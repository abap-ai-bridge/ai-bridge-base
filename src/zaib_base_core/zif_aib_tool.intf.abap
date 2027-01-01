"! Contract of a tool. No COMMIT and no ROLLBACK inside a tool, the call chain commits a writing tool
"! after success and only then reports it. A tool that calls an SAP function with its own COMMIT has to say so in its class.
"! Not yet: precheck, elicitation.
INTERFACE zif_aib_tool PUBLIC.
  CONSTANTS activity_read TYPE c LENGTH 2 VALUE '03'.
  CONSTANTS activity_create TYPE c LENGTH 2 VALUE '01'.
  CONSTANTS activity_delete TYPE c LENGTH 2 VALUE '06'.
  "! Change existing data. Not 02: that is the right to maintain the toolset itself
  CONSTANTS activity_change TYPE c LENGTH 2 VALUE '23'.
  "! A business step such as release, approve or cancel
  CONSTANTS activity_execute TYPE c LENGTH 2 VALUE '16'.
  TYPES:
    BEGIN OF ty_definition,
      input_schema  TYPE string,
      output_schema TYPE string,
      activity      TYPE c LENGTH 2,
    END OF ty_definition,
    BEGIN OF ty_request,
      args_json TYPE string,
      max_rows  TYPE i,
    END OF ty_request,
    BEGIN OF ty_result,
      json      TYPE string,
      row_count TYPE i,
      truncated TYPE abap_bool,
    END OF ty_result.
  METHODS get_definition
    RETURNING VALUE(result) TYPE ty_definition
    RAISING   zcx_aib_tool.
  METHODS execute
    IMPORTING request       TYPE ty_request
    RETURNING VALUE(result) TYPE ty_result
    RAISING   zcx_aib_tool.
ENDINTERFACE.
