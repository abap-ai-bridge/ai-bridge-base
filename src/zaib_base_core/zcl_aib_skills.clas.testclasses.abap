CLASS ltd_invoker DEFINITION FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_aib_invoker PARTIALLY IMPLEMENTED.
    DATA toolset TYPE zif_aib_invoker=>ty_tool-toolset VALUE 'ORDERS'.
ENDCLASS.
CLASS ltd_invoker IMPLEMENTATION.
  METHOD zif_aib_invoker~list.
    DATA tool TYPE zif_aib_invoker=>ty_tool.
    tool-name = `read_order`.
    tool-toolset = toolset.
    APPEND tool TO result.
    tool-name = `read_item`.
    APPEND tool TO result.
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_skills DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    DATA invoker TYPE REF TO ltd_invoker.
    DATA cut TYPE REF TO zcl_aib_skills.
    DATA skill TYPE zaib_skill.
    DATA context TYPE zif_aib_invoker=>ty_context.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    "! Is the skill with these values accepted?
    METHODS is_valid
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS whole_file FOR TESTING.
    METHODS only_released FOR TESTING.
    METHODS only_with_tool_of_toolset FOR TESTING.
    METHODS unknown_skill FOR TESTING.
    METHODS checks_name FOR TESTING.
    METHODS checks_release FOR TESTING.
    METHODS checks_texts FOR TESTING.
ENDCLASS.
CLASS ltcl_skills IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #( ( 'ZAIB_SKILL' ) ( 'ZAIB_TOOLSET' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    DATA toolset TYPE zaib_toolset.
    environment->clear_doubles( ).
    invoker = NEW #( ).
    cut = NEW zcl_aib_skills( invoker ).
    toolset-toolset = 'ORDERS'.
    INSERT zaib_toolset FROM @toolset.
    skill = VALUE #( skill_name = 'check-orders' toolset = 'ORDERS' status = 'R' description = 'Find "late" orders'
                     body = `# Steps` && cl_abap_char_utilities=>cr_lf && `Prüfe zuerst den Kunden.` ).
    INSERT zaib_skill FROM @skill.
  ENDMETHOD.
  METHOD is_valid.
    TRY.
        zcl_aib_skills=>check( skill ).
        result = abap_true.
      CATCH zcx_aib_tool.
        result = abap_false.
    ENDTRY.
  ENDMETHOD.
  METHOD whole_file.
    DATA(nl) = cl_abap_char_utilities=>newline.
    DATA(skills) = cut->list( context ).
    cl_abap_unit_assert=>assert_equals( act = lines( skills ) exp = 1 ).
    DATA(result) = skills[ 1 ].
    cl_abap_unit_assert=>assert_equals( act = result-name exp = `check-orders` ).
    cl_abap_unit_assert=>assert_equals( act = result-description exp = `Find "late" orders` ).
    cl_abap_unit_assert=>assert_equals( act = result-text
      exp = `---` && nl && `name: "check-orders"` && nl && `description: "Find \"late\" orders"` && nl && `---` && nl && nl
         && `# Steps` && nl && `Prüfe zuerst den Kunden.` && nl ).
    cl_abap_unit_assert=>assert_equals( act = result-size exp = strlen( result-text ) + 1 ). " the umlaut has two bytes
    cl_abap_unit_assert=>assert_equals( act = result-digest
      exp = `96421293c82f09a8acd42285b839c9c8eca82f49fcb7d2bd7620e517eca7af46` ).
    cl_abap_unit_assert=>assert_equals( act = cut->read( context = context name = `check-orders` ) exp = result ).
  ENDMETHOD.
  METHOD only_released.
    UPDATE zaib_skill SET status = 'P' WHERE skill_name = 'check-orders'.
    cl_abap_unit_assert=>assert_equals( act = lines( cut->list( context ) ) exp = 1 ).
    UPDATE zaib_skill SET status = 'D' WHERE skill_name = 'check-orders'.
    cl_abap_unit_assert=>assert_initial( cut->list( context ) ).
    UPDATE zaib_skill SET status = 'X' WHERE skill_name = 'check-orders'.
    cl_abap_unit_assert=>assert_initial( cut->read( context = context name = `check-orders` ) ).
  ENDMETHOD.
  METHOD only_with_tool_of_toolset.
    invoker->toolset = 'OTHER'.
    cl_abap_unit_assert=>assert_initial( cut->list( context ) ).
    cl_abap_unit_assert=>assert_initial( cut->read( context = context name = `check-orders` ) ).
  ENDMETHOD.
  METHOD unknown_skill.
    cl_abap_unit_assert=>assert_initial( cut->read( context = context name = `` ) ).
    cl_abap_unit_assert=>assert_initial( cut->read( context = context name = `other` ) ).
  ENDMETHOD.
  METHOD checks_name.
    cl_abap_unit_assert=>assert_true( is_valid( ) ).
    DATA(names) = VALUE string_table( ( `` ) ( `Check` ) ( `check_orders` ) ( `-check` ) ( `check-` ) ( `check--orders` )
                                      ( `anthropic-skills` ) ).
    LOOP AT names INTO DATA(name).
      skill-skill_name = name.
      cl_abap_unit_assert=>assert_false( act = is_valid( ) msg = name ).
    ENDLOOP.
  ENDMETHOD.
  METHOD checks_release.
    CLEAR skill-body.
    cl_abap_unit_assert=>assert_false( is_valid( ) ).
    skill-status = 'D'.
    cl_abap_unit_assert=>assert_true( is_valid( ) ).
    skill-status = 'Z'.
    cl_abap_unit_assert=>assert_false( is_valid( ) ).
    skill-status = 'D'.
    skill-toolset = 'MISSING'.
    cl_abap_unit_assert=>assert_false( is_valid( ) ).
  ENDMETHOD.
  METHOD checks_texts.
    skill-description = 'Orders --- and more'.
    cl_abap_unit_assert=>assert_false( is_valid( ) ).
    skill-description = ''.
    cl_abap_unit_assert=>assert_false( is_valid( ) ).
    skill-description = 'Orders'.
    skill-body = `---` && cl_abap_char_utilities=>newline && `name: other`.
    cl_abap_unit_assert=>assert_false( is_valid( ) ).
    skill-body = repeat( val = `x` occ = zcl_aib_skills=>max_body_chars + 1 ).
    cl_abap_unit_assert=>assert_false( is_valid( ) ).
  ENDMETHOD.
ENDCLASS.
