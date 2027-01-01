"! Knows which placeholder stands for which real value. Lives as long as one conversation with a model.
INTERFACE zif_aib_vault PUBLIC.
  TYPES ty_type TYPE c LENGTH 20.
  "! The same value of the same type always gets the same placeholder
  "! @parameter type | what the value is, for example CUSTOMER, only A to Z and 0 to 9
  "! @parameter value | as the tool would show it, without leading zeros if the tool removes them
  "! @parameter name | readable name that the person sees together with the value
  METHODS hide
    IMPORTING type          TYPE ty_type
              value         TYPE string
              name          TYPE string OPTIONAL
    RETURNING VALUE(result) TYPE string
    RAISING   zcx_aib_tool.
  "! Real value of an input. A value that is no placeholder comes back as it is.
  "! @parameter type | type of the input, initial if it takes no placeholders
  "! @raising zcx_aib_tool | unknown placeholder or one of another type
  METHODS resolve
    IMPORTING type          TYPE ty_type OPTIONAL
              value         TYPE string
    RETURNING VALUE(result) TYPE string
    RAISING   zcx_aib_tool.
  METHODS has_placeholder
    IMPORTING text          TYPE string
    RETURNING VALUE(result) TYPE abap_bool.
  "! Replaces value and name in a text that goes to the model, but only as whole words
  METHODS hide_in_text
    IMPORTING text          TYPE string
              type          TYPE ty_type
              value         TYPE string
              name          TYPE string OPTIONAL
    RETURNING VALUE(result) TYPE string
    RAISING   zcx_aib_tool.
  "! Text for the person. Placeholders inside links stay, a prepared link could carry the values away.
  METHODS reveal
    IMPORTING text          TYPE string
    RETURNING VALUE(result) TYPE string.
  "! JSON for the audit
  METHODS reveal_json
    IMPORTING json          TYPE string
    RETURNING VALUE(result) TYPE string.
ENDINTERFACE.
