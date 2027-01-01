CLASS zcl_aib_confirmer DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_confirmer.
    "! Clients wait up to about four minutes for the person
    CONSTANTS valid_seconds TYPE i VALUE 600.
  PRIVATE SECTION.
    METHODS digest
      IMPORTING subject       TYPE zif_aib_confirmer=>ty_subject
      RETURNING VALUE(result) TYPE zaib_question-digest
      RAISING   cx_abap_message_digest.
ENDCLASS.
CLASS zcl_aib_confirmer IMPLEMENTATION.
  METHOD zif_aib_confirmer~ask.
    DATA question TYPE zaib_question.
    DATA now TYPE timestamp.
    DATA seconds TYPE i.
    GET TIME STAMP FIELD now.
    " Questions of this user that nobody answered
    DELETE FROM zaib_question WHERE uname = @sy-uname AND expires_at < @now.
    question-question_id = cl_system_uuid=>create_uuid_c32_static( ).
    question-uname       = sy-uname.
    question-digest      = digest( subject ).
    seconds = valid_seconds.
    question-expires_at  = cl_abap_tstmp=>add( tstmp = now secs = seconds ).
    INSERT zaib_question FROM @question.
    result = question-question_id.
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
      WHERE question_id = @id AND uname = @sy-uname AND digest = @digest AND expires_at >= @now.
    result = boolc( sy-subrc = 0 ).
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
