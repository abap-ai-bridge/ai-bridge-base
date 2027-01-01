"! Customizing requests with the released API of SAP. The only place that knows this API.
CLASS zcl_aib_transport DEFINITION PUBLIC FINAL CREATE PRIVATE.
  PUBLIC SECTION.
    INTERFACES zif_aib_transport.
    "! Message for changes that are saved although IS_ALLOWED is false
    CLASS-METHODS not_recorded RETURNING VALUE(result) TYPE string.
    "! The API does not tell whether the client records at all: without automatic recording it does nothing
    CLASS-METHODS recorded
      IMPORTING request       TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS get RETURNING VALUE(result) TYPE REF TO zif_aib_transport.
    "! Only for unit tests: they must not write into a real request
    CLASS-METHODS inject IMPORTING double TYPE REF TO zif_aib_transport OPTIONAL.
  PRIVATE SECTION.
    CLASS-DATA instance TYPE REF TO zif_aib_transport.
    METHODS service
      IMPORTING table         TYPE zif_aib_transport=>ty_table
      RETURNING VALUE(result) TYPE REF TO if_bcfg_cd_transport_service
      RAISING   zcx_aib_tool.
    METHODS choose_request
      IMPORTING manager       TYPE REF TO if_bcfg_cd_transport_manager
      RETURNING VALUE(result) TYPE if_bcfg_cd_transport_manager=>ty_transport_request
      RAISING   cx_bcfg_transport_request.
ENDCLASS.
CLASS zcl_aib_transport IMPLEMENTATION.
  METHOD not_recorded.
    result = `Not recorded in a transport request, because this client does not allow transports.`.
  ENDMETHOD.

  METHOD recorded.
    result = |Transport request { request } was used. Check it if this client does not record automatically.|.
  ENDMETHOD.

  METHOD get.
    IF instance IS NOT BOUND.
      instance = NEW zcl_aib_transport( ).
    ENDIF.
    result = instance.
  ENDMETHOD.

  METHOD inject.
    instance = double. " nothing: the real one comes back with the next GET
  ENDMETHOD.

  METHOD zif_aib_transport~is_editable.
    " The factory returns nothing for a table it does not accept. Then nobody may change it.
    DATA(customizing) = cl_bcfg_cd_reuse_api_factory=>get_cust_obj_service_instance(
      iv_objectname = CONV #( table )
      iv_objecttype = cl_bcfg_cd_reuse_api_factory=>simple_table ).
    result = xsdbool( customizing IS BOUND AND customizing->is_editable( ) = abap_true ).
  ENDMETHOD.

  METHOD zif_aib_transport~is_allowed.
    TRY.
        result = service( table )->is_transport_allowed( ).
      CATCH zcx_aib_tool.
        result = abap_false.
    ENDTRY.
  ENDMETHOD.

  METHOD zif_aib_transport~record.
    IF rows IS INITIAL.
      RETURN.
    ENDIF.
    DATA messages TYPE REF TO if_xco_messages.
    DATA(transport) = service( table ).
    TRY.
        DATA(manager) = transport->get_transport_request( ).
        DATA(request) = choose_request( manager ).
        manager->set_transport( request ).
        transport->get_transport_recorder( )->add_tabu_content(
          EXPORTING it_entries_to_be_recorded = rows
          IMPORTING eo_messages               = messages ).
      CATCH cx_bcfg_transport_request cx_bcfg_transport_recorder INTO DATA(error).
        " The exception only has a general text, the reason is in the messages
        DATA(text) = |{ table } was not recorded: { error->get_text( ) }|.
        IF messages IS BOUND.
          LOOP AT messages->value INTO DATA(message).
            text = |{ text } { message->get_text( ) }|.
          ENDLOOP.
        ENDIF.
        RAISE EXCEPTION NEW zcx_aib_tool( message = text previous = error ).
    ENDTRY.
    result = request.
  ENDMETHOD.

  METHOD choose_request.
    DATA(requests) = manager->get_open_requests( sy-uname ).
    SORT requests BY request DESCENDING.
    LOOP AT requests INTO DATA(open) WHERE type = if_bcfg_cd_transport_manager=>customizing.
      result = open-request.
      RETURN.
    ENDLOOP.
    " A request from SE10 is not accepted without the attribute SAP_CUS_TRANSPORT_CATEGORY, this one has it
    result = manager->create( 'AI Bridge: maintenance app' ).
  ENDMETHOD.

  METHOD service.
    result = cl_bcfg_cd_reuse_api_factory=>get_transport_service_instance(
      iv_objectname = CONV #( table )
      iv_objecttype = cl_bcfg_cd_reuse_api_factory=>simple_table ).
    IF result IS NOT BOUND.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |Table { table } cannot be transported.| ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.
