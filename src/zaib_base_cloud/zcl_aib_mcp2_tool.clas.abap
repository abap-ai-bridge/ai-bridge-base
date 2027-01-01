"! Glue for existing servers built with the open source library mcp2 (github.com/abap-ai/mcp2). The server class
"! stays as it is, every tool of it is one row in ZAIB_TOOL: CLASS_NAME is this class, SOURCE is the server class.
"! ZCL_AIB_MCP2_SETUP writes the rows.
"! All calls of mcp2 are dynamic, because this class must also be active where mcp2 is not installed.
"! The tool runs through the dispatcher of mcp2, so its own checks of the input still work.
"! A tool that does not say read_only_hint counts as writing. A COMMIT inside the old code cannot be undone here.
CLASS zcl_aib_mcp2_tool DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    INTERFACES zif_aib_tool_config.
    TYPES:
      BEGIN OF ty_tool,
        mcp2_name     TYPE string,
        title         TYPE string,
        description   TYPE string,
        input_schema  TYPE string,
        "! Initial if the tool has none
        output_schema TYPE string,
        activity      TYPE zif_aib_tool=>ty_definition-activity,
        "! Only works as a background task of mcp2, which does not exist here
        needs_task    TYPE abap_bool,
      END OF ty_tool,
      tt_tool TYPE STANDARD TABLE OF ty_tool WITH DEFAULT KEY,
      BEGIN OF ty_server,
        instructions TYPE string,
        "! What the server offers besides tools, for example resources. Not available through the bridge
        not_offered  TYPE string_table,
        tools        TYPE tt_tool,
      END OF ty_server.
    "! Between an own prefix and the name of the tool, if two servers have a tool with the same name
    CONSTANTS prefix_end TYPE string VALUE `__`.
    "! @parameter server_class | class with the interface ZIF_MCP2_SERVER
    CLASS-METHODS read_server
      IMPORTING server_class  TYPE csequence
      RETURNING VALUE(result) TYPE ty_server
      RAISING   zcx_aib_tool.
    "! Name in ZAIB_TOOL: Create-Order is create_order, with the prefix sd it is sd__create_order
    CLASS-METHODS get_tool_name
      IMPORTING mcp2_name     TYPE string
                prefix        TYPE csequence OPTIONAL
      RETURNING VALUE(result) TYPE zaib_tool-tool_name.
  PRIVATE SECTION.
    TYPES:
      "! Replaced in unit tests, which must run without mcp2
      BEGIN OF ty_names,
        rpc           TYPE string,
        dispatcher    TYPE string,
        server        TYPE string,
        json          TYPE string,
        servers_table TYPE string,
      END OF ty_names,
      BEGIN OF ty_cached,
        server_class TYPE string,
        tools        TYPE tt_tool,
      END OF ty_cached.
    CLASS-DATA names TYPE ty_names.
    "! A list of tools asks for the definition of each one, the server builds all of them every time
    CLASS-DATA cache TYPE STANDARD TABLE OF ty_cached WITH DEFAULT KEY.
    DATA tool_name TYPE zaib_tool-tool_name.
    DATA server_class TYPE string.
    CLASS-METHODS get_library
      IMPORTING server_class  TYPE string
      RETURNING VALUE(result) TYPE REF TO lcl_mcp2
      RAISING   zcx_aib_tool.
    CLASS-METHODS read_tools
      IMPORTING library       TYPE REF TO lcl_mcp2
      RETURNING VALUE(result) TYPE tt_tool
      RAISING   zcx_aib_tool.
    METHODS find_tool
      RETURNING VALUE(result) TYPE ty_tool
      RAISING   zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_mcp2_tool IMPLEMENTATION.
  METHOD zif_aib_tool_config~configure.
    me->tool_name = tool.
    me->server_class = to_upper( condense( source ) ).
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    DATA(tool) = find_tool( ).
    IF tool-needs_task = abap_true.
      RAISE EXCEPTION TYPE zcx_aib_tool
        EXPORTING message = |{ tool-mcp2_name } only runs as a background task of mcp2, the AI Bridge has none.|.
    ENDIF.
    result-activity = tool-activity.
    result-input_schema = tool-input_schema.
    result-output_schema = tool-output_schema.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA(tool) = find_tool( ).
    DATA(library) = get_library( server_class ).
    IF library->is_authorized( ) = abap_false.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `No authorization for this tool.`.
    ENDIF.
    DATA(arguments) = request-args_json.
    IF arguments IS INITIAL.
      arguments = `{}`.
    ENDIF.
    DATA(answer) = library->call( method = `tools/call`
                                  params = `{"name":` && zcl_aib_json=>quote( tool-mcp2_name )
                                        && `,"arguments":` && arguments && `}` ).
    result-json = NEW lcl_answer( answer )->to_json( ).
    result-row_count = 1.
  ENDMETHOD.

  METHOD read_server.
    DATA(library) = get_library( to_upper( condense( server_class ) ) ).
    result-tools = read_tools( library ).
    DATA(hello) = library->call( method = `initialize`
                                 params = `{"protocolVersion":"2025-11-25","capabilities":{},`
                                       && `"clientInfo":{"name":"abap-ai-bridge","version":"1"}}` ).
    result-instructions = hello->get_string( `/instructions` ).
    LOOP AT VALUE string_table( ( `resources` ) ( `prompts` ) ( `completions` ) ( `tasks` ) ) INTO DATA(capability).
      IF hello->exists( |/capabilities/{ capability }| ) = abap_true.
        APPEND capability TO result-not_offered.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_tool_name.
    DATA name TYPE string.
    DATA(source) = to_lower( mcp2_name ).
    DO strlen( source ) TIMES.
      DATA(character) = substring( val = source off = sy-index - 1 len = 1 ).
      IF character CO `abcdefghijklmnopqrstuvwxyz0123456789_`.
        name = name && character.
      ELSE.
        name = name && `_`.
      ENDIF.
    ENDDO.
    IF prefix IS NOT INITIAL.
      name = to_lower( condense( prefix ) ) && prefix_end && name.
    ENDIF.
    result = name. " cut off at the length of the field
  ENDMETHOD.

  METHOD get_library.
    IF names IS INITIAL.
      names-rpc           = `ZCL_MCP2_JSONRPC`.
      names-dispatcher    = `ZCL_MCP2_DISPATCH_LEGACY`.
      names-server        = `ZIF_MCP2_SERVER`.
      names-json          = `ZIF_MCP2_AJSON`.
      names-servers_table = `ZMCP2_SERVERS`.
    ENDIF.
    result = NEW #( rpc           = names-rpc
                    dispatcher    = names-dispatcher
                    server        = names-server
                    json          = names-json
                    servers_table = names-servers_table
                    server_class  = server_class ).
  ENDMETHOD.

  METHOD read_tools.
    DATA tool TYPE ty_tool.
    DATA params TYPE string VALUE `{}`.
    DO 50 TIMES. " pages
      DATA(list) = library->call( method = `tools/list` params = params ).
      DATA(index) = 1.
      WHILE list->exists( |/tools/{ index }| ) = abap_true.
        DATA(path) = |/tools/{ index }|.
        CLEAR tool.
        tool-mcp2_name    = list->get_string( |{ path }/name| ).
        tool-title        = list->get_string( |{ path }/title| ).
        tool-description  = list->get_string( |{ path }/description| ).
        tool-input_schema = list->to_json( |{ path }/inputSchema| ).
        " MCP allows only objects here
        IF list->get_string( |{ path }/outputSchema/type| ) = `object`.
          tool-output_schema = list->to_json( |{ path }/outputSchema| ).
        ENDIF.
        " Without these hints a tool may do everything, that is what MCP says too
        IF list->get_boolean( |{ path }/annotations/readOnlyHint| ) = abap_true.
          tool-activity = zif_aib_tool=>activity_read.
        ELSEIF list->exists( |{ path }/annotations/destructiveHint| ) = abap_true
            AND list->get_boolean( |{ path }/annotations/destructiveHint| ) = abap_false.
          tool-activity = zif_aib_tool=>activity_create.
        ELSE.
          tool-activity = zif_aib_tool=>activity_change.
        ENDIF.
        tool-needs_task = xsdbool( list->get_string( |{ path }/execution/taskSupport| ) = `required` ).
        APPEND tool TO result.
        index = index + 1.
      ENDWHILE.
      DATA(cursor) = list->get_string( `/nextCursor` ).
      IF cursor IS INITIAL.
        RETURN.
      ENDIF.
      params = `{"cursor":` && zcl_aib_json=>quote( cursor ) && `}`.
    ENDDO.
  ENDMETHOD.

  METHOD find_tool.
    DATA prefix TYPE string.
    DATA rest TYPE string.
    DATA found TYPE tt_tool.
    READ TABLE cache INTO DATA(cached) WITH KEY server_class = server_class.
    IF sy-subrc <> 0.
      cached-server_class = server_class.
      cached-tools = read_tools( get_library( server_class ) ).
      APPEND cached TO cache.
    ENDIF.
    LOOP AT cached-tools INTO DATA(tool).
      IF get_tool_name( tool-mcp2_name ) = tool_name.
        APPEND tool TO found.
      ENDIF.
    ENDLOOP.
    IF found IS INITIAL AND tool_name CS prefix_end.
      SPLIT tool_name AT prefix_end INTO prefix rest.
      LOOP AT cached-tools INTO tool.
        IF get_tool_name( mcp2_name = tool-mcp2_name prefix = prefix ) = tool_name.
          APPEND tool TO found.
        ENDIF.
      ENDLOOP.
    ENDIF.
    IF lines( found ) <> 1.
      RAISE EXCEPTION TYPE zcx_aib_tool
        EXPORTING message = |{ server_class } has { lines( found ) } tools for the name { tool_name }, it must be one.|.
    ENDIF.
    result = found[ 1 ].
  ENDMETHOD.
ENDCLASS.
