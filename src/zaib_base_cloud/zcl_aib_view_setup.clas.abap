"! Registers a reading tool on a CDS view, for setup classes that run with F9 in ADT.
"! No COMMIT: in ADT the end of the program does it, the installation kit commits itself.
"! Creates access point and toolset if they are missing and leaves existing ones as they are.
CLASS zcl_aib_view_setup DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES:
      tt_field TYPE STANDARD TABLE OF zaib_tool_field WITH EMPTY KEY,
      BEGIN OF ty_tool,
        access_id   TYPE zaib_access-access_id,
        toolset     TYPE zaib_toolset-toolset,
        tool_name   TYPE zaib_tool-tool_name,
        view        TYPE zaib_tool-source,
        description TYPE zaib_tool-description,
        max_rows    TYPE zaib_tool-max_rows, " initial = 50
        fields      TYPE tt_field,           " in output order, TOOL_NAME and POS are filled here
      END OF ty_tool.
    "! Replaces the tool if it exists for the same view and toolset. Returns what happened as text and raises no exception.
    "! A tool with a broken definition stays a draft, so no client sees it.
    METHODS write
      IMPORTING tool          TYPE ty_tool
      RETURNING VALUE(result) TYPE string.
  PRIVATE SECTION.
    CONSTANTS handler TYPE zaib_tool-class_name VALUE 'ZCL_AIB_TOOL_VIEW'.
    METHODS check
      IMPORTING tool TYPE ty_tool
      RAISING   zcx_aib_tool.
    METHODS write_rows
      IMPORTING tool TYPE ty_tool.
    "! Checks the written tool the way a call does
    METHODS report
      IMPORTING tool          TYPE ty_tool
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_view_setup IMPLEMENTATION.
  METHOD write.
    DATA(new_tool) = tool.
    new_tool-access_id = to_upper( tool-access_id ).
    new_tool-toolset = to_upper( tool-toolset ).
    new_tool-view = to_upper( tool-view ).
    TRY.
        check( new_tool ).
      CATCH zcx_aib_tool INTO DATA(error).
        result = |ERROR, nothing written: { error->get_text( ) }|.
        RETURN.
    ENDTRY.
    write_rows( new_tool ).
    TRY.
        result = report( new_tool ).
      CATCH zcx_aib_tool INTO error.
        UPDATE zaib_tool SET status = @zif_aib_catalog=>status-draft WHERE tool_name = @new_tool-tool_name.
        result = |ERROR, { new_tool-tool_name } stays a draft: { error->get_text( ) }|.
    ENDTRY.
  ENDMETHOD.

  METHOD check.
    IF tool-access_id IS INITIAL OR tool-toolset IS INITIAL OR tool-view IS INITIAL OR tool-description IS INITIAL.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Access point, toolset, view and description are mandatory.`.
    ENDIF.
    DATA(name) = CONV string( tool-tool_name ).
    IF name IS INITIAL OR name CN `abcdefghijklmnopqrstuvwxyz0123456789_`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Tool name: only a to z, 0 to 9 and _ are allowed.`.
    ENDIF.
    " The access point is part of the address
    DATA(ids) = |{ tool-access_id }{ tool-toolset }|.
    IF ids CN `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Access point and toolset: only A to Z, 0 to 9 and _ are allowed.`.
    ENDIF.
    SELECT SINGLE FROM zaib_tool FIELDS toolset, class_name, source WHERE tool_name = @tool-tool_name INTO @DATA(existing).
    IF sy-subrc = 0 AND ( existing-toolset <> tool-toolset OR existing-class_name <> handler
                          OR existing-source <> tool-view ).
      RAISE EXCEPTION TYPE zcx_aib_tool
        EXPORTING message = |{ name } already exists in toolset { existing-toolset } with { existing-class_name } |
               && |{ existing-source }. Choose another tool name.|.
    ENDIF.
  ENDMETHOD.

  METHOD write_rows.
    DATA fields TYPE tt_field.
    " INSERT of one row just sets sy-subrc = 4 if the row exists, so nobody's settings are overwritten
    INSERT zaib_access FROM @( VALUE #( access_id = tool-access_id status = zif_aib_catalog=>status-released
                                        langu = 'E' calls_per_min = 30 description = tool-access_id ) ).
    INSERT zaib_toolset FROM @( VALUE #( toolset = tool-toolset status = zif_aib_catalog=>status-released
                                         description = tool-toolset ) ).
    INSERT zaib_acc_toolset FROM @( VALUE #( access_id = tool-access_id toolset = tool-toolset ) ).
    MODIFY zaib_tool FROM @( VALUE #( tool_name   = tool-tool_name
                                      toolset     = tool-toolset
                                      class_name  = handler
                                      source      = tool-view
                                      status      = zif_aib_catalog=>status-released
                                      max_rows    = COND #( WHEN tool-max_rows > 0 THEN tool-max_rows ELSE 50 )
                                      description = tool-description ) ).
    LOOP AT tool-fields INTO DATA(field).
      field-tool_name = tool-tool_name.
      field-pos = sy-tabix.
      field-field_name = to_upper( field-field_name ).
      " A field listed twice would dump at the INSERT below, the last one wins
      DELETE fields WHERE field_name = field-field_name.
      APPEND field TO fields.
    ENDLOOP.
    DELETE FROM zaib_tool_field WHERE tool_name = @tool-tool_name.
    INSERT zaib_tool_field FROM TABLE @fields.
  ENDMETHOD.

  METHOD report.
    DATA catalog TYPE REF TO zif_aib_catalog.
    DATA factory TYPE REF TO zif_aib_factory.
    DATA authorizer TYPE REF TO zif_aib_authorizer.
    catalog = NEW zcl_aib_catalog( ).
    factory = NEW zcl_aib_factory( ).
    authorizer = NEW zcl_aib_authorizer( ).
    DATA(entry) = catalog->read_one( access_id = tool-access_id tool = CONV #( tool-tool_name ) ).
    factory->create( entry )->get_definition( ).
    result = |{ tool-tool_name } is registered at access point { tool-access_id }.|.
    IF entry-is_locked = abap_true.
      result = |{ result } It is locked in ZAIB_LOCK, nobody can call it.|.
    ENDIF.
    IF ( entry-access_status <> zif_aib_catalog=>status-released
         AND entry-access_status <> zif_aib_catalog=>status-deprecated )
        OR ( entry-toolset_status <> zif_aib_catalog=>status-released
         AND entry-toolset_status <> zif_aib_catalog=>status-deprecated ).
      result = |{ result } Access point or toolset is not released, nobody can call it.|.
    ENDIF.
    DATA(may_use) = authorizer->may_use_tool( toolset  = entry-toolset
                                              tool     = entry-tool_name
                                              activity = zif_aib_tool=>activity_read ).
    result = |{ result } { sy-uname } { COND #( WHEN may_use = abap_true THEN `may` ELSE `may NOT` ) } use it.|
          && | Others need ZAIB_TOOL with ACTVT 03, ZAIB_TSET { tool-toolset }, ZAIB_TNAM { to_upper( tool-tool_name ) }.|.
  ENDMETHOD.
ENDCLASS.
