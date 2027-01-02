"! Call chain: the same checks for list and call.
"! Inbound calls only reach servers, outbound calls only processes.
"! A tool that writes needs an access point with MAY_WRITE and its own activity in ZAIB_TOOL.
"! Before it runs a person is asked, if the client can do that and the tool does not rule it out.
CLASS zcl_aib_invoker DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_invoker.
    CONSTANTS max_out_chars TYPE i VALUE 200000.
    CONSTANTS max_question_chars TYPE i VALUE 3500. " Claude shows 4000
    CONSTANTS:
      BEGIN OF reason_code,
        access     TYPE c LENGTH 1 VALUE '1', " does not belong to this access point
        status     TYPE c LENGTH 1 VALUE '2', " access point, toolset or tool not released
        channel    TYPE c LENGTH 1 VALUE '3', " writes data, not allowed at this access point
        off        TYPE c LENGTH 1 VALUE '4', " switched off for this process
        direction  TYPE c LENGTH 1 VALUE 'K', " process called from outside or server used as a process
        lock       TYPE c LENGTH 1 VALUE 'B', " access point, toolset or tool locked
        limit      TYPE c LENGTH 1 VALUE 'L', " too many calls
        role       TYPE c LENGTH 1 VALUE '5', " no authorization
        definition TYPE c LENGTH 1 VALUE 'D', " configuration or view is broken
        protection TYPE c LENGTH 1 VALUE 'P', " cannot hide the real values, but the toolset demands it
        confirmation TYPE c LENGTH 1 VALUE 'C', " a person must agree, but the client cannot ask
      END OF reason_code.
    METHODS constructor
      IMPORTING catalog    TYPE REF TO zif_aib_catalog
                authorizer TYPE REF TO zif_aib_authorizer
                factory    TYPE REF TO zif_aib_factory
                limiter    TYPE REF TO zif_aib_limiter
                audit      TYPE REF TO zif_aib_audit
                tx         TYPE REF TO zif_aib_tx
                confirmer  TYPE REF TO zif_aib_confirmer OPTIONAL
                starter    TYPE REF TO zif_aib_task_starter OPTIONAL. " without it nothing runs in the background
  PRIVATE SECTION.
    CONSTANTS declined_text TYPE string
      VALUE `Nothing was changed, the person declined. Do not try again unless the person asks for it.`.
    CONSTANTS about_placeholders TYPE string
      VALUE `Values such as CUSTOMER_K7M2QX are placeholders for real data. Use them exactly as they are written, ` &
            `in tool inputs and in your answer. The person sees the real data instead. Never guess what is behind them.`.
    TYPES:
      BEGIN OF ty_check,
        reason  TYPE zaib_audit-reason,
        message TYPE string,
        tool    TYPE REF TO zif_aib_tool,
        def     TYPE zif_aib_tool=>ty_definition,
      END OF ty_check.
    DATA catalog TYPE REF TO zif_aib_catalog.
    DATA authorizer    TYPE REF TO zif_aib_authorizer.
    DATA factory TYPE REF TO zif_aib_factory.
    DATA limiter TYPE REF TO zif_aib_limiter.
    DATA audit   TYPE REF TO zif_aib_audit.
    DATA tx      TYPE REF TO zif_aib_tx.
    DATA confirmer TYPE REF TO zif_aib_confirmer.
    DATA starter TYPE REF TO zif_aib_task_starter.
    DATA tasks TYPE REF TO zcl_aib_tasks.
    "! @parameter is_task | runs in the background now: it has counted as a call, and the person has agreed if necessary
    METHODS process
      IMPORTING context       TYPE zif_aib_invoker=>ty_context
                tool          TYPE string
                args_json     TYPE string
                answer        TYPE zif_aib_invoker=>ty_answer
                is_task       TYPE abap_bool
      RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_outcome.
    "! @parameter result | initial: that did not work, the call has to run now
    METHODS start_task
      IMPORTING context       TYPE zif_aib_invoker=>ty_context
                tool          TYPE zaib_task-tool_name
                args_json     TYPE string
      RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_outcome
      RAISING   cx_uuid_error.
    METHODS is_usable
      IMPORTING status        TYPE c
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS check
      IMPORTING context       TYPE zif_aib_invoker=>ty_context
                entry         TYPE zif_aib_catalog=>ty_entry
      RETURNING VALUE(result) TYPE ty_check.
    "! @parameter result | why the tool cannot hide real values, initial if it does now
    METHODS protect
      IMPORTING tool          TYPE REF TO zif_aib_tool
                vault         TYPE REF TO zif_aib_vault
      RETURNING VALUE(result) TYPE string.
    "! Asks the person or reads the answer. Commits, because nothing of the tool has run yet.
    "! @parameter result | initial: the tool may run now
    METHODS confirm
      IMPORTING context       TYPE zif_aib_invoker=>ty_context
                entry         TYPE zif_aib_catalog=>ty_entry
                tool          TYPE REF TO zif_aib_tool
                request       TYPE zif_aib_tool=>ty_request
                answer        TYPE zif_aib_invoker=>ty_answer
      RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_outcome
      RAISING   zcx_aib_tool cx_uuid_error cx_abap_message_digest.
    "! For a tool whose change is approved on a page in SAP. What the client says about the answer does not count there.
    METHODS approve
      IMPORTING subject       TYPE zif_aib_confirmer=>ty_subject
                answer        TYPE zif_aib_invoker=>ty_answer
      RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_outcome
      RAISING   cx_uuid_error cx_abap_message_digest.
    "! For tools that do not describe the call themselves
    METHODS default_question
      IMPORTING entry         TYPE zif_aib_catalog=>ty_entry
                args_json     TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_json.
ENDCLASS.
CLASS zcl_aib_invoker IMPLEMENTATION.
  METHOD constructor.
    me->catalog = catalog.
    me->authorizer    = authorizer.
    me->factory = factory.
    me->limiter = limiter.
    me->audit   = audit.
    me->tx      = tx.
    me->confirmer = confirmer.
    me->starter = starter.
    CREATE OBJECT tasks.
    IF confirmer IS NOT BOUND.
      CREATE OBJECT me->confirmer TYPE zcl_aib_confirmer.
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_invoker~list.
    DATA tool TYPE zif_aib_invoker=>ty_tool.
    LOOP AT catalog->read_all( context-access_id ) INTO DATA(entry).
      DATA(verdict) = check( context = context entry = entry ).
      IF verdict-reason IS NOT INITIAL.
        CONTINUE.
      ENDIF.
      tool-name          = entry-tool_name.
      tool-description   = entry-description.
      tool-input_schema  = verdict-def-input_schema.
      tool-output_schema = verdict-def-output_schema.
      tool-read_only     = boolc( verdict-def-activity = zif_aib_tool=>activity_read ).
      tool-destructive   = boolc( verdict-def-activity <> zif_aib_tool=>activity_read
                              AND verdict-def-activity <> zif_aib_tool=>activity_create ).
      tool-log_edge      = entry-log_edge.
      tool-is_protected  = entry-is_protected.
      tool-toolset       = entry-toolset.
      tool-result_view   = entry-result_view.
      APPEND tool TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD zif_aib_invoker~get_instructions.
    " The text must not reveal an access point that the user cannot use
    DATA tools TYPE zif_aib_invoker=>tt_tool.
    tools = zif_aib_invoker~list( context ).
    IF tools IS INITIAL.
      RETURN.
    ENDIF.
    result = catalog->read_instructions( context-access_id ).
    READ TABLE tools WITH KEY is_protected = abap_true TRANSPORTING NO FIELDS.
    IF sy-subrc = 0.
      result = condense( |{ result } { about_placeholders }| ).
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_invoker~call.
    result = process( context = context tool = tool args_json = args_json answer = answer is_task = abap_false ).
  ENDMETHOD.

  METHOD zif_aib_invoker~read_task.
    DATA row TYPE zaib_task.
    DATA verdict TYPE ty_check.
    row = tasks->read( task_id = task_id access_id = context-access_id ).
    IF row-task_id IS INITIAL.
      RETURN.
    ENDIF.
    DATA(entry) = catalog->read_one( access_id = context-access_id tool = |{ row-tool_name }| ).
    IF entry-tool_name IS INITIAL.
      RETURN.
    ENDIF.
    verdict = check( context = context entry = entry ).
    IF verdict-reason IS NOT INITIAL.
      RETURN.
    ENDIF.
    result-task_id         = row-task_id.
    result-is_finished     = boolc( row-status = zcl_aib_tasks=>status-finished ).
    result-is_cancelled    = boolc( row-status = zcl_aib_tasks=>status-cancelled ).
    result-outcome-status  = row-outcome.
    result-outcome-json    = row-result_json.
    result-outcome-message = row-message.
    result-created_at      = row-created_at.
    result-changed_at      = row-changed_at.
    result-ttl_seconds     = zcl_aib_tasks=>valid_seconds.
    IF tasks->is_overdue( row ) = abap_false.
      RETURN.
    ENDIF.
    IF row-status = zcl_aib_tasks=>status-waiting.
      " From now on it cannot begin any more, so the answer below is certain
      tasks->cancel( task_id ).
      tx->save_log( ).
      row = tasks->read( task_id = task_id access_id = context-access_id ).
      IF row-status <> zcl_aib_tasks=>status-cancelled.
        RETURN. " it has begun just now
      ENDIF.
      result-outcome-message = `The call did not start within 30 minutes and will not run any more. Nothing was changed.`.
    ELSE.
      result-outcome-message = `There is no result after 30 minutes, the run has probably broken off. It is not known whether ` &
                               `something was changed. Check that before you repeat the call.`.
    ENDIF.
    result-is_finished    = abap_true.
    result-outcome-status = zif_aib_invoker=>status-failure.
  ENDMETHOD.

  METHOD zif_aib_invoker~cancel_task.
    DATA row TYPE zaib_task.
    row = tasks->read( task_id = task_id access_id = context-access_id ).
    IF row-task_id IS INITIAL.
      RETURN.
    ENDIF.
    tasks->cancel( task_id ).
    tx->save_log( ).
    result = abap_true.
  ENDMETHOD.

  METHOD zif_aib_invoker~run_task.
    DATA row TYPE zaib_task.
    DATA context TYPE zif_aib_invoker=>ty_context.
    DATA answer TYPE zif_aib_invoker=>ty_answer.
    DATA outcome TYPE zif_aib_invoker=>ty_outcome.
    row = tasks->begin( task_id ).
    tx->save_log( ).
    IF row-task_id IS INITIAL.
      RETURN.
    ENDIF.
    context-direction = zif_aib_invoker=>direction-inbound.
    context-access_id = row-access_id.
    context-caller    = row-caller.
    context-trace_id  = row-trace_id.
    outcome = process( context = context tool = |{ row-tool_name }| args_json = row-args_json
                       answer = answer is_task = abap_true ).
    tasks->finish( task_id = task_id outcome = outcome ).
    tx->save_log( ).
  ENDMETHOD.

  METHOD process.
    DATA audit_entry TYPE zaib_audit.
    DATA verdict TYPE ty_check.
    DATA tool_result TYPE zif_aib_tool=>ty_result.
    DATA request TYPE zif_aib_tool=>ty_request.
    DATA schema TYPE REF TO zcl_aib_schema.
    DATA log_message TYPE string.
    DATA tool_error TYPE REF TO zcx_aib_tool.
    DATA unexpected_error TYPE REF TO cx_root.
    DATA after_save TYPE REF TO lcl_after_save.
    DATA saved TYPE abap_bool.
    DATA log_level TYPE zaib_access-log_sap.
    DATA is_logged TYPE abap_bool.

    TRY.
        audit_entry-call_id = cl_system_uuid=>create_uuid_x16_static( ).
      CATCH cx_uuid_error.
        result-status = zif_aib_invoker=>status-failure.
        result-message = `Internal error.`.
        RETURN. " no audit, no call
    ENDTRY.

    DATA(entry) = catalog->read_one( access_id = context-access_id tool = tool ).
    IF entry-tool_name IS INITIAL.
      verdict-reason = reason_code-access.
      log_level = catalog->read_log_level( context-access_id ).
    ELSE.
      log_level = entry-log_sap.
      verdict = check( context = context entry = entry ).
      IF verdict-reason IS INITIAL
          AND verdict-def-activity <> zif_aib_tool=>activity_read
          AND entry-confirmation = zif_aib_catalog=>confirmation-mandatory
          AND context-can_ask = abap_false
          AND is_task = abap_false.
        verdict-reason = reason_code-confirmation.
      ENDIF.
      " Only calls that would run count. The commit below releases the counter right away.
      IF verdict-reason IS INITIAL
          AND is_task = abap_false
          AND limiter->exceeded( access_id     = context-access_id
                                 calls_per_min = entry-calls_per_min ) = abap_true.
        verdict-reason = reason_code-limit.
      ENDIF.
    ENDIF.

    " Without a log only reading calls that succeed leave no trace. Whether one succeeds shows at the end.
    is_logged = boolc( log_level <> zif_aib_catalog=>log_level-none
                       OR verdict-reason IS NOT INITIAL
                       OR verdict-def-activity <> zif_aib_tool=>activity_read ).

    " Commit the audit start. If the tool dumps, an entry without an end time remains.
    GET TIME STAMP FIELD audit_entry-ts_start.
    audit_entry-uname     = sy-uname.
    audit_entry-direction = context-direction.
    audit_entry-access_id = context-access_id.
    audit_entry-caller    = context-caller.
    audit_entry-trace_id  = context-trace_id.
    audit_entry-toolset   = entry-toolset.
    audit_entry-tool_name = tool.
    IF log_level <> zif_aib_catalog=>log_level-short AND log_level <> zif_aib_catalog=>log_level-none.
      audit_entry-args_json = args_json.
      IF context-vault IS BOUND.
        " The placeholders are worthless after the conversation, and the audit must tell whose data was read
        audit_entry-args_json = context-vault->reveal_json( args_json ).
      ENDIF.
    ENDIF.
    audit_entry-reason    = verdict-reason.
    IF is_logged = abap_true.
      audit->start( audit_entry ).
    ENDIF.

    IF verdict-reason IS NOT INITIAL.
      result-status = zif_aib_invoker=>status-unavail.
      IF verdict-reason = reason_code-limit.
        result-status = zif_aib_invoker=>status-limit.
        result-message = `Too many calls, try again in a minute.`.
      ELSEIF verdict-reason = reason_code-confirmation.
        result-status = zif_aib_invoker=>status-error.
        result-message = `Nothing was changed. A person must confirm this tool, and this client cannot ask.`.
      ENDIF.
      audit->finish( call_id = audit_entry-call_id outcome = result-status
                     message = verdict-message ).
      tx->save_log( ).
      RETURN.
    ENDIF.
    tx->save_log( ).

    TRY.
        IF entry-is_protected = abap_false AND context-vault IS BOUND.
          IF context-vault->has_placeholder( args_json ) = abap_true.
            " It would search for the placeholder itself and find nothing
            RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `This tool does not know placeholders.`.
          ENDIF.
        ENDIF.
        schema = NEW zcl_aib_schema( ).
        schema->check( schema_json = verdict-def-input_schema
                       args_json   = args_json ).
        request-args_json = args_json.
        request-max_rows  = entry-max_rows.
        IF verdict-def-activity <> zif_aib_tool=>activity_read
            AND is_task = abap_false
            AND ( entry-confirmation = zif_aib_catalog=>confirmation-in_sap
               OR ( entry-confirmation <> zif_aib_catalog=>confirmation-never AND context-can_ask = abap_true ) ).
          result = confirm( context = context entry = entry tool = verdict-tool request = request answer = answer ).
          IF result-status = zif_aib_invoker=>status-declined.
            log_message = result-message.
          ENDIF.
        ENDIF.
        IF result-status IS INITIAL
            AND is_task = abap_false
            AND entry-run_mode = zif_aib_catalog=>run_mode-background
            AND context-can_wait = abap_true
            AND context-vault IS NOT BOUND
            AND starter IS BOUND.
          result = start_task( context = context tool = entry-tool_name args_json = args_json ).
        ENDIF.
        IF result-status IS INITIAL.
          tool_result = verdict-tool->execute( request ).
        ENDIF.
        IF strlen( tool_result-json ) > max_out_chars.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Result too large, use narrower filters.`.
        ENDIF.
        IF verdict-def-activity <> zif_aib_tool=>activity_read AND result-status IS INITIAL.
          " Before anybody hears of a success. The audit follows with its own commit.
          CREATE OBJECT after_save
            EXPORTING
              tool   = verdict-tool
              result = tool_result.
          tx->save( after_save ).
          saved = abap_true.
          tool_result = after_save->get_result( ).
        ENDIF.
        IF saved = abap_true AND after_save->get_error( ) IS NOT INITIAL.
          " Otherwise the model tries again and creates everything twice
          result-status  = zif_aib_invoker=>status-failure.
          result-message = |The data was saved, but the answer failed. Do not repeat the call. |
                        && |Reference { audit_entry-call_id }.|.
          log_message    = after_save->get_error( ).
        ELSEIF result-status IS INITIAL.
          result-status = zif_aib_invoker=>status-success.
          result-json   = tool_result-json.
        ENDIF.
      CATCH zcx_aib_tool INTO tool_error.
        result-status  = zif_aib_invoker=>status-error.
        result-message = tool_error->get_text( ).
        log_message    = result-message.
        IF entry-is_protected = abap_true AND tool_error->previous IS BOUND.
          log_message = |{ result-message } { tool_error->previous->get_text( ) }|.
        ENDIF.
      CATCH cx_root INTO unexpected_error.
        result-status  = zif_aib_invoker=>status-failure.
        result-message = |Internal error, reference { audit_entry-call_id }.|.
        log_message    = unexpected_error->get_text( ).
    ENDTRY.
    IF saved = abap_false.
      tx->discard( ). " reading and failed tools leave nothing behind
    ENDIF.
    IF is_logged = abap_false AND result-status <> zif_aib_invoker=>status-success
        AND result-status <> zif_aib_invoker=>status-task. " the run gets its own entry if something goes wrong
      audit->start( audit_entry ). " with the time of the call
      is_logged = abap_true.
    ENDIF.
    IF is_logged = abap_true.
      audit->finish( call_id   = audit_entry-call_id
                     outcome   = result-status
                     row_count = tool_result-row_count
                     message   = log_message ).
      tx->save_log( ).
    ENDIF.
  ENDMETHOD.

  METHOD start_task.
    DATA task_id TYPE string.
    task_id = tasks->create( context = context tool = tool args_json = args_json ).
    " The client may ask for it at once, and the run must find it
    tx->save_log( ).
    TRY.
        starter->start( task_id ).
        tx->save_log( ).
        result-status  = zif_aib_invoker=>status-task.
        result-task_id = task_id.
      CATCH zcx_aib_tool.
        tx->discard( ).
        tasks->delete( task_id ).
        tx->save_log( ).
    ENDTRY.
  ENDMETHOD.

  METHOD confirm.
    DATA subject TYPE zif_aib_confirmer=>ty_subject.
    DATA question TYPE string.
    DATA json_error TYPE REF TO zcx_aib_json.
    question = tool->describe_call( request ).
    tx->discard( ). " the description only reads, and its data may be old when the tool runs
    IF question IS INITIAL.
      TRY.
          question = default_question( entry = entry args_json = request-args_json ).
        CATCH zcx_aib_json INTO json_error.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = json_error->get_text( ).
      ENDTRY.
    ENDIF.
    IF strlen( question ) > max_question_chars.
      " Nobody can agree to something that is cut off
      RAISE EXCEPTION TYPE zcx_aib_tool
        EXPORTING message = `Nothing was changed. The input is too long for a question to the person, split the change.`.
    ENDIF.
    subject-access_id = context-access_id.
    subject-tool      = entry-tool_name.
    subject-args_json = request-args_json.
    subject-question  = question.
    IF entry-confirmation = zif_aib_catalog=>confirmation-in_sap.
      result = approve( subject = subject answer = answer ).
      tx->save_log( ). " before the tool runs, so that the answer is used up in any case
      RETURN.
    ENDIF.
    CASE answer-action.
      WHEN zif_aib_invoker=>action-accept.
        IF confirmer->take( question_id = answer-question_id subject = subject ) = abap_true.
          tx->save_log( ). " before the tool runs, so that the answer is used up in any case
          RETURN.
        ENDIF.
        " Too late, used already or meant for something else: ask again
      WHEN zif_aib_invoker=>action-decline OR zif_aib_invoker=>action-cancel.
        confirmer->take( question_id = answer-question_id subject = subject ).
        tx->save_log( ).
        result-status = zif_aib_invoker=>status-declined.
        IF answer-action = zif_aib_invoker=>action-decline.
          result-message = declined_text.
        ELSE.
          result-message = `Nothing was changed, the person did not answer the question.`.
        ENDIF.
        RETURN.
    ENDCASE.
    result-status      = zif_aib_invoker=>status-question.
    result-message     = question.
    result-question_id = confirmer->ask( subject ).
    tx->save_log( ).
  ENDMETHOD.

  METHOD approve.
    DATA approval TYPE zif_aib_confirmer=>ty_approval.
    approval = confirmer->approval(
      subject  = subject
      withdraw = boolc( answer-action = zif_aib_invoker=>action-decline OR answer-action = zif_aib_invoker=>action-cancel ) ).
    CASE approval-state.
      WHEN zif_aib_confirmer=>approval_state-agreed.
        RETURN.
      WHEN zif_aib_confirmer=>approval_state-declined.
        result-status  = zif_aib_invoker=>status-declined.
        result-message = declined_text.
      WHEN OTHERS.
        result-status      = zif_aib_invoker=>status-question.
        result-message     = subject-question.
        result-question_id = approval-question_id.
        result-is_in_sap   = abap_true.
    ENDCASE.
  ENDMETHOD.

  METHOD default_question.
    DATA args TYPE REF TO zcl_aib_json.
    DATA node TYPE zcl_aib_json=>ty_node.
    DATA values TYPE string.
    args = zcl_aib_json=>parse_string( args_json ).
    LOOP AT args->children( ) INTO node.
      IF values IS NOT INITIAL.
        values = values && `, `.
      ENDIF.
      " As JSON: the quotes show where a text from the model starts and ends
      values = values && node-name && ` = ` && args->to_json( node-id ).
    ENDLOOP.
    result = |Change data in SAP with { entry-tool_name }? { entry-description }|.
    IF values IS NOT INITIAL.
      result = |{ result } Input: { values }|.
    ENDIF.
  ENDMETHOD.

  METHOD is_usable.
    result = boolc( status = zif_aib_catalog=>status-released OR status = zif_aib_catalog=>status-deprecated ).
  ENDMETHOD.

  METHOD check.
    DATA unexpected_error TYPE REF TO cx_root.
    DATA expected_kind TYPE zaib_access-kind.
    IF context-direction = zif_aib_invoker=>direction-outbound.
      expected_kind = zif_aib_catalog=>kind-process.
    ENDIF.
    IF entry-access_kind <> expected_kind.
      result-reason = reason_code-direction.
      RETURN.
    ENDIF.
    IF is_usable( entry-access_status ) = abap_false
        OR is_usable( entry-toolset_status ) = abap_false
        OR is_usable( entry-status ) = abap_false.
      result-reason = reason_code-status.
      RETURN.
    ENDIF.
    IF entry-is_off = abap_true.
      result-reason = reason_code-off.
      RETURN.
    ENDIF.
    IF entry-is_locked = abap_true.
      result-reason = reason_code-lock.
      result-message = entry-lock_reason. " only for the audit
      RETURN.
    ENDIF.
    " Check the role first (activity 03), run code of the tool only afterwards
    IF authorizer->may_use_tool( toolset  = entry-toolset
                                 tool     = entry-tool_name
                                 activity = zif_aib_tool=>activity_read ) = abap_false.
      result-reason = reason_code-role.
      RETURN.
    ENDIF.
    TRY.
        result-tool = factory->create( entry ).
        IF entry-is_protected = abap_true.
          result-message = protect( tool = result-tool vault = context-vault ).
          IF result-message IS NOT INITIAL.
            result-reason = reason_code-protection.
            RETURN.
          ENDIF.
        ENDIF.
        result-def = result-tool->get_definition( ).
      CATCH cx_root INTO unexpected_error. " one broken tool must not break the list
        result-reason = reason_code-definition.
        result-message = unexpected_error->get_text( ).
        RETURN.
    ENDTRY.
    IF result-def-activity = zif_aib_tool=>activity_read.
      RETURN.
    ENDIF.
    " Nobody can confirm a change if only a placeholder tells who it is about
    IF entry-is_protected = abap_true.
      result-reason = reason_code-protection.
      RETURN.
    ENDIF.
    " A process has nobody who confirms a change, so it only reads for now
    IF entry-may_write = abap_false OR context-direction = zif_aib_invoker=>direction-outbound.
      result-reason = reason_code-channel.
    ELSEIF authorizer->may_use_tool( toolset  = entry-toolset
                                     tool     = entry-tool_name
                                     activity = result-def-activity ) = abap_false.
      result-reason = reason_code-role.
    ENDIF.
  ENDMETHOD.

  METHOD protect.
    DATA protected_tool TYPE REF TO zif_aib_protected_tool.
    DATA error TYPE REF TO zcx_aib_tool.
    IF vault IS NOT BOUND.
      result = `The toolset demands data protection, this caller does not support it.`.
      RETURN.
    ENDIF.
    TRY.
        protected_tool ?= tool.
        protected_tool->protect( vault ).
      CATCH cx_sy_move_cast_error.
        result = `The toolset demands data protection, this tool does not support it.`.
      CATCH zcx_aib_tool INTO error.
        result = error->get_text( ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
