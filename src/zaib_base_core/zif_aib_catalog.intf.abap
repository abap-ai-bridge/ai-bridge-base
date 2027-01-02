"! Internal: the only read access to access points, toolsets, tools and locks
INTERFACE zif_aib_catalog PUBLIC.
  CONSTANTS:
    BEGIN OF status,
      draft      TYPE c LENGTH 1 VALUE 'D',
      released   TYPE c LENGTH 1 VALUE 'R',
      deprecated TYPE c LENGTH 1 VALUE 'P', " still works
      removed    TYPE c LENGTH 1 VALUE 'X',
    END OF status,
    BEGIN OF kind,
      server  TYPE c LENGTH 1 VALUE ' ', " MCP clients call in, tools come from toolsets
      process TYPE c LENGTH 1 VALUE 'P', " ABAP calls a model, tools are assigned one by one
    END OF kind,
    BEGIN OF lock_kind,
      access  TYPE c LENGTH 1 VALUE 'A',
      toolset TYPE c LENGTH 1 VALUE 'S',
      tool    TYPE c LENGTH 1 VALUE 'T',
    END OF lock_kind,
    "! How much is logged. Initial at an access point: the toolset decides. Initial there too: full in SAP, and the MCP server
    "! in front of SAP decides for its own log.
    BEGIN OF log_level,
      full  TYPE c LENGTH 1 VALUE 'F',
      short TYPE c LENGTH 1 VALUE 'S', " without the arguments
      none  TYPE c LENGTH 1 VALUE 'N', " only refused, failed and writing calls, and these short
    END OF log_level,
    "! Must a person agree before a writing tool runs? Only a client that can show a question can ask in the chat.
    BEGIN OF confirmation,
      if_possible TYPE c LENGTH 1 VALUE ' ', " a client that cannot ask runs the tool without a question
      mandatory   TYPE c LENGTH 1 VALUE 'M', " a client that cannot ask cannot use the tool
      in_sap      TYPE c LENGTH 1 VALUE 'A', " always, on a page of this system that the person opens by link
      never       TYPE c LENGTH 1 VALUE 'N',
    END OF confirmation,
    "! How a client that can show pages in the chat shows the result to the person. The model gets the same data in any case.
    BEGIN OF result_view,
      none  TYPE c LENGTH 1 VALUE ' ', " only the answer of the model
      table TYPE c LENGTH 1 VALUE 'T',
    END OF result_view,
    "! Where a call runs. Only a client that can wait for the result later lets it run in the background.
    BEGIN OF run_mode,
      direct     TYPE c LENGTH 1 VALUE ' ', " the client waits for the answer
      background TYPE c LENGTH 1 VALUE 'B', " if the client can do that, otherwise as above
    END OF run_mode.
  TYPES:
    BEGIN OF ty_entry,
      tool_name      TYPE zaib_tool-tool_name,
      toolset        TYPE zaib_tool-toolset,
      class_name     TYPE zaib_tool-class_name,
      source         TYPE zaib_tool-source,
      status         TYPE zaib_tool-status,
      max_rows       TYPE zaib_tool-max_rows,
      description    TYPE zaib_tool-description, " in the language of the access point, if there is one
      access_kind    TYPE zaib_access-kind,
      access_status  TYPE zaib_access-status,
      toolset_status TYPE zaib_toolset-status,
      calls_per_min  TYPE zaib_access-calls_per_min,
      may_write      TYPE abap_bool,          " the access point offers writing tools too
      is_off         TYPE abap_bool,          " switched off for this process
      is_locked      TYPE abap_bool,          " access point, toolset or tool
      lock_reason    TYPE zaib_lock-reason,
      log_sap        TYPE zaib_access-log_sap, " never initial
      log_edge       TYPE zaib_access-log_edge, " initial: not set, the edge decides
      is_protected   TYPE abap_bool,          " the model must only see placeholders, set at the toolset
      confirmation   TYPE zaib_tool-confirmation,
      result_view    TYPE zaib_tool-result_view,
      run_mode       TYPE zaib_tool-run_mode,
    END OF ty_entry,
    tt_entry TYPE STANDARD TABLE OF ty_entry WITH DEFAULT KEY,
    tt_tool_name TYPE STANDARD TABLE OF zaib_tool-tool_name WITH DEFAULT KEY.
  "! All tools of the access point by name, including unreleased ones
  METHODS read_all
    IMPORTING access_id     TYPE zaib_acc_toolset-access_id
    RETURNING VALUE(result) TYPE tt_entry.
  "! Initial if the tool does not belong to the access point
  METHODS read_one
    IMPORTING access_id     TYPE zaib_acc_toolset-access_id
              tool          TYPE string
    RETURNING VALUE(result) TYPE ty_entry.
  "! Tools without which a process must not start, whether they can be used or not
  METHODS read_mandatory
    IMPORTING access_id     TYPE zaib_access-access_id
    RETURNING VALUE(result) TYPE tt_tool_name.
  METHODS read_instructions
    IMPORTING access_id     TYPE zaib_access-access_id
    RETURNING VALUE(result) TYPE string.
  "! For calls of a tool that does not belong to the access point
  METHODS read_log_level DEFAULT IGNORE
    IMPORTING access_id     TYPE zaib_access-access_id
    RETURNING VALUE(result) TYPE zaib_access-log_sap.
ENDINTERFACE.
