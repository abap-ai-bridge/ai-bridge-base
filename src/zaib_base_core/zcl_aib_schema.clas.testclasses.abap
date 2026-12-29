CLASS ltcl_schema DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    "! Error text, initial if the input is valid
    METHODS check
      IMPORTING schema        TYPE string OPTIONAL
                args          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS valid FOR TESTING.
    METHODS empty_schema FOR TESTING.
    METHODS required_is_missing FOR TESTING.
    METHODS unknown_property FOR TESTING.
    METHODS wrong_type FOR TESTING.
    METHODS integer_only FOR TESTING.
    METHODS text_length FOR TESTING.
    METHODS enumeration FOR TESTING.
    METHODS nested FOR TESTING.
    METHODS number_of_entries FOR TESTING.
    METHODS broken_json FOR TESTING.
ENDCLASS.
CLASS ltcl_schema IMPLEMENTATION.
  METHOD check.
    DATA error TYPE REF TO zcx_aib_tool.
    DATA(used_schema) = schema.
    IF used_schema IS INITIAL.
      used_schema = `{"type":"object","additionalProperties":false,"required":["id"],"properties":{`
        && `"id":{"type":"string","minLength":2,"maxLength":4},"count":{"type":"integer"},`
        && `"note":{"type":["string","null"]},"kind":{"type":"string","enum":["A","B"]},`
        && `"items":{"type":"array","minItems":1,"maxItems":2,"items":{"type":"object","required":["pos"],`
        && `"properties":{"pos":{"type":"number"}}}}}}`.
    ENDIF.
    TRY.
        NEW zcl_aib_schema( )->check( schema_json = used_schema args_json = args ).
      CATCH zcx_aib_tool INTO error.
        result = error->get_text( ).
    ENDTRY.
  ENDMETHOD.
  METHOD valid.
    cl_abap_unit_assert=>assert_initial(
      check( `{"id":"abc","count":-3,"note":null,"kind":"A","items":[{"pos":1.5}]}` ) ).
  ENDMETHOD.
  METHOD empty_schema.
    cl_abap_unit_assert=>assert_initial( check( schema = `{}` args = `{"x":1}` ) ).
  ENDMETHOD.
  METHOD required_is_missing.
    cl_abap_unit_assert=>assert_equals( act = check( `{}` ) exp = `id is missing.` ).
  ENDMETHOD.
  METHOD unknown_property.
    cl_abap_unit_assert=>assert_equals( act = check( `{"id":"abc","x":1}` ) exp = `x is unknown.` ).
  ENDMETHOD.
  METHOD wrong_type.
    cl_abap_unit_assert=>assert_equals( act = check( `{"id":17}` ) exp = `id: string expected.` ).
  ENDMETHOD.
  METHOD integer_only.
    cl_abap_unit_assert=>assert_equals( act = check( `{"id":"abc","count":1.5}` ) exp = `count: integer expected.` ).
  ENDMETHOD.
  METHOD text_length.
    cl_abap_unit_assert=>assert_equals( act = check( `{"id":"a"}` ) exp = `id: at least 2 characters.` ).
    cl_abap_unit_assert=>assert_equals( act = check( `{"id":"abcde"}` ) exp = `id: at most 4 characters.` ).
  ENDMETHOD.
  METHOD enumeration.
    cl_abap_unit_assert=>assert_equals( act = check( `{"id":"abc","kind":"C"}` )
                                        exp = `kind: allowed values are ["A","B"].` ).
  ENDMETHOD.
  METHOD nested.
    cl_abap_unit_assert=>assert_equals( act = check( `{"id":"abc","items":[{"pos":1},{}]}` )
                                        exp = `items[2].pos is missing.` ).
  ENDMETHOD.
  METHOD number_of_entries.
    cl_abap_unit_assert=>assert_equals( act = check( `{"id":"abc","items":[]}` )
                                        exp = `items: at least 1 entries.` ).
    cl_abap_unit_assert=>assert_equals( act = check( `{"id":"abc","items":[{"pos":1},{"pos":2},{"pos":3}]}` )
                                        exp = `items: at most 2 entries.` ).
  ENDMETHOD.
  METHOD broken_json.
    cl_abap_unit_assert=>assert_equals( act = check( `[1]` ) exp = `The input is not a valid JSON object.` ).
  ENDMETHOD.
ENDCLASS.
