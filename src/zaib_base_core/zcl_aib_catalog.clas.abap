CLASS zcl_aib_catalog DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_catalog.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_row.
        INCLUDE TYPE zif_aib_catalog=>ty_entry.
    TYPES:
        text            TYPE zaib_tool_text-description,
        enabled         TYPE zaib_acc_tool-enabled,
        access_log_sap  TYPE zaib_access-log_sap,
        toolset_log_sap TYPE zaib_toolset-log_sap,
        access_log_edge  TYPE zaib_access-log_edge,
        toolset_log_edge TYPE zaib_toolset-log_edge,
      END OF ty_row,
      tt_row TYPE STANDARD TABLE OF ty_row WITH DEFAULT KEY.
    "! Adds language and locks
    METHODS complete
      IMPORTING access_id     TYPE zaib_access-access_id
                rows          TYPE tt_row
      RETURNING VALUE(result) TYPE zif_aib_catalog=>tt_entry.
    METHODS log_level
      IMPORTING access        TYPE zaib_access-log_sap
                toolset       TYPE zaib_toolset-log_sap OPTIONAL
      RETURNING VALUE(result) TYPE zaib_access-log_sap.
ENDCLASS.
CLASS zcl_aib_catalog IMPLEMENTATION.
  METHOD zif_aib_catalog~read_all.
    DATA rows TYPE tt_row.
    SELECT t~tool_name, t~toolset, t~class_name, t~source, t~status, t~max_rows, t~description, t~confirmation,
           t~result_view, t~run_mode,
           a~kind AS access_kind, a~status AS access_status, a~calls_per_min, a~may_write,
           s~status AS toolset_status, s~is_protected, x~description AS text,
           a~log_sap AS access_log_sap, s~log_sap AS toolset_log_sap,
           a~log_edge AS access_log_edge, s~log_edge AS toolset_log_edge
      FROM zaib_access AS a
        INNER JOIN zaib_acc_toolset AS z ON z~access_id = a~access_id
        INNER JOIN zaib_toolset AS s ON s~toolset = z~toolset
        INNER JOIN zaib_tool AS t ON t~toolset = s~toolset
        LEFT OUTER JOIN zaib_tool_text AS x ON x~tool_name = t~tool_name AND x~langu = a~langu
      WHERE a~access_id = @access_id AND a~kind <> @zif_aib_catalog=>kind-process
      ORDER BY t~tool_name
      INTO CORRESPONDING FIELDS OF TABLE @rows.
    SELECT t~tool_name, t~toolset, t~class_name, t~source, t~status, t~max_rows, t~description, t~confirmation,
           t~result_view, t~run_mode,
           a~kind AS access_kind, a~status AS access_status, a~calls_per_min, a~may_write,
           s~status AS toolset_status, s~is_protected, z~enabled, x~description AS text,
           a~log_sap AS access_log_sap, s~log_sap AS toolset_log_sap,
           a~log_edge AS access_log_edge, s~log_edge AS toolset_log_edge
      FROM zaib_access AS a
        INNER JOIN zaib_acc_tool AS z ON z~access_id = a~access_id
        INNER JOIN zaib_tool AS t ON t~tool_name = z~tool_name
        INNER JOIN zaib_toolset AS s ON s~toolset = t~toolset
        LEFT OUTER JOIN zaib_tool_text AS x ON x~tool_name = t~tool_name AND x~langu = a~langu
      WHERE a~access_id = @access_id AND a~kind = @zif_aib_catalog=>kind-process
      ORDER BY t~tool_name
      APPENDING CORRESPONDING FIELDS OF TABLE @rows.
    result = complete( access_id = access_id rows = rows ).
  ENDMETHOD.

  METHOD zif_aib_catalog~read_one.
    DATA rows TYPE tt_row.
    DATA tool_name TYPE zaib_tool-tool_name.
    tool_name = tool.
    IF tool_name <> tool.
      RETURN. " too long: the truncated name could match a different tool
    ENDIF.
    SELECT t~tool_name, t~toolset, t~class_name, t~source, t~status, t~max_rows, t~description, t~confirmation,
           t~result_view, t~run_mode,
           a~kind AS access_kind, a~status AS access_status, a~calls_per_min, a~may_write,
           s~status AS toolset_status, s~is_protected, x~description AS text,
           a~log_sap AS access_log_sap, s~log_sap AS toolset_log_sap,
           a~log_edge AS access_log_edge, s~log_edge AS toolset_log_edge
      FROM zaib_access AS a
        INNER JOIN zaib_acc_toolset AS z ON z~access_id = a~access_id
        INNER JOIN zaib_toolset AS s ON s~toolset = z~toolset
        INNER JOIN zaib_tool AS t ON t~toolset = s~toolset
        LEFT OUTER JOIN zaib_tool_text AS x ON x~tool_name = t~tool_name AND x~langu = a~langu
      WHERE a~access_id = @access_id AND a~kind <> @zif_aib_catalog=>kind-process
        AND t~tool_name = @tool_name
      INTO CORRESPONDING FIELDS OF TABLE @rows.
    SELECT t~tool_name, t~toolset, t~class_name, t~source, t~status, t~max_rows, t~description, t~confirmation,
           t~result_view, t~run_mode,
           a~kind AS access_kind, a~status AS access_status, a~calls_per_min, a~may_write,
           s~status AS toolset_status, s~is_protected, z~enabled, x~description AS text,
           a~log_sap AS access_log_sap, s~log_sap AS toolset_log_sap,
           a~log_edge AS access_log_edge, s~log_edge AS toolset_log_edge
      FROM zaib_access AS a
        INNER JOIN zaib_acc_tool AS z ON z~access_id = a~access_id
        INNER JOIN zaib_tool AS t ON t~tool_name = z~tool_name
        INNER JOIN zaib_toolset AS s ON s~toolset = t~toolset
        LEFT OUTER JOIN zaib_tool_text AS x ON x~tool_name = t~tool_name AND x~langu = a~langu
      WHERE a~access_id = @access_id AND a~kind = @zif_aib_catalog=>kind-process
        AND t~tool_name = @tool_name
      APPENDING CORRESPONDING FIELDS OF TABLE @rows.
    READ TABLE complete( access_id = access_id rows = rows ) INTO result INDEX 1.
  ENDMETHOD.

  METHOD zif_aib_catalog~read_instructions.
    SELECT SINGLE instructions FROM zaib_access
      WHERE access_id = @access_id
      INTO @result.
  ENDMETHOD.

  METHOD zif_aib_catalog~read_log_level.
    DATA access_level TYPE zaib_access-log_sap.
    SELECT SINGLE log_sap FROM zaib_access
      WHERE access_id = @access_id
      INTO @access_level.
    result = log_level( access_level ).
  ENDMETHOD.

  METHOD log_level.
    result = access.
    IF result IS INITIAL.
      result = toolset.
    ENDIF.
    IF result <> zif_aib_catalog=>log_level-short AND result <> zif_aib_catalog=>log_level-none.
      result = zif_aib_catalog=>log_level-full. " also for an unknown value: rather too much than too little
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_catalog~read_mandatory.
    SELECT z~tool_name FROM zaib_access AS a
        INNER JOIN zaib_acc_tool AS z ON z~access_id = a~access_id
      WHERE a~access_id = @access_id AND a~kind = @zif_aib_catalog=>kind-process AND z~mandatory = @abap_true
      ORDER BY z~tool_name
      INTO TABLE @result.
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
      entry-is_off = boolc( row-access_kind = zif_aib_catalog=>kind-process AND row-enabled = abap_false ).
      entry-log_sap = log_level( access = row-access_log_sap toolset = row-toolset_log_sap ).
      entry-log_edge = row-access_log_edge.
      IF entry-log_edge IS INITIAL.
        entry-log_edge = row-toolset_log_edge.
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
