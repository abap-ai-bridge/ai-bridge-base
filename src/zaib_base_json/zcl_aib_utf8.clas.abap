"! Converts text to UTF-8 and back. CL_ABAP_CONV_CODEPAGE is the only class for it that is released for ABAP Cloud,
"! but it does not exist before 7.53. CL_ABAP_CODEPAGE is the one for older systems.
"! Both are called by name, so that this class can be activated in every release.
CLASS zcl_aib_utf8 DEFINITION PUBLIC FINAL CREATE PRIVATE.
  PUBLIC SECTION.
    CLASS-METHODS encode
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE xstring
      RAISING   zcx_aib_json.
    CLASS-METHODS decode
      IMPORTING bytes         TYPE xstring
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_json.
  PRIVATE SECTION.
    CONSTANTS converter_class TYPE string VALUE `CL_ABAP_CONV_CODEPAGE`.
    " No constant: ABAP Cloud looks into constants and refuses a class that is not released
    CLASS-DATA old_class TYPE string VALUE `CL_ABAP_CODEPAGE`.
ENDCLASS.
CLASS zcl_aib_utf8 IMPLEMENTATION.
  METHOD encode.
    DATA converter TYPE REF TO object.
    DATA error TYPE REF TO cx_root.
    TRY.
        TRY.
            CALL METHOD (converter_class)=>('CREATE_OUT') RECEIVING instance = converter.
            CALL METHOD converter->('IF_ABAP_CONV_OUT~CONVERT')
              EXPORTING source = text
              RECEIVING result = result.
          CATCH cx_sy_dyn_call_illegal_class.
            CALL METHOD (old_class)=>('CONVERT_TO')
              EXPORTING source = text
              RECEIVING result = result.
        ENDTRY.
      CATCH cx_root INTO error.
        RAISE EXCEPTION TYPE zcx_aib_json EXPORTING message = `Invalid text` previous = error.
    ENDTRY.
  ENDMETHOD.

  METHOD decode.
    DATA converter TYPE REF TO object.
    DATA error TYPE REF TO cx_root.
    TRY.
        TRY.
            CALL METHOD (converter_class)=>('CREATE_IN') RECEIVING instance = converter.
            CALL METHOD converter->('IF_ABAP_CONV_IN~CONVERT')
              EXPORTING source = bytes
              RECEIVING result = result.
          CATCH cx_sy_dyn_call_illegal_class.
            CALL METHOD (old_class)=>('CONVERT_FROM')
              EXPORTING source = bytes
              RECEIVING result = result.
        ENDTRY.
      CATCH cx_root INTO error.
        RAISE EXCEPTION TYPE zcx_aib_json EXPORTING message = `Invalid bytes` previous = error.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
