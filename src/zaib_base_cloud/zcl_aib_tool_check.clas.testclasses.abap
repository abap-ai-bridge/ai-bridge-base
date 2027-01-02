"! The table ZAIB_TOOL stands in for a CDS view here, only its columns matter
CLASS ltcl_check DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    METHODS tool
      IMPORTING status        TYPE zaib_tool-status DEFAULT 'R'
      RETURNING VALUE(result) TYPE zaib_tool.
    METHODS fields RETURNING VALUE(result) TYPE zcl_aib_tool_view=>tt_config.
    "! Empty if the check passes
    METHODS message_for
      IMPORTING tool          TYPE zaib_tool
                fields        TYPE zcl_aib_tool_view=>tt_config
      RETURNING VALUE(result) TYPE string.
    METHODS complete_tool FOR TESTING.
    METHODS draft_may_have_gaps FOR TESTING.
    METHODS deprecated_is_checked_too FOR TESTING.
    METHODS bad_tool_name FOR TESTING.
    METHODS no_description FOR TESTING.
    METHODS no_mandatory_filter FOR TESTING.
    METHODS unknown_view FOR TESTING.
    METHODS unknown_field FOR TESTING.
    METHODS field_name_in_any_case FOR TESTING.
    METHODS field_twice FOR TESTING.
    METHODS bad_json_name FOR TESTING.
    METHODS json_name_twice FOR TESTING.
    METHODS unknown_class FOR TESTING.
    METHODS fields_of_unknown_class FOR TESTING.
    METHODS bad_id FOR TESTING.
    METHODS proposes_fields FOR TESTING RAISING zcx_aib_tool.
    METHODS protection
      IMPORTING first         TYPE zaib_tool_field-protection
                first_type    TYPE zaib_tool_field-protection_type OPTIONAL
                second        TYPE zaib_tool_field-protection
                second_type   TYPE zaib_tool_field-protection_type OPTIONAL
      RETURNING VALUE(result) TYPE string.
    METHODS bad_protection FOR TESTING.
    METHODS good_protection FOR TESTING.
    METHODS toolset_with_gaps FOR TESTING.
    METHODS confirmation FOR TESTING.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS save_toolset IMPORTING is_protected TYPE abap_bool.
    METHODS message_for_toolset RETURNING VALUE(result) TYPE string.
ENDCLASS.
CLASS ltcl_check IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #(
      ( 'ZAIB_TOOLSET' ) ( 'ZAIB_TOOL' ) ( 'ZAIB_TOOL_FIELD' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    environment->clear_doubles( ).
  ENDMETHOD.
  METHOD tool.
    result = VALUE #( tool_name = 'test_search' toolset = 'TEST' class_name = 'ZCL_AIB_TOOL_VIEW' source = 'ZAIB_TOOL'
                      status = status max_rows = 50 description = 'Test' ).
  ENDMETHOD.
  METHOD fields.
    result = VALUE #( ( field_name = 'TOOLSET' json_name = 'toolset' role = 'R' )
                      ( field_name = 'STATUS' json_name = 'status' ) ).
  ENDMETHOD.
  METHOD message_for.
    TRY.
        NEW zcl_aib_tool_check( )->check( tool = tool fields = fields ).
      CATCH zcx_aib_tool INTO DATA(error).
        result = error->get_text( ).
    ENDTRY.
  ENDMETHOD.
  METHOD complete_tool.
    cl_abap_unit_assert=>assert_initial( message_for( tool = tool( ) fields = fields( ) ) ).
  ENDMETHOD.
  METHOD draft_may_have_gaps.
    DATA(draft) = tool( 'D' ).
    CLEAR: draft-description, draft-source.
    cl_abap_unit_assert=>assert_initial( message_for( tool = draft fields = VALUE #( ) ) ).
  ENDMETHOD.
  METHOD deprecated_is_checked_too.
    cl_abap_unit_assert=>assert_not_initial( message_for( tool = tool( 'P' ) fields = VALUE #( ) ) ).
  ENDMETHOD.
  METHOD bad_tool_name.
    DATA(changed) = tool( 'D' ).
    changed-tool_name = 'Test Search'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = changed fields = fields( ) ) exp = `Tool name:*` ).
  ENDMETHOD.
  METHOD no_description.
    DATA(changed) = tool( ).
    CLEAR changed-description.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = changed fields = fields( ) ) exp = `Description*` ).
  ENDMETHOD.
  METHOD confirmation.
    DATA(changed) = tool( 'D' ).
    changed-confirmation = 'X'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = changed fields = fields( ) ) exp = `The confirmation*` ).
    changed-confirmation = zif_aib_catalog=>confirmation-mandatory.
    cl_abap_unit_assert=>assert_initial( message_for( tool = changed fields = fields( ) ) ).
    changed-confirmation = zif_aib_catalog=>confirmation-in_sap.
    cl_abap_unit_assert=>assert_initial( message_for( tool = changed fields = fields( ) ) ).
    changed-run_mode = 'X'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = changed fields = fields( ) ) exp = `The run mode*` ).
    changed-run_mode = zif_aib_catalog=>run_mode-background.
    cl_abap_unit_assert=>assert_initial( message_for( tool = changed fields = fields( ) ) ).
    changed-result_view = 'X'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = changed fields = fields( ) ) exp = `The view of the*` ).
  ENDMETHOD.
  METHOD no_mandatory_filter.
    DATA(changed) = fields( ).
    changed[ 1 ]-role = 'O'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = tool( ) fields = changed ) exp = `*mandatory filter*` ).
  ENDMETHOD.
  METHOD unknown_view.
    DATA(changed) = tool( ).
    changed-source = 'ZAIB_NOT_THERE'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = changed fields = fields( ) ) exp = `*not found*` ).
  ENDMETHOD.
  METHOD unknown_field.
    DATA(changed) = fields( ).
    changed[ 2 ]-field_name = 'NOT_THERE'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = tool( ) fields = changed ) exp = `*NOT_THERE*` ).
  ENDMETHOD.
  METHOD field_name_in_any_case.
    DATA(changed) = fields( ).
    changed[ 1 ]-field_name = 'ToolSet'.
    cl_abap_unit_assert=>assert_initial( message_for( tool = tool( ) fields = changed ) ).
  ENDMETHOD.
  METHOD field_twice.
    DATA(changed) = fields( ).
    changed[ 2 ]-field_name = 'ToolSet'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = tool( ) fields = changed ) exp = `*twice*` ).
  ENDMETHOD.
  METHOD bad_json_name.
    DATA(changed) = fields( ).
    changed[ 2 ]-json_name = 'my status'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = tool( ) fields = changed ) exp = `Field STATUS:*` ).
  ENDMETHOD.
  METHOD json_name_twice.
    DATA(changed) = fields( ).
    changed[ 2 ]-json_name = 'toolset'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = tool( ) fields = changed ) exp = `*two fields*` ).
  ENDMETHOD.
  METHOD unknown_class.
    DATA(changed) = tool( ).
    changed-class_name = 'ZCL_NOT_THERE'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = changed fields = VALUE #( ) ) exp = `Class ZCL_NOT*` ).
  ENDMETHOD.
  METHOD fields_of_unknown_class.
    DATA(changed) = tool( ).
    changed-class_name = 'ZCL_NOT_THERE'.
    cl_abap_unit_assert=>assert_char_cp( act = message_for( tool = changed fields = fields( ) ) exp = `Class ZCL_NOT*` ).
  ENDMETHOD.
  METHOD bad_id.
    TRY.
        NEW zcl_aib_tool_check( )->check_id( 'Sales' ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool.
        RETURN.
    ENDTRY.
  ENDMETHOD.
  METHOD proposes_fields.
    DATA(proposal) = NEW zcl_aib_tool_view( )->propose_fields( 'ZAIB_TOOL' ).
    READ TABLE proposal INTO DATA(field) WITH KEY field_name = 'CLASS_NAME'.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( act = field-json_name exp = 'className' ).
    cl_abap_unit_assert=>assert_initial( field-role ).
  ENDMETHOD.
  METHOD protection.
    DATA(changed) = fields( ).
    changed[ 1 ]-protection = first.
    changed[ 1 ]-protection_type = first_type.
    changed[ 2 ]-protection = second.
    changed[ 2 ]-protection_type = second_type.
    result = message_for( tool = tool( ) fields = changed ).
  ENDMETHOD.
  METHOD bad_protection.
    " Also without data protection in the toolset, otherwise it only shows when that is switched on
    cl_abap_unit_assert=>assert_char_cp( act = protection( first = 'C' second = '?' ) exp = `Field STATUS: unknown*` ).
    cl_abap_unit_assert=>assert_char_cp( act = protection( first = 'C' second = 'P' ) exp = `Type of the*` ).
    cl_abap_unit_assert=>assert_char_cp( act = protection( first = 'C' second = 'P' second_type = 'a b' ) exp = `Type of the*` ).
    cl_abap_unit_assert=>assert_char_cp( act = protection( first = 'C' second = 'R' second_type = 'SET' )
                                         exp = `Field STATUS: only*` ).
    cl_abap_unit_assert=>assert_char_cp( act = protection( first = 'C' second = 'N' second_type = 'SET' )
                                         exp = `Field STATUS: a name*` ).
  ENDMETHOD.
  METHOD good_protection.
    cl_abap_unit_assert=>assert_initial( protection( first = 'C' second = ' ' ) ).
    cl_abap_unit_assert=>assert_initial( protection( first = 'P' first_type = 'SET' second = 'N' second_type = 'SET' ) ).
    save_toolset( abap_true ).
    cl_abap_unit_assert=>assert_initial( protection( first = 'P' first_type = 'SET' second = 'N' second_type = 'SET' ) ).
    cl_abap_unit_assert=>assert_char_cp( act = protection( first = 'C' second = ' ' ) exp = `Field STATUS: decide*` ).
    cl_abap_unit_assert=>assert_char_cp( act = protection( first = 'R' second = 'C' ) exp = `Field TOOLSET: a mandatory*` ).
  ENDMETHOD.
  METHOD toolset_with_gaps.
    DATA(saved) = tool( ).
    INSERT zaib_tool FROM @saved.
    LOOP AT fields( ) INTO DATA(field).
      field-tool_name = saved-tool_name.
      field-protection = COND #( WHEN field-field_name = 'TOOLSET' THEN 'C' ).
      INSERT zaib_tool_field FROM @field.
    ENDLOOP.
    cl_abap_unit_assert=>assert_char_cp( act = message_for_toolset( ) exp = `*tool test_search: Field STATUS:*` ).
    " A draft can still be completed
    UPDATE zaib_tool SET status = 'D' WHERE tool_name = @saved-tool_name.
    cl_abap_unit_assert=>assert_initial( message_for_toolset( ) ).
    UPDATE zaib_tool SET status = 'R' WHERE tool_name = @saved-tool_name.
    UPDATE zaib_tool_field SET protection = 'X' WHERE tool_name = @saved-tool_name AND field_name = 'STATUS'.
    cl_abap_unit_assert=>assert_initial( message_for_toolset( ) ).
  ENDMETHOD.
  METHOD save_toolset.
    DATA toolset TYPE zaib_toolset.
    toolset-toolset = 'TEST'.
    toolset-is_protected = is_protected.
    INSERT zaib_toolset FROM @toolset.
  ENDMETHOD.
  METHOD message_for_toolset.
    TRY.
        NEW zcl_aib_tool_check( )->check_toolset( VALUE #( toolset = 'TEST' is_protected = abap_true ) ).
      CATCH zcx_aib_tool INTO DATA(error).
        result = error->get_text( ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
