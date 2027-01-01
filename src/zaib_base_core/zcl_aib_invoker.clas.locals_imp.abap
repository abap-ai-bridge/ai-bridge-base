"! Runs the step of the tool after the save. Keeps an error until the save is complete, because the
"! transaction control must not be interrupted in the middle.
CLASS lcl_after_save DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_aib_after_save.
    METHODS constructor
      IMPORTING tool   TYPE REF TO zif_aib_tool
                result TYPE zif_aib_tool=>ty_result.
    "! The final answer
    METHODS get_result
      RETURNING VALUE(result) TYPE zif_aib_tool=>ty_result.
    "! What went wrong after the save, empty if nothing did
    METHODS get_error
      RETURNING VALUE(result) TYPE string.
  PRIVATE SECTION.
    DATA tool TYPE REF TO zif_aib_tool.
    DATA result TYPE zif_aib_tool=>ty_result.
    DATA error TYPE string.
ENDCLASS.
CLASS lcl_after_save IMPLEMENTATION.
  METHOD constructor.
    me->tool = tool.
    me->result = result.
  ENDMETHOD.

  METHOD zif_aib_after_save~execute.
    DATA step TYPE REF TO zif_aib_after_save.
    DATA unexpected_error TYPE REF TO cx_root.
    TRY.
        step ?= tool.
      CATCH cx_sy_move_cast_error.
        RETURN. " the tool has no such step
    ENDTRY.
    TRY.
        me->result = step->execute( ).
      CATCH cx_root INTO unexpected_error.
        error = |After the save: { unexpected_error->get_text( ) }|.
    ENDTRY.
    IF strlen( me->result-json ) > zcl_aib_invoker=>max_out_chars.
      error = `After the save: result too large`.
    ENDIF.
    result = me->result.
  ENDMETHOD.

  METHOD get_result.
    result = me->result.
  ENDMETHOD.

  METHOD get_error.
    result = error.
  ENDMETHOD.
ENDCLASS.
