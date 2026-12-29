CLASS zcl_aib_limiter DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_limiter.
    CONSTANTS default_calls TYPE i VALUE 30.
ENDCLASS.
CLASS zcl_aib_limiter IMPLEMENTATION.
  METHOD zif_aib_limiter~exceeded.
    DATA now TYPE timestamp.
    DATA time_text TYPE c LENGTH 14.
    DATA rate TYPE zaib_rate.
    DATA limit TYPE i.
    GET TIME STAMP FIELD now.
    time_text = |{ now }|.
    rate-uname     = sy-uname.
    rate-access_id = access_id.
    rate-time_slot = time_text(12).
    rate-calls     = 1.
    " The first UPDATE or INSERT locks the row until the commit, so parallel calls count one after another
    UPDATE zaib_rate SET calls = calls + 1
      WHERE uname = @rate-uname AND access_id = @rate-access_id AND time_slot = @rate-time_slot.
    IF sy-subrc <> 0.
      INSERT zaib_rate FROM @rate.
      IF sy-subrc = 0.
        " First call of the minute: old counters of this user are no longer needed
        DELETE FROM zaib_rate
          WHERE uname = @rate-uname AND access_id = @rate-access_id AND time_slot < @rate-time_slot.
      ELSE. " a parallel call was faster
        UPDATE zaib_rate SET calls = calls + 1
          WHERE uname = @rate-uname AND access_id = @rate-access_id AND time_slot = @rate-time_slot.
      ENDIF.
    ENDIF.
    SELECT SINGLE calls FROM zaib_rate
      WHERE uname = @rate-uname AND access_id = @rate-access_id AND time_slot = @rate-time_slot
      INTO @rate-calls.
    limit = calls_per_min.
    IF limit <= 0.
      limit = default_calls.
    ENDIF.
    result = boolc( rate-calls > limit ).
  ENDMETHOD.
ENDCLASS.
