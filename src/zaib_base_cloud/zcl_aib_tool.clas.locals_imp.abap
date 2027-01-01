"! What ABAP and JSON call the same thing
CLASS lcl_names DEFINITION FINAL.
  PUBLIC SECTION.
    "! VALID_DAYS is validDays
    CLASS-METHODS to_json
      IMPORTING name          TYPE csequence
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS is_boolean
      IMPORTING type          TYPE REF TO cl_abap_typedescr
      RETURNING VALUE(result) TYPE abap_bool.
ENDCLASS.
CLASS lcl_names IMPLEMENTATION.
  METHOD to_json.
    SPLIT to_lower( name ) AT `_` INTO TABLE DATA(parts).
    LOOP AT parts INTO DATA(part).
      IF sy-tabix > 1 AND part IS NOT INITIAL.
        part = to_upper( substring( val = part len = 1 ) ) && substring( val = part off = 1 ).
      ENDIF.
      result = result && part.
    ENDLOOP.
  ENDMETHOD.

  METHOD is_boolean.
    result = xsdbool( type->absolute_name = `\TYPE=ABAP_BOOL` OR type->absolute_name = `\TYPE=ABAP_BOOLEAN`
                      OR type->absolute_name = `\TYPE=XSDBOOLEAN`
                      OR type->absolute_name = `\TYPE-POOL=ABAP\TYPE=ABAP_BOOL` ).
  ENDMETHOD.
ENDCLASS.

"! JSON schema of an ABAP structure
CLASS lcl_schema DEFINITION FINAL.
  PUBLIC SECTION.
    METHODS constructor
      IMPORTING fields TYPE zcl_aib_tool=>tt_field.
    "! @parameter name | INPUT or OUTPUT
    METHODS build
      IMPORTING data          TYPE REF TO data
                name          TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    "! Finds typing errors in DEFINE
    METHODS check_all_used
      RAISING zcx_aib_tool.
  PRIVATE SECTION.
    DATA fields TYPE zcl_aib_tool=>tt_field.
    DATA used TYPE string_table.
    DATA is_input TYPE abap_bool.
    METHODS structure
      IMPORTING type          TYPE REF TO cl_abap_typedescr
                path          TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    "! Without the brackets around it
    METHODS value
      IMPORTING type          TYPE REF TO cl_abap_typedescr
                path          TYPE string
                min_length    TYPE i
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    METHODS elementary
      IMPORTING type          TYPE REF TO cl_abap_typedescr
                path          TYPE string
                min_length    TYPE i
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    "! Settings that do not fit to the type would have no effect
    METHODS check_field
      IMPORTING type  TYPE REF TO cl_abap_typedescr
                field TYPE zcl_aib_tool=>ty_field
      RAISING   zcx_aib_tool.
ENDCLASS.
CLASS lcl_schema IMPLEMENTATION.
  METHOD constructor.
    me->fields = fields.
  ENDMETHOD.

  METHOD build.
    DATA(type) = cl_abap_typedescr=>describe_by_data_ref( data ).
    IF type->kind <> cl_abap_typedescr=>kind_struct.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ name } must be a structure.|.
    ENDIF.
    is_input = xsdbool( name = `INPUT` ).
    result = |\{{ structure( type = type path = name ) }\}|.
  ENDMETHOD.

  METHOD structure.
    DATA properties TYPE string_table.
    DATA mandatory TYPE string_table.
    DATA allowed TYPE string_table.
    LOOP AT CAST cl_abap_structdescr( type )->get_components( ) INTO DATA(component).
      DATA(component_path) = |{ path }-{ component-name }|.
      IF component-name IS INITIAL OR component-as_include = abap_true.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ path }: a structure with an include is not possible.|.
      ENDIF.
      READ TABLE fields INTO DATA(field) WITH KEY name = component_path.
      IF sy-subrc = 0.
        APPEND component_path TO used.
      ELSE.
        CLEAR field.
      ENDIF.
      IF is_input = abap_true AND field-text IS INITIAL.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |DEFINE has no text for { component_path }.|.
      ENDIF.
      check_field( type = component-type field = field ).
      DATA(is_mandatory) = xsdbool( field-optional = abap_false AND field-default IS INITIAL ).
      DATA(min_length) = field-min_length.
      IF min_length = 0 AND is_input = abap_true AND is_mandatory = abap_true.
        min_length = 1.
      ENDIF.
      DATA(property) = value( type = component-type path = component_path min_length = min_length ).
      IF field-min_entries > 0.
        property = |{ property },"minItems":{ field-min_entries }|.
      ENDIF.
      IF field-max_entries > 0.
        property = |{ property },"maxItems":{ field-max_entries }|.
      ENDIF.
      IF field-text IS NOT INITIAL.
        property = |{ property },"description":{ zcl_aib_json=>quote( field-text ) }|.
      ENDIF.
      IF field-allowed IS NOT INITIAL.
        CLEAR allowed.
        LOOP AT field-allowed INTO DATA(allowed_value).
          APPEND zcl_aib_json=>quote( allowed_value ) TO allowed.
        ENDLOOP.
        property = |{ property },"enum":[{ concat_lines_of( table = allowed sep = `,` ) }]|.
      ENDIF.
      DATA(json_name) = zcl_aib_json=>quote( lcl_names=>to_json( component-name ) ).
      APPEND |{ json_name }:\{{ property }\}| TO properties.
      IF is_mandatory = abap_true.
        APPEND json_name TO mandatory.
      ENDIF.
    ENDLOOP.
    result = `"type":"object","additionalProperties":false,"required":[`
          && concat_lines_of( table = mandatory sep = `,` ) && `],"properties":{`
          && concat_lines_of( table = properties sep = `,` ) && `}`.
  ENDMETHOD.

  METHOD value.
    CASE type->kind.
      WHEN cl_abap_typedescr=>kind_elem.
        result = elementary( type = type path = path min_length = min_length ).
      WHEN cl_abap_typedescr=>kind_struct.
        result = structure( type = type path = path ).
      WHEN cl_abap_typedescr=>kind_table.
        DATA(line) = value( type       = CAST cl_abap_tabledescr( type )->get_table_line_type( )
                            path       = path
                            min_length = COND #( WHEN is_input = abap_true THEN 1 ) ).
        result = `"type":"array","items":{` && line && `}`.
      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ path }: a reference is not possible.|.
    ENDCASE.
  ENDMETHOD.

  METHOD elementary.
    IF lcl_names=>is_boolean( type ) = abap_true.
      result = `"type":"boolean"`.
      RETURN.
    ENDIF.
    CASE type->type_kind.
      WHEN cl_abap_typedescr=>typekind_string.
        result = `"type":"string"`.
      WHEN cl_abap_typedescr=>typekind_char OR cl_abap_typedescr=>typekind_num.
        result = |"type":"string","maxLength":{ CAST cl_abap_elemdescr( type )->output_length }|.
      WHEN cl_abap_typedescr=>typekind_date.
        result = `"type":"string","format":"date","maxLength":10`.
      WHEN cl_abap_typedescr=>typekind_int OR cl_abap_typedescr=>typekind_int1
          OR cl_abap_typedescr=>typekind_int2 OR cl_abap_typedescr=>typekind_int8.
        result = `"type":"integer"`.
        RETURN.
      WHEN cl_abap_typedescr=>typekind_packed OR cl_abap_typedescr=>typekind_decfloat16
          OR cl_abap_typedescr=>typekind_decfloat34.
        result = `"type":"number"`.
        RETURN.
      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ path }: this type is not possible.|.
    ENDCASE.
    IF min_length > 0.
      result = |{ result },"minLength":{ min_length }|.
    ENDIF.
  ENDMETHOD.

  METHOD check_field.
    IF type->kind <> cl_abap_typedescr=>kind_table AND ( field-min_entries <> 0 OR field-max_entries <> 0 ).
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ field-name }: MIN_ENTRIES and MAX_ENTRIES are only for tables.|.
    ENDIF.
    IF type->kind <> cl_abap_typedescr=>kind_elem
        AND ( field-allowed IS NOT INITIAL OR field-default IS NOT INITIAL OR field-min_length <> 0 ).
      RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = |{ field-name }: ALLOWED, DEFAULT and MIN_LENGTH are only for single values.|.
    ENDIF.
    IF is_input = abap_false AND field-default IS NOT INITIAL.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ field-name }: DEFAULT is only for the input.|.
    ENDIF.
  ENDMETHOD.

  METHOD check_all_used.
    LOOP AT fields INTO DATA(field).
      READ TABLE used WITH KEY table_line = field-name TRANSPORTING NO FIELDS.
      IF sy-subrc <> 0.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |DEFINE names { field-name }, but this field does not exist.|.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

"! JSON into ABAP data and back
CLASS lcl_mapper DEFINITION FINAL.
  PUBLIC SECTION.
    METHODS constructor
      IMPORTING args   TYPE REF TO zcl_aib_json
                fields TYPE zcl_aib_tool=>tt_field.
    "! @parameter path | INPUT, INPUT-FIELD and so on
    METHODS read
      IMPORTING node   TYPE zcl_aib_json=>ty_node
                target TYPE REF TO data
                path   TYPE string
      RAISING   zcx_aib_tool.
    "! @parameter path | OUTPUT, OUTPUT-FIELD and so on
    METHODS write
      IMPORTING source        TYPE REF TO data
                path          TYPE string
      RETURNING VALUE(result) TYPE string.
  PRIVATE SECTION.
    DATA args TYPE REF TO zcl_aib_json.
    DATA fields TYPE zcl_aib_tool=>tt_field.
    METHODS read_value
      IMPORTING node   TYPE zcl_aib_json=>ty_node
                target TYPE REF TO data
      RAISING   zcx_aib_tool.
    METHODS write_value
      IMPORTING source        TYPE REF TO data
      RETURNING VALUE(result) TYPE string.
ENDCLASS.
CLASS lcl_mapper IMPLEMENTATION.
  METHOD constructor.
    me->args = args.
    me->fields = fields.
  ENDMETHOD.

  METHOD read.
    DATA line TYPE REF TO data.
    FIELD-SYMBOLS <target> TYPE any.
    FIELD-SYMBOLS <table> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <component> TYPE any.
    FIELD-SYMBOLS <line> TYPE any.
    DATA(type) = cl_abap_typedescr=>describe_by_data_ref( target ).
    CASE type->kind.
      WHEN cl_abap_typedescr=>kind_struct.
        ASSIGN target->* TO <target>.
        LOOP AT CAST cl_abap_structdescr( type )->get_components( ) INTO DATA(component).
          DATA(component_path) = |{ path }-{ component-name }|.
          DATA(member) = args->child( parent_id = node-id name = lcl_names=>to_json( component-name ) ).
          IF member-id = 0.
            READ TABLE fields INTO DATA(field) WITH KEY name = component_path.
            IF sy-subrc <> 0 OR field-default IS INITIAL.
              CONTINUE.
            ENDIF.
            member-name = lcl_names=>to_json( component-name ).
            member-value = field-default.
          ENDIF.
          ASSIGN COMPONENT component-name OF STRUCTURE <target> TO <component>.
          read( node = member target = REF #( <component> ) path = component_path ).
        ENDLOOP.
      WHEN cl_abap_typedescr=>kind_table.
        ASSIGN target->* TO <table>.
        LOOP AT args->children( node-id ) INTO DATA(entry).
          " For error texts
          entry-name = node-name.
          CREATE DATA line LIKE LINE OF <table>.
          read( node = entry target = line path = path ).
          ASSIGN line->* TO <line>.
          APPEND <line> TO <table>.
        ENDLOOP.
      WHEN OTHERS.
        read_value( node = node target = target ).
    ENDCASE.
  ENDMETHOD.

  METHOD read_value.
    FIELD-SYMBOLS <target> TYPE any.
    ASSIGN target->* TO <target>.
    DATA(type) = cl_abap_typedescr=>describe_by_data_ref( target ).
    DATA(value) = node-value.
    IF lcl_names=>is_boolean( type ) = abap_true.
      <target> = xsdbool( value = `true` ).
      RETURN.
    ENDIF.
    CASE type->type_kind.
      WHEN cl_abap_typedescr=>typekind_char.
        " An assignment would silently drop them, and a text of spaces would be initial
        IF strlen( value ) > 0 AND substring( val = value off = strlen( value ) - 1 ) = ` `.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ node-name }: no spaces at the end.|.
        ENDIF.
      WHEN cl_abap_typedescr=>typekind_num.
        " An assignment would silently drop everything that is not a digit
        IF value CN `0123456789`.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ node-name }: only digits are allowed.|.
        ENDIF.
      WHEN cl_abap_typedescr=>typekind_date.
        IF value IS INITIAL.
          RETURN.
        ENDIF.
        DATA(digits) = replace( val = value sub = `-` with = `` occ = 0 ).
        IF strlen( value ) <> 10 OR strlen( digits ) <> 8 OR digits CN `0123456789`
            OR value <> |{ digits(4) }-{ digits+4(2) }-{ digits+6(2) }|.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ node-name }: date as YYYY-MM-DD expected.|.
        ENDIF.
        value = digits.
    ENDCASE.
    TRY.
        <target> = value.
      CATCH cx_sy_conversion_error INTO DATA(error).
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ node-name }: the value is not possible.| previous = error.
    ENDTRY.
  ENDMETHOD.

  METHOD write.
    DATA parts TYPE string_table.
    FIELD-SYMBOLS <source> TYPE any.
    FIELD-SYMBOLS <table> TYPE ANY TABLE.
    FIELD-SYMBOLS <component> TYPE any.
    FIELD-SYMBOLS <line> TYPE any.
    DATA(type) = cl_abap_typedescr=>describe_by_data_ref( source ).
    CASE type->kind.
      WHEN cl_abap_typedescr=>kind_struct.
        ASSIGN source->* TO <source>.
        LOOP AT CAST cl_abap_structdescr( type )->get_components( ) INTO DATA(component).
          DATA(component_path) = |{ path }-{ component-name }|.
          ASSIGN COMPONENT component-name OF STRUCTURE <source> TO <component>.
          IF <component> IS INITIAL AND line_exists( fields[ name = component_path optional = abap_true ] ).
            CONTINUE.
          ENDIF.
          APPEND zcl_aib_json=>quote( lcl_names=>to_json( component-name ) ) && `:`
              && write( source = REF #( <component> ) path = component_path ) TO parts.
        ENDLOOP.
        result = `{` && concat_lines_of( table = parts sep = `,` ) && `}`.
      WHEN cl_abap_typedescr=>kind_table.
        ASSIGN source->* TO <table>.
        LOOP AT <table> ASSIGNING <line>.
          APPEND write( source = REF #( <line> ) path = path ) TO parts.
        ENDLOOP.
        result = `[` && concat_lines_of( table = parts sep = `,` ) && `]`.
      WHEN OTHERS.
        result = write_value( source ).
    ENDCASE.
  ENDMETHOD.

  METHOD write_value.
    DATA date TYPE d.
    DATA number TYPE decfloat34.
    FIELD-SYMBOLS <source> TYPE any.
    ASSIGN source->* TO <source>.
    DATA(type) = cl_abap_typedescr=>describe_by_data_ref( source ).
    IF lcl_names=>is_boolean( type ) = abap_true.
      result = COND #( WHEN <source> = abap_true THEN `true` ELSE `false` ).
      RETURN.
    ENDIF.
    CASE type->type_kind.
      WHEN cl_abap_typedescr=>typekind_date.
        date = <source>.
        result = COND #( WHEN date IS INITIAL THEN `""` ELSE |"{ date DATE = ISO }"| ).
      WHEN cl_abap_typedescr=>typekind_int OR cl_abap_typedescr=>typekind_int1
          OR cl_abap_typedescr=>typekind_int2 OR cl_abap_typedescr=>typekind_int8
          OR cl_abap_typedescr=>typekind_packed OR cl_abap_typedescr=>typekind_decfloat16
          OR cl_abap_typedescr=>typekind_decfloat34.
        number = <source>.
        result = |{ number NUMBER = RAW }|.
      WHEN OTHERS.
        result = zcl_aib_json=>quote( |{ <source> }| ).
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
