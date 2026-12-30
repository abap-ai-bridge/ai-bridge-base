"! Shared rules of the maintenance app
CLASS zcl_aib_admin DEFINITION PUBLIC ABSTRACT FINAL.
  PUBLIC SECTION.
    "! ZAIB_TOOL with activity 02. Without a toolset: is there any toolset the user may maintain?
    CLASS-METHODS may_maintain
      IMPORTING toolset       TYPE zaib_toolset-toolset OPTIONAL
      RETURNING VALUE(result) TYPE abap_bool.
    CLASS-METHODS not_allowed
      IMPORTING toolset       TYPE zaib_toolset-toolset
      RETURNING VALUE(result) TYPE string.
    "! A view without access control shows all rows to every user. #MANDATORY makes the system refuse
    "! to read such a view, #CHECK does not. Tables have no annotation, so this also keeps them out.
    CLASS-METHODS is_protected
      IMPORTING view          TYPE zaib_tool-source
      RETURNING VALUE(result) TYPE abap_bool.
ENDCLASS.
CLASS zcl_aib_admin IMPLEMENTATION.
  METHOD may_maintain.
    IF toolset IS INITIAL.
      AUTHORITY-CHECK OBJECT 'ZAIB_TOOL'
        ID 'ZAIB_TSET' DUMMY
        ID 'ZAIB_TNAM' DUMMY
        ID 'ACTVT'     FIELD '02'.
    ELSE.
      AUTHORITY-CHECK OBJECT 'ZAIB_TOOL'
        ID 'ZAIB_TSET' FIELD toolset
        ID 'ZAIB_TNAM' DUMMY
        ID 'ACTVT'     FIELD '02'.
    ENDIF.
    result = xsdbool( sy-subrc = 0 ).
  ENDMETHOD.

  METHOD not_allowed.
    result = |You may not maintain toolset { toolset }.|.
  ENDMETHOD.

  METHOD is_protected.
    DATA value TYPE string.
    IF view IS INITIAL.
      RETURN.
    ENDIF.
    TRY.
        DATA(annotation) = xco_cp_cds=>annotations->direct->of( xco_cp_cds=>entity( to_upper( view ) )
          )->pick( 'ACCESSCONTROL.AUTHORIZATIONCHECK' ).
        IF annotation IS BOUND.
          annotation->get_value( )->write_to( REF #( value ) ).
        ENDIF.
      CATCH cx_root.
        " Not a CDS entity
        CLEAR value.
    ENDTRY.
    result = xsdbool( value CS 'MANDATORY' ).
  ENDMETHOD.
ENDCLASS.
