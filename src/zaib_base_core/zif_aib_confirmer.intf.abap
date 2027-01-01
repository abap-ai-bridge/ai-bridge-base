"! Internal: remembers which question a person was asked before a change. Only writes, the commit is done by ZIF_AIB_TX.
INTERFACE zif_aib_confirmer PUBLIC.
  CONSTANTS:
    "! Of a question that is answered on a page in SAP. Initial: it is answered in the client.
    BEGIN OF approval_state,
      open     TYPE c LENGTH 1 VALUE 'O',
      agreed   TYPE c LENGTH 1 VALUE 'A',
      declined TYPE c LENGTH 1 VALUE 'D',
    END OF approval_state.
  TYPES:
    BEGIN OF ty_approval,
      question_id TYPE string,
      state       TYPE c LENGTH 1, " APPROVAL_STATE
    END OF ty_approval,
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
  "! For questions that are answered on a page in SAP: what has the current user answered? Asks if that has not happened yet.
  "! An answer is used up with this, an open question stays.
  "! @parameter withdraw | the person does not want to open the page
  METHODS approval
    IMPORTING subject       TYPE ty_subject
              withdraw      TYPE abap_bool DEFAULT abap_false
    RETURNING VALUE(result) TYPE ty_approval
    RAISING   cx_uuid_error cx_abap_message_digest.
ENDINTERFACE.
