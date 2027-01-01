CLASS zcl_aib_audit DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_audit.
    "! For the maintenance: are these values of ZIF_AIB_CATALOG=>LOG_LEVEL or initial?
    CLASS-METHODS check_levels
      IMPORTING log_sap  TYPE zaib_access-log_sap
                log_edge TYPE zaib_access-log_edge
      RAISING   zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_audit IMPLEMENTATION.
  METHOD zif_aib_audit~start.
    DATA(new_entry) = entry.
    IF new_entry-ts_start IS INITIAL.
      GET TIME STAMP FIELD new_entry-ts_start.
    ENDIF.
    INSERT zaib_audit FROM @new_entry.
  ENDMETHOD.
  METHOD zif_aib_audit~finish.
    DATA ended_at TYPE zaib_audit-ts_end.
    DATA short_message TYPE zaib_audit-message.
    GET TIME STAMP FIELD ended_at.
    short_message = message.
    UPDATE zaib_audit
      SET ts_end = @ended_at, outcome = @outcome, row_count = @row_count, message = @short_message
      WHERE call_id = @call_id.
  ENDMETHOD.
  METHOD check_levels.
    DATA levels TYPE c LENGTH 4.
    levels = | { zif_aib_catalog=>log_level-full }{ zif_aib_catalog=>log_level-short }{ zif_aib_catalog=>log_level-none }|.
    IF log_sap NA levels OR log_edge NA levels.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `The log must be full (F), short (S), none (N) or empty.`.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
