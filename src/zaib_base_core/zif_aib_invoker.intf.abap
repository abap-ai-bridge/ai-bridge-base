"! The only way to a tool, for MCP servers and for outbound processes
INTERFACE zif_aib_invoker PUBLIC.
  CONSTANTS:
    BEGIN OF status,
      success TYPE c LENGTH 1 VALUE 'S',
      error   TYPE c LENGTH 1 VALUE 'B', " input or business logic, the model may see the text
      unavail TYPE c LENGTH 1 VALUE 'N', " does not exist or not allowed
      limit   TYPE c LENGTH 1 VALUE 'L', " too many calls, the model may see the text
      failure TYPE c LENGTH 1 VALUE 'X', " internal error, only a reference is returned
      question TYPE c LENGTH 1 VALUE 'Q', " nothing happened yet, a person must answer MESSAGE first
      declined TYPE c LENGTH 1 VALUE 'C', " the person did not agree, the model may see the text
    END OF status,
    "! As in MCP
    BEGIN OF action,
      accept  TYPE string VALUE `accept`,
      decline TYPE string VALUE `decline`,
      cancel  TYPE string VALUE `cancel`, " closed without an answer
    END OF action,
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
      can_ask   TYPE abap_bool,          " the client can show a question to a person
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
      toolset       TYPE c LENGTH 30,
      result_view   TYPE c LENGTH 1, " ZIF_AIB_CATALOG=>RESULT_VIEW
    END OF ty_tool,
    tt_tool TYPE STANDARD TABLE OF ty_tool WITH DEFAULT KEY,
    BEGIN OF ty_outcome,
      status  TYPE c LENGTH 1,
      json    TYPE string,
      message TYPE string,
      question_id TYPE string, " only for a question, comes back with the answer
      is_in_sap   TYPE abap_bool, " the person answers on a page of this system, then the same call is repeated
    END OF ty_outcome,
    BEGIN OF ty_answer,
      question_id TYPE string,
      action      TYPE string, " ACTION, initial: nobody was asked yet
    END OF ty_answer.
  METHODS list
    IMPORTING context       TYPE ty_context
    RETURNING VALUE(result) TYPE tt_tool.
  "! Text of the access point for the model. Initial if the user may use none of its tools.
  METHODS get_instructions
    IMPORTING context       TYPE ty_context
    RETURNING VALUE(result) TYPE string.
  "! Raises no exception, every outcome is a status
  "! @parameter answer | only when the same call is repeated after a question
  METHODS call
    IMPORTING context       TYPE ty_context
              tool          TYPE string
              args_json     TYPE string
              answer        TYPE ty_answer OPTIONAL
    RETURNING VALUE(result) TYPE ty_outcome.
ENDINTERFACE.
