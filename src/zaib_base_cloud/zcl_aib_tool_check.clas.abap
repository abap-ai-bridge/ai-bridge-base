"! Is a tool complete enough for its status? For everything that maintains tools.
"! Works on the values handed over, so it also checks what is not saved yet.
CLASS zcl_aib_tool_check DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CONSTANTS view_handler TYPE zaib_tool-class_name VALUE 'ZCL_AIB_TOOL_VIEW'.
    "! Everybody may save a draft with gaps. A tool that clients can call must have a working definition.
    METHODS check
      IMPORTING tool   TYPE zaib_tool
                fields TYPE zcl_aib_tool_view=>tt_config
      RAISING   zcx_aib_tool.
    METHODS check_tool_name
      IMPORTING name TYPE csequence
      RAISING   zcx_aib_tool.
    "! For toolsets and access points
    METHODS check_id
      IMPORTING id TYPE csequence
      RAISING   zcx_aib_tool.
    CLASS-METHODS is_callable
      IMPORTING status        TYPE zaib_tool-status
      RETURNING VALUE(result) TYPE abap_bool.
  PRIVATE SECTION.
    METHODS check_json_names
      IMPORTING fields TYPE zcl_aib_tool_view=>tt_config
      RAISING   zcx_aib_tool.
    METHODS check_definition
      IMPORTING tool   TYPE zaib_tool
                fields TYPE zcl_aib_tool_view=>tt_config
      RAISING   zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_tool_check IMPLEMENTATION.
  METHOD check.
    check_tool_name( tool-tool_name ).
    IF tool-toolset IS INITIAL.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Toolset is mandatory.`.
    ENDIF.
    IF tool-max_rows < 0.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Maximum rows must not be negative.`.
    ENDIF.
    IF is_callable( tool-status ) = abap_false.
      RETURN.
    ENDIF.
    IF tool-description IS INITIAL.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Description is mandatory, the model chooses the tool by it.`.
    ENDIF.
    check_json_names( fields ).
    check_definition( tool = tool fields = fields ).
  ENDMETHOD.

  METHOD check_tool_name.
    DATA(text) = CONV string( name ).
    IF text IS INITIAL OR text CN `abcdefghijklmnopqrstuvwxyz0123456789_`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Tool name: only a to z, 0 to 9 and _ are allowed.`.
    ENDIF.
  ENDMETHOD.

  METHOD check_id.
    DATA(text) = CONV string( id ).
    IF text IS INITIAL OR text CN `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Access point and toolset: only A to Z, 0 to 9 and _ are allowed.`.
    ENDIF.
  ENDMETHOD.

  METHOD is_callable.
    result = xsdbool( status = zif_aib_catalog=>status-released OR status = zif_aib_catalog=>status-deprecated ).
  ENDMETHOD.

  METHOD check_json_names.
    DATA names TYPE string_table.
    LOOP AT fields INTO DATA(field).
      DATA(name) = CONV string( field-json_name ).
      IF name IS INITIAL OR name CN `abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_`.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Field { field-field_name }: the name for the client may only |
                                                 && `contain letters, digits and _.`.
      ENDIF.
      READ TABLE names WITH KEY table_line = name TRANSPORTING NO FIELDS.
      IF sy-subrc = 0.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Name { name } is used for two fields.|.
      ENDIF.
      APPEND name TO names.
    ENDLOOP.
  ENDMETHOD.

  METHOD check_definition.
    DATA factory TYPE REF TO zif_aib_factory.
    DATA view_tool TYPE REF TO zcl_aib_tool_view.
    factory = NEW zcl_aib_factory( ).
    DATA(instance) = factory->create( VALUE #( tool_name = tool-tool_name class_name = tool-class_name source = tool-source ) ).
    IF instance IS INSTANCE OF zcl_aib_tool_view.
      " Also for subclasses. The fields may not be saved yet, so the tool must not read them itself.
      view_tool ?= instance.
      view_tool->check( source = tool-source fields = fields ).
      RETURN.
    ENDIF.
    IF fields IS NOT INITIAL.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Only tools with { view_handler } have fields.|.
    ENDIF.
    instance->get_definition( ).
  ENDMETHOD.
ENDCLASS.
