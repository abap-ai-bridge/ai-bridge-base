CLASS zcl_aib_confirmer DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_confirmer.
    "! Clients wait up to about four minutes for the person
    CONSTANTS valid_seconds TYPE i VALUE 600.
    "! The person may have to log on first, and then comes back to the chat
    CONSTANTS approval_seconds TYPE i VALUE 3600.
    "! For the page: a question of the current user that is still valid, otherwise initial
    METHODS read_approval
      IMPORTING question_id   TYPE string
      RETURNING VALUE(result) TYPE zaib_question.
    "! For the page. The first answer counts. No commit.
    "! @parameter result | the answer was saved
    METHODS answer_approval
      IMPORTING question_id   TYPE string
                is_agreed     TYPE abap_bool
      RETURNING VALUE(result) TYPE abap_bool.
  PRIVATE SECTION.
    METHODS expiry
      IMPORTING seconds       TYPE i
      RETURNING VALUE(result) TYPE zaib_question-expires_at.
    METHODS digest
      IMPORTING subject       TYPE zif_aib_confirmer=>ty_subject
      RETURNING VALUE(result) TYPE zaib_question-digest
      RAISING   cx_abap_message_digest.
ENDCLASS.
CLASS zcl_aib_confirmer IMPLEMENTATION.
  METHOD zif_aib_confirmer~ask.
    DATA row TYPE zaib_question.
    DATA now TYPE timestamp.
    GET TIME STAMP FIELD now.
    " Questions of this user that nobody answered
    DELETE FROM zaib_question WHERE uname = @sy-uname AND expires_at < @now.
    row-question_id = cl_system_uuid=>create_uuid_c32_static( ).
    row-uname       = sy-uname.
    row-digest      = digest( subject ).
    row-expires_at  = expiry( valid_seconds ).
    INSERT zaib_question FROM @row.
    result = row-question_id.
  ENDMETHOD.

  METHOD zif_aib_confirmer~take.
    DATA id TYPE zaib_question-question_id.
    DATA digest TYPE zaib_question-digest.
    DATA now TYPE timestamp.
    id = question_id.
    IF id <> question_id OR id IS INITIAL.
      RETURN. " too long: the truncated value could match
    ENDIF.
    digest = digest( subject ).
    GET TIME STAMP FIELD now.
    " One statement: of two answers at the same time only one finds the row
    DELETE FROM zaib_question
      WHERE question_id = @id AND uname = @sy-uname AND digest = @digest AND expires_at >= @now AND state = ' '.
    result = boolc( sy-subrc = 0 ).
  ENDMETHOD.

  METHOD zif_aib_confirmer~approval.
    DATA row TYPE zaib_question.
    DATA digest TYPE zaib_question-digest.
    DATA now TYPE timestamp.
    digest = digest( subject ).
    GET TIME STAMP FIELD now.
    " They contain data of the call, so they do not stay until the same user asks again
    DELETE FROM zaib_question WHERE expires_at < @now.
    SELECT * FROM zaib_question WHERE uname = @sy-uname AND digest = @digest AND state <> ' ' INTO @row.
      IF row-state <> zif_aib_confirmer=>approval_state-open OR withdraw = abap_true.
        " Of two calls at the same time only one finds the row
        DELETE FROM zaib_question WHERE question_id = @row-question_id.
        IF sy-subrc <> 0.
          CONTINUE.
        ENDIF.
      ENDIF.
      result-question_id = row-question_id.
      result-state       = row-state.
      IF withdraw = abap_true.
        result-state = zif_aib_confirmer=>approval_state-declined.
        CONTINUE. " all of them
      ENDIF.
      RETURN.
    ENDSELECT.
    IF withdraw = abap_true.
      result-state = zif_aib_confirmer=>approval_state-declined.
      RETURN.
    ENDIF.
    row-question_id = cl_system_uuid=>create_uuid_c32_static( ).
    row-uname       = sy-uname.
    row-digest      = digest.
    row-state       = zif_aib_confirmer=>approval_state-open.
    row-access_id   = subject-access_id.
    row-tool_name   = subject-tool.
    row-question    = subject-question.
    row-expires_at  = expiry( approval_seconds ).
    INSERT zaib_question FROM @row.
    result-question_id = row-question_id.
    result-state       = row-state.
  ENDMETHOD.

  METHOD read_approval.
    DATA id TYPE zaib_question-question_id.
    DATA now TYPE timestamp.
    id = question_id.
    IF id <> question_id OR id IS INITIAL.
      RETURN.
    ENDIF.
    GET TIME STAMP FIELD now.
    SELECT SINGLE * FROM zaib_question
      WHERE question_id = @id AND uname = @sy-uname AND expires_at >= @now AND state <> ' '
      INTO @result.
  ENDMETHOD.

  METHOD answer_approval.
    DATA row TYPE zaib_question.
    DATA state TYPE zaib_question-state.
    row = read_approval( question_id ).
    IF row-question_id IS INITIAL.
      RETURN.
    ENDIF.
    state = zif_aib_confirmer=>approval_state-declined.
    IF is_agreed = abap_true.
      state = zif_aib_confirmer=>approval_state-agreed.
    ENDIF.
    UPDATE zaib_question SET state = @state
      WHERE question_id = @row-question_id AND uname = @sy-uname AND state = 'O'.
    result = boolc( sy-subrc = 0 ).
  ENDMETHOD.

  METHOD expiry.
    DATA now TYPE timestamp.
    GET TIME STAMP FIELD now.
    result = cl_abap_tstmp=>add( tstmp = now secs = seconds ).
  ENDMETHOD.

  METHOD digest.
    DATA text TYPE string.
    DATA hash TYPE string.
    " Quoted, so that no part can run into the next one
    text = zcl_aib_json=>quote( subject-access_id ) && zcl_aib_json=>quote( subject-tool )
        && zcl_aib_json=>quote( subject-args_json ) && zcl_aib_json=>quote( subject-question ).
    cl_abap_message_digest=>calculate_hash_for_char( EXPORTING if_algorithm  = `SHA256`
                                                               if_data       = text
                                                     IMPORTING ef_hashstring = hash ).
    result = hash.
  ENDMETHOD.
ENDCLASS.
