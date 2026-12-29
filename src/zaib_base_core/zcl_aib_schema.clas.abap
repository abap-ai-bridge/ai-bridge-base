"! Checks a JSON input against the input schema of a tool, before the tool runs.
"! Supports: type, required, properties, additionalProperties false, items, minItems, maxItems,
"! enum, minLength, maxLength.
"! Other keywords are not checked, the tool has to do that itself.
CLASS zcl_aib_schema DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    "! @raising zcx_aib_tool | text for the model
    METHODS check
      IMPORTING schema_json TYPE string
                args_json   TYPE string
      RAISING   zcx_aib_tool.
  PRIVATE SECTION.
    DATA schema TYPE REF TO zcl_aib_json.
    DATA args TYPE REF TO zcl_aib_json.
    METHODS check_node
      IMPORTING schema_id TYPE i
                node      TYPE zcl_aib_json=>ty_node
                path      TYPE string
      RAISING   zcx_aib_tool.
    METHODS check_object
      IMPORTING schema_id TYPE i
                node      TYPE zcl_aib_json=>ty_node
                path      TYPE string
      RAISING   zcx_aib_tool.
    METHODS check_text
      IMPORTING schema_id TYPE i
                node      TYPE zcl_aib_json=>ty_node
                path      TYPE string
      RAISING   zcx_aib_tool.
    METHODS has_type
      IMPORTING type          TYPE string
                node          TYPE zcl_aib_json=>ty_node
      RETURNING VALUE(result) TYPE abap_bool.
ENDCLASS.
CLASS zcl_aib_schema IMPLEMENTATION.
  METHOD check.
    DATA error TYPE REF TO zcx_aib_json.
    DATA root TYPE zcl_aib_json=>ty_node.
    TRY.
        args = zcl_aib_json=>parse_string( args_json ).
      CATCH zcx_aib_json INTO error.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = `The input is not a valid JSON object.` previous = error.
    ENDTRY.
    TRY.
        schema = zcl_aib_json=>parse_string( schema_json ).
      CATCH zcx_aib_json INTO error.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = `The tool has no valid input schema.` previous = error.
    ENDTRY.
    root-id   = zcl_aib_json=>root_id.
    root-kind = zcl_aib_json=>node_kind-object.
    check_node( schema_id = zcl_aib_json=>root_id node = root path = `Input` ).
  ENDMETHOD.

  METHOD check_node.
    DATA type TYPE zcl_aib_json=>ty_node.
    DATA types TYPE zcl_aib_json=>tt_node.
    DATA allowed TYPE zcl_aib_json=>ty_node.
    DATA matches TYPE abap_bool.
    DATA index TYPE i.
    DATA entries TYPE i.

    type = schema->child( parent_id = schema_id name = `type` ).
    IF type-kind = zcl_aib_json=>node_kind-array.
      types = schema->children( type-id ).
    ELSEIF type-id <> 0.
      APPEND type TO types.
    ENDIF.
    LOOP AT types INTO type.
      IF has_type( type = type-value node = node ) = abap_true.
        matches = abap_true.
      ENDIF.
    ENDLOOP.
    IF types IS NOT INITIAL AND matches = abap_false.
      READ TABLE types INTO type INDEX 1.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ path }: { type-value } expected.|.
    ENDIF.

    allowed = schema->child( parent_id = schema_id name = `enum` ).
    IF allowed-id <> 0.
      matches = abap_false.
      LOOP AT schema->children( allowed-id ) INTO type.
        IF type-kind = node-kind AND type-value = node-value.
          matches = abap_true.
        ENDIF.
      ENDLOOP.
      IF matches = abap_false.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = |{ path }: allowed values are { schema->to_json( allowed-id ) }.|.
      ENDIF.
    ENDIF.

    CASE node-kind.
      WHEN zcl_aib_json=>node_kind-object.
        check_object( schema_id = schema_id node = node path = path ).
      WHEN zcl_aib_json=>node_kind-str.
        check_text( schema_id = schema_id node = node path = path ).
      WHEN zcl_aib_json=>node_kind-array.
        entries = lines( args->children( node-id ) ).
        type = schema->child( parent_id = schema_id name = `minItems` ).
        IF type-id <> 0 AND entries < type-value.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ path }: at least { type-value } entries.|.
        ENDIF.
        type = schema->child( parent_id = schema_id name = `maxItems` ).
        IF type-id <> 0 AND entries > type-value.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ path }: at most { type-value } entries.|.
        ENDIF.
        type = schema->child( parent_id = schema_id name = `items` ).
        IF type-kind = zcl_aib_json=>node_kind-object.
          LOOP AT args->children( node-id ) INTO allowed.
            index = sy-tabix.
            check_node( schema_id = type-id node = allowed path = |{ path }[{ index }]| ).
          ENDLOOP.
        ENDIF.
    ENDCASE.
  ENDMETHOD.

  METHOD check_object.
    DATA required TYPE zcl_aib_json=>ty_node.
    DATA properties TYPE zcl_aib_json=>ty_node.
    DATA property TYPE zcl_aib_json=>ty_node.
    DATA additional TYPE zcl_aib_json=>ty_node.
    DATA member TYPE zcl_aib_json=>ty_node.
    DATA prefix TYPE string.
    IF node-id <> zcl_aib_json=>root_id.
      prefix = |{ path }.|.
    ENDIF.
    required = schema->child( parent_id = schema_id name = `required` ).
    IF required-id <> 0.
      LOOP AT schema->children( required-id ) INTO member.
        IF args->child( parent_id = node-id name = member-value )-id = 0.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ prefix }{ member-value } is missing.|.
        ENDIF.
      ENDLOOP.
    ENDIF.
    properties = schema->child( parent_id = schema_id name = `properties` ).
    additional = schema->child( parent_id = schema_id name = `additionalProperties` ).
    LOOP AT args->children( node-id ) INTO member.
      CLEAR property.
      IF properties-id <> 0.
        property = schema->child( parent_id = properties-id name = member-name ).
      ENDIF.
      IF property-kind = zcl_aib_json=>node_kind-object.
        check_node( schema_id = property-id node = member path = prefix && member-name ).
      ELSEIF property-id = 0 AND additional-kind = zcl_aib_json=>node_kind-bool AND additional-value = `false`.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ prefix }{ member-name } is unknown.|.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD check_text.
    DATA limit TYPE zcl_aib_json=>ty_node.
    limit = schema->child( parent_id = schema_id name = `minLength` ).
    IF limit-id <> 0 AND strlen( node-value ) < limit-value.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ path }: at least { limit-value } characters.|.
    ENDIF.
    limit = schema->child( parent_id = schema_id name = `maxLength` ).
    IF limit-id <> 0 AND strlen( node-value ) > limit-value.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = |{ path }: at most { limit-value } characters.|.
    ENDIF.
  ENDMETHOD.

  METHOD has_type.
    CASE type.
      WHEN `string`.
        result = boolc( node-kind = zcl_aib_json=>node_kind-str ).
      WHEN `number`.
        result = boolc( node-kind = zcl_aib_json=>node_kind-num ).
      WHEN `integer`.
        result = boolc( node-kind = zcl_aib_json=>node_kind-num AND node-value CO `-0123456789` ).
      WHEN `boolean`.
        result = boolc( node-kind = zcl_aib_json=>node_kind-bool ).
      WHEN OTHERS. " object, array and null have the same name on both sides
        result = boolc( node-kind = type ).
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
