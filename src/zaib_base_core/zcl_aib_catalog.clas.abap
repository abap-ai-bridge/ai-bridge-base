CLASS zcl_aib_catalog DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_catalog.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_row.
        INCLUDE TYPE zif_aib_catalog=>ty_entry.
    TYPES:
        text TYPE zaib_tool_text-description,
      END OF ty_row,
      tt_row TYPE STANDARD TABLE OF ty_row WITH DEFAULT KEY.
    "! Adds language and locks
    METHODS complete
      IMPORTING access_id     TYPE zaib_access-access_id
                rows          TYPE tt_row
      RETURNING VALUE(result) TYPE zif_aib_catalog=>tt_entry.
ENDCLASS.
CLASS zcl_aib_catalog IMPLEMENTATION.
  METHOD zif_aib_catalog~read_all.
    DATA rows TYPE tt_row.
    SELECT t~tool_name, t~toolset, t~class_name, t~source, t~status, t~max_rows, t~description,
           a~status AS access_status, a~calls_per_min, a~may_write, s~status AS toolset_status,
           x~description AS text
      FROM zaib_access AS a
        INNER JOIN zaib_acc_toolset AS z ON z~access_id = a~access_id
        INNER JOIN zaib_toolset AS s ON s~toolset = z~toolset
        INNER JOIN zaib_tool AS t ON t~toolset = s~toolset
        LEFT OUTER JOIN zaib_tool_text AS x ON x~tool_name = t~tool_name AND x~langu = a~langu
      WHERE a~access_id = @access_id
      ORDER BY t~tool_name
      INTO CORRESPONDING FIELDS OF TABLE @rows.
    result = complete( access_id = access_id rows = rows ).
  ENDMETHOD.

  METHOD zif_aib_catalog~read_one.
    DATA rows TYPE tt_row.
    DATA tool_name TYPE zaib_tool-tool_name.
    tool_name = tool.
    IF tool_name <> tool.
      RETURN. " too long: the truncated name could match a different tool
    ENDIF.
    SELECT t~tool_name, t~toolset, t~class_name, t~source, t~status, t~max_rows, t~description,
           a~status AS access_status, a~calls_per_min, a~may_write, s~status AS toolset_status,
           x~description AS text
      FROM zaib_access AS a
        INNER JOIN zaib_acc_toolset AS z ON z~access_id = a~access_id
        INNER JOIN zaib_toolset AS s ON s~toolset = z~toolset
        INNER JOIN zaib_tool AS t ON t~toolset = s~toolset
        LEFT OUTER JOIN zaib_tool_text AS x ON x~tool_name = t~tool_name AND x~langu = a~langu
      WHERE a~access_id = @access_id AND t~tool_name = @tool_name
      INTO CORRESPONDING FIELDS OF TABLE @rows.
    READ TABLE complete( access_id = access_id rows = rows ) INTO result INDEX 1.
  ENDMETHOD.

  METHOD zif_aib_catalog~read_instructions.
    SELECT SINGLE instructions FROM zaib_access
      WHERE access_id = @access_id
      INTO @result.
  ENDMETHOD.

  METHOD complete.
    DATA locks TYPE STANDARD TABLE OF zaib_lock WITH DEFAULT KEY.
    DATA entry TYPE zif_aib_catalog=>ty_entry.
    IF rows IS INITIAL.
      RETURN.
    ENDIF.
    SELECT object_kind, object_name, reason FROM zaib_lock
      WHERE ( object_kind = @zif_aib_catalog=>lock_kind-access AND object_name = @access_id )
         OR object_kind = @zif_aib_catalog=>lock_kind-toolset
         OR object_kind = @zif_aib_catalog=>lock_kind-tool
      ORDER BY object_kind, object_name
      INTO CORRESPONDING FIELDS OF TABLE @locks.
    LOOP AT rows INTO DATA(row).
      MOVE-CORRESPONDING row TO entry.
      IF row-text IS NOT INITIAL.
        entry-description = row-text.
      ENDIF.
      CLEAR: entry-is_locked, entry-lock_reason.
      LOOP AT locks INTO DATA(lock).
        IF ( lock-object_kind = zif_aib_catalog=>lock_kind-access AND lock-object_name = access_id )
            OR ( lock-object_kind = zif_aib_catalog=>lock_kind-toolset AND lock-object_name = entry-toolset )
            OR ( lock-object_kind = zif_aib_catalog=>lock_kind-tool AND lock-object_name = entry-tool_name ).
          entry-is_locked = abap_true.
          entry-lock_reason = lock-reason.
          EXIT.
        ENDIF.
      ENDLOOP.
      APPEND entry TO result.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
