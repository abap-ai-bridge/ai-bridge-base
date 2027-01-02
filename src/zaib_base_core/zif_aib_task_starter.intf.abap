"! Starts a saved call in the background. Every kind of system has its own way, so the entry point brings it along.
INTERFACE zif_aib_task_starter PUBLIC.
  "! Runs as the current user and only has to call ZIF_AIB_INVOKER~RUN_TASK of an invoker like the one of the entry point.
  "! May commit: the call is saved already.
  METHODS start
    IMPORTING task_id TYPE string
    RAISING   zcx_aib_tool.
ENDINTERFACE.
