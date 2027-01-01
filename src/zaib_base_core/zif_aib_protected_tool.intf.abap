"! For tools that can hide real values from a language model. Only such tools work in a toolset with data protection.
INTERFACE zif_aib_protected_tool PUBLIC.
  "! Called once before the definition is read. From now on definition, input and result contain placeholders.
  "! Messages of the tool must not contain values. Put the original exception into PREVIOUS, only the audit sees it.
  "! @raising zcx_aib_tool | the configuration does not say for every field what may leave the system
  METHODS protect
    IMPORTING vault TYPE REF TO zif_aib_vault
    RAISING   zcx_aib_tool.
ENDINTERFACE.
