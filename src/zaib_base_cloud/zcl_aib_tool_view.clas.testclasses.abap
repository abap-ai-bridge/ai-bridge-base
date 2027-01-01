"! The table ZAIB_TOOL stands in for a CDS view: TOOLSET is the key, DESCRIPTION the name
CLASS ltd_view DEFINITION INHERITING FROM zcl_aib_tool_view.
  PROTECTED SECTION.
    METHODS read_rows REDEFINITION.
ENDCLASS.
CLASS ltd_view IMPLEMENTATION.
  METHOD read_rows.
    DATA(where) = condition( filters ).
    SELECT FROM zaib_tool FIELDS * WHERE (where) ORDER BY tool_name
      INTO CORRESPONDING FIELDS OF TABLE @rows UP TO @row_limit ROWS.
  ENDMETHOD.
ENDCLASS.

"! Data protection
CLASS ltcl_protection DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    DATA cut TYPE REF TO zif_aib_tool.
    DATA vault TYPE REF TO zif_aib_vault.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS configure IMPORTING fields TYPE zcl_aib_tool_view=>tt_config.
    METHODS add_row IMPORTING name TYPE string key TYPE string text TYPE string number TYPE i DEFAULT 1234.
    METHODS protect RAISING zcx_aib_tool.
    METHODS rows
      IMPORTING args          TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    METHODS without_protection FOR TESTING RAISING zcx_aib_tool.
    METHODS hides_everything FOR TESTING RAISING zcx_aib_tool.
    METHODS rough_numbers FOR TESTING RAISING zcx_aib_tool.
    METHODS definition FOR TESTING RAISING zcx_aib_tool.
    METHODS finds_by_placeholder FOR TESTING RAISING zcx_aib_tool.
    METHODS leading_zeros FOR TESTING RAISING zcx_aib_tool.
    METHODS order_says_nothing FOR TESTING RAISING zcx_aib_tool.
    METHODS no_guessing_by_filter FOR TESTING RAISING zcx_aib_tool.
    METHODS undecided_field FOR TESTING.
ENDCLASS.
CLASS ltcl_protection IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #(
      ( 'ZAIB_TOOL' ) ( 'ZAIB_TOOL_FIELD' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    DATA config TYPE REF TO zif_aib_tool_config.
    environment->clear_doubles( ).
    vault = NEW zcl_aib_vault( ).
    cut = NEW ltd_view( ).
    config ?= cut.
    config->configure( tool = 'test' source = 'ZAIB_TOOL' ).
  ENDMETHOD.
  METHOD configure.
    LOOP AT fields INTO DATA(field).
      field-tool_name = 'test'.
      field-pos = sy-tabix.
      INSERT zaib_tool_field FROM @field.
    ENDLOOP.
  ENDMETHOD.
  METHOD add_row.
    DATA row TYPE zaib_tool.
    row-tool_name = name.
    row-status = 'R'.
    row-toolset = key.
    row-description = text.
    row-max_rows = number.
    INSERT zaib_tool FROM @row.
  ENDMETHOD.
  METHOD protect.
    DATA protected_tool TYPE REF TO zif_aib_protected_tool.
    protected_tool ?= cut.
    protected_tool->protect( vault ).
  ENDMETHOD.
  METHOD rows.
    result = cut->execute( VALUE #( args_json = args ) )-json.
  ENDMETHOD.
  METHOD without_protection.
    add_row( name = `a` key = `10001` text = `Miller` ).
    configure( VALUE #( ( field_name = 'STATUS' json_name = 'status' role = 'R' )
                        ( field_name = 'TOOLSET' json_name = 'id' protection = 'P' protection_type = 'CUSTOMER' )
                        ( field_name = 'DESCRIPTION' json_name = 'name' protection = 'X' ) ) ).
    cl_abap_unit_assert=>assert_equals( act = rows( `{"status":"R"}` )
      exp = `{"rows":[{"status":"R","id":"10001","name":"Miller"}],"truncated":false}` ).
  ENDMETHOD.
  METHOD hides_everything.
    add_row( name = `secret` key = `10001` text = `Miller` ).
    configure( VALUE #( ( field_name = 'STATUS' json_name = 'status' role = 'R' protection = 'C' )
                        ( field_name = 'TOOLSET' json_name = 'id' protection = 'P' protection_type = 'CUSTOMER' )
                        ( field_name = 'DESCRIPTION' json_name = 'name' protection = 'N' protection_type = 'CUSTOMER' )
                        ( field_name = 'MAX_ROWS' json_name = 'amount' protection = 'R' )
                        ( field_name = 'TOOL_NAME' json_name = 'tool' protection = 'X' ) ) ).
    protect( ).
    DATA(json) = rows( `{"status":"R"}` ).
    DATA(placeholder) = vault->hide( type = 'CUSTOMER' value = `10001` ).
    cl_abap_unit_assert=>assert_equals( act = json
      exp = |\{"rows":[\{"status":"R","id":"{ placeholder }","amount":1200\}],"truncated":false\}| ).
    cl_abap_unit_assert=>assert_equals( act = vault->reveal( placeholder ) exp = `Miller (10001)` ).
  ENDMETHOD.
  METHOD rough_numbers.
    add_row( name = `a` key = `1` text = `` number = 99 ).
    add_row( name = `b` key = `2` text = `` number = 7 ).
    add_row( name = `c` key = `3` text = `` number = -7 ).
    add_row( name = `d` key = `4` text = `` number = 128500 ).
    add_row( name = `e` key = `5` text = `` number = -345 ).
    add_row( name = `f` key = `6` text = `` number = 0 ).
    configure( VALUE #( ( field_name = 'TOOLSET' json_name = 'id' protection = 'C' )
                        ( field_name = 'MAX_ROWS' json_name = 'n' protection = 'R' )
                        ( field_name = 'STATUS' json_name = 's' role = 'R' protection = 'C' ) ) ).
    protect( ).
    cl_abap_unit_assert=>assert_equals( act = rows( `{"s":"R"}` )
      exp = `{"rows":[{"id":"1","n":90,"s":"R"},{"id":"2","n":0,"s":"R"},{"id":"3","n":0,"s":"R"},` &&
            `{"id":"4","n":120000,"s":"R"},{"id":"5","n":-340,"s":"R"},{"id":"6","n":0,"s":"R"}],"truncated":false}` ).
  ENDMETHOD.
  METHOD definition.
    configure( VALUE #( ( field_name = 'STATUS' json_name = 'status' role = 'R' protection = 'P' protection_type = 'CUSTOMER'
                          text = 'Customer' )
                        ( field_name = 'DESCRIPTION' json_name = 'name' protection = 'N' protection_type = 'CUSTOMER' )
                        ( field_name = 'TOOL_NAME' json_name = 'tool' protection = 'X' ) ) ).
    protect( ).
    DATA(definition) = cut->get_definition( ).
    " Otherwise the check of the input would refuse the placeholder
    cl_abap_unit_assert=>assert_char_cp( act = definition-input_schema
                                         exp = `*"maxLength":15,*Customer (placeholder CUSTOMER_*` ).
    cl_abap_unit_assert=>assert_equals( act = find( val = definition-output_schema sub = `"name"` ) exp = -1 ).
    cl_abap_unit_assert=>assert_equals( act = find( val = definition-output_schema sub = `"tool"` ) exp = -1 ).
  ENDMETHOD.
  METHOD finds_by_placeholder.
    add_row( name = `a` key = `10001` text = `Miller` ).
    add_row( name = `b` key = `10002` text = `Smith` ).
    configure( VALUE #( ( field_name = 'TOOLSET' json_name = 'id' role = 'R' protection = 'P' protection_type = 'CUSTOMER' )
                        ( field_name = 'DESCRIPTION' json_name = 'name' protection = 'R' ) ) ).
    protect( ).
    DATA(placeholder) = vault->hide( type = 'CUSTOMER' value = `10002` ).
    cl_abap_unit_assert=>assert_equals( act = rows( |\{"id":"{ placeholder }"\}| )
      exp = |\{"rows":[\{"id":"{ placeholder }","name":"Smx"\}],"truncated":false\}| ).
    TRY.
        rows( `{"id":"CUSTOMER_222222"}` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool.
        RETURN.
    ENDTRY.
  ENDMETHOD.
  METHOD leading_zeros.
    add_row( name = `a` key = repeat( val = `0` occ = 25 ) && `10001` text = `Miller` ).
    configure( VALUE #( ( field_name = 'TOOLSET' json_name = 'id' role = 'R' is_alpha = 'X'
                          protection = 'P' protection_type = 'CUSTOMER' ) ) ).
    protect( ).
    DATA(placeholder) = vault->hide( type = 'CUSTOMER' value = `10001` ).
    cl_abap_unit_assert=>assert_equals( act = rows( |\{"id":"{ placeholder }"\}| )
      exp = |\{"rows":[\{"id":"{ placeholder }"\}],"truncated":false\}| ).
  ENDMETHOD.
  METHOD order_says_nothing.
    DATA sorted TYPE string_table.
    configure( VALUE #( ( field_name = 'TOOLSET' json_name = 'id' protection = 'P' protection_type = 'CUSTOMER' )
                        ( field_name = 'STATUS' json_name = 'status' role = 'R' protection = 'C' ) ) ).
    DO 5 TIMES.
      add_row( name = |t{ sy-index }| key = |{ 1000 + sy-index }| text = `` ).
      APPEND vault->hide( type = 'CUSTOMER' value = |{ 1000 + sy-index }| ) TO sorted.
    ENDDO.
    SORT sorted.
    protect( ).
    DATA(json) = rows( `{"status":"R"}` ).
    DATA(last) = -1.
    LOOP AT sorted INTO DATA(placeholder).
      DATA(position) = find( val = json sub = placeholder ).
      cl_abap_unit_assert=>assert_true( xsdbool( position > last ) ).
      last = position.
    ENDLOOP.
  ENDMETHOD.
  METHOD no_guessing_by_filter.
    configure( VALUE #( ( field_name = 'STATUS' json_name = 'status' role = 'R' protection = 'C' )
                        ( field_name = 'TOOLSET' json_name = 'id' role = 'O' filter_kind = 'R'
                          protection = 'P' protection_type = 'CUSTOMER' )
                        ( field_name = 'DESCRIPTION' json_name = 'name' role = 'O' protection = 'R' )
                        ( field_name = 'SOURCE' json_name = 'source' role = 'O' protection = 'X' ) ) ).
    protect( ).
    DATA(schema) = cut->get_definition( )-input_schema.
    cl_abap_unit_assert=>assert_char_cp( act = schema exp = `*"properties":{"status":{*` ).
    cl_abap_unit_assert=>assert_equals( act = find( val = schema sub = `"idFrom"` ) exp = -1 ).
    cl_abap_unit_assert=>assert_equals( act = find( val = schema sub = `"name"` ) exp = -1 ).
    cl_abap_unit_assert=>assert_equals( act = find( val = schema sub = `"source"` ) exp = -1 ).
  ENDMETHOD.
  METHOD undecided_field.
    configure( VALUE #( ( field_name = 'STATUS' json_name = 'status' role = 'R' protection = 'C' )
                        ( field_name = 'TOOLSET' json_name = 'id' ) ) ).
    TRY.
        protect( ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `Field TOOLSET: decide*` ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
