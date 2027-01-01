"! Superclass for the global class of a toolset. It knows the tools of the toolset, each one is a local class.
"! A subclass only redefines CREATE_TOOL. In ZAIB_TOOL it is CLASS_NAME of all its tools, SOURCE says which one is meant.
CLASS zcl_aib_toolset DEFINITION PUBLIC ABSTRACT CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool FINAL METHODS get_definition execute describe_call.
    INTERFACES zif_aib_tool_config FINAL METHODS configure.
    INTERFACES zif_aib_after_save FINAL METHODS execute.
  PROTECTED SECTION.
    "! @parameter source | SOURCE in ZAIB_TOOL, in upper case
    "! @parameter result | the tool, nothing if SOURCE is unknown
    METHODS create_tool ABSTRACT
      IMPORTING source        TYPE zaib_tool-source
      RETURNING VALUE(result) TYPE REF TO zif_aib_tool.
  PRIVATE SECTION.
    DATA source TYPE zaib_tool-source.
    DATA tool TYPE REF TO zif_aib_tool.
    DATA result TYPE zif_aib_tool=>ty_result.
    METHODS check_tool
      RAISING zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_toolset IMPLEMENTATION.
  METHOD zif_aib_tool_config~configure.
    me->source = to_upper( source ).
    me->tool = create_tool( me->source ).
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    check_tool( ).
    result = me->tool->get_definition( ).
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    check_tool( ).
    me->result = me->tool->execute( request ).
    result = me->result.
  ENDMETHOD.

  METHOD zif_aib_tool~describe_call.
    check_tool( ).
    result = me->tool->describe_call( request ).
  ENDMETHOD.

  METHOD zif_aib_after_save~execute.
    " A tool without the superclass may have no such step
    IF me->tool IS INSTANCE OF zif_aib_after_save.
      me->result = CAST zif_aib_after_save( me->tool )->execute( ).
    ENDIF.
    result = me->result.
  ENDMETHOD.

  METHOD check_tool.
    IF me->tool IS NOT BOUND.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |SOURCE "{ me->source }" has no line in CREATE_TOOL of the class.|.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
