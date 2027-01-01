"! A JSON document of mcp2. Paths are like /tools/1/name, the first entry of a table is 1.
CLASS lcl_json DEFINITION FINAL.
  PUBLIC SECTION.
    "! @parameter type | name of the interface of the document
    METHODS constructor
      IMPORTING document TYPE REF TO object
                type     TYPE string.
    METHODS exists
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    "! Initial if it does not exist
    METHODS get_string
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS get_boolean
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS to_json
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE string.
  PRIVATE SECTION.
    DATA document TYPE REF TO object.
    DATA type TYPE string.
ENDCLASS.
CLASS lcl_json IMPLEMENTATION.
  METHOD constructor.
    me->document = document.
    me->type = type.
  ENDMETHOD.

  METHOD exists.
    DATA(method) = type && `~EXISTS`.
    CALL METHOD document->(method)
      EXPORTING
        iv_path   = path
      RECEIVING
        rv_exists = result.
  ENDMETHOD.

  METHOD get_string.
    DATA(method) = type && `~GET_STRING`.
    CALL METHOD document->(method)
      EXPORTING
        iv_path  = path
      RECEIVING
        rv_value = result.
  ENDMETHOD.

  METHOD get_boolean.
    DATA(method) = type && `~GET_BOOLEAN`.
    CALL METHOD document->(method)
      EXPORTING
        iv_path  = path
      RECEIVING
        rv_value = result.
  ENDMETHOD.

  METHOD to_json.
    DATA part TYPE REF TO object.
    DATA(method) = type && `~SLICE`.
    CALL METHOD document->(method)
      EXPORTING
        iv_path = path
      RECEIVING
        ri_json = part.
    method = type && `~STRINGIFY`.
    CALL METHOD part->(method)
      RECEIVING
        rv_json = result.
  ENDMETHOD.
ENDCLASS.

"! One server class and the parts of mcp2 that are needed to call it
CLASS lcl_mcp2 DEFINITION FINAL.
  PUBLIC SECTION.
    "! @parameter rpc | class that reads JSON-RPC
    "! @parameter dispatcher | class that checks a request and calls the server
    "! @parameter server | interface of all servers
    "! @parameter json | interface of JSON documents
    "! @parameter servers_table | table with the addresses of the servers
    "! @raising zcx_aib_tool | mcp2 or the server class is missing
    METHODS constructor
      IMPORTING rpc           TYPE string
                dispatcher    TYPE string
                server        TYPE string
                json          TYPE string
                servers_table TYPE string
                server_class  TYPE string
      RAISING   zcx_aib_tool.
    "! The check that the server class may have itself
    METHODS is_authorized
      RETURNING VALUE(result) TYPE abap_bool.
    "! @raising zcx_aib_tool | error of the server, for example a missing argument
    METHODS call
      IMPORTING method        TYPE string
                params        TYPE string
      RETURNING VALUE(result) TYPE REF TO lcl_json
      RAISING   zcx_aib_tool.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_address,
        area   TYPE c LENGTH 255,
        server TYPE c LENGTH 255,
      END OF ty_address,
      tt_address TYPE STANDARD TABLE OF ty_address WITH DEFAULT KEY.
    DATA rpc TYPE string.
    DATA server_type TYPE string.
    DATA json_type TYPE string.
    DATA servers_table TYPE string.
    DATA server_class TYPE string.
    DATA server TYPE REF TO object.
    DATA dispatcher TYPE REF TO object.
    "! Where mcp2 itself serves the class. One empty address if nowhere
    METHODS read_addresses
      RETURNING VALUE(result) TYPE tt_address.
ENDCLASS.
CLASS lcl_mcp2 IMPLEMENTATION.
  METHOD constructor.
    DATA typed_server TYPE REF TO data.
    FIELD-SYMBOLS <server> TYPE any.
    me->rpc = rpc.
    me->server_type = server.
    me->json_type = json.
    me->servers_table = servers_table.
    me->server_class = server_class.
    TRY.
        " A parameter needs a reference of its own type
        CREATE DATA typed_server TYPE REF TO (server_type).
        ASSIGN typed_server->* TO <server>.
      CATCH cx_root INTO DATA(error).
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message  = `The library mcp2 is not installed or lies in another software component than the AI Bridge.`
                    previous = error.
    ENDTRY.
    TRY.
        CREATE OBJECT me->server TYPE (server_class).
        <server> ?= me->server.
      CATCH cx_root INTO error.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message  = |Class { server_class } is missing, lies in another software component |
                            && |or is not a server of mcp2.|
                    previous = error.
    ENDTRY.
    TRY.
        CREATE OBJECT me->dispatcher TYPE (dispatcher)
          EXPORTING
            mcp_server = <server>.
      CATCH cx_root INTO error.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = `This version of mcp2 is not supported.` previous = error.
    ENDTRY.
  ENDMETHOD.

  METHOD is_authorized.
    DATA(method) = server_type && `~CHECK_AUTHORIZATION`.
    LOOP AT read_addresses( ) INTO DATA(address).
      " A dynamic call needs the exact type
      DATA(area) = |{ address-area }|.
      DATA(server_name) = |{ address-server }|.
      CLEAR result.
      CALL METHOD server->(method)
        EXPORTING
          area   = area
          server = server_name
        RECEIVING
          result = result.
      IF result = abap_false.
        RETURN. " with several addresses all of them must be allowed
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD read_addresses.
    TRY.
        SELECT area, server FROM (servers_table)
          WHERE class = @server_class
          INTO TABLE @result.
      CATCH cx_sy_dynamic_osql_error.
        CLEAR result.
    ENDTRY.
    IF result IS INITIAL.
      APPEND VALUE #( ) TO result.
    ENDIF.
  ENDMETHOD.

  METHOD call.
    DATA request TYPE REF TO data.
    DATA response TYPE REF TO data.
    DATA document TYPE REF TO object.
    FIELD-SYMBOLS <request> TYPE any.
    FIELD-SYMBOLS <response> TYPE any.
    FIELD-SYMBOLS <error> TYPE any.
    FIELD-SYMBOLS <value> TYPE any.
    DATA(type) = rpc && `=>REQUEST`.
    CREATE DATA request TYPE (type).
    ASSIGN request->* TO <request>.
    type = rpc && `=>RESPONSE`.
    CREATE DATA response TYPE (type).
    ASSIGN response->* TO <response>.

    DATA(json) = `{"jsonrpc":"2.0","id":1,"method":"` && method && `","params":` && params && `}`.
    CALL METHOD (rpc)=>('PARSE_REQUEST')
      EXPORTING
        json   = json
      RECEIVING
        result = <request>.
    CALL METHOD dispatcher->('DISPATCH')
      EXPORTING
        request = <request>
      RECEIVING
        result  = <response>.

    ASSIGN COMPONENT 'ERROR' OF STRUCTURE <response> TO <error>.
    ASSIGN COMPONENT 'CODE' OF STRUCTURE <error> TO <value>.
    IF <value> <> 0.
      ASSIGN COMPONENT 'MESSAGE' OF STRUCTURE <error> TO <value>.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ <value> }|.
    ENDIF.
    ASSIGN COMPONENT 'RESULT' OF STRUCTURE <response> TO <value>.
    document ?= <value>.
    result = NEW #( document = document type = json_type ).
  ENDMETHOD.
ENDCLASS.

"! Turns the answer of a tool of mcp2 into the one JSON object that a tool of the bridge returns
CLASS lcl_answer DEFINITION FINAL.
  PUBLIC SECTION.
    METHODS constructor
      IMPORTING answer TYPE REF TO lcl_json.
    "! @raising zcx_aib_tool | the tool itself reports an error
    METHODS to_json
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
  PRIVATE SECTION.
    DATA answer TYPE REF TO lcl_json.
    DATA texts TYPE string_table.
    "! Links to resources and resources with a text, as JSON
    DATA resources TYPE string_table.
    "! Kinds of content that the bridge cannot pass on, as JSON strings
    DATA left_out TYPE string_table.
    METHODS read_content.
ENDCLASS.
CLASS lcl_answer IMPLEMENTATION.
  METHOD constructor.
    me->answer = answer.
    read_content( ).
  ENDMETHOD.

  METHOD read_content.
    DATA(index) = 1.
    WHILE answer->exists( |/content/{ index }| ) = abap_true.
      DATA(path) = |/content/{ index }|.
      DATA(type) = answer->get_string( |{ path }/type| ).
      IF type = `text`.
        APPEND answer->get_string( |{ path }/text| ) TO texts.
      ELSEIF type = `resource_link` OR ( type = `resource` AND answer->exists( |{ path }/resource/blob| ) = abap_false ).
        APPEND answer->to_json( path ) TO resources.
      ELSE.
        APPEND zcl_aib_json=>quote( type ) TO left_out.
      ENDIF.
      index = index + 1.
    ENDWHILE.
  ENDMETHOD.

  METHOD to_json.
    DATA parts TYPE string_table.
    DATA(text) = concat_lines_of( table = texts sep = |\n| ).
    IF answer->get_boolean( `/isError` ) = abap_true.
      IF text IS INITIAL.
        text = `The tool reports an error without a text.`.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = text.
    ENDIF.
    IF answer->exists( `/structuredContent` ) = abap_true.
      result = answer->to_json( `/structuredContent` ).
      IF result CP `{*`.
        RETURN. " the texts beside it usually say the same
      ENDIF.
      APPEND `"result":` && result TO parts. " a table, but MCP wants an object
    ELSEIF texts IS NOT INITIAL.
      APPEND `"text":` && zcl_aib_json=>quote( text ) TO parts.
    ENDIF.
    IF resources IS NOT INITIAL.
      APPEND `"resources":[` && concat_lines_of( table = resources sep = `,` ) && `]` TO parts.
    ENDIF.
    IF left_out IS NOT INITIAL.
      APPEND `"leftOut":[` && concat_lines_of( table = left_out sep = `,` ) && `]` TO parts.
    ENDIF.
    result = `{` && concat_lines_of( table = parts sep = `,` ) && `}`.
  ENDMETHOD.
ENDCLASS.
