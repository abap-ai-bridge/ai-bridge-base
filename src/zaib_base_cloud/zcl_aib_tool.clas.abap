"! Superclass for a tool with its own code. A subclass has a structure for the input and one for the output,
"! names them in DEFINE and does its work in RUN. This class does the rest: the JSON schemas, reading the input
"! into the structure and writing the output as JSON. VALID_DAYS in ABAP is validDays for the client.
CLASS zcl_aib_tool DEFINITION PUBLIC ABSTRACT CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool FINAL METHODS get_definition execute describe_call.
    INTERFACES zif_aib_after_save FINAL METHODS execute.
    TYPES:
      BEGIN OF ty_field,
        "! INPUT-FIELD or OUTPUT-FIELD. For tables and structures inside: OUTPUT-ITEMS-PRICE
        name     TYPE string,
        "! For the model. Mandatory for every field of the input
        text     TYPE string,
        "! Input: the field may be missing and is initial then. Output: it is left out if it is initial
        optional TYPE abap_bool,
        "! Only for the input: the field may be missing and has this value then. Write it as in JSON, and name it in TEXT
        default  TYPE string,
        "! If only certain values are possible
        allowed  TYPE string_table,
        "! Only for texts. Without it a mandatory text has at least one character
        min_length TYPE i,
        "! Only for tables
        min_entries TYPE i,
        "! Only for tables
        max_entries TYPE i,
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
    "! Only for writing tools, redefine it to ask the person a better question than tool name and input, for example
    "! "Release order 4711 over 12,000 EUR?". The input is filled. Plain text in one paragraph, only read here.
    "! @raising zcx_aib_tool | the call makes no sense, nobody is asked. Text that the model may see
    METHODS describe
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    "! Only for writing tools, redefine it if the output needs something that exists only after the save,
    "! for example a number that is assigned while saving. Input and output are as RUN left them.
    "! The data is saved already: change nothing here.
    METHODS after_save.
  PRIVATE SECTION.
    "! Fills the input, empties the output
    METHODS read_input
      IMPORTING tool      TYPE ty_tool
                args_json TYPE string
      RAISING   zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_tool IMPLEMENTATION.
  METHOD zif_aib_tool~get_definition.
    DATA(tool) = define( ).
    IF tool-activity IS INITIAL OR tool-output IS NOT BOUND.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `DEFINE must set ACTIVITY and OUTPUT.`.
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
    DATA no_args TYPE REF TO zcl_aib_json. " only needed for reading the input
    DATA(tool) = define( ).
    read_input( tool = tool args_json = request-args_json ).
    run( ).
    result-json = NEW lcl_mapper( args = no_args fields = tool-fields )->write( source = tool-output path = `OUTPUT` ).
    result-row_count = 1.
  ENDMETHOD.

  METHOD zif_aib_tool~describe_call.
    read_input( tool = define( ) args_json = request-args_json ).
    result = describe( ).
  ENDMETHOD.

  METHOD read_input.
    FIELD-SYMBOLS <input> TYPE any.
    FIELD-SYMBOLS <output> TYPE any.
    DATA args TYPE REF TO zcl_aib_json.
    TRY.
        args = zcl_aib_json=>parse_string( args_json ).
      CATCH zcx_aib_json INTO DATA(error).
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `The input is not a valid JSON object.` previous = error.
    ENDTRY.
    DATA(mapper) = NEW lcl_mapper( args = args fields = tool-fields ).
    IF tool-input IS BOUND.
      ASSIGN tool-input->* TO <input>.
      CLEAR <input>.
      mapper->read( node = VALUE #( id = zcl_aib_json=>root_id ) target = tool-input path = `INPUT` ).
    ENDIF.
    ASSIGN tool-output->* TO <output>.
    CLEAR <output>.
  ENDMETHOD.

  METHOD zif_aib_after_save~execute.
    DATA no_args TYPE REF TO zcl_aib_json. " only needed for reading the input
    after_save( ).
    DATA(tool) = define( ).
    result-json = NEW lcl_mapper( args = no_args fields = tool-fields )->write( source = tool-output path = `OUTPUT` ).
    result-row_count = 1.
  ENDMETHOD.

  METHOD describe.
    CLEAR result.
  ENDMETHOD.

  METHOD after_save.
    RETURN.
  ENDMETHOD.
ENDCLASS.
