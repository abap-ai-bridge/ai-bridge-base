"! A toolset with two small tools, written the way a developer would write them. Tests ZCL_AIB_TOOL too.
CLASS ltcl_assign_role DEFINITION INHERITING FROM zcl_aib_tool FINAL.
  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS run REDEFINITION.
    METHODS after_save REDEFINITION.
    METHODS describe REDEFINITION.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_line,
        product_id TYPE n LENGTH 6,
        quantity   TYPE p LENGTH 7 DECIMALS 2,
      END OF ty_line,
      tt_line TYPE STANDARD TABLE OF ty_line WITH EMPTY KEY.
    DATA:
      BEGIN OF input,
        user_name TYPE c LENGTH 12,
        roles     TYPE string_table,
        days      TYPE i,
        valid_to  TYPE d,
        is_test   TYPE abap_bool,
        lines     TYPE tt_line,
      END OF input,
      BEGIN OF output,
        user_name TYPE string,
        assigned  TYPE abap_bool,
        days      TYPE i,
        valid_to  TYPE d,
        roles     TYPE string_table,
        lines     TYPE tt_line,
      END OF output.
ENDCLASS.
CLASS ltcl_assign_role IMPLEMENTATION.
  METHOD define.
    result = VALUE #(
      activity = zif_aib_tool=>activity_create
      input    = REF #( input )
      output   = REF #( output )
      fields   = VALUE #(
        ( name = `INPUT-USER_NAME`        text = `Existing user` )
        ( name = `INPUT-ROLES`            text = `Existing "roles"` )
        ( name = `INPUT-DAYS`             text = `Days` optional = abap_true )
        ( name = `INPUT-VALID_TO`         text = `Date` optional = abap_true )
        ( name = `INPUT-IS_TEST`          text = `Test` optional = abap_true )
        ( name = `INPUT-LINES`            text = `Lines` optional = abap_true )
        ( name = `INPUT-LINES-PRODUCT_ID` text = `Product` )
        ( name = `INPUT-LINES-QUANTITY`   text = `Quantity` optional = abap_true )
        ( name = `OUTPUT-ASSIGNED`        text = `true: done` ) ) ).
  ENDMETHOD.
  METHOD run.
    IF input-user_name = 'NOBODY'.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `User does not exist.`.
    ENDIF.
    output-user_name = input-user_name.
    output-assigned = xsdbool( input-is_test = abap_false ).
    output-days = input-days.
    output-valid_to = input-valid_to.
    output-roles = input-roles.
    output-lines = input-lines.
  ENDMETHOD.
  METHOD describe.
    IF input-user_name = 'NOBODY'.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `User does not exist.`.
    ENDIF.
    result = |Assign { lines( input-roles ) } roles to { input-user_name }?|.
  ENDMETHOD.
  METHOD after_save.
    output-user_name = |{ input-user_name } saved|.
  ENDMETHOD.
ENDCLASS.

"! No input, and with FAULT one mistake in DEFINE
CLASS ltcl_ping DEFINITION INHERITING FROM zcl_aib_tool FINAL.
  PUBLIC SECTION.
    METHODS constructor IMPORTING fault TYPE string OPTIONAL.
  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS run REDEFINITION.
  PRIVATE SECTION.
    DATA fault TYPE string.
    DATA:
      BEGIN OF input,
        name TYPE string,
      END OF input,
      BEGIN OF output,
        kind TYPE string,
      END OF output.
ENDCLASS.
CLASS ltcl_ping IMPLEMENTATION.
  METHOD constructor.
    super->constructor( ).
    me->fault = fault.
  ENDMETHOD.
  METHOD define.
    result = VALUE #( activity = zif_aib_tool=>activity_read output = REF #( output )
                      fields   = VALUE #( ( name = `OUTPUT-KIND` allowed = VALUE #( ( `A` ) ( `B` ) ) ) ) ).
    CASE fault.
      WHEN `NO_TEXT`.
        result-input = REF #( input ).
      WHEN `TYPING_ERROR`.
        APPEND VALUE #( name = `OUTPUT-KIN` text = `Kind` ) TO result-fields.
      WHEN `NO_OUTPUT`.
        CLEAR result-output.
      WHEN `ENTRIES`.
        result-fields[ 1 ]-max_entries = 2.
      WHEN `DEFAULT`.
        result-fields[ 1 ]-default = `A`.
    ENDCASE.
  ENDMETHOD.
  METHOD run.
    output-kind = output-kind && `A`.
  ENDMETHOD.
ENDCLASS.

"! All limits that DEFINE can set
CLASS ltcl_limits DEFINITION INHERITING FROM zcl_aib_tool FINAL.
  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS run REDEFINITION.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_line,
        unit TYPE c LENGTH 3,
      END OF ty_line.
    DATA:
      BEGIN OF input,
        name  TYPE c LENGTH 12,
        days  TYPE i,
        lines TYPE STANDARD TABLE OF ty_line WITH EMPTY KEY,
      END OF input,
      BEGIN OF output,
        days     TYPE i,
        units    TYPE string_table,
        password TYPE string,
      END OF output.
ENDCLASS.
CLASS ltcl_limits IMPLEMENTATION.
  METHOD define.
    result = VALUE #(
      activity = zif_aib_tool=>activity_read
      input    = REF #( input )
      output   = REF #( output )
      fields   = VALUE #(
        ( name = `INPUT-NAME`       text = `Name` min_length = 6 )
        ( name = `INPUT-DAYS`       text = `Default 30` default = `30` )
        ( name = `INPUT-LINES`      text = `Lines` min_entries = 1 max_entries = 2 )
        ( name = `INPUT-LINES-UNIT` text = `Default PC` default = `PC` )
        ( name = `OUTPUT-PASSWORD`  optional = abap_true ) ) ).
  ENDMETHOD.
  METHOD run.
    output-days = input-days.
    output-units = VALUE #( FOR line IN input-lines ( |{ line-unit }| ) ).
    IF input-name = 'SECRET'.
      output-password = `x`.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_tools DEFINITION INHERITING FROM zcl_aib_toolset FINAL.
  PROTECTED SECTION.
    METHODS create_tool REDEFINITION.
ENDCLASS.
CLASS ltcl_tools IMPLEMENTATION.
  METHOD create_tool.
    CASE source.
      WHEN 'ASSIGN_ROLE'.
        result = NEW ltcl_assign_role( ).
      WHEN 'PING'.
        result = NEW ltcl_ping( ).
    ENDCASE.
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_test DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    METHODS toolset
      IMPORTING source        TYPE zaib_tool-source
      RETURNING VALUE(result) TYPE REF TO zif_aib_tool.
    "! Checks the input like a real call. The answer or the error text
    METHODS call
      IMPORTING tool          TYPE REF TO zif_aib_tool
                args          TYPE string DEFAULT `{}`
      RETURNING VALUE(result) TYPE string.
    METHODS assign_role
      IMPORTING args          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS input_schema FOR TESTING RAISING cx_static_check.
    METHODS output_schema FOR TESTING RAISING cx_static_check.
    METHODS all_values FOR TESTING.
    METHODS only_mandatory_values FOR TESTING.
    METHODS bad_values FOR TESTING.
    METHODS error_of_the_tool FOR TESTING.
    METHODS question FOR TESTING RAISING cx_static_check.
    METHODS second_call_starts_empty FOR TESTING.
    METHODS after_save FOR TESTING.
    METHODS unknown_source FOR TESTING.
    METHODS mistakes_in_define FOR TESTING.
    METHODS limits_in_schema FOR TESTING RAISING cx_static_check.
    METHODS limits_in_call FOR TESTING.
ENDCLASS.
CLASS ltcl_test IMPLEMENTATION.
  METHOD toolset.
    DATA(tools) = NEW ltcl_tools( ).
    tools->zif_aib_tool_config~configure( tool = 'test' source = source ).
    result = tools.
  ENDMETHOD.
  METHOD call.
    TRY.
        NEW zcl_aib_schema( )->check( schema_json = tool->get_definition( )-input_schema args_json = args ).
        result = tool->execute( VALUE #( args_json = args ) )-json.
      CATCH zcx_aib_tool INTO DATA(error).
        result = error->get_text( ).
    ENDTRY.
  ENDMETHOD.
  METHOD assign_role.
    result = call( tool = toolset( 'ASSIGN_ROLE' ) args = args ).
  ENDMETHOD.
  METHOD input_schema.
    DATA(definition) = toolset( 'ASSIGN_ROLE' )->get_definition( ).
    cl_abap_unit_assert=>assert_equals( act = definition-activity exp = zif_aib_tool=>activity_create ).
    cl_abap_unit_assert=>assert_equals( act = definition-input_schema exp =
      `{"type":"object","additionalProperties":false,"required":["userName","roles"],"properties":{` &&
      `"userName":{"type":"string","maxLength":12,"minLength":1,"description":"Existing user"},` &&
      `"roles":{"type":"array","items":{"type":"string","minLength":1},"description":"Existing \"roles\""},` &&
      `"days":{"type":"integer","description":"Days"},` &&
      `"validTo":{"type":"string","format":"date","maxLength":10,"description":"Date"},` &&
      `"isTest":{"type":"boolean","description":"Test"},` &&
      `"lines":{"type":"array","items":{"type":"object","additionalProperties":false,"required":["productId"],` &&
      `"properties":{"productId":{"type":"string","maxLength":6,"minLength":1,"description":"Product"},` &&
      `"quantity":{"type":"number","description":"Quantity"}}},"description":"Lines"}}}` ).
  ENDMETHOD.
  METHOD output_schema.
    cl_abap_unit_assert=>assert_equals( act = toolset( 'PING' )->get_definition( )-output_schema exp =
      `{"type":"object","additionalProperties":false,"required":["kind"],"properties":{` &&
      `"kind":{"type":"string","enum":["A","B"]}}}` ).
  ENDMETHOD.
  METHOD all_values.
    cl_abap_unit_assert=>assert_equals(
      act = assign_role( `{"userName":"ANNA","roles":["A","B"],"days":5,"validTo":"2027-01-31","isTest":true,` &&
                         `"lines":[{"productId":"17","quantity":1.25},{"productId":"18","quantity":-2.75}]}` )
      exp = `{"userName":"ANNA","assigned":false,"days":5,"validTo":"2027-01-31","roles":["A","B"],` &&
            `"lines":[{"productId":"000017","quantity":1.25},{"productId":"000018","quantity":-2.75}]}` ).
  ENDMETHOD.
  METHOD only_mandatory_values.
    cl_abap_unit_assert=>assert_equals(
      act = assign_role( `{"userName":"ANNA","roles":[]}` )
      exp = `{"userName":"ANNA","assigned":true,"days":0,"validTo":"","roles":[],"lines":[]}` ).
  ENDMETHOD.
  METHOD bad_values.
    cl_abap_unit_assert=>assert_equals( act = assign_role( `{"roles":[]}` ) exp = `userName is missing.` ).
    cl_abap_unit_assert=>assert_equals( act = assign_role( `{"userName":"ANNA","roles":[],"validTo":"31.01.2027"}` )
                                        exp = `validTo: date as YYYY-MM-DD expected.` ).
    cl_abap_unit_assert=>assert_equals(
      act = assign_role( `{"userName":"ANNA","roles":[],"lines":[{"productId":"1A"}]}` )
      exp = `productId: only digits are allowed.` ).
    cl_abap_unit_assert=>assert_equals( act = assign_role( `{"userName":"ANNA","roles":[],"days":99999999999}` )
                                        exp = `days: the value is not possible.` ).
    cl_abap_unit_assert=>assert_equals( act = assign_role( `{"userName":" ","roles":[]}` )
                                        exp = `userName: no spaces at the end.` ).
  ENDMETHOD.
  METHOD question.
    DATA(tool) = toolset( 'ASSIGN_ROLE' ).
    cl_abap_unit_assert=>assert_equals(
      act = tool->describe_call( VALUE #( args_json = `{"userName":"MILLER","roles":["A","B"]}` ) )
      exp = `Assign 2 roles to MILLER?` ).
    cl_abap_unit_assert=>assert_initial( toolset( 'PING' )->describe_call( VALUE #( args_json = `{}` ) ) ).
    TRY.
        tool->describe_call( VALUE #( args_json = `{"userName":"NOBODY","roles":["A"]}` ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->get_text( ) exp = `User does not exist.` ).
    ENDTRY.
  ENDMETHOD.
  METHOD error_of_the_tool.
    cl_abap_unit_assert=>assert_equals( act = assign_role( `{"userName":"NOBODY","roles":[]}` )
                                        exp = `User does not exist.` ).
  ENDMETHOD.
  METHOD second_call_starts_empty.
    DATA(tool) = toolset( 'PING' ).
    call( tool ).
    cl_abap_unit_assert=>assert_equals( act = call( tool ) exp = `{"kind":"A"}` ).
  ENDMETHOD.
  METHOD after_save.
    DATA step TYPE REF TO zif_aib_after_save.
    DATA(tool) = toolset( 'ASSIGN_ROLE' ).
    call( tool = tool args = `{"userName":"ANNA","roles":["A"],"days":5}` ).
    step ?= tool.
    cl_abap_unit_assert=>assert_equals( act = step->execute( )-json
      exp = `{"userName":"ANNA saved","assigned":true,"days":5,"validTo":"","roles":["A"],"lines":[]}` ).
    " Without a redefinition the answer stays the same
    tool = toolset( 'PING' ).
    call( tool ).
    step ?= tool.
    cl_abap_unit_assert=>assert_equals( act = step->execute( )-json exp = `{"kind":"A"}` ).
  ENDMETHOD.
  METHOD unknown_source.
    cl_abap_unit_assert=>assert_equals( act = call( toolset( 'OTHER' ) )
                                        exp = `SOURCE "OTHER" has no line in CREATE_TOOL of the class.` ).
  ENDMETHOD.
  METHOD mistakes_in_define.
    cl_abap_unit_assert=>assert_equals( act = call( NEW ltcl_ping( `NO_TEXT` ) )
                                        exp = `DEFINE has no text for INPUT-NAME.` ).
    cl_abap_unit_assert=>assert_equals( act = call( NEW ltcl_ping( `TYPING_ERROR` ) )
                                        exp = `DEFINE names OUTPUT-KIN, but this field does not exist.` ).
    cl_abap_unit_assert=>assert_equals( act = call( NEW ltcl_ping( `NO_OUTPUT` ) )
                                        exp = `DEFINE must set ACTIVITY and OUTPUT.` ).
    cl_abap_unit_assert=>assert_equals( act = call( NEW ltcl_ping( `ENTRIES` ) )
                                        exp = `OUTPUT-KIND: MIN_ENTRIES and MAX_ENTRIES are only for tables.` ).
    cl_abap_unit_assert=>assert_equals( act = call( NEW ltcl_ping( `DEFAULT` ) )
                                        exp = `OUTPUT-KIND: DEFAULT is only for the input.` ).
  ENDMETHOD.
  METHOD limits_in_schema.
    DATA(definition) = NEW ltcl_limits( )->zif_aib_tool~get_definition( ).
    cl_abap_unit_assert=>assert_equals( act = definition-input_schema exp =
      `{"type":"object","additionalProperties":false,"required":["name","lines"],"properties":{` &&
      `"name":{"type":"string","maxLength":12,"minLength":6,"description":"Name"},` &&
      `"days":{"type":"integer","description":"Default 30"},` &&
      `"lines":{"type":"array","items":{"type":"object","additionalProperties":false,"required":[],` &&
      `"properties":{"unit":{"type":"string","maxLength":3,"description":"Default PC"}}},` &&
      `"minItems":1,"maxItems":2,"description":"Lines"}}}` ).
    cl_abap_unit_assert=>assert_equals( act = definition-output_schema exp =
      `{"type":"object","additionalProperties":false,"required":["days","units"],"properties":{` &&
      `"days":{"type":"integer"},"units":{"type":"array","items":{"type":"string"}},` &&
      `"password":{"type":"string"}}}` ).
  ENDMETHOD.
  METHOD limits_in_call.
    DATA(tool) = NEW ltcl_limits( ).
    " A default only counts if the field is missing
    cl_abap_unit_assert=>assert_equals( act = call( tool = tool args = `{"name":"SECRET","lines":[{},{"unit":"KG"}]}` )
                                        exp = `{"days":30,"units":["PC","KG"],"password":"x"}` ).
    cl_abap_unit_assert=>assert_equals( act = call( tool = tool args = `{"name":"OTHERS","days":0,"lines":[{}]}` )
                                        exp = `{"days":0,"units":["PC"]}` ).
    LOOP AT VALUE string_table( ( `{"name":"SHORT","lines":[{}]}` ) ( `{"name":"OTHERS","lines":[]}` )
                                ( `{"name":"OTHERS","lines":[{},{},{}]}` ) ) INTO DATA(args).
      cl_abap_unit_assert=>assert_false( act = xsdbool( call( tool = tool args = args ) CP `{*` ) msg = args ).
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
