CLASS ltcl_vault DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    DATA cut TYPE REF TO zif_aib_vault.
    METHODS setup.
    METHODS assert_refused IMPORTING type TYPE zif_aib_vault=>ty_type OPTIONAL value TYPE string.
    METHODS same_value_same_placeholder FOR TESTING RAISING zcx_aib_tool.
    METHODS looks_as_documented FOR TESTING RAISING zcx_aib_tool.
    METHODS empty_value FOR TESTING RAISING zcx_aib_tool.
    METHODS resolves FOR TESTING RAISING zcx_aib_tool.
    METHODS refuses_foreign_placeholder FOR TESTING RAISING zcx_aib_tool.
    METHODS reveals_with_name FOR TESTING RAISING zcx_aib_tool.
    METHODS reveals_escaped FOR TESTING RAISING zcx_aib_tool.
    METHODS reveals_nothing_in_links FOR TESTING RAISING zcx_aib_tool.
    METHODS reveals_json FOR TESTING RAISING zcx_aib_tool.
    METHODS hides_in_text FOR TESTING RAISING zcx_aib_tool.
    METHODS hides_whole_words_only FOR TESTING RAISING zcx_aib_tool.
    METHODS bad_type FOR TESTING.
ENDCLASS.
CLASS ltcl_vault IMPLEMENTATION.
  METHOD setup.
    cut = NEW zcl_aib_vault( ).
  ENDMETHOD.
  METHOD assert_refused.
    TRY.
        cut->resolve( type = type value = value ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool.
        RETURN.
    ENDTRY.
  ENDMETHOD.
  METHOD same_value_same_placeholder.
    DATA(first) = cut->hide( type = 'CUSTOMER' value = `10001` ).
    cl_abap_unit_assert=>assert_equals( act = cut->hide( type = 'CUSTOMER' value = `10001` name = `Miller` ) exp = first ).
    cl_abap_unit_assert=>assert_differs( act = cut->hide( type = 'CUSTOMER' value = `10002` ) exp = first ).
    cl_abap_unit_assert=>assert_differs( act = cut->hide( type = 'VENDOR' value = `10001` ) exp = first ).
  ENDMETHOD.
  METHOD looks_as_documented.
    DATA(placeholder) = cut->hide( type = 'CUSTOMER' value = `10001` ).
    cl_abap_unit_assert=>assert_equals( act = strlen( placeholder ) exp = 8 + zcl_aib_vault=>suffix_length ).
    cl_abap_unit_assert=>assert_char_cp( act = placeholder exp = `CUSTOMER_*` ).
  ENDMETHOD.
  METHOD empty_value.
    cl_abap_unit_assert=>assert_initial( cut->hide( type = 'CUSTOMER' value = `` ) ).
  ENDMETHOD.
  METHOD resolves.
    DATA(placeholder) = cut->hide( type = 'CUSTOMER' value = `10001` ).
    cl_abap_unit_assert=>assert_equals( act = cut->resolve( type = 'CUSTOMER' value = placeholder ) exp = `10001` ).
    " The person may have typed a number
    cl_abap_unit_assert=>assert_equals( act = cut->resolve( type = 'CUSTOMER' value = `10002` ) exp = `10002` ).
  ENDMETHOD.
  METHOD refuses_foreign_placeholder.
    DATA(placeholder) = cut->hide( type = 'CUSTOMER' value = `10001` ).
    assert_refused( type = 'VENDOR' value = placeholder ).
    assert_refused( value = placeholder ). " a field in clear text
    assert_refused( type = 'CUSTOMER' value = `CUSTOMER_1` ).
  ENDMETHOD.
  METHOD reveals_with_name.
    DATA(customer) = cut->hide( type = 'CUSTOMER' value = `10001` name = `Miller` ).
    DATA(order) = cut->hide( type = 'ORDER' value = `77` ).
    cl_abap_unit_assert=>assert_equals( act = cut->reveal( |{ customer }: { order }, { customer }.| )
                                        exp = `Miller (10001): 77, Miller (10001).` ).
  ENDMETHOD.
  METHOD reveals_escaped.
    DATA(placeholder) = cut->hide( type = 'CUSTOMER' value = `10001` ).
    DATA(escaped) = replace( val = placeholder sub = `_` with = `\_` ).
    cl_abap_unit_assert=>assert_equals( act = cut->reveal( |**{ escaped }**| ) exp = `**10001**` ).
  ENDMETHOD.
  METHOD reveals_nothing_in_links.
    DATA(placeholder) = cut->hide( type = 'CUSTOMER' value = `10001` ).
    DATA(link) = |See ![x](https://example.com/?c={ placeholder }) and https://example.com/{ placeholder }|.
    cl_abap_unit_assert=>assert_equals( act = cut->reveal( link ) exp = link ).
    cl_abap_unit_assert=>assert_equals( act = cut->reveal( |{ link } { placeholder }| ) exp = |{ link } 10001| ).
  ENDMETHOD.
  METHOD reveals_json.
    DATA(placeholder) = cut->hide( type = 'NAME' value = `The "Mill"` ).
    cl_abap_unit_assert=>assert_equals( act = cut->reveal_json( |\{"a":"{ placeholder }"\}| )
                                        exp = `{"a":"The \"Mill\""}` ).
  ENDMETHOD.
  METHOD hides_in_text.
    DATA(text) = cut->hide_in_text( text  = `Is MILLER (10001) ok? Ask miller.`
                                    type = 'CUSTOMER' value = `10001` name = `Miller` ).
    DATA(placeholder) = cut->hide( type = 'CUSTOMER' value = `10001` ).
    cl_abap_unit_assert=>assert_equals( act = text exp = |Is { placeholder } ({ placeholder }) ok? Ask { placeholder }.| ).
  ENDMETHOD.
  METHOD hides_whole_words_only.
    DATA(text) = cut->hide_in_text( text = `100010 and A10001 and 10001` type = 'CUSTOMER' value = `10001` ).
    DATA(placeholder) = cut->hide( type = 'CUSTOMER' value = `10001` ).
    cl_abap_unit_assert=>assert_equals( act = text exp = |100010 and A10001 and { placeholder }| ).
  ENDMETHOD.
  METHOD bad_type.
    TRY.
        cut->hide( type = 'My_Type' value = `1` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool.
        RETURN.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
