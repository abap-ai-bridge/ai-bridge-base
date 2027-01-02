"! Table ZAIB_TASK: calls that run in the background, with their results. Everybody sees only their own.
"! Only writes, the commit is done by ZIF_AIB_TX.
CLASS zcl_aib_tasks DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CONSTANTS:
      BEGIN OF status,
        waiting   TYPE c LENGTH 1 VALUE 'W',
        running   TYPE c LENGTH 1 VALUE 'R',
        finished  TYPE c LENGTH 1 VALUE 'F',
        cancelled TYPE c LENGTH 1 VALUE 'C', " before it began
      END OF status.
    "! The result contains business data, so it does not stay longer than this
    CONSTANTS valid_seconds TYPE i VALUE 86400.
    "! A dump leaves the task as it is. After this time nobody waits any longer.
    CONSTANTS patience_seconds TYPE i VALUE 1800.
    METHODS create
      IMPORTING context       TYPE zif_aib_invoker=>ty_context
                tool          TYPE zaib_task-tool_name
                args_json     TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   cx_uuid_error.
    "! Initial if it does not exist, is too old or belongs to another user or access point
    METHODS read
      IMPORTING task_id       TYPE string
                access_id     TYPE zaib_task-access_id
      RETURNING VALUE(result) TYPE zaib_task.
    "! Waits or runs for too long
    METHODS is_overdue
      IMPORTING task          TYPE zaib_task
      RETURNING VALUE(result) TYPE abap_bool.
    "! Takes the call out of the queue, so that it never runs twice
    "! @parameter result | initial: cancelled, already begun or not a task of this user
    METHODS begin
      IMPORTING task_id       TYPE string
      RETURNING VALUE(result) TYPE zaib_task.
    METHODS finish
      IMPORTING task_id TYPE string
                outcome TYPE zif_aib_invoker=>ty_outcome.
    "! Nothing happens if it has begun already
    METHODS cancel
      IMPORTING task_id TYPE string.
    METHODS delete
      IMPORTING task_id TYPE string.
  PRIVATE SECTION.
    METHODS to_key
      IMPORTING task_id       TYPE string
      RETURNING VALUE(result) TYPE zaib_task-task_id.
ENDCLASS.
CLASS zcl_aib_tasks IMPLEMENTATION.
  METHOD create.
    DATA row TYPE zaib_task.
    GET TIME STAMP FIELD row-created_at.
    DELETE FROM zaib_task WHERE expires_at < @row-created_at.
    row-task_id    = cl_system_uuid=>create_uuid_c32_static( ).
    row-uname      = sy-uname.
    row-status     = status-waiting.
    row-access_id  = context-access_id.
    row-tool_name  = tool.
    row-caller     = context-caller.
    row-trace_id   = context-trace_id.
    row-args_json  = args_json.
    row-changed_at = row-created_at.
    row-expires_at = cl_abap_tstmp=>add( tstmp = row-created_at secs = valid_seconds ).
    INSERT zaib_task FROM @row.
    result = row-task_id.
  ENDMETHOD.

  METHOD read.
    DATA now TYPE timestamp.
    DATA key TYPE zaib_task-task_id.
    key = to_key( task_id ).
    GET TIME STAMP FIELD now.
    SELECT SINGLE * FROM zaib_task
      WHERE task_id = @key AND uname = @sy-uname AND access_id = @access_id AND expires_at >= @now
      INTO @result.
  ENDMETHOD.

  METHOD is_overdue.
    DATA now TYPE timestamp.
    DATA limit TYPE timestamp.
    IF task-status <> status-waiting AND task-status <> status-running.
      RETURN.
    ENDIF.
    GET TIME STAMP FIELD now.
    limit = cl_abap_tstmp=>add( tstmp = task-changed_at secs = patience_seconds ).
    result = boolc( limit < now ).
  ENDMETHOD.

  METHOD begin.
    DATA no_args TYPE string.
    DATA now TYPE timestamp.
    DATA key TYPE zaib_task-task_id.
    key = to_key( task_id ).
    GET TIME STAMP FIELD now.
    " One statement: of two starts at the same time only one changes the row
    UPDATE zaib_task SET status = 'R', changed_at = @now
      WHERE task_id = @key AND uname = @sy-uname AND status = 'W'.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    SELECT SINGLE * FROM zaib_task WHERE task_id = @key INTO @result.
    UPDATE zaib_task SET args_json = @no_args WHERE task_id = @key. " not needed any more
  ENDMETHOD.

  METHOD finish.
    DATA now TYPE timestamp.
    DATA key TYPE zaib_task-task_id.
    DATA outcome_status TYPE zaib_task-outcome.
    DATA json TYPE string.
    DATA message TYPE string.
    key = to_key( task_id ).
    outcome_status = outcome-status.
    json = outcome-json.
    message = outcome-message.
    GET TIME STAMP FIELD now.
    UPDATE zaib_task SET status = 'F', outcome = @outcome_status, result_json = @json,
                         message = @message, changed_at = @now
      WHERE task_id = @key AND uname = @sy-uname AND status = 'R'.
  ENDMETHOD.

  METHOD cancel.
    DATA no_args TYPE string.
    DATA now TYPE timestamp.
    DATA key TYPE zaib_task-task_id.
    key = to_key( task_id ).
    GET TIME STAMP FIELD now.
    UPDATE zaib_task SET status = 'C', args_json = @no_args, changed_at = @now
      WHERE task_id = @key AND uname = @sy-uname AND status = 'W'.
  ENDMETHOD.

  METHOD delete.
    DATA key TYPE zaib_task-task_id.
    key = to_key( task_id ).
    DELETE FROM zaib_task WHERE task_id = @key AND uname = @sy-uname.
  ENDMETHOD.

  METHOD to_key.
    result = task_id.
    IF result <> task_id.
      CLEAR result. " too long: the truncated value could match
    ENDIF.
  ENDMETHOD.
ENDCLASS.
