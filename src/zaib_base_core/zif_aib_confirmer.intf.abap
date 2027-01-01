"! Internal: remembers which question a person was asked before a change. Only writes, the commit is done by ZIF_AIB_TX.
INTERFACE zif_aib_confirmer PUBLIC.
  TYPES:
    "! What the answer is valid for. Another call, or the same call after the data in the question has changed, needs a new one.
    BEGIN OF ty_subject,
      access_id TYPE string,
      tool      TYPE string,
      args_json TYPE string,
      question  TYPE string,
    END OF ty_subject.
  "! Remembers the question for the current user
  METHODS ask
    IMPORTING subject       TYPE ty_subject
    RETURNING VALUE(result) TYPE string
    RAISING   cx_uuid_error cx_abap_message_digest.
  "! Uses up the question, so that one answer never counts twice
  "! @parameter result | the current user was asked exactly this, and the time for the answer is not over
  METHODS take
    IMPORTING question_id   TYPE string
              subject       TYPE ty_subject
    RETURNING VALUE(result) TYPE abap_bool
    RAISING   cx_abap_message_digest.
ENDINTERFACE.
