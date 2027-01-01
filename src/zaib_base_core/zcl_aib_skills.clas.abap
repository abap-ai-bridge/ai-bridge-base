"! Skills: instructions for the model on how to use the tools of a toolset for one kind of work.
"! A user sees a skill only if they can use at least one tool of its toolset at the access point.
CLASS zcl_aib_skills DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CONSTANTS max_body_chars TYPE i VALUE 100000.
    "! More than clients take from one server
    CONSTANTS max_skills TYPE i VALUE 100.
    TYPES:
      BEGIN OF ty_skill,
        name        TYPE string,
        description TYPE string,
        text        TYPE string, " the whole file SKILL.md with its header
        size        TYPE i,      " bytes of it in UTF-8
        digest      TYPE string, " SHA-256 of these bytes, lower case
      END OF ty_skill,
      tt_skill TYPE STANDARD TABLE OF ty_skill WITH DEFAULT KEY.
    METHODS constructor
      IMPORTING invoker TYPE REF TO zif_aib_invoker.
    "! By name. A skill that cannot be read is left out
    METHODS list
      IMPORTING context       TYPE zif_aib_invoker=>ty_context
      RETURNING VALUE(result) TYPE tt_skill.
    "! Initial if the skill does not exist for this user
    METHODS read
      IMPORTING context       TYPE zif_aib_invoker=>ty_context
                name          TYPE string
      RETURNING VALUE(result) TYPE ty_skill.
    "! For the maintenance. Works on the values handed over, so it also checks what is not saved yet
    CLASS-METHODS check
      IMPORTING skill TYPE zaib_skill
      RAISING   zcx_aib_tool.
  PRIVATE SECTION.
    DATA invoker TYPE REF TO zif_aib_invoker.
    "! The file as clients expect it
    METHODS build
      IMPORTING skill         TYPE zaib_skill
      RETURNING VALUE(result) TYPE ty_skill
      RAISING   zcx_aib_json cx_abap_message_digest.
ENDCLASS.
CLASS zcl_aib_skills IMPLEMENTATION.
  METHOD constructor.
    me->invoker = invoker.
  ENDMETHOD.

  METHOD list.
    DATA toolsets TYPE SORTED TABLE OF zaib_skill-toolset WITH UNIQUE KEY table_line.
    DATA skills TYPE STANDARD TABLE OF zaib_skill WITH DEFAULT KEY.
    DATA toolset TYPE zaib_skill-toolset.
    DATA new_skill TYPE ty_skill.
    SELECT * FROM zaib_skill
      WHERE status = @zif_aib_catalog=>status-released OR status = @zif_aib_catalog=>status-deprecated
      ORDER BY skill_name
      INTO TABLE @skills.
    IF skills IS INITIAL.
      RETURN. " most systems: save the work for the tools
    ENDIF.
    " The list of tools has passed all checks: status, lock, authorization and data protection
    LOOP AT invoker->list( context ) INTO DATA(tool).
      toolset = tool-toolset.
      INSERT toolset INTO TABLE toolsets.
    ENDLOOP.
    LOOP AT skills INTO DATA(skill).
      READ TABLE toolsets WITH TABLE KEY table_line = skill-toolset TRANSPORTING NO FIELDS.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      TRY.
          new_skill = build( skill ).
        CATCH zcx_aib_json cx_abap_message_digest.
          CONTINUE.
      ENDTRY.
      APPEND new_skill TO result.
      IF lines( result ) = max_skills.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD read.
    READ TABLE list( context ) WITH KEY name = name INTO result.
    IF sy-subrc <> 0.
      CLEAR result.
    ENDIF.
  ENDMETHOD.

  METHOD check.
    DATA name TYPE string.
    DATA toolset TYPE zaib_toolset-toolset.
    name = skill-skill_name.
    IF name IS INITIAL OR name CN `abcdefghijklmnopqrstuvwxyz0123456789-`
        OR name CP `-*` OR name CP `*-` OR name CS `--`.
      RAISE EXCEPTION TYPE zcx_aib_tool
        EXPORTING message = `Skill name: only a to z, 0 to 9 and single hyphens between them are allowed.`.
    ENDIF.
    IF name = `anthropic-skills`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `This skill name is reserved.`.
    ENDIF.
    IF skill-status <> zif_aib_catalog=>status-draft AND skill-status <> zif_aib_catalog=>status-released
        AND skill-status <> zif_aib_catalog=>status-deprecated AND skill-status <> zif_aib_catalog=>status-removed.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `The status must be D, R, P or X.`.
    ENDIF.
    SELECT SINGLE toolset FROM zaib_toolset WHERE toolset = @skill-toolset INTO @toolset.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `The skill needs an existing toolset.`.
    ENDIF.
    IF skill-description CS `---`.
      " Clients take it for the end of the header
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `The description must not contain three hyphens.`.
    ENDIF.
    IF strlen( skill-body ) > max_body_chars.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |The text must not be longer than { max_body_chars } characters.|.
    ENDIF.
    IF skill-body CP `---*`.
      RAISE EXCEPTION TYPE zcx_aib_tool
        EXPORTING message = `Leave out the header with the three hyphens, it is made from name and description.`.
    ENDIF.
    IF skill-status <> zif_aib_catalog=>status-released AND skill-status <> zif_aib_catalog=>status-deprecated.
      RETURN. " a draft may have gaps
    ENDIF.
    IF skill-description IS INITIAL.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Description is mandatory, the model chooses the skill by it.`.
    ENDIF.
    IF skill-body IS INITIAL.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `The text is mandatory.`.
    ENDIF.
  ENDMETHOD.

  METHOD build.
    DATA body TYPE string.
    DATA bytes TYPE xstring.
    DATA hash TYPE string.
    " Browsers and SAP GUI send CR and LF
    body = replace( val = skill-body sub = cl_abap_char_utilities=>cr_lf with = cl_abap_char_utilities=>newline occ = 0 ).
    result-name = skill-skill_name.
    result-description = skill-description.
    " A JSON text is also a valid YAML text. Without quotes, YAML would take a name such as 007 for a number
    result-text = `---` && cl_abap_char_utilities=>newline
               && `name: ` && zcl_aib_json=>quote( result-name ) && cl_abap_char_utilities=>newline
               && `description: ` && zcl_aib_json=>quote( result-description ) && cl_abap_char_utilities=>newline
               && `---` && cl_abap_char_utilities=>newline && cl_abap_char_utilities=>newline
               && body && cl_abap_char_utilities=>newline.
    bytes = zcl_aib_utf8=>encode( result-text ).
    result-size = xstrlen( bytes ).
    cl_abap_message_digest=>calculate_hash_for_raw( EXPORTING if_algorithm  = `SHA256`
                                                              if_data       = bytes
                                                    IMPORTING ef_hashstring = hash ).
    result-digest = to_lower( hash ).
  ENDMETHOD.
ENDCLASS.
