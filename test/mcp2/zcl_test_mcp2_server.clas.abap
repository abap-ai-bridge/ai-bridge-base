"! A server as customers write it with mcp2. Knows nothing of the AI Bridge.
CLASS zcl_test_mcp2_server DEFINITION PUBLIC INHERITING FROM zcl_mcp2_tool_server_base CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS zif_mcp2_server~get_name REDEFINITION.
    METHODS zif_mcp2_server~get_version REDEFINITION.
    METHODS zif_mcp2_server~get_instructions REDEFINITION.
    METHODS zif_mcp2_server~supports_prompts REDEFINITION.
    METHODS zif_mcp2_server~check_authorization REDEFINITION.
    CLASS-DATA forbidden_area TYPE string.
  PROTECTED SECTION.
    METHODS define_tools REDEFINITION.
    METHODS call_tool REDEFINITION.
ENDCLASS.
CLASS zcl_test_mcp2_server IMPLEMENTATION.
  METHOD zif_mcp2_server~get_name.
    result = `test`.
  ENDMETHOD.
  METHOD zif_mcp2_server~get_version.
    result = `1`.
  ENDMETHOD.
  METHOD zif_mcp2_server~get_instructions.
    result = `Order numbers have ten digits.`.
  ENDMETHOD.
  METHOD zif_mcp2_server~supports_prompts.
    result = abap_true.
  ENDMETHOD.
  METHOD zif_mcp2_server~check_authorization.
    result = xsdbool( forbidden_area IS INITIAL OR area <> forbidden_area ).
  ENDMETHOD.
  METHOD define_tools.
    DATA(schema) = NEW zcl_mcp2_schema_builder( )->add_string( name = `customer` required = abap_true
      )->add_integer( name = `quantity` )->to_json( ).
    result = VALUE #(
      ( name = `Order-Read` title = `Read` description = `Reads an order` input_schema = schema
        annotations = VALUE #( read_only_hint = abap_true ) )
      ( name = `order_create` description = `Creates an order` input_schema = schema
        annotations = VALUE #( destructive_hint_set = abap_true ) )
      ( name = `order_change` description = `Changes an order` )
      ( name = `order_batch` description = `Long work` task_support = `required` )
      ( name = `mixed` description = `Several contents` annotations = VALUE #( read_only_hint = abap_true ) )
      ( name = `crash` description = `Dumps` annotations = VALUE #( read_only_hint = abap_true ) ) ).
  ENDMETHOD.
  METHOD call_tool.
    DATA number TYPE i.
    DATA response TYPE REF TO zcl_mcp2_resp_call_tool.
    DATA:
      BEGIN OF order,
        customer TYPE string,
        quantity TYPE i,
      END OF order.
    CASE request->get_name( ).
      WHEN `Order-Read`.
        order-customer = request->require_arg_string( `customer` ).
        order-quantity = request->get_arg_integer( `quantity` ).
        result = zcl_mcp2_resp_call_tool=>structured_data( order ).
      WHEN `order_create`.
        IF request->get_arg_integer( `quantity` ) = 0.
          result = zcl_mcp2_resp_call_tool=>error_text( `Quantity must not be 0.` ).
        ELSE.
          result = zcl_mcp2_resp_call_tool=>text( |Order for "{ request->get_arg_string( `customer` ) }"| ).
        ENDIF.
      WHEN `order_change`.
        " Not with the helper methods of the class: the transpiler does not know RAISE EXCEPTION NEW
        RAISE EXCEPTION TYPE zcx_mcp2_error EXPORTING error_code = -32602 error_msg = `Order is locked`.
      WHEN `mixed`.
        response = NEW #( ).
        response->add_text( `one` ).
        response->add_text( `two` ).
        response->add_image( data = `AAAA` mime_type = `image/png` ).
        response->add_resource_link( VALUE #( uri = `a://b` name = `b` ) ).
        result = response.
      WHEN `crash`.
        number = 1 / number.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
