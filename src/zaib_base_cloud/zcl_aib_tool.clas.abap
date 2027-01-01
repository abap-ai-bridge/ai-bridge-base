"! Superclass for a tool with its own code. A subclass has a structure for the input and one for the output,
"! names them in DEFINE and does its work in RUN. This class does the rest: the JSON schemas, reading the input
"! into the structure and writing the output as JSON. VALID_DAYS in ABAP is validDays for the client.
CLASS zcl_aib_tool DEFINITION PUBLIC ABSTRACT CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool FINAL METHODS get_definition execute.
    TYPES:
      BEGIN OF ty_field,
        "! INPUT-FIELD or OUTPUT-FIELD. For tables and structures inside: OUTPUT-ITEMS-PRICE
        name     TYPE string,
        "! For the model. Mandatory for every field of the input
        text     TYPE string,
        "! Only for the input: the field may be missing and is initial then
        optional TYPE abap_bool,
        "! If only certain values are possible
        allowed  TYPE string_table,
      END OF ty_field,
      tt_field TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY,
      BEGIN OF ty_tool,
        "! Constant ZIF_AIB_TOOL=>ACTIVITY_*
        activity TYPE zif_aib_tool=>ty_definition-activity,
        "! Reference to the input structure, leave it out for a tool without input
        input    TYPE REF TO data,
        "! Reference to the output structure
        output   TYPE REF TO data,
        fields   TYPE tt_field,
      END OF ty_tool.
  PROTECTED SECTION.
    METHODS define ABSTRACT
      RETURNING VALUE(result) TYPE ty_tool.
    "! The input is filled, the output is empty. No COMMIT and no ROLLBACK.
    "! @raising zcx_aib_tool | text that the model may see
    METHODS run ABSTRACT
      RAISING zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_tool IMPLEMENTATION.
  METHOD zif_aib_tool~get_definition.
    DATA(tool) = define( ).
    IF tool-activity IS INITIAL OR tool-output IS NOT BOUND.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `DEFINE must set ACTIVITY and OUTPUT.` ).
    ENDIF.
    DATA(schema) = NEW lcl_schema( tool-fields ).
    result-activity = tool-activity.
    result-input_schema = `{"type":"object","additionalProperties":false,"properties":{}}`.
    IF tool-input IS BOUND.
      result-input_schema = schema->build( data = tool-input name = `INPUT` ).
    ENDIF.
    result-output_schema = schema->build( data = tool-output name = `OUTPUT` ).
    schema->check_all_used( ).
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    FIELD-SYMBOLS <input> TYPE any.
    FIELD-SYMBOLS <output> TYPE any.
    DATA args TYPE REF TO zcl_aib_json.
    DATA(tool) = define( ).
    TRY.
        args = zcl_aib_json=>parse_string( request-args_json ).
      CATCH zcx_aib_json INTO DATA(error).
        RAISE EXCEPTION NEW zcx_aib_tool( message = `The input is not a valid JSON object.` previous = error ).
    ENDTRY.
    DATA(mapper) = NEW lcl_mapper( args ).
    IF tool-input IS BOUND.
      ASSIGN tool-input->* TO <input>.
      CLEAR <input>.
      mapper->read( node = VALUE #( id = zcl_aib_json=>root_id ) target = tool-input ).
    ENDIF.
    ASSIGN tool-output->* TO <output>.
    CLEAR <output>.
    run( ).
    result-json = mapper->write( tool-output ).
    result-row_count = 1.
  ENDMETHOD.
ENDCLASS.
