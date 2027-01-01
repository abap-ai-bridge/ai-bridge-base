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
  METHOD removes_expired_questions.
    DATA(id) = cut->ask( subject ).
    UPDATE zaib_question SET expires_at = 20200101000000 WHERE question_id = @id.
    cut->ask( subject ).
    SELECT COUNT(*) FROM zaib_question INTO @DATA(count).
    cl_abap_unit_assert=>assert_equals( act = count exp = 1 ).
  ENDMETHOD.
ENDCLASS.
