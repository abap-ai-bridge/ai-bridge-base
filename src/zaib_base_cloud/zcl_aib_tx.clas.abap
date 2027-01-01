"! LUW of an entry point without RAP. Reasons for a failed save are only known to the transaction control for RAP.
CLASS zcl_aib_tx DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tx.
ENDCLASS.
CLASS zcl_aib_tx IMPLEMENTATION.
  METHOD zif_aib_tx~save_log.
    COMMIT WORK.
  ENDMETHOD.
  METHOD zif_aib_tx~save.
    " WAIT: only then errors in the update task are known here
    COMMIT WORK AND WAIT.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `The data could not be saved.`.
    ENDIF.
    IF after_save IS BOUND.
      after_save->execute( ).
    ENDIF.
  ENDMETHOD.
  METHOD zif_aib_tx~discard.
    ROLLBACK WORK.
  ENDMETHOD.
ENDCLASS.
