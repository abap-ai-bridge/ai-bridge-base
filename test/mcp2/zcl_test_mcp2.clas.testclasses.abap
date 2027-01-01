"! The glue together with the real library mcp2 and a server as customers write it
CLASS ltcl_test DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    METHODS setup.
    METHODS create
      IMPORTING tool          TYPE string
                class         TYPE string DEFAULT `ZCL_TEST_MCP2_SERVER`
      RETURNING VALUE(result) TYPE REF TO zif_aib_tool.
    "! The answer or the error text
    METHODS call
      IMPORTING tool          TYPE string
                args          TYPE string DEFAULT `{}`
      RETURNING VALUE(result) TYPE string.
    METHODS definitions FOR TESTING RAISING cx_static_check.
    METHODS answers FOR TESTING.
    METHODS own_authorization FOR TESTING.
    METHODS demo_server_of_mcp2 FOR TESTING RAISING cx_static_check.
    METHODS register FOR TESTING RAISING cx_static_check.
    METHODS register_with_prefix FOR TESTING RAISING cx_static_check.
    METHODS unknown_class FOR TESTING.
ENDCLASS.
CLASS ltcl_test IMPLEMENTATION.
  METHOD setup.
    DELETE FROM zmcp2_servers.
    DELETE FROM zaib_tool.
    DELETE FROM zaib_access.
    CLEAR zcl_test_mcp2_server=>forbidden_area.
  ENDMETHOD.
  METHOD create.
    DATA(instance) = NEW zcl_aib_mcp2_tool( ).
    instance->zif_aib_tool_config~configure( tool = CONV #( tool ) source = CONV #( class ) ).
    result = instance.
  ENDMETHOD.
  METHOD call.
    TRY.
        result = create( tool )->execute( VALUE #( args_json = args ) )-json.
      CATCH zcx_aib_tool INTO DATA(error).
        result = |ERROR { error->get_text( ) }|.
    ENDTRY.
  ENDMETHOD.
  METHOD definitions.
    DATA(definition) = create( `order_read` )->get_definition( ).
    cl_abap_unit_assert=>assert_equals( act = definition-activity exp = zif_aib_tool=>activity_read ).
    cl_abap_unit_assert=>assert_char_cp( act = definition-input_schema exp = `{*"required":["customer"]*}` ).
    cl_abap_unit_assert=>assert_initial( definition-output_schema ).
    definition = create( `order_create` )->get_definition( ).
    cl_abap_unit_assert=>assert_equals( act = definition-activity exp = zif_aib_tool=>activity_create ).
    definition = create( `order_change` )->get_definition( ).
    cl_abap_unit_assert=>assert_equals( act = definition-activity exp = zif_aib_tool=>activity_change ).
    cl_abap_unit_assert=>assert_equals( act = definition-input_schema exp = `{"type":"object"}` ).
    LOOP AT VALUE string_table( ( `order_batch` ) ( `order_delete` ) ) INTO DATA(tool).
      TRY.
          create( tool )->get_definition( ).
          cl_abap_unit_assert=>fail( tool ).
        CATCH zcx_aib_tool.
          CONTINUE.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.
  METHOD answers.
    cl_abap_unit_assert=>assert_equals( act = call( tool = `order_read` args = `{"customer":"17","quantity":3}` )
                                        exp = `{"customer":"17","quantity":3}` ).
    cl_abap_unit_assert=>assert_equals( act = call( tool = `order_create` args = `{"customer":"17","quantity":3}` )
                                        exp = `{"text":"Order for \"17\""}` ).
    cl_abap_unit_assert=>assert_equals( act = call( tool = `order_create` args = `{"customer":"17"}` )
                                        exp = `ERROR Quantity must not be 0.` ).
    " mcp2 checks the input too
    cl_abap_unit_assert=>assert_char_cp( act = call( `order_read` ) exp = `ERROR Invalid tool input*customer*` ).
    cl_abap_unit_assert=>assert_char_cp( act = call( `order_change` ) exp = `ERROR *Order is locked*` ).
    cl_abap_unit_assert=>assert_equals( act = call( `mixed` )
      exp = `{"text":"one\ntwo","resources":[{"name":"b","type":"resource_link","uri":"a://b"}],"leftOut":["image"]}` ).
    TRY.
        call( `crash` ).
        cl_abap_unit_assert=>fail( ).
      CATCH cx_root INTO DATA(error). " the call chain hides the text from the client
        cl_abap_unit_assert=>assert_bound( error ).
    ENDTRY.
  ENDMETHOD.
  METHOD own_authorization.
    zcl_test_mcp2_server=>forbidden_area = `SALES`.
    DATA(args) = `{"customer":"17"}`.
    cl_abap_unit_assert=>assert_char_cp( act = call( tool = `order_read` args = args ) exp = `{*` ).
    INSERT zmcp2_servers FROM @( VALUE #( area = 'PUBLIC' server = 'ORDERS' class = 'ZCL_TEST_MCP2_SERVER' ) ).
    cl_abap_unit_assert=>assert_char_cp( act = call( tool = `order_read` args = args ) exp = `{*` ).
    INSERT zmcp2_servers FROM @( VALUE #( area = 'SALES' server = 'ORDERS' class = 'ZCL_TEST_MCP2_SERVER' ) ).
    cl_abap_unit_assert=>assert_equals( act = call( tool = `order_read` args = args )
                                        exp = `ERROR No authorization for this tool.` ).
  ENDMETHOD.
  METHOD demo_server_of_mcp2.
    DATA(tool) = create( tool = `text_stats` class = `ZCL_MCP2_DEMO_BASIC` ).
    cl_abap_unit_assert=>assert_char_cp( act = tool->get_definition( )-output_schema exp = `{*"chars"*}` ).
    cl_abap_unit_assert=>assert_char_cp( act = tool->execute( VALUE #( args_json = `{"text":"a bc"}` ) )-json
                                         exp = `{"chars":4*"words":2}` ).
  ENDMETHOD.
  METHOD register.
    DATA(server) = VALUE zcl_aib_mcp2_setup=>ty_server( access_id = 'old' toolset = 'OLD' release = abap_true
                                                        server_class = 'zcl_test_mcp2_server' ).
    DATA(report) = concat_lines_of( table = NEW zcl_aib_mcp2_setup( )->write( server ) sep = |\n| ).
    cl_abap_unit_assert=>assert_char_cp( act = report
      exp = `*order_read: released, reads*Its name in mcp2 is Order-Read.*order_create: released, creates*` ).
    cl_abap_unit_assert=>assert_char_cp( act = report exp = `*order_batch: ERROR, stays a draft*` ).
    cl_abap_unit_assert=>assert_char_cp( act = report exp = `*may not write*Not available through the AI Bridge: prompts.*` ).
    SELECT SINGLE instructions FROM zaib_access WHERE access_id = 'OLD' INTO @DATA(instructions).
    cl_abap_unit_assert=>assert_equals( act = instructions exp = `Order numbers have ten digits.` ).
    SELECT COUNT(*) FROM zaib_tool WHERE status = 'R' INTO @DATA(released).
    cl_abap_unit_assert=>assert_equals( act = released exp = 5 ).
    DATA(lines) = NEW zcl_aib_mcp2_setup( )->write( server ).
    cl_abap_unit_assert=>assert_equals( act = lines[ 1 ] exp = `order_read: exists already, not changed.` ).
  ENDMETHOD.
  METHOD register_with_prefix.
    INSERT zaib_tool FROM @( VALUE #( tool_name = 'order_read' toolset = 'OTHER' class_name = 'X' ) ).
    DATA(server) = VALUE zcl_aib_mcp2_setup=>ty_server( access_id = 'OLD' toolset = 'OLD'
                                                        server_class = 'ZCL_TEST_MCP2_SERVER' ).
    DATA(lines) = NEW zcl_aib_mcp2_setup( )->write( server ).
    cl_abap_unit_assert=>assert_char_cp( act = lines[ 1 ] exp = `ERROR order_read: the name is used in toolset OTHER*` ).
    server-prefix = `sd`.
    lines = NEW zcl_aib_mcp2_setup( )->write( server ).
    cl_abap_unit_assert=>assert_char_cp( act = lines[ 1 ] exp = `sd__order_read: draft, reads*` ).
    cl_abap_unit_assert=>assert_char_cp( act = call( tool = `sd__order_read` args = `{"customer":"1"}` ) exp = `{*` ).
  ENDMETHOD.
  METHOD unknown_class.
    TRY.
        zcl_aib_mcp2_tool=>read_server( 'ZCL_NOT_THERE' ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `Class ZCL_NOT_THERE is missing*` ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
