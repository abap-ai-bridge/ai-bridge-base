"! Transaction control. Only the entry point knows the LUW.
INTERFACE zif_aib_tx PUBLIC.
  "! Commit the audit
  METHODS save_log.
  "! Discard everything since the last commit
  METHODS discard.
  "! Save the data of a writing tool. If this raises, nothing was saved and the caller discards the rest.
  "! An implementation that only commits the audit may leave it out. A call would fail then.
  "! @parameter after_save | runs after a successful save, before the next commit. Raises nothing
  "! @raising zcx_aib_tool | why the data was not saved, the model may see the text
  METHODS save DEFAULT FAIL
    IMPORTING after_save TYPE REF TO zif_aib_after_save OPTIONAL
    RAISING   zcx_aib_tool.
ENDINTERFACE.
