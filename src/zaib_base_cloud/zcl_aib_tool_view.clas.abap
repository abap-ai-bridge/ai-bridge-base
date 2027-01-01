"! Handler for all reading tools on CDS views. SOURCE = view, fields are in ZAIB_TOOL_FIELD.
"! Data authorization comes only from the DCL of the view. A view without DCL shows everything.
"! Never use it below 7.50: ABAP SQL does not evaluate the DCL there.
"! A subclass can read the rows from somewhere else: inputs, output and limits stay the same.
CLASS zcl_aib_tool_view DEFINITION PUBLIC CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    INTERFACES zif_aib_tool_config.
    TYPES tt_config TYPE STANDARD TABLE OF zaib_tool_field WITH EMPTY KEY.
    "! Checks fields that are not saved yet
    METHODS check
      IMPORTING source TYPE zaib_tool-source
                fields TYPE tt_config
      RAISING   zcx_aib_tool.
    "! All fields of a view that a tool can return, as output fields
    METHODS propose_fields
      IMPORTING source        TYPE zaib_tool-source
      RETURNING VALUE(result) TYPE tt_config
      RAISING   zcx_aib_tool.
  PROTECTED SECTION.
    TYPES:
      BEGIN OF ty_filter,
        field_name TYPE zaib_tool_field-field_name,
        "! =, >=, <= or IN
        operator   TYPE string,
        "! Checked and in the database format
        values     TYPE string_table,
      END OF ty_filter,
      tt_filter TYPE STANDARD TABLE OF ty_filter WITH EMPTY KEY.
    DATA tool TYPE zaib_tool-tool_name.
    DATA source TYPE zaib_tool-source.
    "! @parameter filters   | all of them must be met
    "! @parameter row_limit | one row more than the answer may have, so that the caller sees whether there are more
    "! @parameter rows      | empty table with the fields of the tool, all names are checked
    METHODS read_rows
      IMPORTING filters   TYPE tt_filter
                row_limit TYPE i
      CHANGING  rows      TYPE STANDARD TABLE
      RAISING   zcx_aib_tool.
    "! The filters as condition for ABAP SQL, values are escaped literals
    METHODS condition
      IMPORTING filters       TYPE tt_filter
      RETURNING VALUE(result) TYPE string.
  PRIVATE SECTION.
    CONSTANTS:
      BEGIN OF field_role,
        required TYPE c LENGTH 1 VALUE 'R', " mandatory filter and output
        optional TYPE c LENGTH 1 VALUE 'O', " optional filter and output
      END OF field_role,
      BEGIN OF filter_kind, " initial = one value
        range TYPE c LENGTH 1 VALUE 'R', " two inputs: <json_name>From and <json_name>To
        list  TYPE c LENGTH 1 VALUE 'L', " array of values
      END OF filter_kind,
      default_rows TYPE i VALUE 50,
      max_values   TYPE i VALUE 50.
    TYPES:
      BEGIN OF ty_field,
        field_name  TYPE zaib_tool_field-field_name,
        json_name   TYPE zaib_tool_field-json_name,
        role        TYPE zaib_tool_field-role,
        is_alpha    TYPE zaib_tool_field-is_alpha,
        filter_kind TYPE zaib_tool_field-filter_kind,
        text        TYPE zaib_tool_field-text,
        kind        TYPE c LENGTH 1,
        length      TYPE i,
      END OF ty_field,
      BEGIN OF ty_input,
        name     TYPE string,
        operator TYPE string,
        field    TYPE ty_field,
      END OF ty_input.
    DATA view_fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY.
    DATA inputs TYPE STANDARD TABLE OF ty_input WITH EMPTY KEY.
    DATA components TYPE cl_abap_structdescr=>component_table.
    "! Reads the fields and checks them against the view
    METHODS load RAISING zcx_aib_tool.
    METHODS load_fields
      IMPORTING config TYPE tt_config
      RAISING   zcx_aib_tool.
    METHODS view_components
      RETURNING VALUE(result) TYPE cl_abap_structdescr=>component_table
      RAISING   zcx_aib_tool.
    "! Derives the inputs from the fields with a role
    METHODS load_inputs RAISING zcx_aib_tool.
    METHODS read_filters
      IMPORTING args_json     TYPE string
      RETURNING VALUE(result) TYPE tt_filter
      RAISING   zcx_aib_tool.
    METHODS filter_value
      IMPORTING input         TYPE ty_input
                node          TYPE zcl_aib_json=>ty_node
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    "! Checks an input value and converts it to the database format
    METHODS to_db
      IMPORTING field         TYPE ty_field
                value         TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    METHODS to_json
      IMPORTING field         TYPE ty_field
                value         TYPE any
      RETURNING VALUE(result) TYPE string.
    METHODS schema_type
      IMPORTING field         TYPE ty_field
                for_input     TYPE abap_bool
      RETURNING VALUE(result) TYPE string.
ENDCLASS.
CLASS zcl_aib_tool_view IMPLEMENTATION.
  METHOD zif_aib_tool_config~configure.
    me->tool = tool.
    me->source = to_upper( source ).
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    DATA input_properties TYPE string_table.
    DATA required_names TYPE string_table.
    DATA output_properties TYPE string_table.
    load( ).
    LOOP AT view_fields INTO DATA(field).
      DATA(name) = zcl_aib_json=>quote( CONV #( field-json_name ) ).
      APPEND |{ name }:{ schema_type( field = field for_input = abap_false ) }| TO output_properties.
    ENDLOOP.
    LOOP AT inputs INTO DATA(input).
      name = zcl_aib_json=>quote( input-name ).
      DATA(type) = schema_type( field = input-field for_input = abap_true ).
      IF input-operator = `IN`.
        type = |\{"type":"array","minItems":1,"maxItems":{ max_values },"items":{ type }\}|.
      ENDIF.
      APPEND |{ name }:{ type }| TO input_properties.
      IF input-field-role = field_role-required.
        APPEND name TO required_names.
      ENDIF.
    ENDLOOP.
    result-activity = zif_aib_tool=>activity_read.
    result-input_schema = `{"type":"object","additionalProperties":false,"required":[`
      && concat_lines_of( table = required_names sep = `,` ) && `],"properties":{`
      && concat_lines_of( table = input_properties sep = `,` ) && `}}`.
    result-output_schema = `{"type":"object","required":["rows","truncated"],"properties":{`
      && `"rows":{"type":"array","items":{"type":"object","properties":{`
      && concat_lines_of( table = output_properties sep = `,` )
      && `}}},"truncated":{"type":"boolean","description":"true: there are more hits, use narrower filters"}}}`.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA rows_ref TYPE REF TO data.
    DATA json_rows TYPE string_table.
    DATA json_members TYPE string_table.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.

    load( ).
    DATA(filters) = read_filters( request-args_json ).
    DATA(table_descr) = cl_abap_tabledescr=>create( cl_abap_structdescr=>create( components ) ).
    CREATE DATA rows_ref TYPE HANDLE table_descr.
    ASSIGN rows_ref->* TO <rows>.
    DATA(max_rows) = COND i( WHEN request-max_rows > 0 THEN request-max_rows ELSE default_rows ).
    DATA(row_limit) = max_rows + 1.
    read_rows( EXPORTING filters = filters row_limit = row_limit CHANGING rows = <rows> ).

    IF lines( <rows> ) > max_rows.
      DELETE <rows> FROM row_limit.
      result-truncated = abap_true.
    ENDIF.
    result-row_count = lines( <rows> ).
    LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<row>).
      CLEAR json_members.
      LOOP AT view_fields INTO DATA(field).
        ASSIGN COMPONENT field-field_name OF STRUCTURE <row> TO FIELD-SYMBOL(<value>).
        APPEND |{ zcl_aib_json=>quote( CONV #( field-json_name ) ) }:|
            && to_json( field = field value = <value> ) TO json_members.
      ENDLOOP.
      APPEND `{` && concat_lines_of( table = json_members sep = `,` ) && `}` TO json_rows.
    ENDLOOP.
    result-json = `{"rows":[` && concat_lines_of( table = json_rows sep = `,` ) && `],"truncated":`
      && COND string( WHEN result-truncated = abap_true THEN `true` ELSE `false` ) && `}`.
  ENDMETHOD.

  METHOD read_rows.
    DATA column_names TYPE string_table.
    " Column names come only from load( ), so they are checked against the view
    LOOP AT view_fields INTO DATA(field).
      APPEND CONV string( field-field_name ) TO column_names.
    ENDLOOP.
    DATA(columns) = concat_lines_of( table = column_names sep = `, ` ).
    DATA(where) = condition( filters ).

    " The name must be exactly the dictionary type that load( ) found
    DATA(view) = cl_abap_typedescr=>describe_by_name( source )->get_relative_name( ).
    TRY.
        DATA(checked_view) = cl_abap_dyn_prg=>check_whitelist_tab( val       = source
                                                                   whitelist = VALUE #( ( view ) ) ).
      CATCH cx_abap_not_in_whitelist INTO DATA(error).
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |View { source } not found.| previous = error.
    ENDTRY.

    SELECT (columns) FROM (checked_view) WHERE (where) ORDER BY (columns)
      INTO CORRESPONDING FIELDS OF TABLE @rows UP TO @row_limit ROWS.
  ENDMETHOD.

  METHOD condition.
    DATA conditions TYPE string_table.
    DATA literals TYPE string_table.
    LOOP AT filters INTO DATA(filter).
      CLEAR literals.
      LOOP AT filter-values INTO DATA(value).
        APPEND cl_abap_dyn_prg=>quote( value ) TO literals.
      ENDLOOP.
      DATA(operand) = concat_lines_of( table = literals sep = `, ` ).
      IF filter-operator = `IN`.
        operand = |( { operand } )|.
      ENDIF.
      APPEND |{ filter-field_name } { filter-operator } { operand }| TO conditions.
    ENDLOOP.
    result = concat_lines_of( table = conditions sep = ` AND ` ).
  ENDMETHOD.

  METHOD read_filters.
    DATA filter TYPE ty_filter.
    TRY.
        DATA(args) = zcl_aib_json=>parse_string( args_json ).
      CATCH zcx_aib_json INTO DATA(error).
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `The input is not a valid JSON object.` previous = error.
    ENDTRY.
    LOOP AT args->children( ) INTO DATA(arg).
      READ TABLE inputs INTO DATA(input) WITH KEY name = arg-name.
      IF sy-subrc <> 0.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Unknown filter: { arg-name }|.
      ENDIF.
      CLEAR filter.
      filter-field_name = input-field-field_name.
      filter-operator   = input-operator.
      IF input-operator <> `IN`.
        APPEND filter_value( input = input node = arg ) TO filter-values.
        APPEND filter TO result.
        CONTINUE.
      ENDIF.
      DATA(values) = args->children( arg-id ).
      IF arg-kind <> zcl_aib_json=>node_kind-array OR values IS INITIAL OR lines( values ) > max_values.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ arg-name }: list with 1 to { max_values } values expected.|.
      ENDIF.
      LOOP AT values INTO DATA(value).
        APPEND filter_value( input = input node = value ) TO filter-values.
      ENDLOOP.
      APPEND filter TO result.
    ENDLOOP.
    LOOP AT inputs INTO input WHERE field-role = field_role-required.
      IF args->child( name = input-name )-id = 0.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Mandatory filter missing: { input-name }|.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD filter_value.
    IF node-kind <> zcl_aib_json=>node_kind-str OR node-value IS INITIAL.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ input-name }: non-empty text expected.|.
    ENDIF.
    result = to_db( field = input-field value = node-value ).
  ENDMETHOD.

  METHOD to_db.
    result = value.
    IF field-kind = cl_abap_typedescr=>typekind_date.
      result = replace( val = value sub = `-` with = `` occ = 0 ).
      IF strlen( value ) <> 10 OR strlen( result ) <> 8 OR result CN `0123456789`.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ field-json_name }: date expected as YYYY-MM-DD.|.
      ENDIF.
      RETURN.
    ENDIF.
    IF strlen( value ) > field-length.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ field-json_name }: at most { field-length } characters.|.
    ENDIF.
    IF field-is_alpha = abap_true AND value CO `0123456789`.
      result = repeat( val = `0` occ = field-length - strlen( value ) ) && value.
    ENDIF.
  ENDMETHOD.

  METHOD to_json.
    DATA date_value TYPE d.
    DATA(text) = |{ value }|.
    CASE field-kind.
      WHEN cl_abap_typedescr=>typekind_date.
        date_value = value.
        result = COND #( WHEN date_value IS INITIAL THEN `null`
                          ELSE |"{ date_value(4) }-{ date_value+4(2) }-{ date_value+6(2) }"| ).
      WHEN cl_abap_typedescr=>typekind_int.
        result = text.
      WHEN cl_abap_typedescr=>typekind_packed.
        " As text so that no client rounds it. Zeros from the third decimal place on are dropped.
        IF text CS `.`.
          DATA(min_length) = sy-fdpos + 3.
          WHILE strlen( text ) > min_length
              AND substring( val = text off = strlen( text ) - 1 len = 1 ) = `0`.
            text = substring( val = text len = strlen( text ) - 1 ).
          ENDWHILE.
        ENDIF.
        result = zcl_aib_json=>quote( text ).
      WHEN OTHERS.
        IF field-is_alpha = abap_true AND text IS NOT INITIAL AND text CO `0123456789`.
          text = shift_left( val = text sub = `0` ).
          IF text IS INITIAL.
            text = `0`.
          ENDIF.
        ENDIF.
        result = zcl_aib_json=>quote( text ).
    ENDCASE.
  ENDMETHOD.

  METHOD schema_type.
    CASE field-kind.
      WHEN cl_abap_typedescr=>typekind_date.
        result = COND #( WHEN for_input = abap_true THEN `"type":"string"` ELSE `"type":["string","null"]` )
               && `,"format":"date"`.
      WHEN cl_abap_typedescr=>typekind_int.
        result = `"type":"integer"`.
      WHEN OTHERS.
        result = `"type":"string"`.
        IF for_input = abap_true.
          result = |{ result },"minLength":1,"maxLength":{ field-length }|.
        ENDIF.
    ENDCASE.
    result = |\{{ result },"description":{ zcl_aib_json=>quote( CONV #( field-text ) ) }\}|.
  ENDMETHOD.

  METHOD check.
    CLEAR: view_fields, inputs, components.
    me->source = to_upper( source ).
    load_fields( fields ).
  ENDMETHOD.

  METHOD propose_fields.
    me->source = to_upper( source ).
    LOOP AT view_components( ) INTO DATA(component).
      CASE component-type->type_kind.
        WHEN cl_abap_typedescr=>typekind_char OR cl_abap_typedescr=>typekind_num OR cl_abap_typedescr=>typekind_date
            OR cl_abap_typedescr=>typekind_packed OR cl_abap_typedescr=>typekind_int.
          APPEND VALUE #( field_name = component-name
                          pos        = 10 * ( lines( result ) + 1 )
                          json_name  = to_mixed( val = component-name case = 'a' ) ) TO result.
      ENDCASE.
    ENDLOOP.
  ENDMETHOD.

  METHOD load.
    DATA config TYPE tt_config.
    IF view_fields IS NOT INITIAL.
      RETURN.
    ENDIF.
    SELECT FROM zaib_tool_field FIELDS * WHERE tool_name = @tool ORDER BY pos, field_name INTO TABLE @config.
    load_fields( config ).
  ENDMETHOD.

  METHOD view_components.
    DATA type_descr TYPE REF TO cl_abap_typedescr.
    DATA view_descr TYPE REF TO cl_abap_structdescr.
    DATA error TYPE REF TO cx_root.
    TRY.
        cl_abap_typedescr=>describe_by_name( EXPORTING  p_name         = source
                                             RECEIVING  p_descr_ref    = type_descr
                                             EXCEPTIONS type_not_found = 1 ).
      CATCH cx_root INTO error.
        " View of SAP that is not released for ABAP Cloud. Older releases do not know the exception class.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = |View { source } is not released for ABAP Cloud.| previous = error.
    ENDTRY.
    IF sy-subrc <> 0 OR type_descr->kind <> cl_abap_typedescr=>kind_struct.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |View { source } not found.|.
    ENDIF.
    view_descr ?= type_descr.
    result = view_descr->get_components( ).
  ENDMETHOD.

  METHOD load_fields.
    DATA configured LIKE view_fields.
    DATA new_components LIKE components.
    configured = CORRESPONDING #( config ).
    IF NOT line_exists( configured[ role = field_role-required ] ).
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `No mandatory filter configured.`.
    ENDIF.
    DATA(all_components) = view_components( ).
    LOOP AT configured ASSIGNING FIELD-SYMBOL(<field>).
      <field>-field_name = to_upper( <field>-field_name ).
      READ TABLE new_components WITH KEY name = <field>-field_name TRANSPORTING NO FIELDS.
      IF sy-subrc = 0.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Field { <field>-field_name } is configured twice.|.
      ENDIF.
      READ TABLE all_components INTO DATA(component) WITH KEY name = <field>-field_name.
      IF sy-subrc <> 0.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Field { <field>-field_name } is missing in the view.|.
      ENDIF.
      <field>-kind = component-type->type_kind.
      CASE <field>-kind.
        WHEN cl_abap_typedescr=>typekind_char OR cl_abap_typedescr=>typekind_num.
          <field>-length = CAST cl_abap_elemdescr( component-type )->output_length.
        WHEN cl_abap_typedescr=>typekind_date.
          <field>-length = 10.
        WHEN cl_abap_typedescr=>typekind_packed OR cl_abap_typedescr=>typekind_int.
          IF <field>-role IS NOT INITIAL.
            RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Field { <field>-field_name }: a number cannot be a filter.|.
          ENDIF.
        WHEN OTHERS.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Field { <field>-field_name }: type not supported.|.
      ENDCASE.
      APPEND component TO new_components.
    ENDLOOP.
    view_fields = configured. " only now, otherwise a broken configuration would count as loaded on the second call
    components = new_components.
    load_inputs( ).
  ENDMETHOD.

  METHOD load_inputs.
    DATA new_inputs LIKE inputs.
    LOOP AT view_fields INTO DATA(field) WHERE role IS NOT INITIAL.
      CASE field-filter_kind.
        WHEN filter_kind-range.
          APPEND VALUE #( name = |{ field-json_name }From| operator = `>=` field = field ) TO new_inputs.
          APPEND VALUE #( name = |{ field-json_name }To| operator = `<=` field = field ) TO new_inputs.
        WHEN filter_kind-list.
          APPEND VALUE #( name = field-json_name operator = `IN` field = field ) TO new_inputs.
        WHEN OTHERS.
          APPEND VALUE #( name = field-json_name operator = `=` field = field ) TO new_inputs.
      ENDCASE.
    ENDLOOP.
    LOOP AT new_inputs INTO DATA(input).
      DATA(position) = sy-tabix.
      IF line_index( new_inputs[ name = input-name ] ) <> position.
        CLEAR view_fields. " stays invalid on the next call
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Input { input-name } is configured twice.|.
      ENDIF.
    ENDLOOP.
    inputs = new_inputs.
  ENDMETHOD.
ENDCLASS.
