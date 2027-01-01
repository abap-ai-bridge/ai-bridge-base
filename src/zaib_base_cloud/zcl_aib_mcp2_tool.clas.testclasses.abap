"! The parts of mcp2 that the glue uses, with the same names and types, so that the dynamic calls are tested
"! without mcp2. The server and its dispatcher are one step: the double answers with fixed JSON.
INTERFACE lif_json.
  METHODS exists
    IMPORTING iv_path          TYPE string
    RETURNING VALUE(rv_exists) TYPE abap_bool.
  METHODS get_string
    IMPORTING iv_path         TYPE string
    RETURNING VALUE(rv_value) TYPE string.
  METHODS get_boolean
    IMPORTING iv_path         TYPE string
    RETURNING VALUE(rv_value) TYPE abap_bool.
  METHODS slice
    IMPORTING iv_path        TYPE string
    RETURNING VALUE(ri_json) TYPE REF TO lif_json.
  METHODS stringify
    RETURNING VALUE(rv_json) TYPE string.
ENDINTERFACE.

INTERFACE lif_server.
  METHODS check_authorization
    IMPORTING area          TYPE string
              server        TYPE string
    RETURNING VALUE(result) TYPE abap_bool.
ENDINTERFACE.

CLASS ltd_json DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES lif_json.
    METHODS constructor
      IMPORTING json TYPE REF TO zcl_aib_json
                id   TYPE i.
  PRIVATE SECTION.
    DATA json TYPE REF TO zcl_aib_json.
    DATA id TYPE i.
    METHODS find
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE zcl_aib_json=>ty_node.
ENDCLASS.
CLASS ltd_json IMPLEMENTATION.
  METHOD constructor.
    me->json = json.
    me->id = id.
  ENDMETHOD.
  METHOD find.
    SPLIT substring( val = path off = 1 ) AT `/` INTO TABLE DATA(names).
    result-id = id.
    LOOP AT names INTO DATA(name).
      DATA(children) = json->children( result-id ).
      CLEAR result.
      IF name CO `0123456789`.
        READ TABLE children INTO result INDEX CONV i( name ).
      ELSE.
        READ TABLE children INTO result WITH KEY name = name.
      ENDIF.
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.
  METHOD lif_json~exists.
    rv_exists = xsdbool( find( iv_path )-id <> 0 ).
  ENDMETHOD.
  METHOD lif_json~get_string.
    rv_value = find( iv_path )-value.
  ENDMETHOD.
  METHOD lif_json~get_boolean.
    rv_value = xsdbool( find( iv_path )-value = `true` ).
  ENDMETHOD.
  METHOD lif_json~slice.
    ri_json = NEW ltd_json( json = json id = find( iv_path )-id ).
  ENDMETHOD.
  METHOD lif_json~stringify.
    rv_json = json->to_json( id ).
  ENDMETHOD.
ENDCLASS.

CLASS ltd_server DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES lif_server.
    CLASS-DATA is_allowed TYPE abap_bool.
    "! Answer to tools/call
    CLASS-DATA answer TYPE string.
ENDCLASS.
CLASS ltd_server IMPLEMENTATION.
  METHOD lif_server~check_authorization.
    " Without mcp2 there is no table with addresses
    result = xsdbool( is_allowed = abap_true AND area IS INITIAL AND server IS INITIAL ).
  ENDMETHOD.
ENDCLASS.

"! Not a server
CLASS ltd_other DEFINITION FINAL.
ENDCLASS.
CLASS ltd_other IMPLEMENTATION.
ENDCLASS.

CLASS ltd_rpc DEFINITION FINAL.
  PUBLIC SECTION.
    TYPES:
      BEGIN OF rpc_error,
        code    TYPE i,
        message TYPE string,
        data    TYPE REF TO lif_json,
      END OF rpc_error,
      BEGIN OF request,
        method TYPE string,
        params TYPE REF TO lif_json,
      END OF request,
      BEGIN OF response,
        jsonrpc TYPE string,
        result  TYPE REF TO lif_json,
        error   TYPE rpc_error,
      END OF response.
    CLASS-METHODS to_document
      IMPORTING json          TYPE string
      RETURNING VALUE(result) TYPE REF TO lif_json.
    CLASS-METHODS parse_request
      IMPORTING json          TYPE string
      RETURNING VALUE(result) TYPE request.
ENDCLASS.
CLASS ltd_rpc IMPLEMENTATION.
  METHOD to_document.
    TRY.
        result = NEW ltd_json( json = zcl_aib_json=>parse_string( json ) id = zcl_aib_json=>root_id ).
      CATCH zcx_aib_json.
        cl_abap_unit_assert=>fail( json ).
    ENDTRY.
  ENDMETHOD.
  METHOD parse_request.
    DATA(document) = to_document( json ).
    result-method = document->get_string( `/method` ).
    result-params = document->slice( `/params` ).
  ENDMETHOD.
ENDCLASS.

CLASS ltd_dispatcher DEFINITION FINAL.
  PUBLIC SECTION.
    METHODS constructor
      IMPORTING mcp_server TYPE REF TO lif_server.
    METHODS dispatch
      IMPORTING request       TYPE ltd_rpc=>request
      RETURNING VALUE(result) TYPE ltd_rpc=>response.
  PRIVATE SECTION.
    DATA server TYPE REF TO lif_server.
ENDCLASS.
CLASS ltd_dispatcher IMPLEMENTATION.
  METHOD constructor.
    server = mcp_server.
  ENDMETHOD.
  METHOD dispatch.
    DATA json TYPE string.
    cl_abap_unit_assert=>assert_bound( server ).
    CASE request-method.
      WHEN `initialize`.
        json = `{"instructions":"Ten digits","capabilities":{"tools":{},"prompts":{},"resources":{}}}`.
      WHEN `tools/list`.
        IF request-params->get_string( `/cursor` ) = `page2`.
          json = `{"tools":[{"name":"remove","inputSchema":{"type":"object"}}]}`.
        ELSE.
          json = `{"tools":[{"name":"Order-Read","title":"Read","description":"Reads","inputSchema":{"type":"object"},`
              && `"outputSchema":{"type":"object","properties":{}},"annotations":{"readOnlyHint":true}},`
              && `{"name":"create","inputSchema":{"type":"object"},"outputSchema":{"type":"array"},`
              && `"annotations":{"destructiveHint":false}},`
              && `{"name":"batch","inputSchema":{"type":"object"},"execution":{"taskSupport":"required"}}],`
              && `"nextCursor":"page2"}`.
        ENDIF.
      WHEN `tools/call`.
        IF ltd_server=>answer IS INITIAL.
          result-error-code = -32602.
          result-error-message = `Refused`.
          RETURN.
        ENDIF.
        json = replace( val = ltd_server=>answer sub = `&name` with = request-params->get_string( `/name` ) ).
        json = replace( val = json sub = `&no` with = request-params->get_string( `/arguments/no` ) ).
    ENDCASE.
    result-result = ltd_rpc=>to_document( json ).
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_test DEFINITION DEFERRED.
CLASS zcl_aib_mcp2_tool DEFINITION LOCAL FRIENDS ltcl_test.
CLASS ltcl_test DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    METHODS setup.
    METHODS teardown.
    METHODS definition
      IMPORTING tool          TYPE zaib_tool-tool_name
                class         TYPE zaib_tool-source DEFAULT 'LTD_SERVER'
      RETURNING VALUE(result) TYPE zif_aib_tool=>ty_definition
      RAISING   zcx_aib_tool.
    METHODS error_of
      IMPORTING tool          TYPE zaib_tool-tool_name
                class         TYPE zaib_tool-source DEFAULT 'LTD_SERVER'
      RETURNING VALUE(result) TYPE string.
    "! @parameter answer | what the tool of mcp2 returns
    "! @parameter result | the answer for the client or the error text
    METHODS call
      IMPORTING answer        TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS definitions FOR TESTING RAISING cx_static_check.
    METHODS no_definition FOR TESTING.
    METHODS not_a_server FOR TESTING.
    METHODS tool_names FOR TESTING.
    METHODS server FOR TESTING RAISING cx_static_check.
    METHODS answers FOR TESTING.
    METHODS errors FOR TESTING.
    METHODS no_authorization FOR TESTING.
    METHODS without_mcp2 FOR TESTING.
ENDCLASS.
CLASS ltcl_test IMPLEMENTATION.
  METHOD setup.
    zcl_aib_mcp2_tool=>names = VALUE #( rpc = `LTD_RPC` dispatcher = `LTD_DISPATCHER` server = `LIF_SERVER`
                                        json = `LIF_JSON` servers_table = `ZAIB_NOT_THERE` ).
    CLEAR zcl_aib_mcp2_tool=>cache.
    ltd_server=>is_allowed = abap_true.
  ENDMETHOD.
  METHOD teardown.
    CLEAR: zcl_aib_mcp2_tool=>names, zcl_aib_mcp2_tool=>cache.
  ENDMETHOD.
  METHOD definition.
    DATA(instance) = NEW zcl_aib_mcp2_tool( ).
    instance->zif_aib_tool_config~configure( tool = tool source = class ).
    result = instance->zif_aib_tool~get_definition( ).
  ENDMETHOD.
  METHOD error_of.
    TRY.
        definition( tool = tool class = class ).
      CATCH zcx_aib_tool INTO DATA(error).
        result = error->get_text( ).
    ENDTRY.
  ENDMETHOD.
  METHOD call.
    ltd_server=>answer = answer.
    DATA(instance) = NEW zcl_aib_mcp2_tool( ).
    instance->zif_aib_tool_config~configure( tool = 'order_read' source = 'LTD_SERVER' ).
    TRY.
        result = instance->zif_aib_tool~execute( VALUE #( args_json = `{"no":"17"}` ) )-json.
      CATCH zcx_aib_tool INTO DATA(error).
        result = |ERROR { error->get_text( ) }|.
    ENDTRY.
  ENDMETHOD.
  METHOD definitions.
    cl_abap_unit_assert=>assert_equals( act = definition( 'order_read' ) exp = VALUE zif_aib_tool=>ty_definition(
      activity = zif_aib_tool=>activity_read input_schema = `{"type":"object"}`
      output_schema = `{"type":"object","properties":{}}` ) ).
    " Only objects are possible as output
    cl_abap_unit_assert=>assert_equals( act = definition( 'create' ) exp = VALUE zif_aib_tool=>ty_definition(
      activity = zif_aib_tool=>activity_create input_schema = `{"type":"object"}` ) ).
    " On the second page, and without hints it counts as writing
    cl_abap_unit_assert=>assert_equals( act = definition( 'sd__remove' )-activity exp = zif_aib_tool=>activity_change ).
  ENDMETHOD.
  METHOD no_definition.
    cl_abap_unit_assert=>assert_char_cp( act = error_of( 'batch' ) exp = `batch only runs as a background task*` ).
    cl_abap_unit_assert=>assert_char_cp( act = error_of( 'unknown' ) exp = `LTD_SERVER has 0 tools*` ).
    " The tool must not become another one
    cl_abap_unit_assert=>assert_char_cp( act = error_of( 'sd_remove' ) exp = `LTD_SERVER has 0 tools*` ).
    cl_abap_unit_assert=>assert_char_cp( act = error_of( tool = 'x' class = 'ZCL_AIB_NOT_THERE' ) exp = `*is missing*` ).
  ENDMETHOD.
  METHOD not_a_server.
    cl_abap_unit_assert=>assert_char_cp( act = error_of( tool = 'x' class = 'LTD_OTHER' ) exp = `*not a server of mcp2*` ).
  ENDMETHOD.
  METHOD tool_names.
    cl_abap_unit_assert=>assert_equals( act = zcl_aib_mcp2_tool=>get_tool_name( `Get.Order-Items2` )
                                        exp = 'get_order_items2' ).
    cl_abap_unit_assert=>assert_equals( act = zcl_aib_mcp2_tool=>get_tool_name( mcp2_name = `read` prefix = 'SD' )
                                        exp = 'sd__read' ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_aib_mcp2_tool=>get_tool_name( `a123456789b123456789c123456789d123456789e` )
      exp = 'a123456789b123456789c123456789d123456789' ).
  ENDMETHOD.
  METHOD server.
    DATA(server) = zcl_aib_mcp2_tool=>read_server( 'ltd_server' ).
    cl_abap_unit_assert=>assert_equals( act = server-instructions exp = `Ten digits` ).
    cl_abap_unit_assert=>assert_equals( act = server-not_offered exp = VALUE string_table( ( `resources` ) ( `prompts` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( server-tools ) exp = 4 ).
    cl_abap_unit_assert=>assert_equals( act = server-tools[ 1 ]-mcp2_name exp = `Order-Read` ).
  ENDMETHOD.
  METHOD answers.
    cl_abap_unit_assert=>assert_equals(
      act = call( `{"content":[{"type":"text","text":"x"}],"structuredContent":{"name":"&name","no":"&no"}}` )
      exp = `{"name":"Order-Read","no":"17"}` ).
    cl_abap_unit_assert=>assert_equals( act = call( `{"content":[],"structuredContent":[1,2]}` ) exp = `{"result":[1,2]}` ).
    cl_abap_unit_assert=>assert_equals(
      act = call( `{"content":[{"type":"text","text":"a"},{"type":"text","text":"b"},{"type":"audio","data":"AA"},`
               && `{"type":"resource","resource":{"uri":"a:b","text":"c"}},{"type":"resource","resource":{"blob":"AA"}}]}` )
      exp = `{"text":"a\nb","resources":[{"type":"resource","resource":{"uri":"a:b","text":"c"}}],`
         && `"leftOut":["audio","resource"]}` ).
    cl_abap_unit_assert=>assert_equals( act = call( `{"content":[]}` ) exp = `{}` ).
  ENDMETHOD.
  METHOD errors.
    cl_abap_unit_assert=>assert_equals( act = call( `{"content":[{"type":"text","text":"Locked"}],"isError":true}` )
                                        exp = `ERROR Locked` ).
    cl_abap_unit_assert=>assert_equals( act = call( `{"content":[],"isError":true}` )
                                        exp = `ERROR The tool reports an error without a text.` ).
    cl_abap_unit_assert=>assert_equals( act = call( `` ) exp = `ERROR Refused` ).
  ENDMETHOD.
  METHOD no_authorization.
    ltd_server=>is_allowed = abap_false.
    cl_abap_unit_assert=>assert_equals( act = call( `{"content":[]}` ) exp = `ERROR No authorization for this tool.` ).
  ENDMETHOD.
  METHOD without_mcp2.
    zcl_aib_mcp2_tool=>names-server = `ZIF_AIB_NOT_THERE`.
    cl_abap_unit_assert=>assert_char_cp( act = error_of( 'order_read' ) exp = `The library mcp2 is not installed*` ).
  ENDMETHOD.
ENDCLASS.
