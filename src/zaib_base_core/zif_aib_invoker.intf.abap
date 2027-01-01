"! The only way to a tool, for MCP servers and for outbound processes
INTERFACE zif_aib_invoker PUBLIC.
  CONSTANTS:
    BEGIN OF status,
      success TYPE c LENGTH 1 VALUE 'S',
      error   TYPE c LENGTH 1 VALUE 'B', " input or business logic, the model may see the text
      unavail TYPE c LENGTH 1 VALUE 'N', " does not exist or not allowed
      limit   TYPE c LENGTH 1 VALUE 'L', " too many calls, the model may see the text
      failure TYPE c LENGTH 1 VALUE 'X', " internal error, only a reference is returned
    END OF status,
    BEGIN OF direction,
      inbound  TYPE c LENGTH 1 VALUE 'I', " an MCP client calls a server
      outbound TYPE c LENGTH 1 VALUE 'O', " an ABAP process uses the tools itself
    END OF direction.
  TYPES:
    BEGIN OF ty_context,
      direction TYPE c LENGTH 1,         " I inbound, O outbound
      access_id TYPE c LENGTH 30,
      caller    TYPE c LENGTH 120,       " as stated by the client, never use for authorization
      trace_id  TYPE c LENGTH 64,
      vault     TYPE REF TO zif_aib_vault, " only with it tools of a toolset with data protection can be used
    END OF ty_context,
    BEGIN OF ty_tool,
      name          TYPE string,
      description   TYPE string,
      input_schema  TYPE string,
      output_schema TYPE string,
      read_only     TYPE abap_bool,
      destructive   TYPE abap_bool, " may delete or change existing data
      log_edge      TYPE c LENGTH 1, " ZIF_AIB_CATALOG=>LOG_LEVEL for an MCP server in front of SAP, may be initial
      is_protected  TYPE abap_bool,     " shows placeholders instead of real values
    END OF ty_tool,
    tt_tool TYPE STANDARD TABLE OF ty_tool WITH DEFAULT KEY,
    BEGIN OF ty_outcome,
      status  TYPE c LENGTH 1,
      json    TYPE string,
      message TYPE string,
    END OF ty_outcome.
  METHODS list
    IMPORTING context       TYPE ty_context
    RETURNING VALUE(result) TYPE tt_tool.
  "! Text of the access point for the model. Initial if the user may use none of its tools.
  METHODS get_instructions
    IMPORTING context       TYPE ty_context
    RETURNING VALUE(result) TYPE string.
  "! Raises no exception, every outcome is a status
  METHODS call
    IMPORTING context       TYPE ty_context
              tool          TYPE string
              args_json     TYPE string
    RETURNING VALUE(result) TYPE ty_outcome.
ENDINTERFACE.
