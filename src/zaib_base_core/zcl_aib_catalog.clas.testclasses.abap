CLASS ltcl_catalog DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    DATA cut TYPE REF TO zif_aib_catalog.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS lock IMPORTING kind TYPE zaib_lock-object_kind name TYPE zaib_lock-object_name.
    METHODS assert_locked IMPORTING exp TYPE abap_bool.
    METHODS reads_status_and_limit FOR TESTING.
    METHODS reads_instructions FOR TESTING.
    METHODS only_own_access_point FOR TESTING.
    METHODS too_long_name FOR TESTING.
    METHODS text_of_access_language FOR TESTING.
    METHODS locks_access FOR TESTING.
    METHODS locks_toolset FOR TESTING.
    METHODS locks_tool FOR TESTING.
    METHODS other_lock_has_no_effect FOR TESTING.
    METHODS make_process IMPORTING enabled TYPE abap_bool.
    METHODS process_ignores_toolsets FOR TESTING.
    METHODS process_has_single_tools FOR TESTING.
    METHODS tool_switched_off FOR TESTING.
    METHODS server_ignores_single_tools FOR TESTING.
    METHODS mandatory_even_if_missing FOR TESTING.
    METHODS assert_log_level
      IMPORTING of_access  TYPE zaib_access-log_sap
                of_toolset TYPE zaib_toolset-log_sap
                exp        TYPE zaib_access-log_sap.
    METHODS log_level_of_server FOR TESTING.
    METHODS log_level_of_process FOR TESTING.
    METHODS log_level_without_tool FOR TESTING.
    METHODS log_level_of_edge FOR TESTING.
    METHODS data_protection FOR TESTING.
ENDCLASS.
CLASS ltcl_catalog IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #(
      ( 'ZAIB_ACCESS' ) ( 'ZAIB_ACC_TOOLSET' ) ( 'ZAIB_ACC_TOOL' ) ( 'ZAIB_TOOLSET' )
      ( 'ZAIB_TOOL' ) ( 'ZAIB_TOOL_TEXT' ) ( 'ZAIB_LOCK' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    DATA access TYPE zaib_access.
    DATA assignment TYPE zaib_acc_toolset.
    DATA toolset TYPE zaib_toolset.
    DATA tool TYPE zaib_tool.
    environment->clear_doubles( ).
    access-access_id = 'ACC'.
    access-status = 'R'.
    access-langu = 'D'.
    access-calls_per_min = 7.
    access-instructions = `Ask for the customer first.`.
    INSERT zaib_access FROM @access.
    assignment-access_id = 'ACC'.
    assignment-toolset = 'SET'.
    INSERT zaib_acc_toolset FROM @assignment.
    toolset-toolset = 'SET'.
    toolset-status = 'P'.
    INSERT zaib_toolset FROM @toolset.
    tool-tool_name = 'first'.
    tool-toolset = 'SET'.
    tool-status = 'R'.
    tool-description = 'default text'.
    INSERT zaib_tool FROM @tool.
    cut = NEW zcl_aib_catalog( ).
  ENDMETHOD.
  METHOD lock.
    DATA new_lock TYPE zaib_lock.
    new_lock-object_kind = kind.
    new_lock-object_name = name.
    new_lock-reason = 'incident'.
    INSERT zaib_lock FROM @new_lock.
  ENDMETHOD.
  METHOD assert_locked.
    DATA(entry) = cut->read_one( access_id = 'ACC' tool = `first` ).
    cl_abap_unit_assert=>assert_equals( act = entry-is_locked exp = exp ).
    READ TABLE cut->read_all( 'ACC' ) INTO entry INDEX 1.
    cl_abap_unit_assert=>assert_equals( act = entry-is_locked exp = exp ).
  ENDMETHOD.
  METHOD reads_status_and_limit.
    DATA(entry) = cut->read_one( access_id = 'ACC' tool = `first` ).
    cl_abap_unit_assert=>assert_equals( act = entry-access_status exp = 'R' ).
    cl_abap_unit_assert=>assert_equals( act = entry-toolset_status exp = 'P' ).
    cl_abap_unit_assert=>assert_equals( act = entry-calls_per_min exp = 7 ).
    cl_abap_unit_assert=>assert_equals( act = entry-description exp = 'default text' ).
  ENDMETHOD.
  METHOD reads_instructions.
    cl_abap_unit_assert=>assert_equals( act = cut->read_instructions( 'ACC' ) exp = `Ask for the customer first.` ).
    cl_abap_unit_assert=>assert_initial( cut->read_instructions( 'OTHER' ) ).
  ENDMETHOD.
  METHOD only_own_access_point.
    cl_abap_unit_assert=>assert_initial( cut->read_all( 'OTHER' ) ).
    cl_abap_unit_assert=>assert_initial( cut->read_one( access_id = 'OTHER' tool = `first` ) ).
  ENDMETHOD.
  METHOD too_long_name.
    cl_abap_unit_assert=>assert_initial(
      cut->read_one( access_id = 'ACC' tool = `first` && repeat( val = ` ` occ = 40 ) && `x` ) ).
  ENDMETHOD.
  METHOD text_of_access_language.
    DATA text TYPE zaib_tool_text.
    text-tool_name = 'first'.
    text-langu = 'E'.
    text-description = 'english'.
    INSERT zaib_tool_text FROM @text.
    text-langu = 'D'.
    text-description = 'deutsch'.
    INSERT zaib_tool_text FROM @text.
    cl_abap_unit_assert=>assert_equals( act = lines( cut->read_all( 'ACC' ) ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = cut->read_one( access_id = 'ACC' tool = `first` )-description
                                        exp = 'deutsch' ).
  ENDMETHOD.
  METHOD locks_access.
    lock( kind = 'A' name = 'ACC' ).
    assert_locked( abap_true ).
  ENDMETHOD.
  METHOD locks_toolset.
    lock( kind = 'S' name = 'SET' ).
    assert_locked( abap_true ).
  ENDMETHOD.
  METHOD locks_tool.
    lock( kind = 'T' name = 'first' ).
    assert_locked( abap_true ).
  ENDMETHOD.
  METHOD other_lock_has_no_effect.
    lock( kind = 'T' name = 'SET' ).
    lock( kind = 'A' name = 'OTHER' ).
    assert_locked( abap_false ).
  ENDMETHOD.
  METHOD make_process.
    DATA assignment TYPE zaib_acc_tool.
    UPDATE zaib_access SET kind = 'P' WHERE access_id = 'ACC'.
    assignment-access_id = 'ACC'.
    assignment-tool_name = 'first'.
    assignment-enabled = enabled.
    INSERT zaib_acc_tool FROM @assignment.
  ENDMETHOD.
  METHOD process_ignores_toolsets.
    UPDATE zaib_access SET kind = 'P' WHERE access_id = 'ACC'.
    cl_abap_unit_assert=>assert_initial( cut->read_all( 'ACC' ) ).
    cl_abap_unit_assert=>assert_initial( cut->read_one( access_id = 'ACC' tool = `first` ) ).
  ENDMETHOD.
  METHOD process_has_single_tools.
    make_process( abap_true ).
    DATA(entries) = cut->read_all( 'ACC' ).
    cl_abap_unit_assert=>assert_equals( act = lines( entries ) exp = 1 ).
    DATA(entry) = cut->read_one( access_id = 'ACC' tool = `first` ).
    cl_abap_unit_assert=>assert_equals( act = entry-access_kind exp = 'P' ).
    cl_abap_unit_assert=>assert_equals( act = entry-toolset exp = 'SET' ).
    cl_abap_unit_assert=>assert_equals( act = entry-is_off exp = abap_false ).
  ENDMETHOD.
  METHOD tool_switched_off.
    make_process( abap_false ).
    cl_abap_unit_assert=>assert_equals( act = cut->read_one( access_id = 'ACC' tool = `first` )-is_off
                                        exp = abap_true ).
  ENDMETHOD.
  METHOD server_ignores_single_tools.
    make_process( abap_true ).
    UPDATE zaib_access SET kind = ' ' WHERE access_id = 'ACC'.
    DATA(entries) = cut->read_all( 'ACC' ).
    cl_abap_unit_assert=>assert_equals( act = lines( entries ) exp = 1 ). " only through the toolset
    cl_abap_unit_assert=>assert_equals( act = entries[ 1 ]-is_off exp = abap_false ).
  ENDMETHOD.
  METHOD mandatory_even_if_missing.
    DATA assignment TYPE zaib_acc_tool.
    make_process( abap_true ).
    assignment-access_id = 'ACC'.
    assignment-tool_name = 'does_not_exist'.
    assignment-mandatory = abap_true.
    INSERT zaib_acc_tool FROM @assignment.
    cl_abap_unit_assert=>assert_equals( act = cut->read_mandatory( 'ACC' )
                                        exp = VALUE zif_aib_catalog=>tt_tool_name( ( 'does_not_exist' ) ) ).
  ENDMETHOD.
  METHOD assert_log_level.
    UPDATE zaib_access SET log_sap = @of_access WHERE access_id = 'ACC'.
    UPDATE zaib_toolset SET log_sap = @of_toolset WHERE toolset = 'SET'.
    DATA(entry) = cut->read_one( access_id = 'ACC' tool = `first` ).
    cl_abap_unit_assert=>assert_equals( act = entry-log_sap exp = exp ).
    READ TABLE cut->read_all( 'ACC' ) INTO entry INDEX 1.
    cl_abap_unit_assert=>assert_equals( act = entry-log_sap exp = exp ).
  ENDMETHOD.
  METHOD log_level_of_server.
    assert_log_level( of_access = ' ' of_toolset = ' ' exp = 'F' ). " as before this setting existed
    assert_log_level( of_access = ' ' of_toolset = 'N' exp = 'N' ).
    assert_log_level( of_access = 'S' of_toolset = ' ' exp = 'S' ).
    assert_log_level( of_access = 'F' of_toolset = 'N' exp = 'F' ). " the access point wins
    assert_log_level( of_access = 'N' of_toolset = 'F' exp = 'N' ).
    assert_log_level( of_access = '?' of_toolset = 'N' exp = 'F' ).
  ENDMETHOD.
  METHOD log_level_of_process.
    make_process( abap_true ).
    assert_log_level( of_access = ' ' of_toolset = 'S' exp = 'S' ).
    assert_log_level( of_access = 'N' of_toolset = 'S' exp = 'N' ).
  ENDMETHOD.
  METHOD log_level_of_edge.
    cl_abap_unit_assert=>assert_initial( cut->read_one( access_id = 'ACC' tool = `first` )-log_edge ).
    UPDATE zaib_toolset SET log_edge = 'N' WHERE toolset = 'SET'.
    cl_abap_unit_assert=>assert_equals( act = cut->read_one( access_id = 'ACC' tool = `first` )-log_edge exp = 'N' ).
    UPDATE zaib_access SET log_edge = 'F' WHERE access_id = 'ACC'. " the access point wins
    DATA(entry) = cut->read_one( access_id = 'ACC' tool = `first` ).
    cl_abap_unit_assert=>assert_equals( act = entry-log_edge exp = 'F' ).
    READ TABLE cut->read_all( 'ACC' ) INTO entry INDEX 1.
    cl_abap_unit_assert=>assert_equals( act = entry-log_edge exp = 'F' ).
    cl_abap_unit_assert=>assert_equals( act = entry-log_sap exp = 'F' ). " its own default
  ENDMETHOD.
  METHOD log_level_without_tool.
    cl_abap_unit_assert=>assert_equals( act = cut->read_log_level( 'ACC' ) exp = 'F' ).
    cl_abap_unit_assert=>assert_equals( act = cut->read_log_level( 'OTHER' ) exp = 'F' ).
    UPDATE zaib_access SET log_sap = 'N' WHERE access_id = 'ACC'.
    cl_abap_unit_assert=>assert_equals( act = cut->read_log_level( 'ACC' ) exp = 'N' ).
  ENDMETHOD.
  METHOD data_protection.
    DO 2 TIMES.
      DATA(process) = xsdbool( sy-index = 2 ).
      IF process = abap_true.
        make_process( abap_true ).
      ENDIF.
      DATA(expected) = abap_false.
      DO 2 TIMES.
        UPDATE zaib_toolset SET is_protected = @expected WHERE toolset = 'SET'.
        cl_abap_unit_assert=>assert_equals( act = cut->read_one( access_id = 'ACC' tool = `first` )-is_protected
                                            exp = expected ).
        READ TABLE cut->read_all( 'ACC' ) INTO DATA(entry) INDEX 1.
        cl_abap_unit_assert=>assert_equals( act = entry-is_protected exp = expected ).
        expected = abap_true.
      ENDDO.
    ENDDO.
  ENDMETHOD.
ENDCLASS.
