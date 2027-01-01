CLASS ltcl_utf8 DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    METHODS encode FOR TESTING RAISING cx_static_check.
    METHODS decode FOR TESTING RAISING cx_static_check.
ENDCLASS.
CLASS ltcl_utf8 IMPLEMENTATION.
  METHOD encode.
    DATA expected TYPE xstring.
    expected = '61C3A9'.
    cl_abap_unit_assert=>assert_equals( act = zcl_aib_utf8=>encode( `aé` ) exp = expected ).
  ENDMETHOD.
  METHOD decode.
    DATA bytes TYPE xstring.
    bytes = '61C3A9'.
    cl_abap_unit_assert=>assert_equals( act = zcl_aib_utf8=>decode( bytes ) exp = `aé` ).
  ENDMETHOD.
ENDCLASS.
