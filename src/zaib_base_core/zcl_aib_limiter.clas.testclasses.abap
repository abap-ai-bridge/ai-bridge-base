CLASS ltcl_limiter DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    DATA cut TYPE REF TO zif_aib_limiter.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    "! Number of calls that pass before the limit applies
    METHODS passed
      IMPORTING access_id     TYPE zaib_rate-access_id DEFAULT 'S'
                calls_per_min TYPE i
      RETURNING VALUE(result) TYPE i.
    METHODS stops_after_limit FOR TESTING.
    METHODS default_limit FOR TESTING.
    METHODS counts_per_access FOR TESTING.
    METHODS removes_old_counters FOR TESTING.
ENDCLASS.
CLASS ltcl_limiter IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #( ( 'ZAIB_RATE' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    environment->clear_doubles( ).
    cut = NEW zcl_aib_limiter( ).
  ENDMETHOD.
  METHOD passed.
    DO 100 TIMES.
      IF cut->exceeded( access_id = access_id calls_per_min = calls_per_min ) = abap_true.
        RETURN.
      ENDIF.
      result = result + 1.
    ENDDO.
  ENDMETHOD.
  METHOD stops_after_limit.
    " A new minute during the test may start the counter again
    DATA(count) = passed( calls_per_min = 3 ).
    cl_abap_unit_assert=>assert_true( boolc( count BETWEEN 3 AND 6 ) ).
  ENDMETHOD.
  METHOD default_limit.
    DATA(count) = passed( calls_per_min = 0 ).
    cl_abap_unit_assert=>assert_true( boolc( count BETWEEN 30 AND 60 ) ).
  ENDMETHOD.
  METHOD counts_per_access.
    passed( calls_per_min = 1 ).
    cl_abap_unit_assert=>assert_false( cut->exceeded( access_id = 'OTHER' calls_per_min = 1 ) ).
  ENDMETHOD.
  METHOD removes_old_counters.
    DATA old_rate TYPE zaib_rate.
    old_rate-uname = sy-uname.
    old_rate-access_id = 'S'.
    old_rate-time_slot = '202001010000'.
    old_rate-calls = 99.
    INSERT zaib_rate FROM @old_rate.
    cl_abap_unit_assert=>assert_false( cut->exceeded( access_id = 'S' calls_per_min = 1 ) ).
    SELECT COUNT(*) FROM zaib_rate WHERE time_slot = '202001010000' INTO @DATA(count).
    cl_abap_unit_assert=>assert_equals( act = count exp = 0 ).
  ENDMETHOD.
ENDCLASS.
