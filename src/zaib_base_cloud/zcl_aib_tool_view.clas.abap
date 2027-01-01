"! Handler for all reading tools on CDS views. SOURCE = view, fields are in ZAIB_TOOL_FIELD.
"! Data authorization comes only from the DCL of the view. A view without DCL shows everything.
"! Never use it below 7.50: ABAP SQL does not evaluate the DCL there.
"! A subclass can read the rows from somewhere else: inputs, output and limits stay the same.
CLASS zcl_aib_tool_view DEFINITION PUBLIC CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    INTERFACES zif_aib_tool_config.
    INTERFACES zif_aib_protected_tool.
    CONSTANTS:
      "! What a model sees of a field in a toolset with data protection, ZAIB_TOOL_FIELD-PROTECTION
      BEGIN OF protection,
        undecided   TYPE c LENGTH 1 VALUE ' ', " not allowed in such a toolset
        clear       TYPE c LENGTH 1 VALUE 'C', " the real value
        placeholder TYPE c LENGTH 1 VALUE 'P', " CUSTOMER_K7M2QX, PROTECTION_TYPE is the first part
        name        TYPE c LENGTH 1 VALUE 'N', " nothing, but the person sees it next to the key with the same type
        rough       TYPE c LENGTH 1 VALUE 'R', " month, number rounded down or first two characters
        hidden      TYPE c LENGTH 1 VALUE 'X', " nothing
      END OF protection.
    TYPES tt_config TYPE STANDARD TABLE OF zaib_tool_field WITH EMPTY KEY.
    "! Checks fields that are not saved yet
    "! @parameter is_protected | as in a toolset with data protection: every field needs a decision
    METHODS check
      IMPORTING source       TYPE zaib_tool-source
                fields       TYPE tt_config
                is_protected TYPE abap_bool DEFAULT abap_false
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
        field_name      TYPE zaib_tool_field-field_name,
        json_name       TYPE zaib_tool_field-json_name,
        role            TYPE zaib_tool_field-role,
        is_alpha        TYPE zaib_tool_field-is_alpha,
        filter_kind     TYPE zaib_tool_field-filter_kind,
        text            TYPE zaib_tool_field-text,
        protection      TYPE zaib_tool_field-protection,
        protection_type TYPE zaib_tool_field-protection_type,
        kind            TYPE c LENGTH 1,
        length          TYPE i,
      END OF ty_field,
      BEGIN OF ty_input,
        name     TYPE string,
        operator TYPE string,
        field    TYPE ty_field,
      END OF ty_input.
    DATA view_fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY.
    DATA inputs TYPE STANDARD TABLE OF ty_input WITH EMPTY KEY.
    DATA components TYPE cl_abap_structdescr=>component_table.
    "! Initial: the model may see everything
    DATA vault TYPE REF TO zif_aib_vault.
    "! Reads the fields and checks them against the view
    METHODS load RAISING zcx_aib_tool.
    METHODS load_fields
      IMPORTING config TYPE tt_config
      RAISING   zcx_aib_tool.
    METHODS view_components
      RETURNING VALUE(result) TYPE cl_abap_structdescr=>component_table
      RAISING   zcx_aib_tool.
    "! Do the protection settings fit together?
    METHODS check_protection
      IMPORTING fields LIKE view_fields
      RAISING   zcx_aib_tool.
    "! Takes away the fields and filters that would show or guess a hidden value
    METHODS hide_fields
      CHANGING fields         LIKE view_fields
               new_components LIKE components
      RAISING  zcx_aib_tool.
    "! Value of a field in the answer, as the model may see it
    METHODS output_value
      IMPORTING field         TYPE ty_field
                row           TYPE any
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    METHODS roughly
      IMPORTING field         TYPE ty_field
                text          TYPE string
      RETURNING VALUE(result) TYPE string.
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
    "! Text of a character field without the leading zeros of an ALPHA field
    METHODS external_text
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

  METHOD zif_aib_protected_tool~protect.
    CLEAR: view_fields, inputs, components.
    me->vault = vault.
    load( ).
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    DATA input_properties TYPE string_table.
    DATA required_names TYPE string_table.
    DATA output_properties TYPE string_table.
    load( ).
    LOOP AT view_fields INTO DATA(field).
      IF vault IS BOUND AND field-protection = protection-name.
        CONTINUE.
      ENDIF.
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
    TRY.
        read_rows( EXPORTING filters = filters row_limit = row_limit CHANGING rows = <rows> ).
      CATCH zcx_aib_tool INTO DATA(error).
        IF vault IS NOT BOUND.
          RAISE EXCEPTION error.
        ENDIF.
        " The text can come from foreign code and contain a real value
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `The data could not be read.` previous = error.
    ENDTRY.

    IF lines( <rows> ) > max_rows.
      DELETE <rows> FROM row_limit.
      result-truncated = abap_true.
    ENDIF.
    result-row_count = lines( <rows> ).
    LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<row>).
      CLEAR json_members.
      LOOP AT view_fields INTO DATA(field).
        IF vault IS BOUND AND field-protection = protection-name.
          CONTINUE.
        ENDIF.
        APPEND |{ zcl_aib_json=>quote( CONV #( field-json_name ) ) }:|
            && output_value( field = field row = <row> ) TO json_members.
      ENDLOOP.
      APPEND `{` && concat_lines_of( table = json_members sep = `,` ) && `}` TO json_rows.
    ENDLOOP.
    IF vault IS BOUND.
      " The rows are sorted by the real values, that would say something about the placeholders
      SORT json_rows.
    ENDIF.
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
    DATA(value) = node-value.
    IF vault IS BOUND.
      value = vault->resolve( type = input-field-protection_type value = value ).
    ENDIF.
    result = to_db( field = input-field value = value ).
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

  METHOD output_value.
    ASSIGN COMPONENT field-field_name OF STRUCTURE row TO FIELD-SYMBOL(<value>).
    result = to_json( field = field value = <value> ).
    IF vault IS NOT BOUND.
      RETURN.
    ENDIF.
    CASE field-protection.
      WHEN protection-placeholder.
        DATA name TYPE string.
        LOOP AT view_fields INTO DATA(name_field) WHERE protection = protection-name
                                                    AND protection_type = field-protection_type.
          ASSIGN COMPONENT name_field-field_name OF STRUCTURE row TO FIELD-SYMBOL(<name>).
          name = <name>.
        ENDLOOP.
        result = zcl_aib_json=>quote( vault->hide( type  = field-protection_type
                                                   value = external_text( field = field value = <value> )
                                                   name  = name ) ).
      WHEN protection-rough.
        result = roughly( field = field text = result ).
    ENDCASE.
  ENDMETHOD.

  METHOD roughly.
    DATA digits TYPE i.
    DATA all_digits TYPE i.
    DATA is_fraction TYPE abap_bool.
    CASE field-kind.
      WHEN cl_abap_typedescr=>typekind_date.
        result = text.
        IF text <> `null`.
          result = substring( val = text len = 8 ) && `"`. " "2027-01"
        ENDIF.
      WHEN cl_abap_typedescr=>typekind_packed OR cl_abap_typedescr=>typekind_int.
        " The first two digits stay, but never the last one before the decimal point: 99.50 would be as good as exact
        DO strlen( text ) TIMES.
          DATA(character) = substring( val = text off = sy-index - 1 len = 1 ).
          IF character = `.`.
            EXIT.
          ELSEIF character CO `0123456789`.
            all_digits = all_digits + 1.
          ENDIF.
        ENDDO.
        DO strlen( text ) TIMES.
          character = substring( val = text off = sy-index - 1 len = 1 ).
          IF character = `.`.
            is_fraction = abap_true.
          ELSEIF character CO `0123456789`.
            digits = digits + 1.
            IF digits > 2 OR digits >= all_digits OR is_fraction = abap_true.
              character = `0`.
            ENDIF.
          ENDIF.
          result = result && character.
        ENDDO.
        IF result NA `123456789`.
          result = replace( val = result sub = `-` with = `` ).
        ENDIF.
      WHEN OTHERS.
        " Short values would be recognizable from their first two characters
        result = COND #( WHEN text = `""` THEN text
                         WHEN strlen( text ) > 5 AND substring( val = text len = 3 ) NS `\`
                         THEN substring( val = text len = 3 ) && `x"`
                         ELSE `"x"` ).
    ENDCASE.
  ENDMETHOD.

  METHOD external_text.
    result = |{ value }|.
    IF field-is_alpha = abap_true AND result IS NOT INITIAL AND result CO `0123456789`.
      result = shift_left( val = result sub = `0` ).
      IF result IS INITIAL.
        result = `0`.
      ENDIF.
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
        result = zcl_aib_json=>quote( external_text( field = field value = value ) ).
    ENDCASE.
  ENDMETHOD.

  METHOD schema_type.
    DATA(length) = field-length.
    DATA(text) = CONV string( field-text ).
    DATA(format) = `,"format":"date"`.
    IF vault IS BOUND.
      CASE field-protection.
        WHEN protection-placeholder.
          length = nmax( val1 = length
                         val2 = strlen( field-protection_type ) + zcl_aib_vault=>suffix_length ).
          text = condense( |{ text } (placeholder { field-protection_type }_..., use it exactly as it is written)| ).
        WHEN protection-rough.
          format = ``.
          text = condense( |{ text } (only roughly: | && SWITCH string( field-kind
            WHEN cl_abap_typedescr=>typekind_date THEN `year and month)`
            WHEN cl_abap_typedescr=>typekind_packed OR cl_abap_typedescr=>typekind_int THEN `rounded down, at least to tens)`
            ELSE `first two characters, then x)` ) ).
      ENDCASE.
    ENDIF.
    CASE field-kind.
      WHEN cl_abap_typedescr=>typekind_date.
        result = COND #( WHEN for_input = abap_true THEN `"type":"string"` ELSE `"type":["string","null"]` )
               && format.
      WHEN cl_abap_typedescr=>typekind_int.
        result = `"type":"integer"`.
      WHEN OTHERS.
        result = `"type":"string"`.
        IF for_input = abap_true.
          result = |{ result },"minLength":1,"maxLength":{ length }|.
        ENDIF.
    ENDCASE.
    result = |\{{ result },"description":{ zcl_aib_json=>quote( text ) }\}|.
  ENDMETHOD.

  METHOD check.
    CLEAR: view_fields, inputs, components, vault.
    me->source = to_upper( source ).
    IF is_protected = abap_true.
      vault = NEW zcl_aib_vault( ).
    ENDIF.
    load_fields( fields ).
    IF is_protected = abap_false.
      check_protection( view_fields ).
    ENDIF.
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
    IF vault IS BOUND.
      check_protection( configured ).
      hide_fields( CHANGING fields = configured new_components = new_components ).
    ENDIF.
    view_fields = configured. " only now, otherwise a broken configuration would count as loaded on the second call
    components = new_components.
    load_inputs( ).
  ENDMETHOD.

  METHOD check_protection.
    LOOP AT fields INTO DATA(field).
      CASE field-protection.
        WHEN protection-undecided OR protection-clear OR protection-rough OR protection-hidden.
          IF field-protection_type IS NOT INITIAL.
            RAISE EXCEPTION TYPE zcx_aib_tool
              EXPORTING message = |Field { field-field_name }: only placeholders and names have a type.|.
          ENDIF.
        WHEN protection-placeholder OR protection-name.
          IF field-kind <> cl_abap_typedescr=>typekind_char AND field-kind <> cl_abap_typedescr=>typekind_num.
            RAISE EXCEPTION TYPE zcx_aib_tool
              EXPORTING message = |Field { field-field_name }: only a text can have a placeholder.|.
          ENDIF.
          zcl_aib_vault=>check_type( field-protection_type ).
        WHEN OTHERS.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |Field { field-field_name }: unknown data protection.|.
      ENDCASE.
      IF field-protection = protection-name.
        DATA(keys) = 0.
        DATA(names) = 0.
        LOOP AT fields INTO DATA(other) WHERE protection_type = field-protection_type.
          IF other-protection = protection-name.
            names = names + 1.
          ELSE.
            keys = keys + 1.
          ENDIF.
        ENDLOOP.
        IF keys <> 1 OR names <> 1.
          RAISE EXCEPTION TYPE zcx_aib_tool
            EXPORTING message = |Field { field-field_name }: a name belongs to exactly one placeholder with the same type.|.
        ENDIF.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD hide_fields.
    LOOP AT fields ASSIGNING FIELD-SYMBOL(<field>).
      IF <field>-protection = protection-undecided.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = |Field { <field>-field_name }: decide what the model may see of it.|.
      ENDIF.
      " With a filter the model could find out a hidden value step by step, with a range also one behind a placeholder
      IF <field>-role IS INITIAL OR <field>-protection = protection-clear
          OR ( <field>-protection = protection-placeholder AND <field>-filter_kind <> filter_kind-range ).
        CONTINUE.
      ENDIF.
      IF <field>-role = field_role-required.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = |Field { <field>-field_name }: a mandatory filter needs clear text or a placeholder without range.|.
      ENDIF.
      CLEAR <field>-role.
    ENDLOOP.
    LOOP AT fields INTO DATA(field) WHERE protection = protection-hidden.
      DELETE new_components WHERE name = field-field_name.
    ENDLOOP.
    DELETE fields WHERE protection = protection-hidden.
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
