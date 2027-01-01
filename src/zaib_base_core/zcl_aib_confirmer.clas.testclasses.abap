CLASS ltcl_confirmer DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    DATA cut TYPE REF TO zif_aib_confirmer.
    DATA subject TYPE zif_aib_confirmer=>ty_subject.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS only_once FOR TESTING RAISING cx_static_check.
    METHODS only_for_this_call FOR TESTING RAISING cx_static_check.
    METHODS only_for_this_user FOR TESTING RAISING cx_static_check.
    METHODS too_late FOR TESTING RAISING cx_static_check.
    METHODS unknown_question FOR TESTING RAISING cx_static_check.
    METHODS removes_expired_questions FOR TESTING RAISING cx_static_check.
    METHODS approval FOR TESTING RAISING cx_static_check.
    METHODS approval_declined FOR TESTING RAISING cx_static_check.
    METHODS approval_withdrawn FOR TESTING RAISING cx_static_check.
    METHODS approval_of_others FOR TESTING RAISING cx_static_check.
    METHODS approval_is_no_answer FOR TESTING RAISING cx_static_check.
    METHODS state
      IMPORTING withdraw      TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string
      RAISING   cx_static_check.
ENDCLASS.
CLASS ltcl_confirmer IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #( ( 'ZAIB_QUESTION' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    environment->clear_doubles( ).
    cut = NEW zcl_aib_confirmer( ).
    subject = VALUE #( access_id = `S` tool = `release` args_json = `{"order":"4711"}` question = `Release 4711?` ).
  ENDMETHOD.
  METHOD only_once.
    DATA(id) = cut->ask( subject ).
    cl_abap_unit_assert=>assert_true( cut->take( question_id = id subject = subject ) ).
    cl_abap_unit_assert=>assert_false( cut->take( question_id = id subject = subject ) ).
  ENDMETHOD.
  METHOD only_for_this_call.
    DATA(id) = cut->ask( subject ).
    DATA(other) = subject.
    other-args_json = `{"order":"4712"}`.
    cl_abap_unit_assert=>assert_false( cut->take( question_id = id subject = other ) ).
    other = subject.
    other-question = `Release 4711 over 5 EUR?`.
    cl_abap_unit_assert=>assert_false( cut->take( question_id = id subject = other ) ).
    other = subject.
    other-tool = `cancel`.
    cl_abap_unit_assert=>assert_false( cut->take( question_id = id subject = other ) ).
    other = subject.
    other-access_id = `T`.
    cl_abap_unit_assert=>assert_false( cut->take( question_id = id subject = other ) ).
    cl_abap_unit_assert=>assert_true( cut->take( question_id = id subject = subject ) ).
  ENDMETHOD.
  METHOD only_for_this_user.
    DATA(id) = cut->ask( subject ).
    UPDATE zaib_question SET uname = 'SOMEBODY' WHERE question_id = @id.
    cl_abap_unit_assert=>assert_false( cut->take( question_id = id subject = subject ) ).
  ENDMETHOD.
  METHOD too_late.
    DATA(id) = cut->ask( subject ).
    UPDATE zaib_question SET expires_at = 20200101000000 WHERE question_id = @id.
    cl_abap_unit_assert=>assert_false( cut->take( question_id = id subject = subject ) ).
  ENDMETHOD.
  METHOD unknown_question.
    DATA(id) = cut->ask( subject ).
    cl_abap_unit_assert=>assert_false( cut->take( question_id = `` subject = subject ) ).
    cl_abap_unit_assert=>assert_false( cut->take( question_id = `1` subject = subject ) ).
    cl_abap_unit_assert=>assert_false( cut->take( question_id = id && `1` subject = subject ) ).
  ENDMETHOD.
  METHOD state.
    result = cut->approval( subject = subject withdraw = withdraw )-state.
  ENDMETHOD.
  METHOD approval.
    DATA(page) = NEW zcl_aib_confirmer( ).
    DATA(first) = cut->approval( subject ).
    cl_abap_unit_assert=>assert_equals( act = first-state exp = 'O' ).
    " The same call again does not ask a second time
    cl_abap_unit_assert=>assert_equals( act = cut->approval( subject ) exp = first ).
    DATA(question) = page->read_approval( first-question_id ).
    cl_abap_unit_assert=>assert_equals( act = question-question exp = `Release 4711?` ).
    cl_abap_unit_assert=>assert_equals( act = question-tool_name exp = `release` ).
    cl_abap_unit_assert=>assert_true( page->answer_approval( question_id = first-question_id is_agreed = abap_true ) ).
    cl_abap_unit_assert=>assert_false( page->answer_approval( question_id = first-question_id is_agreed = abap_false ) ).
    DATA(same) = subject.
    subject-args_json = `{"order":"4712"}`.
    cl_abap_unit_assert=>assert_equals( act = state( ) exp = 'O' msg = 'another call' ).
    subject = same.
    cl_abap_unit_assert=>assert_equals( act = state( ) exp = 'A' ).
    cl_abap_unit_assert=>assert_equals( act = state( ) exp = 'O' msg = 'only once' ).
  ENDMETHOD.
  METHOD approval_declined.
    DATA(page) = NEW zcl_aib_confirmer( ).
    page->answer_approval( question_id = cut->approval( subject )-question_id is_agreed = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = state( ) exp = 'D' ).
    cl_abap_unit_assert=>assert_equals( act = state( ) exp = 'O' ).
  ENDMETHOD.
  METHOD approval_withdrawn.
    DATA(page) = NEW zcl_aib_confirmer( ).
    DATA(id) = cut->approval( subject )-question_id.
    page->answer_approval( question_id = id is_agreed = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = state( abap_true ) exp = 'D' ).
    cl_abap_unit_assert=>assert_initial( page->read_approval( id ) ).
    cl_abap_unit_assert=>assert_equals( act = state( abap_true ) exp = 'D' msg = 'nothing was asked' ).
  ENDMETHOD.
  METHOD approval_of_others.
    DATA(page) = NEW zcl_aib_confirmer( ).
    DATA(id) = cut->approval( subject )-question_id.
    UPDATE zaib_question SET uname = 'SOMEBODY' WHERE question_id = @id.
    cl_abap_unit_assert=>assert_initial( page->read_approval( id ) ).
    cl_abap_unit_assert=>assert_false( page->answer_approval( question_id = id is_agreed = abap_true ) ).
    UPDATE zaib_question SET uname = @sy-uname, expires_at = 20200101000000 WHERE question_id = @id.
    cl_abap_unit_assert=>assert_initial( page->read_approval( id ) ).
    cl_abap_unit_assert=>assert_initial( page->read_approval( id && `1` ) ).
  ENDMETHOD.
  METHOD approval_is_no_answer.
    " The client knows the ID from the link, but only the page may answer
    DATA(id) = cut->approval( subject )-question_id.
    cl_abap_unit_assert=>assert_false( cut->take( question_id = id subject = subject ) ).
    DATA(page) = NEW zcl_aib_confirmer( ).
    cl_abap_unit_assert=>assert_initial( page->read_approval( cut->ask( subject ) ) ).
  ENDMETHOD.
  METHOD removes_expired_questions.
    DATA(id) = cut->ask( subject ).
    UPDATE zaib_question SET expires_at = 20200101000000 WHERE question_id = @id.
    cut->ask( subject ).
    SELECT COUNT(*) FROM zaib_question INTO @DATA(count).
    cl_abap_unit_assert=>assert_equals( act = count exp = 1 ).
  ENDMETHOD.
ENDCLASS.
