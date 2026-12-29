CLASS ltcl_access_control DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CLASS-DATA cds_environment TYPE REF TO if_cds_test_environment.
    CLASS-DATA sql_environment TYPE REF TO if_osql_test_environment.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS teardown.
    "! Simulates a user with exactly one authorization for ZAIB_DEMO
    METHODS grant
      IMPORTING sales_org TYPE string
                activity  TYPE string DEFAULT `03`.
    METHODS search
      IMPORTING args_json     TYPE string DEFAULT `{"soldToParty":"99"}`
      RETURNING VALUE(result) TYPE zif_aib_tool=>ty_result
      RAISING   zcx_aib_tool.
    "! Control: without access control all orders of the test data arrive
    METHODS no_access_control FOR TESTING RAISING cx_static_check.
    METHODS first_sales_org FOR TESTING RAISING cx_static_check.
    METHODS second_sales_org FOR TESTING RAISING cx_static_check.
    METHODS no_authorization FOR TESTING RAISING cx_static_check.
    METHODS wrong_activity FOR TESTING RAISING cx_static_check.
    METHODS filter_does_not_widen FOR TESTING RAISING cx_static_check.
    METHODS date_range FOR TESTING RAISING cx_static_check.
    METHODS list_of_orders FOR TESTING RAISING cx_static_check.
    METHODS list_escapes_quotes FOR TESTING RAISING cx_static_check.
    METHODS list_needs_values FOR TESTING.
    METHODS schema_matches_filters FOR TESTING RAISING cx_static_check.
ENDCLASS.
CLASS ltcl_access_control IMPLEMENTATION.
  METHOD class_setup.
    cds_environment = cl_cds_test_environment=>create( i_for_entity = 'ZC_AIB_DEMOORDER' ).
    sql_environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #(
      ( 'ZAIB_ACCESS' ) ( 'ZAIB_TOOLSET' ) ( 'ZAIB_ACC_TOOLSET' ) ( 'ZAIB_TOOL' ) ( 'ZAIB_TOOL_FIELD' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    cds_environment->destroy( ).
    sql_environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    DATA orders TYPE STANDARD TABLE OF zaib_demo_order WITH EMPTY KEY.
    cds_environment->clear_doubles( ).
    cds_environment->get_access_control_double( )->disable_access_control( ).
    sql_environment->clear_doubles( ).
    " A sold-to party that the demo data does not have: real rows cannot make a test green
    orders = VALUE #( sold_to_party = '0000000099' net_amount = '10.00' currency = 'EUR'
      ( sales_order = '0000000901' sales_org = '1000' order_date = '20261101' )
      ( sales_order = '0000000902' sales_org = '1000' order_date = '20261201' )
      ( sales_order = '0000000903' sales_org = '2000' order_date = '20261215' ) ).
    cds_environment->insert_test_data( orders ).
    " Only now: rows written to the SQL doubles before the call above are gone after it
    NEW zcl_aib_demo_setup( )->write_config( ).
  ENDMETHOD.
  METHOD teardown.
    cds_environment->get_access_control_double( )->disable_access_control( ).
  ENDMETHOD.
  METHOD grant.
    cds_environment->get_access_control_double( )->enable_access_control(
      cl_cds_test_data=>create_access_control_data( VALUE #(
        ( object = 'ZAIB_DEMO' authorizations = VALUE #( ( VALUE #(
          ( fieldname = 'ZAIB_VKORG' fieldvalues = VALUE #( ( lower_value = sales_org ) ) )
          ( fieldname = 'ACTVT'      fieldvalues = VALUE #( ( lower_value = activity ) ) ) ) ) ) ) ) ) ).
  ENDMETHOD.
  METHOD search.
    DATA(cut) = NEW zcl_aib_tool_view( ).
    cut->zif_aib_tool_config~configure( tool   = zcl_aib_demo_setup=>tool_name
                                        source = 'ZC_AIB_DEMOORDER' ).
    result = cut->zif_aib_tool~execute( VALUE #( args_json = args_json ) ).
  ENDMETHOD.
  METHOD no_access_control.
    cl_abap_unit_assert=>assert_equals( act = search( )-row_count exp = 3 ).
  ENDMETHOD.
  METHOD first_sales_org.
    grant( sales_org = `1000` ).
    DATA(result) = search( ).
    cl_abap_unit_assert=>assert_equals( act = result-row_count exp = 2 ).
    cl_abap_unit_assert=>assert_char_cp( act = result-json exp = `*"901"*"902"*` ).
  ENDMETHOD.
  METHOD second_sales_org.
    grant( sales_org = `2000` ).
    DATA(result) = search( ).
    cl_abap_unit_assert=>assert_equals( act = result-row_count exp = 1 ).
    cl_abap_unit_assert=>assert_char_cp( act = result-json exp = `*"903"*` ).
  ENDMETHOD.
  METHOD no_authorization.
    cds_environment->get_access_control_double( )->enable_access_control(
      cl_cds_test_data=>create_access_control_data( VALUE #( ) ) ).
    cl_abap_unit_assert=>assert_equals( act = search( )-row_count exp = 0 ).
  ENDMETHOD.
  METHOD wrong_activity.
    grant( sales_org = `1000` activity = `02` ).
    cl_abap_unit_assert=>assert_equals( act = search( )-row_count exp = 0 ).
  ENDMETHOD.
  METHOD filter_does_not_widen.
    grant( sales_org = `1000` ).
    DATA(result) = search( `{"soldToParty":"99","salesOrganization":"2000"}` ).
    cl_abap_unit_assert=>assert_equals( act = result-row_count exp = 0 ).
  ENDMETHOD.
  METHOD date_range.
    DATA(result) = search( `{"soldToParty":"99","orderDateFrom":"2026-12-01","orderDateTo":"2026-12-14"}` ).
    cl_abap_unit_assert=>assert_equals( act = result-row_count exp = 1 ).
    cl_abap_unit_assert=>assert_char_cp( act = result-json exp = `*"902"*` ).
    " Both ends belong to the range, one end is enough
    cl_abap_unit_assert=>assert_equals( act = search( `{"soldToParty":"99","orderDateFrom":"2026-12-01"}` )-row_count
                                        exp = 2 ).
  ENDMETHOD.
  METHOD list_of_orders.
    DATA(result) = search( `{"soldToParty":"99","salesOrder":["901","903","17"]}` ).
    cl_abap_unit_assert=>assert_equals( act = result-row_count exp = 2 ).
    cl_abap_unit_assert=>assert_char_cp( act = result-json exp = `*"901"*"903"*` ).
  ENDMETHOD.
  METHOD list_escapes_quotes.
    DATA(result) = search( `{"soldToParty":"99","salesOrder":["' OR 1=1"]}` ).
    cl_abap_unit_assert=>assert_equals( act = result-row_count exp = 0 ).
  ENDMETHOD.
  METHOD list_needs_values.
    TRY.
        search( `{"soldToParty":"99","salesOrder":[]}` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `salesOrder: list*` ).
    ENDTRY.
  ENDMETHOD.
  METHOD schema_matches_filters.
    DATA(cut) = NEW zcl_aib_tool_view( ).
    cut->zif_aib_tool_config~configure( tool = zcl_aib_demo_setup=>tool_name source = 'ZC_AIB_DEMOORDER' ).
    DATA(schema) = cut->zif_aib_tool~get_definition( )-input_schema.
    NEW zcl_aib_schema( )->check(
      schema_json = schema
      args_json   = `{"soldToParty":"99","orderDateFrom":"2026-12-01","salesOrder":["901"]}` ).
    TRY.
        NEW zcl_aib_schema( )->check( schema_json = schema args_json = `{"soldToParty":"99","orderDate":"2026-12-01"}` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->get_text( ) exp = `orderDate is unknown.` ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
