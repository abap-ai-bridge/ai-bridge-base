"! Tools of the demo scenarios that need their own code. SOURCE in ZAIB_TOOL says which one is meant.
"! A new tool is a local class and one line in CONFIGURE, not another global class.
CLASS zcl_aib_scenario_tools DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    INTERFACES zif_aib_tool_config.
    CONSTANTS:
      BEGIN OF tools,
        invoice_check TYPE zaib_tool-source VALUE 'INVOICE_CHECK',
      END OF tools.
  PRIVATE SECTION.
    DATA tool TYPE REF TO zif_aib_tool.
    METHODS check_configured
      RAISING zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_scenario_tools IMPLEMENTATION.
  METHOD zif_aib_tool_config~configure.
    CLEAR me->tool.
    CASE source.
      WHEN tools-invoice_check.
        me->tool = NEW lcl_invoice_check( ).
    ENDCASE.
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    check_configured( ).
    result = me->tool->get_definition( ).
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    check_configured( ).
    result = me->tool->execute( request ).
  ENDMETHOD.

  METHOD check_configured.
    IF me->tool IS NOT BOUND.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `SOURCE is empty or names no tool of ZCL_AIB_SCENARIO_TOOLS.` ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.
