"! Registers all tools of an existing mcp2 server, for setup classes that run with F9 in ADT. See ZCL_AIB_MCP2_TOOL.
"! No COMMIT: in ADT the end of the program does it.
"! Creates access point and toolset if they are missing and leaves everything that exists as it is. So it can run
"! again after the server got new tools.
CLASS zcl_aib_mcp2_setup DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_server,
        access_id    TYPE zaib_access-access_id,
        toolset      TYPE zaib_toolset-toolset,
        server_class TYPE zaib_tool-class_name,
        "! Only if a tool with the same name exists already: with sd the tool create_order is sd__create_order
        prefix       TYPE string,
        "! Otherwise the tools are drafts, which no client sees
        release      TYPE abap_bool,
      END OF ty_server.
    "! Returns what happened, one line for each tool, and raises no exception
    METHODS write
      IMPORTING server        TYPE ty_server
      RETURNING VALUE(result) TYPE string_table.
  PRIVATE SECTION.
    CONSTANTS handler TYPE zaib_tool-class_name VALUE 'ZCL_AIB_MCP2_TOOL'.
    METHODS check
      IMPORTING server TYPE ty_server
      RAISING   zcx_aib_tool.
    METHODS write_frame
      IMPORTING server       TYPE ty_server
                instructions TYPE string.
    "! @parameter result | line for the report
    METHODS write_tool
      IMPORTING server        TYPE ty_server
                tool          TYPE zcl_aib_mcp2_tool=>ty_tool
      RETURNING VALUE(result) TYPE string.
    "! What to do next, and what the bridge does not take over
    METHODS get_hints
      IMPORTING server        TYPE ty_server
                content       TYPE zcl_aib_mcp2_tool=>ty_server
      RETURNING VALUE(result) TYPE string_table.
ENDCLASS.
CLASS zcl_aib_mcp2_setup IMPLEMENTATION.
  METHOD write.
    DATA(new_server) = server.
    new_server-access_id = to_upper( server-access_id ).
    new_server-toolset = to_upper( server-toolset ).
    new_server-server_class = to_upper( server-server_class ).
    TRY.
        check( new_server ).
        DATA(content) = zcl_aib_mcp2_tool=>read_server( new_server-server_class ).
      CATCH zcx_aib_tool INTO DATA(error).
        APPEND |ERROR, nothing written: { error->get_text( ) }| TO result.
        RETURN.
    ENDTRY.
    write_frame( server = new_server instructions = content-instructions ).
    LOOP AT content-tools INTO DATA(tool).
      APPEND write_tool( server = new_server tool = tool ) TO result.
    ENDLOOP.
    APPEND LINES OF get_hints( server = new_server content = content ) TO result.
  ENDMETHOD.

  METHOD check.
    DATA(checks) = NEW zcl_aib_tool_check( ).
    checks->check_id( server-access_id ).
    checks->check_id( server-toolset ).
    IF server-prefix IS NOT INITIAL.
      checks->check_tool_name( server-prefix ).
    ENDIF.
  ENDMETHOD.

  METHOD write_frame.
    " INSERT of one row just sets sy-subrc = 4 if the row exists, so nobody's settings are overwritten
    INSERT zaib_access FROM @( VALUE #( access_id = server-access_id status = zif_aib_catalog=>status-released
                                        langu = 'E' calls_per_min = 30 description = server-access_id
                                        instructions = instructions ) ).
    INSERT zaib_toolset FROM @( VALUE #( toolset = server-toolset status = zif_aib_catalog=>status-released
                                         description = server-toolset ) ).
    INSERT zaib_acc_toolset FROM @( VALUE #( access_id = server-access_id toolset = server-toolset ) ).
  ENDMETHOD.

  METHOD write_tool.
    DATA(row) = VALUE zaib_tool(
      tool_name   = zcl_aib_mcp2_tool=>get_tool_name( mcp2_name = tool-mcp2_name prefix = server-prefix )
      toolset     = server-toolset
      class_name  = handler
      source      = server-server_class
      status      = zif_aib_catalog=>status-draft
      max_rows    = 50
      description = COND #( WHEN tool-description IS NOT INITIAL THEN tool-description ELSE tool-title ) ).
    SELECT SINGLE FROM zaib_tool FIELDS toolset, class_name, source WHERE tool_name = @row-tool_name INTO @DATA(existing).
    IF sy-subrc = 0.
      IF existing-toolset = row-toolset AND existing-class_name = row-class_name AND existing-source = row-source.
        result = |{ row-tool_name }: exists already, not changed.|.
      ELSE.
        result = |ERROR { row-tool_name }: the name is used in toolset { existing-toolset }, { existing-class_name } |
              && |{ existing-source }. Set PREFIX.|.
      ENDIF.
      RETURN.
    ENDIF.
    INSERT zaib_tool FROM @row.

    result = |{ row-tool_name }: |.
    IF server-release = abap_true.
      TRY.
          row-status = zif_aib_catalog=>status-released.
          NEW zcl_aib_tool_check( )->check( tool = row fields = VALUE #( ) ).
          UPDATE zaib_tool SET status = @row-status WHERE tool_name = @row-tool_name.
          result = result && `released`.
        CATCH zcx_aib_tool INTO DATA(error).
          result = |{ result }ERROR, stays a draft: { error->get_text( ) }|.
      ENDTRY.
    ELSE.
      result = result && `draft`.
    ENDIF.
    result = result && SWITCH string( tool-activity
      WHEN zif_aib_tool=>activity_read   THEN `, reads (activity 03).`
      WHEN zif_aib_tool=>activity_create THEN `, creates data (activity 01).`
      ELSE `, may change or delete data (activity 23), because READ_ONLY_HINT is not set.` ).
    IF row-tool_name <> tool-mcp2_name.
      result = |{ result } Its name in mcp2 is { tool-mcp2_name }.|.
    ENDIF.
    IF strlen( tool-description ) > 255.
      result = result && ` The description was cut off after 255 characters.`.
    ENDIF.
    IF tool-needs_task = abap_true AND server-release = abap_false.
      result = result && ` It only runs as a background task of mcp2 and cannot be released.`.
    ENDIF.
  ENDMETHOD.

  METHOD get_hints.
    SELECT SINGLE FROM zaib_access FIELDS may_write, instructions WHERE access_id = @server-access_id INTO @DATA(access).
    LOOP AT content-tools TRANSPORTING NO FIELDS WHERE activity <> zif_aib_tool=>activity_read.
      IF access-may_write = abap_false.
        APPEND |Access point { server-access_id } may not write, so clients do not see the tools that change data.| TO result.
      ENDIF.
      EXIT.
    ENDLOOP.
    IF content-instructions IS NOT INITIAL AND access-instructions <> content-instructions.
      APPEND |Not taken over: instructions of the server. Add them to access point { server-access_id } if needed.| TO result.
    ENDIF.
    IF content-not_offered IS NOT INITIAL.
      APPEND |Not available through the AI Bridge: { concat_lines_of( table = content-not_offered sep = `, ` ) }.| TO result.
    ENDIF.
    APPEND |Users need ZAIB_TOOL with ACTVT 03 and the activity of the tool, ZAIB_TSET { server-toolset }.| TO result.
  ENDMETHOD.
ENDCLASS.
