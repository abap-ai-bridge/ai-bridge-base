"! Placeholders in memory, for a caller that stays in one session until the answer is there
CLASS zcl_aib_vault DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_vault.
    "! Characters of a placeholder behind its type
    CONSTANTS suffix_length TYPE i VALUE 7.
    CLASS-METHODS check_type
      IMPORTING type TYPE zif_aib_vault=>ty_type
      RAISING   zcx_aib_tool.
  PRIVATE SECTION.
    "! No vowels, so that no words come out, and nothing that looks alike
    CONSTANTS alphabet TYPE string VALUE `BCDFGHJKLMNPQRSTVWXZ23456789`.
    TYPES:
      BEGIN OF ty_entry,
        placeholder TYPE string,
        type        TYPE zif_aib_vault=>ty_type,
        value       TYPE string,
        name        TYPE string,
      END OF ty_entry,
      BEGIN OF ty_index,
        type        TYPE zif_aib_vault=>ty_type,
        value       TYPE string,
        placeholder TYPE string,
      END OF ty_index.
    DATA entries TYPE HASHED TABLE OF ty_entry WITH UNIQUE KEY placeholder.
    DATA index TYPE HASHED TABLE OF ty_index WITH UNIQUE KEY type value.
    DATA random TYPE REF TO cl_abap_random_int.
    "! Not numbered: the order would say something, and number 1 of another conversation is somebody else
    METHODS new_placeholder
      IMPORTING type          TYPE zif_aib_vault=>ty_type
      RETURNING VALUE(result) TYPE string.
    METHODS replace_words
      IMPORTING text          TYPE string
                word          TYPE string
                with          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS is_word_character
      IMPORTING text          TYPE string
                position      TYPE i
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS replace_outside_links
      IMPORTING text          TYPE string
                placeholder   TYPE string
                with          TYPE string
      RETURNING VALUE(result) TYPE string.
    "! Does the part between two spaces around this position look like a link?
    METHODS is_in_link
      IMPORTING text          TYPE string
                position      TYPE i
      RETURNING VALUE(result) TYPE abap_bool.
ENDCLASS.
CLASS zcl_aib_vault IMPLEMENTATION.
  METHOD check_type.
    DATA text TYPE string.
    text = type.
    IF text IS INITIAL OR text CN `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789`.
      RAISE EXCEPTION TYPE zcx_aib_tool
        EXPORTING message = `Type of the placeholder: only A to Z and 0 to 9 are allowed, for example CUSTOMER.`.
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_vault~hide.
    DATA new_index TYPE ty_index.
    DATA entry TYPE ty_entry.
    FIELD-SYMBOLS <entry> TYPE ty_entry.
    IF value IS INITIAL.
      RETURN.
    ENDIF.
    check_type( type ).
    READ TABLE index INTO new_index WITH TABLE KEY type = type value = value.
    IF sy-subrc <> 0.
      entry-placeholder = new_placeholder( type ).
      entry-type = type.
      entry-value = value.
      INSERT entry INTO TABLE entries.
      new_index-type = type.
      new_index-value = value.
      new_index-placeholder = entry-placeholder.
      INSERT new_index INTO TABLE index.
    ENDIF.
    result = new_index-placeholder.
    IF name IS NOT INITIAL.
      READ TABLE entries ASSIGNING <entry> WITH TABLE KEY placeholder = result.
      <entry>-name = name.
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_vault~resolve.
    DATA entry TYPE ty_entry.
    READ TABLE entries INTO entry WITH TABLE KEY placeholder = value.
    IF sy-subrc = 0.
      IF entry-type <> type OR type IS INITIAL.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = |{ value } does not fit here, it stands for a value of type { entry-type }.|.
      ENDIF.
      result = entry-value.
      RETURN.
    ENDIF.
    " Otherwise a search for it would just find nothing, and the model would report that
    IF type IS NOT INITIAL AND value CP |{ type }_*|.
      RAISE EXCEPTION TYPE zcx_aib_tool
        EXPORTING message = |Unknown placeholder. Use one from a result of this conversation, exactly as it is written there.|.
    ENDIF.
    result = value.
  ENDMETHOD.

  METHOD zif_aib_vault~has_placeholder.
    DATA entry TYPE ty_entry.
    LOOP AT entries INTO entry.
      IF text CS entry-placeholder.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD zif_aib_vault~hide_in_text.
    DATA placeholder TYPE string.
    result = text.
    IF value IS INITIAL.
      RETURN.
    ENDIF.
    placeholder = zif_aib_vault~hide( type = type value = value name = name ).
    " The name first, it can contain the value
    IF name IS NOT INITIAL.
      result = replace_words( text = result word = name with = placeholder ).
    ENDIF.
    result = replace_words( text = result word = value with = placeholder ).
  ENDMETHOD.

  METHOD zif_aib_vault~reveal.
    DATA entry TYPE ty_entry.
    DATA real TYPE string.
    DATA escaped TYPE string.
    result = text.
    LOOP AT entries INTO entry.
      real = entry-value.
      IF entry-name IS NOT INITIAL.
        real = |{ entry-name } ({ entry-value })|.
      ENDIF.
      result = replace_outside_links( text = result placeholder = entry-placeholder with = real ).
      " Models like to escape the underscore in Markdown
      escaped = replace( val = entry-placeholder sub = `_` with = `\_` ).
      result = replace_outside_links( text = result placeholder = escaped with = real ).
    ENDLOOP.
  ENDMETHOD.

  METHOD zif_aib_vault~reveal_json.
    DATA entry TYPE ty_entry.
    DATA quoted TYPE string.
    result = json.
    LOOP AT entries INTO entry.
      quoted = zcl_aib_json=>quote( entry-value ).
      result = replace( val  = result
                        sub  = entry-placeholder
                        with = substring( val = quoted off = 1 len = strlen( quoted ) - 2 )
                        occ  = 0 ).
    ENDLOOP.
  ENDMETHOD.

  METHOD new_placeholder.
    DATA suffix TYPE string.
    DATA position TYPE i.
    DATA is_taken TYPE abap_bool.
    DATA entry TYPE ty_entry.
    IF random IS NOT BOUND.
      random = cl_abap_random_int=>create( seed = cl_abap_random=>seed( ) min = 0 max = strlen( alphabet ) - 1 ).
    ENDIF.
    DO.
      CLEAR suffix.
      DO suffix_length - 1 TIMES.
        position = random->get_next( ).
        suffix = suffix && substring( val = alphabet off = position len = 1 ).
      ENDDO.
      " Unique for all types: then no placeholder is a part of another one
      is_taken = abap_false.
      LOOP AT entries INTO entry.
        IF entry-placeholder CP |*_{ suffix }|.
          is_taken = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF is_taken = abap_false.
        result = |{ type }_{ suffix }|.
        RETURN.
      ENDIF.
    ENDDO.
  ENDMETHOD.

  METHOD replace_words.
    DATA rest TYPE string.
    DATA position TYPE i.
    DATA after TYPE i.
    rest = text.
    DO.
      position = find( val = rest sub = word case = abap_false ).
      IF position < 0.
        EXIT.
      ENDIF.
      after = position + strlen( word ).
      IF is_word_character( text = result && substring( val = rest len = position )
                            position = strlen( result ) + position - 1 ) = abap_true
          OR is_word_character( text = rest position = after ) = abap_true.
        result = result && substring( val = rest len = after ).
      ELSE.
        result = result && substring( val = rest len = position ) && with.
      ENDIF.
      rest = substring( val = rest off = after ).
    ENDDO.
    result = result && rest.
  ENDMETHOD.

  METHOD is_word_character.
    DATA character TYPE string.
    IF position < 0 OR position >= strlen( text ).
      RETURN.
    ENDIF.
    character = substring( val = text off = position len = 1 ).
    " Letters are what has an upper and a lower case
    result = boolc( character CO `0123456789_` OR to_upper( character ) <> to_lower( character ) ).
  ENDMETHOD.

  METHOD replace_outside_links.
    DATA offset TYPE i.
    DATA position TYPE i.
    result = text.
    DO.
      IF offset >= strlen( result ).
        EXIT.
      ENDIF.
      position = find( val = result sub = placeholder off = offset ).
      IF position < 0.
        EXIT.
      ENDIF.
      IF is_in_link( text = result position = position ) = abap_true.
        offset = position + strlen( placeholder ).
      ELSE.
        result = replace( val = result off = position len = strlen( placeholder ) with = with ).
        offset = position + strlen( with ).
      ENDIF.
    ENDDO.
  ENDMETHOD.

  METHOD is_in_link.
    DATA spaces TYPE string.
    DATA start TYPE i.
    DATA end TYPE i.
    DATA word TYPE string.
    spaces = ` ` && cl_abap_char_utilities=>newline && cl_abap_char_utilities=>cr_lf && cl_abap_char_utilities=>horizontal_tab.
    start = position.
    WHILE start > 0.
      IF substring( val = text off = start - 1 len = 1 ) CO spaces.
        EXIT.
      ENDIF.
      start = start - 1.
    ENDWHILE.
    end = position.
    WHILE end < strlen( text ).
      IF substring( val = text off = end len = 1 ) CO spaces.
        EXIT.
      ENDIF.
      end = end + 1.
    ENDWHILE.
    word = substring( val = text off = start len = end - start ).
    result = boolc( word CS `//` OR word CS `www.` OR word CS `](` OR word CS `]:` OR word CS `href` OR word CS `src=` ).
  ENDMETHOD.
ENDCLASS.
