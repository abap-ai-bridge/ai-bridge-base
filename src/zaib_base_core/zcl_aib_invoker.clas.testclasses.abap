CLASS ltd_all DEFINITION FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_aib_catalog.
    INTERFACES zif_aib_authorizer.
    INTERFACES zif_aib_factory.
    INTERFACES zif_aib_limiter.
    INTERFACES zif_aib_audit.
    INTERFACES zif_aib_tx.
    INTERFACES zif_aib_tool.
    INTERFACES zif_aib_after_save.
    INTERFACES zif_aib_protected_tool.
    INTERFACES zif_aib_confirmer.
    DATA question TYPE string VALUE `Release order 4711?`.
    DATA is_agreed TYPE abap_bool.
    DATA approval_state TYPE c LENGTH 1 VALUE 'O'.
    DATA subject TYPE zif_aib_confirmer=>ty_subject.
    DATA entry TYPE zif_aib_catalog=>ty_entry.
    DATA allowed TYPE abap_bool VALUE abap_true.
    DATA denied_activity TYPE c LENGTH 2.
    DATA activity TYPE c LENGTH 2 VALUE '03'.
    DATA limit_exceeded TYPE abap_bool.
    DATA schema TYPE string VALUE `{}`.
    DATA mode TYPE string.
    DATA trace TYPE string.
    DATA audit TYPE zaib_audit.
    DATA access_log_level TYPE c LENGTH 1 VALUE 'F'.
ENDCLASS.
CLASS ltd_all IMPLEMENTATION.
  METHOD zif_aib_tool~describe_call.
    me->trace = trace && `Q`.
    IF mode = `senseless`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Order 4711 is released already.`.
    ENDIF.
    result = question.
  ENDMETHOD.
  METHOD zif_aib_confirmer~ask.
    me->trace = trace && `I`.
    me->subject = subject.
    result = `Q1`.
  ENDMETHOD.
  METHOD zif_aib_confirmer~approval.
    me->trace = trace && `V`.
    result-question_id = `Q2`.
    result-state = approval_state.
    IF withdraw = abap_true.
      result-state = zif_aib_confirmer=>approval_state-declined.
    ENDIF.
  ENDMETHOD.
  METHOD zif_aib_confirmer~take.
    me->trace = trace && `T`.
    result = boolc( is_agreed = abap_true AND question_id = `Q1` ).
  ENDMETHOD.
  METHOD zif_aib_protected_tool~protect.
    me->trace = trace && `P`.
    IF mode = `undecided`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Field NAME: undecided`.
    ENDIF.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_all.
    APPEND entry TO result.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_one.
    IF tool = entry-tool_name.
      result = entry.
    ENDIF.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_mandatory.
    RETURN.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_instructions.
    result = `Text for the model`.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_log_level.
    result = access_log_level.
  ENDMETHOD.
  METHOD zif_aib_authorizer~may_use_tool.
    result = boolc( allowed = abap_true AND activity <> denied_activity ).
  ENDMETHOD.
  METHOD zif_aib_factory~create.
    me->trace = trace && `C`.
    result = me.
  ENDMETHOD.
  METHOD zif_aib_limiter~exceeded.
    me->trace = trace && `L`.
    result = limit_exceeded.
  ENDMETHOD.
  METHOD zif_aib_audit~start.
    audit = entry.
    me->trace = trace && `A`.
  ENDMETHOD.
  METHOD zif_aib_audit~finish.
    audit-outcome = outcome.
    audit-row_count = row_count.
    audit-message = message.
    me->trace = trace && `E`.
  ENDMETHOD.
  METHOD zif_aib_tx~save_log.
    me->trace = trace && `S`.
  ENDMETHOD.
  METHOD zif_aib_tx~save.
    me->trace = trace && `W`.
    IF mode = `save`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Plant is missing`.
    ENDIF.
    after_save->execute( ).
  ENDMETHOD.
  METHOD zif_aib_after_save~execute.
    me->trace = trace && `N`.
    IF mode = `after`.
      RAISE EXCEPTION TYPE cx_sy_zerodivide.
    ENDIF.
    result-json = `{"number":"17"}`.
    result-row_count = 1.
  ENDMETHOD.
  METHOD zif_aib_tx~discard.
    me->trace = trace && `D`.
  ENDMETHOD.
  METHOD zif_aib_tool~get_definition.
    IF mode = `def`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `View missing`.
    ENDIF.
    result-activity = activity.
    result-input_schema = schema.
  ENDMETHOD.
  METHOD zif_aib_tool~execute.
    me->trace = trace && `X`.
    CASE mode.
      WHEN `business`.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Filter missing`.
      WHEN `foreign`.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message  = `Not readable.`
                    previous = NEW zcx_aib_tool( message = `Miller is locked.` ).
      WHEN `crash`.
        RAISE EXCEPTION TYPE cx_sy_zerodivide.
      WHEN `big`.
        result-json = repeat( val = `x` occ = 200001 ).
      WHEN OTHERS.
        result-json = request-args_json.
        result-row_count = 3.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_invoker DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    DATA double TYPE REF TO ltd_all.
    DATA cut TYPE REF TO zif_aib_invoker.
    METHODS setup.
    METHODS call IMPORTING tool          TYPE string DEFAULT `t`
                           direction     TYPE c DEFAULT 'I'
                 RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_outcome.
    METHODS assert_hidden IMPORTING reason TYPE c.
    METHODS allowed FOR TESTING.
    METHODS instructions FOR TESTING.
    METHODS no_role FOR TESTING.
    METHODS not_released FOR TESTING.
    METHODS access_not_released FOR TESTING.
    METHODS toolset_not_released FOR TESTING.
    METHODS deprecated_still_works FOR TESTING.
    METHODS locked FOR TESTING.
    METHODS too_many_calls FOR TESTING.
    METHODS invalid_input FOR TESTING.
    METHODS write_tool FOR TESTING.
    METHODS write_allowed FOR TESTING.
    METHODS write_without_activity FOR TESTING.
    METHODS write_error_is_discarded FOR TESTING.
    METHODS failed_save_is_no_success FOR TESTING.
    METHODS saved_but_answer_failed FOR TESTING.
    METHODS change_and_execute FOR TESTING.
    METHODS broken_definition FOR TESTING.
    METHODS not_assigned FOR TESTING.
    METHODS business_error FOR TESTING.
    METHODS crash_hides_text FOR TESTING.
    METHODS too_big FOR TESTING.
    METHODS process_not_from_outside FOR TESTING.
    METHODS server_not_outbound FOR TESTING.
    METHODS process_outbound FOR TESTING.
    METHODS process_tool_off FOR TESTING.
    METHODS process_does_not_write FOR TESTING.
    METHODS log_full FOR TESTING.
    METHODS log_short FOR TESTING.
    METHODS log_none FOR TESTING.
    METHODS log_none_but_failed FOR TESTING.
    METHODS log_none_but_refused FOR TESTING.
    METHODS log_none_but_writing FOR TESTING.
    METHODS log_of_unknown_tool FOR TESTING.
    METHODS are_levels
      IMPORTING sap           TYPE c
                edge          TYPE c
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS checks_levels FOR TESTING.
    METHODS call_with_vault
      IMPORTING args_json     TYPE string DEFAULT `{}`
      RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_outcome.
    METHODS protected_without_vault FOR TESTING.
    METHODS protected_with_vault FOR TESTING.
    METHODS protected_undecided FOR TESTING.
    METHODS protected_does_not_write FOR TESTING.
    METHODS audit_has_real_values FOR TESTING RAISING zcx_aib_tool.
    METHODS audit_has_cause FOR TESTING.
    METHODS placeholder_in_open_tool FOR TESTING RAISING zcx_aib_tool.
    DATA vault TYPE REF TO zif_aib_vault.
    "! Calls a writing tool from a client that can ask
    METHODS change
      IMPORTING action        TYPE string OPTIONAL
                args_json     TYPE string DEFAULT `{}`
                can_ask       TYPE abap_bool DEFAULT abap_true
      RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_outcome.
    METHODS asks_before_change FOR TESTING.
    METHODS runs_after_yes FOR TESTING.
    METHODS asks_again_if_not_valid FOR TESTING.
    METHODS person_says_no FOR TESTING.
    METHODS person_does_not_answer FOR TESTING.
    METHODS client_cannot_ask FOR TESTING.
    METHODS mandatory_question FOR TESTING.
    METHODS approval_in_sap FOR TESTING.
    METHODS never_asks FOR TESTING.
    METHODS reading_needs_no_question FOR TESTING.
    METHODS question_without_description FOR TESTING.
    METHODS question_too_long FOR TESTING.
    METHODS senseless_call_is_not_asked FOR TESTING.
    METHODS invalid_input_is_not_asked FOR TESTING.
ENDCLASS.
CLASS ltcl_invoker IMPLEMENTATION.
  METHOD setup.
    double = NEW #( ).
    double->entry = VALUE #( tool_name = 't' toolset = 'S' status = 'R'
                              access_status = 'R' toolset_status = 'R' ).
    vault = NEW zcl_aib_vault( ).
    cut = NEW zcl_aib_invoker( catalog = double authorizer = double factory = double
                               limiter = double audit = double tx = double confirmer = double ).
  ENDMETHOD.
  METHOD call.
    result = cut->call( context = VALUE #( direction = direction access_id = 'S' ) tool = tool args_json = `{}` ).
  ENDMETHOD.
  METHOD assert_hidden.
    " list and call must agree
    cl_abap_unit_assert=>assert_initial( cut->list( VALUE #( access_id = 'S' ) ) ).
    cl_abap_unit_assert=>assert_initial( cut->get_instructions( VALUE #( access_id = 'S' ) ) ).
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = reason ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
  ENDMETHOD.
  METHOD allowed.
    double->entry-result_view = zif_aib_catalog=>result_view-table.
    DATA(tools) = cut->list( VALUE #( access_id = 'S' ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( tools ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = tools[ 1 ]-toolset exp = 'S' ).
    cl_abap_unit_assert=>assert_equals( act = tools[ 1 ]-result_view exp = 'T' ).
    CLEAR double->trace.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
    " Audit is committed before the execution, then discard, write the end, commit
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASXDES` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-row_count exp = 3 ).
  ENDMETHOD.
  METHOD instructions.
    cl_abap_unit_assert=>assert_equals( act = cut->get_instructions( VALUE #( access_id = 'S' ) )
                                        exp = `Text for the model` ).
  ENDMETHOD.
  METHOD no_role.
    double->allowed = abap_false.
    assert_hidden( '5' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `AES` ). " tool never created
  ENDMETHOD.
  METHOD not_released.
    double->entry-status = 'D'.
    assert_hidden( '2' ).
  ENDMETHOD.
  METHOD access_not_released.
    double->entry-access_status = 'D'.
    assert_hidden( '2' ).
  ENDMETHOD.
  METHOD toolset_not_released.
    double->entry-toolset_status = 'X'.
    assert_hidden( '2' ).
  ENDMETHOD.
  METHOD deprecated_still_works.
    double->entry-status = 'P'.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
  ENDMETHOD.
  METHOD locked.
    double->entry-is_locked = abap_true.
    double->entry-lock_reason = 'incident'.
    assert_hidden( 'B' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-message exp = 'incident' ).
    cl_abap_unit_assert=>assert_initial( call( )-message ). " the reason stays inside
  ENDMETHOD.
  METHOD too_many_calls.
    double->limit_exceeded = abap_true.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'L' ).
    cl_abap_unit_assert=>assert_not_initial( outcome-message ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = 'L' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLAES` ). " audited, not executed
  ENDMETHOD.
  METHOD invalid_input.
    double->schema = `{"required":["id"]}`.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = outcome-message exp = `id is missing.` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-message exp = 'id is missing.' ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
  ENDMETHOD.
  METHOD write_tool.
    double->activity = '16'.
    assert_hidden( '3' ).
  ENDMETHOD.
  METHOD write_allowed.
    double->activity = '01'.
    double->entry-may_write = abap_true.
    DATA(tools) = cut->list( VALUE #( access_id = 'S' ) ).
    cl_abap_unit_assert=>assert_equals( act = tools[ 1 ]-read_only exp = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = tools[ 1 ]-destructive exp = abap_false ).
    double->activity = '06'.
    tools = cut->list( VALUE #( access_id = 'S' ) ).
    cl_abap_unit_assert=>assert_equals( act = tools[ 1 ]-destructive exp = abap_true ).
    double->activity = '01'.
    CLEAR double->trace.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'S' ).
    " The answer of the step after the save counts
    cl_abap_unit_assert=>assert_equals( act = outcome-json exp = `{"number":"17"}` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-row_count exp = 1 ).
    " The data is saved first, the end of the audit entry follows with its own commit
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASXWNES` ).
  ENDMETHOD.
  METHOD write_without_activity.
    double->activity = '01'.
    double->entry-may_write = abap_true.
    double->denied_activity = '01'. " may still read
    assert_hidden( '5' ).
  ENDMETHOD.
  METHOD write_error_is_discarded.
    double->activity = '01'.
    double->entry-may_write = abap_true.
    double->mode = `business`.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASXDES` ).
  ENDMETHOD.
  METHOD failed_save_is_no_success.
    double->activity = '01'.
    double->entry-may_write = abap_true.
    double->mode = `save`.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = outcome-message exp = `Plant is missing` ).
    cl_abap_unit_assert=>assert_initial( outcome-json ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-outcome exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-message exp = 'Plant is missing' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASXWDES` ).
  ENDMETHOD.
  METHOD saved_but_answer_failed.
    double->activity = '01'.
    double->entry-may_write = abap_true.
    double->mode = `after`.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'X' ).
    cl_abap_unit_assert=>assert_true( boolc( outcome-message CP `The data was saved*Do not repeat*` ) ).
    cl_abap_unit_assert=>assert_true( boolc( double->audit-message CP `After the save*` ) ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASXWNES` ).
  ENDMETHOD.
  METHOD change_and_execute.
    double->entry-may_write = abap_true.
    double->activity = zif_aib_tool=>activity_change.
    DATA(tools) = cut->list( VALUE #( access_id = 'S' ) ).
    cl_abap_unit_assert=>assert_equals( act = tools[ 1 ]-destructive exp = abap_true ).
    double->activity = zif_aib_tool=>activity_execute.
    tools = cut->list( VALUE #( access_id = 'S' ) ).
    cl_abap_unit_assert=>assert_equals( act = tools[ 1 ]-destructive exp = abap_true ).
    double->denied_activity = zif_aib_tool=>activity_execute.
    cl_abap_unit_assert=>assert_initial( cut->list( VALUE #( access_id = 'S' ) ) ).
  ENDMETHOD.
  METHOD broken_definition.
    double->mode = `def`.
    assert_hidden( 'D' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-message exp = 'View missing' ).
  ENDMETHOD.
  METHOD not_assigned.
    cl_abap_unit_assert=>assert_equals( act = call( tool = `other` )-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = '1' ).
  ENDMETHOD.
  METHOD business_error.
    double->mode = `business`.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = outcome-message exp = `Filter missing` ).
  ENDMETHOD.
  METHOD crash_hides_text.
    double->mode = `crash`.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'X' ).
    cl_abap_unit_assert=>assert_true( boolc( outcome-message CP `Internal error, reference *` ) ).
  ENDMETHOD.
  METHOD too_big.
    double->mode = `big`.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'B' ).
  ENDMETHOD.
  METHOD process_not_from_outside.
    double->entry-access_kind = 'P'.
    assert_hidden( 'K' ).
  ENDMETHOD.
  METHOD server_not_outbound.
    cl_abap_unit_assert=>assert_initial( cut->list( VALUE #( direction = 'O' access_id = 'S' ) ) ).
    cl_abap_unit_assert=>assert_equals( act = call( direction = 'O' )-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = 'K' ).
  ENDMETHOD.
  METHOD process_outbound.
    double->entry-access_kind = 'P'.
    cl_abap_unit_assert=>assert_equals( act = lines( cut->list( VALUE #( direction = 'O' access_id = 'S' ) ) ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = call( direction = 'O' )-status exp = 'S' ).
  ENDMETHOD.
  METHOD process_tool_off.
    double->entry-access_kind = 'P'.
    double->entry-is_off = abap_true.
    cl_abap_unit_assert=>assert_equals( act = call( direction = 'O' )-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = '4' ).
  ENDMETHOD.
  METHOD process_does_not_write.
    double->entry-access_kind = 'P'.
    double->entry-may_write = abap_true.
    double->activity = '01'.
    cl_abap_unit_assert=>assert_equals( act = call( direction = 'O' )-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = '3' ).
  ENDMETHOD.
  METHOD log_full.
    double->entry-log_sap = 'F'.
    call( ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-args_json exp = `{}` ).
    cl_abap_unit_assert=>assert_not_initial( double->audit-ts_start ).
  ENDMETHOD.
  METHOD log_short.
    double->entry-log_sap = 'S'.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASXDES` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-tool_name exp = 't' ).
    cl_abap_unit_assert=>assert_initial( double->audit-args_json ).
  ENDMETHOD.
  METHOD log_none.
    double->entry-log_sap = 'N'.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
    " The first commit stays: it releases the counter
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLSXD` ).
    cl_abap_unit_assert=>assert_initial( double->audit ).
  ENDMETHOD.
  METHOD log_none_but_failed.
    double->entry-log_sap = 'N'.
    double->mode = `crash`.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'X' ).
    " Only after the discard, which would take the entry along
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLSXDAES` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-outcome exp = 'X' ).
    cl_abap_unit_assert=>assert_not_initial( double->audit-ts_start ).
    cl_abap_unit_assert=>assert_initial( double->audit-args_json ).
  ENDMETHOD.
  METHOD log_none_but_refused.
    double->entry-log_sap = 'N'.
    double->allowed = abap_false.
    assert_hidden( '5' ).
    cl_abap_unit_assert=>assert_initial( double->audit-args_json ).
  ENDMETHOD.
  METHOD log_none_but_writing.
    double->entry-log_sap = 'N'.
    double->entry-may_write = abap_true.
    double->activity = '01'.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASXWNES` ).
    cl_abap_unit_assert=>assert_initial( double->audit-args_json ).
  ENDMETHOD.
  METHOD log_of_unknown_tool.
    call( tool = `other` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-args_json exp = `{}` ).
    double->access_log_level = 'N'.
    call( tool = `other` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = '1' ).
    cl_abap_unit_assert=>assert_initial( double->audit-args_json ).
  ENDMETHOD.
  METHOD are_levels.
    TRY.
        zcl_aib_audit=>check_levels( log_sap = sap log_edge = edge ).
        result = abap_true.
      CATCH zcx_aib_tool.
        result = abap_false.
    ENDTRY.
  ENDMETHOD.
  METHOD checks_levels.
    cl_abap_unit_assert=>assert_true( are_levels( sap = ' ' edge = ' ' ) ).
    cl_abap_unit_assert=>assert_true( are_levels( sap = 'F' edge = 'S' ) ).
    cl_abap_unit_assert=>assert_true( are_levels( sap = 'N' edge = ' ' ) ).
    cl_abap_unit_assert=>assert_false( are_levels( sap = 'X' edge = ' ' ) ).
    cl_abap_unit_assert=>assert_false( are_levels( sap = ' ' edge = 'f' ) ).
  ENDMETHOD.
  METHOD call_with_vault.
    result = cut->call( context = VALUE #( direction = 'I' access_id = 'S' vault = vault ) tool = `t` args_json = args_json ).
  ENDMETHOD.
  METHOD protected_without_vault.
    " For example a client over MCP
    double->entry-is_protected = abap_true.
    assert_hidden( 'P' ).
    cl_abap_unit_assert=>assert_not_initial( double->audit-message ).
  ENDMETHOD.
  METHOD protected_with_vault.
    double->entry-is_protected = abap_true.
    DATA(tools) = cut->list( VALUE #( access_id = 'S' vault = vault ) ).
    cl_abap_unit_assert=>assert_equals( act = tools[ 1 ]-is_protected exp = abap_true ).
    cl_abap_unit_assert=>assert_char_cp( act = cut->get_instructions( VALUE #( access_id = 'S' vault = vault ) )
                                         exp = `Text for the model *placeholders*` ).
    CLEAR double->trace.
    cl_abap_unit_assert=>assert_equals( act = call_with_vault( )-status exp = 'S' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CPLASXDES` ).
  ENDMETHOD.
  METHOD protected_undecided.
    double->entry-is_protected = abap_true.
    double->mode = `undecided`.
    cl_abap_unit_assert=>assert_equals( act = call_with_vault( )-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = 'P' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-message exp = 'Field NAME: undecided' ).
  ENDMETHOD.
  METHOD protected_does_not_write.
    double->entry-is_protected = abap_true.
    double->entry-may_write = abap_true.
    double->activity = '01'.
    cl_abap_unit_assert=>assert_equals( act = call_with_vault( )-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = 'P' ).
  ENDMETHOD.
  METHOD audit_has_real_values.
    double->entry-is_protected = abap_true.
    DATA(placeholder) = vault->hide( type = 'CUSTOMER' value = `10001` ).
    DATA(outcome) = call_with_vault( |\{"id":"{ placeholder }"\}| ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-args_json exp = `{"id":"10001"}` ).
    cl_abap_unit_assert=>assert_equals( act = outcome-json exp = |\{"id":"{ placeholder }"\}| ).
  ENDMETHOD.
  METHOD audit_has_cause.
    double->entry-is_protected = abap_true.
    double->mode = `foreign`.
    cl_abap_unit_assert=>assert_equals( act = call_with_vault( )-message exp = `Not readable.` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-message exp = 'Not readable. Miller is locked.' ).
  ENDMETHOD.
  METHOD placeholder_in_open_tool.
    DATA(placeholder) = vault->hide( type = 'CUSTOMER' value = `10001` ).
    cl_abap_unit_assert=>assert_equals( act = call_with_vault( |\{"id":"{ placeholder }"\}| )-status exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = call_with_vault( `{"id":"4711"}` )-status exp = 'S' ).
  ENDMETHOD.
  METHOD change.
    double->activity = zif_aib_tool=>activity_execute.
    double->entry-may_write = abap_true.
    result = cut->call( context   = VALUE #( direction = 'I' access_id = 'S' can_ask = can_ask )
                        tool      = `t`
                        args_json = args_json
                        answer    = VALUE #( question_id = `Q1` action = action ) ).
  ENDMETHOD.
  METHOD asks_before_change.
    DATA(outcome) = change( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'Q' ).
    cl_abap_unit_assert=>assert_equals( act = outcome-message exp = `Release order 4711?` ).
    cl_abap_unit_assert=>assert_equals( act = outcome-question_id exp = `Q1` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-outcome exp = 'Q' ).
    " The question is committed, the tool did not run
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASQDISDES` ).
    cl_abap_unit_assert=>assert_equals( act = double->subject-question exp = `Release order 4711?` ).
    cl_abap_unit_assert=>assert_equals( act = double->subject-tool exp = `t` ).
  ENDMETHOD.
  METHOD runs_after_yes.
    double->is_agreed = abap_true.
    cl_abap_unit_assert=>assert_equals( act = change( action = `accept` )-status exp = 'S' ).
    " The answer is used up before the tool runs
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASQDTSXWNES` ).
  ENDMETHOD.
  METHOD asks_again_if_not_valid.
    cl_abap_unit_assert=>assert_equals( act = change( action = `accept` )-status exp = 'Q' ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
  ENDMETHOD.
  METHOD person_says_no.
    double->is_agreed = abap_true.
    DATA(outcome) = change( action = `decline` ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'C' ).
    cl_abap_unit_assert=>assert_char_cp( act = outcome-message exp = `Nothing was changed*declined*` ).
    cl_abap_unit_assert=>assert_char_cp( act = double->audit-message exp = `*declined*` ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
  ENDMETHOD.
  METHOD person_does_not_answer.
    double->is_agreed = abap_true.
    DATA(outcome) = change( action = `cancel` ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'C' ).
    cl_abap_unit_assert=>assert_char_cp( act = outcome-message exp = `*did not answer*` ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
  ENDMETHOD.
  METHOD client_cannot_ask.
    cl_abap_unit_assert=>assert_equals( act = change( can_ask = abap_false )-status exp = 'S' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASXWNES` ).
  ENDMETHOD.
  METHOD mandatory_question.
    double->entry-confirmation = zif_aib_catalog=>confirmation-mandatory.
    " An answer without the ability to ask does not help either
    DATA(outcome) = change( can_ask = abap_false action = `accept` ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'B' ).
    cl_abap_unit_assert=>assert_char_cp( act = outcome-message exp = `Nothing was changed*cannot ask*` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = 'C' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CAES` ).
    cl_abap_unit_assert=>assert_equals( act = change( )-status exp = 'Q' ).
  ENDMETHOD.
  METHOD approval_in_sap.
    double->entry-confirmation = zif_aib_catalog=>confirmation-in_sap.
    double->is_agreed = abap_true.
    " Neither a client without questions nor one that claims an agreement gets past the page
    DATA(outcome) = change( can_ask = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'Q' ).
    cl_abap_unit_assert=>assert_equals( act = outcome-question_id exp = `Q2` ).
    cl_abap_unit_assert=>assert_true( outcome-is_in_sap ).
    cl_abap_unit_assert=>assert_equals( act = change( action = `accept` )-status exp = 'Q' ).
    cl_abap_unit_assert=>assert_equals( act = change( action = `decline` )-status exp = 'C' ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
    double->approval_state = 'D'.
    cl_abap_unit_assert=>assert_equals( act = change( )-status exp = 'C' ).
    double->approval_state = 'A'.
    CLEAR double->trace.
    cl_abap_unit_assert=>assert_equals( act = change( can_ask = abap_false )-status exp = 'S' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CLASQDVSXWNES` ).
  ENDMETHOD.
  METHOD never_asks.
    double->entry-confirmation = zif_aib_catalog=>confirmation-never.
    cl_abap_unit_assert=>assert_equals( act = change( )-status exp = 'S' ).
  ENDMETHOD.
  METHOD reading_needs_no_question.
    double->entry-confirmation = zif_aib_catalog=>confirmation-mandatory.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
  ENDMETHOD.
  METHOD question_without_description.
    CLEAR double->question.
    double->entry-description = 'Releases an order.'.
    cl_abap_unit_assert=>assert_equals(
      act = change( args_json = `{"order":"4711","days":3}` )-message
      exp = `Change data in SAP with t? Releases an order. Input: order = "4711", days = 3` ).
    cl_abap_unit_assert=>assert_equals( act = change( )-message
                                        exp = `Change data in SAP with t? Releases an order.` ).
  ENDMETHOD.
  METHOD question_too_long.
    double->question = repeat( val = `x` occ = 3501 ).
    cl_abap_unit_assert=>assert_equals( act = change( )-status exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
  ENDMETHOD.
  METHOD senseless_call_is_not_asked.
    double->mode = `senseless`.
    DATA(outcome) = change( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = outcome-message exp = `Order 4711 is released already.` ).
  ENDMETHOD.
  METHOD invalid_input_is_not_asked.
    double->schema = `{"type":"object","required":["order"],"properties":{"order":{"type":"string"}}}`.
    cl_abap_unit_assert=>assert_equals( act = change( )-status exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `Q` ) exp = -1 ).
  ENDMETHOD.
ENDCLASS.

CLASS ltd_starter DEFINITION FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_aib_task_starter.
    DATA task_id TYPE string.
    DATA is_broken TYPE abap_bool.
ENDCLASS.
CLASS ltd_starter IMPLEMENTATION.
  METHOD zif_aib_task_starter~start.
    me->task_id = task_id.
    IF is_broken = abap_true.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `No job`.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_task DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    DATA double TYPE REF TO ltd_all.
    DATA starter TYPE REF TO ltd_starter.
    DATA cut TYPE REF TO zif_aib_invoker.
    DATA context TYPE zif_aib_invoker=>ty_context.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS runs_later FOR TESTING.
    METHODS runs_once FOR TESTING.
    METHODS client_cannot_wait FOR TESTING.
    METHODS start_fails FOR TESTING.
    METHODS change_is_confirmed_first FOR TESTING.
    METHODS checks_run_again FOR TESTING.
    METHODS cancel FOR TESTING.
    METHODS of_others FOR TESTING.
    METHODS broken_off FOR TESTING.
    METHODS never_started FOR TESTING.
    METHODS call
      IMPORTING action        TYPE string DEFAULT ``
      RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_outcome.
    METHODS task
      RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_task.
ENDCLASS.
CLASS ltcl_task IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #( ( 'ZAIB_TASK' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    environment->clear_doubles( ).
    double = NEW #( ).
    double->entry = VALUE #( tool_name = 't' toolset = 'S' status = 'R' access_status = 'R' toolset_status = 'R'
                             run_mode = zif_aib_catalog=>run_mode-background ).
    starter = NEW #( ).
    context = VALUE #( direction = 'I' access_id = 'S' can_wait = abap_true caller = 'c' ).
    cut = NEW zcl_aib_invoker( catalog = double authorizer = double factory = double limiter = double
                               audit = double tx = double confirmer = double starter = starter ).
  ENDMETHOD.
  METHOD call.
    result = cut->call( context = context tool = `t` args_json = `{}` answer = VALUE #( question_id = `Q1` action = action ) ).
  ENDMETHOD.
  METHOD task.
    result = cut->read_task( context = context task_id = starter->task_id ).
  ENDMETHOD.
  METHOD runs_later.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'T' ).
    cl_abap_unit_assert=>assert_equals( act = outcome-task_id exp = starter->task_id ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
    DATA(task) = task( ).
    cl_abap_unit_assert=>assert_equals( act = task-task_id exp = outcome-task_id ).
    cl_abap_unit_assert=>assert_false( task-is_finished ).
    cut->run_task( outcome-task_id ).
    task = task( ).
    cl_abap_unit_assert=>assert_true( task-is_finished ).
    cl_abap_unit_assert=>assert_equals( act = task-outcome-status exp = 'S' ).
    cl_abap_unit_assert=>assert_not_initial( task-outcome-json ).
    SELECT SINGLE args_json FROM zaib_task INTO @DATA(args).
    cl_abap_unit_assert=>assert_initial( args ).
  ENDMETHOD.
  METHOD runs_once.
    DATA(outcome) = call( ).
    cut->run_task( outcome-task_id ).
    CLEAR double->trace.
    cut->run_task( outcome-task_id ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
  ENDMETHOD.
  METHOD client_cannot_wait.
    context-can_wait = abap_false.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
    context-can_wait = abap_true.
    CLEAR double->entry-run_mode.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
    cl_abap_unit_assert=>assert_initial( starter->task_id ).
  ENDMETHOD.
  METHOD start_fails.
    starter->is_broken = abap_true.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
    cl_abap_unit_assert=>assert_initial( task( ) ).
  ENDMETHOD.
  METHOD change_is_confirmed_first.
    double->activity = zif_aib_tool=>activity_execute.
    double->entry-may_write = abap_true.
    double->entry-confirmation = zif_aib_catalog=>confirmation-mandatory.
    context-can_ask = abap_true.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'Q' ).
    cl_abap_unit_assert=>assert_initial( starter->task_id ).
    double->is_agreed = abap_true.
    cl_abap_unit_assert=>assert_equals( act = call( action = `accept` )-status exp = 'T' ).
    double->is_agreed = abap_false. " used up, in the background nobody asks again
    cut->run_task( starter->task_id ).
    cl_abap_unit_assert=>assert_equals( act = task( )-outcome-status exp = 'S' ).
  ENDMETHOD.
  METHOD checks_run_again.
    call( ).
    double->entry-is_locked = abap_true.
    cut->run_task( starter->task_id ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
    cl_abap_unit_assert=>assert_initial( act = task( ) msg = 'locked: no result either' ).
    double->entry-is_locked = abap_false.
    cl_abap_unit_assert=>assert_equals( act = task( )-outcome-status exp = 'N' ).
  ENDMETHOD.
  METHOD cancel.
    call( ).
    cl_abap_unit_assert=>assert_true( cut->cancel_task( context = context task_id = starter->task_id ) ).
    cut->run_task( starter->task_id ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
    cl_abap_unit_assert=>assert_true( task( )-is_cancelled ).
    cl_abap_unit_assert=>assert_false( cut->cancel_task( context = context task_id = `1` ) ).
  ENDMETHOD.
  METHOD broken_off.
    call( ).
    UPDATE zaib_task SET status = 'R' WHERE status = 'W'.
    cl_abap_unit_assert=>assert_false( task( )-is_finished ).
    UPDATE zaib_task SET changed_at = 20270101000000 WHERE status = 'R'.
    cl_abap_unit_assert=>assert_true( task( )-is_finished ).
    cl_abap_unit_assert=>assert_equals( act = task( )-outcome-status exp = 'X' ).
    cl_abap_unit_assert=>assert_char_cp( act = task( )-outcome-message exp = `*not known whether*` ).
  ENDMETHOD.
  METHOD never_started.
    call( ).
    UPDATE zaib_task SET changed_at = 20270101000000 WHERE status = 'W'.
    cl_abap_unit_assert=>assert_char_cp( act = task( )-outcome-message exp = `*did not start*Nothing was changed.` ).
    CLEAR double->trace.
    cut->run_task( starter->task_id ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
    " The answer stays the same
    cl_abap_unit_assert=>assert_true( task( )-is_finished ).
    cl_abap_unit_assert=>assert_equals( act = task( )-outcome-status exp = 'X' ).
    cl_abap_unit_assert=>assert_char_cp( act = task( )-outcome-message exp = `*did not start*Nothing was changed.` ).
  ENDMETHOD.
  METHOD of_others.
    call( ).
    context-access_id = 'OTHER'.
    cl_abap_unit_assert=>assert_initial( task( ) ).
    context-access_id = 'S'.
    UPDATE zaib_task SET uname = 'SOMEBODY' WHERE status = 'W'.
    cl_abap_unit_assert=>assert_initial( task( ) ).
    cl_abap_unit_assert=>assert_false( cut->cancel_task( context = context task_id = starter->task_id ) ).
    cut->run_task( starter->task_id ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
  ENDMETHOD.
ENDCLASS.
