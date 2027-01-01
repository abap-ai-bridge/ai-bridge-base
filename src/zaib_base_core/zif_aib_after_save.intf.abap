"! For writing tools that need something which exists only after the save, for example a number that is assigned
"! while saving. Optional: a tool implements it besides ZIF_AIB_TOOL. ZCL_AIB_TOOL does it already.
INTERFACE zif_aib_after_save PUBLIC.
  "! Runs once after a successful save and returns the final answer of the tool. The data is already saved,
  "! so there is no way back: change nothing here. Called by ZIF_AIB_TX.
  METHODS execute
    RETURNING VALUE(result) TYPE zif_aib_tool=>ty_result.
ENDINTERFACE.
