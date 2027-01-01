"! The rules of the invoice check. They only see the rows handed over, so they can be tested without a database.
CLASS lcl_invoice_rules DEFINITION FINAL.
  PUBLIC SECTION.
    CONSTANTS:
      "! A higher price is accepted up to this limit
      price_tolerance_percent TYPE i VALUE 2,
      BEGIN OF rule,
        purchase_order TYPE string VALUE `PURCHASE_ORDER`,
        currency       TYPE string VALUE `CURRENCY`,
        price          TYPE string VALUE `PRICE`,
        quantity       TYPE string VALUE `QUANTITY`,
      END OF rule.
    TYPES:
      ty_price TYPE p LENGTH 12 DECIMALS 3,
      BEGIN OF ty_invoice_item,
        invoice           TYPE zaib_demo_inv-invoice,
        item              TYPE zaib_demo_inv-item,
        supplier          TYPE zaib_demo_inv-supplier,
        purchaseorder     TYPE zaib_demo_inv-purchase_order,
        purchaseorderitem TYPE zaib_demo_inv-purchase_order_item,
        quantity          TYPE i,
        netprice          TYPE ty_price,
        currency          TYPE zaib_demo_inv-currency,
      END OF ty_invoice_item,
      tt_invoice_item TYPE STANDARD TABLE OF ty_invoice_item WITH EMPTY KEY,
      BEGIN OF ty_purchase,
        purchaseorder    TYPE zaib_demo_purch-purchase_order,
        item             TYPE zaib_demo_purch-item,
        receivedquantity TYPE i,
        netprice         TYPE ty_price,
        currency         TYPE zaib_demo_purch-currency,
      END OF ty_purchase,
      tt_purchase TYPE STANDARD TABLE OF ty_purchase WITH EMPTY KEY,
      BEGIN OF ty_finding,
        item        TYPE zaib_demo_inv-item,
        rule        TYPE string,
        expected    TYPE string,
        actual      TYPE string,
        explanation TYPE string,
      END OF ty_finding,
      tt_finding TYPE STANDARD TABLE OF ty_finding WITH EMPTY KEY.
    "! @parameter items | all items of the invoice to check
    "! @parameter purchases | the purchase order items they refer to
    "! @parameter all_items | items of all invoices for these purchase orders, to find what was invoiced before
    "! @parameter result | empty if everything is right
    METHODS check
      IMPORTING items         TYPE tt_invoice_item
                purchases     TYPE tt_purchase
                all_items     TYPE tt_invoice_item
      RETURNING VALUE(result) TYPE tt_finding.
    "! Without leading zeros
    CLASS-METHODS number
      IMPORTING value         TYPE csequence
      RETURNING VALUE(result) TYPE string.
  PRIVATE SECTION.
    METHODS check_price
      IMPORTING item     TYPE ty_invoice_item
                purchase TYPE ty_purchase
      CHANGING  findings TYPE tt_finding.
    METHODS check_quantity
      IMPORTING item      TYPE ty_invoice_item
                purchase  TYPE ty_purchase
                all_items TYPE tt_invoice_item
      CHANGING  findings  TYPE tt_finding.
ENDCLASS.
CLASS lcl_invoice_rules IMPLEMENTATION.
  METHOD check.
    LOOP AT items INTO DATA(item).
      READ TABLE purchases INTO DATA(purchase) WITH KEY purchaseorder = item-purchaseorder
                                                        item          = item-purchaseorderitem.
      IF sy-subrc <> 0.
        " Do not tell whether it does not exist or the user may not see it
        APPEND VALUE #( item        = item-item
                        rule        = rule-purchase_order
                        expected    = `an existing purchase order item`
                        actual      = |{ number( item-purchaseorder ) } item { number( item-purchaseorderitem ) }|
                        explanation = |Purchase order { number( item-purchaseorder ) } item |
                                   && |{ number( item-purchaseorderitem ) } was not found, |
                                   && `so price and quantity cannot be compared.` ) TO result.
        CONTINUE.
      ENDIF.
      check_price( EXPORTING item = item purchase = purchase CHANGING findings = result ).
      check_quantity( EXPORTING item = item purchase = purchase all_items = all_items CHANGING findings = result ).
    ENDLOOP.
  ENDMETHOD.

  METHOD check_price.
    DATA limit TYPE ty_price.
    DATA difference TYPE ty_price.
    IF item-currency <> purchase-currency.
      APPEND VALUE #( item        = item-item
                      rule        = rule-currency
                      expected    = |{ purchase-currency }|
                      actual      = |{ item-currency }|
                      explanation = |The invoice is in { item-currency }, the purchase order in { purchase-currency }. |
                                 && `The prices cannot be compared.` ) TO findings.
      RETURN.
    ENDIF.
    limit = purchase-netprice * ( 100 + price_tolerance_percent ) / 100.
    IF item-netprice <= limit.
      RETURN.
    ENDIF.
    difference = ( item-netprice - purchase-netprice ) * item-quantity.
    APPEND VALUE #( item        = item-item
                    rule        = rule-price
                    expected    = |{ purchase-netprice DECIMALS = 2 } { purchase-currency }|
                    actual      = |{ item-netprice DECIMALS = 2 } { item-currency }|
                    explanation = |The invoice charges { item-netprice DECIMALS = 2 } { item-currency } per piece, |
                               && |the purchase order says { purchase-netprice DECIMALS = 2 } { purchase-currency }. |
                               && |Up to { price_tolerance_percent } percent more would be accepted. |
                               && |For { item-quantity } pieces the difference is |
                               && |{ difference DECIMALS = 2 } { item-currency }.| ) TO findings.
  ENDMETHOD.

  METHOD check_quantity.
    DATA invoiced_before TYPE i.
    DATA earlier_invoices TYPE string_table.
    DATA can_be_invoiced TYPE i.
    LOOP AT all_items INTO DATA(other) WHERE purchaseorder = item-purchaseorder
                                         AND purchaseorderitem = item-purchaseorderitem.
      IF other-invoice > item-invoice OR ( other-invoice = item-invoice AND other-item >= item-item ).
        CONTINUE.
      ENDIF.
      invoiced_before = invoiced_before + other-quantity.
      DATA(name) = |{ number( other-invoice ) } item { number( other-item ) }|.
      APPEND name TO earlier_invoices.
    ENDLOOP.
    can_be_invoiced = nmax( val1 = 0 val2 = purchase-receivedquantity - invoiced_before ).
    IF item-quantity <= can_be_invoiced.
      RETURN.
    ENDIF.
    DATA(explanation) = |{ purchase-receivedquantity } pieces were received|.
    IF invoiced_before > 0.
      explanation = |{ explanation } and { invoiced_before } pieces were already charged by invoice |
                 && concat_lines_of( table = earlier_invoices sep = `, ` ).
    ENDIF.
    explanation = |{ explanation }, so { can_be_invoiced } pieces can be charged. |
               && |This invoice charges { item-quantity }, that is { item-quantity - can_be_invoiced } too many.|.
    IF can_be_invoiced = 0 AND invoiced_before > 0.
      explanation = |{ explanation } The same delivery was probably invoiced twice.|.
    ENDIF.
    APPEND VALUE #( item        = item-item
                    rule        = rule-quantity
                    expected    = |{ can_be_invoiced }|
                    actual      = |{ item-quantity }|
                    explanation = explanation ) TO findings.
  ENDMETHOD.

  METHOD number.
    result = shift_left( val = condense( CONV string( value ) ) sub = `0` ).
  ENDMETHOD.
ENDCLASS.

"! Compares a supplier invoice with purchase order and goods receipt. Only reads, it blocks and posts nothing.
"! ABAP decides, the model only explains the findings. Reads through views with DCL, so the user
"! gets only invoices of their plants.
CLASS lcl_invoice_check DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
  PRIVATE SECTION.
    METHODS read_invoice_number
      IMPORTING args_json     TYPE string
      RETURNING VALUE(result) TYPE zaib_demo_inv-invoice
      RAISING   zcx_aib_tool.
    METHODS to_json
      IMPORTING items         TYPE lcl_invoice_rules=>tt_invoice_item
                findings      TYPE lcl_invoice_rules=>tt_finding
      RETURNING VALUE(result) TYPE string.
ENDCLASS.
CLASS lcl_invoice_check IMPLEMENTATION.
  METHOD zif_aib_tool~get_definition.
    result-activity = zif_aib_tool=>activity_read.
    result-input_schema =
      `{"type":"object","additionalProperties":false,"required":["invoice"],"properties":{` &&
      `"invoice":{"type":"string","minLength":1,"maxLength":10,"description":"Number of the supplier invoice"}}}`.
    result-output_schema =
      `{"type":"object","required":["invoice","supplier","passed","checkedItems","findings"],"properties":{` &&
      `"invoice":{"type":"string"},"supplier":{"type":"string"},` &&
      `"passed":{"type":"boolean","description":"true: no rule is violated"},` &&
      `"checkedItems":{"type":"integer","description":"Number of checked invoice items"},` &&
      `"findings":{"type":"array","description":"One entry per violated rule, empty if the invoice passed",` &&
      `"items":{"type":"object","properties":{` &&
      `"item":{"type":"string","description":"Item of the invoice"},` &&
      `"rule":{"type":"string","description":"PURCHASE_ORDER not found, CURRENCY differs, ` &&
      `PRICE above the purchase order, QUANTITY above what was received and not yet charged"},` &&
      `"expected":{"type":"string"},"actual":{"type":"string"},` &&
      `"explanation":{"type":"string","description":"The reason in plain language with all numbers"}}}}}}`.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA items TYPE lcl_invoice_rules=>tt_invoice_item.
    DATA all_items TYPE lcl_invoice_rules=>tt_invoice_item.
    DATA purchases TYPE lcl_invoice_rules=>tt_purchase.
    DATA(invoice) = read_invoice_number( request-args_json ).
    SELECT FROM ZC_AIB_DemoInvoice
      FIELDS Invoice, Item, Supplier, PurchaseOrder, PurchaseOrderItem, Quantity, NetPrice, Currency
      WHERE Invoice = @invoice
      ORDER BY Item
      INTO CORRESPONDING FIELDS OF TABLE @items.
    IF items IS INITIAL.
      " The same text for an invoice that the user may not see
      RAISE EXCEPTION NEW zcx_aib_tool( message = |Invoice { lcl_invoice_rules=>number( invoice ) } was not found.| ).
    ENDIF.
    SELECT FROM ZC_AIB_DemoInvoice
      FIELDS Invoice, Item, Supplier, PurchaseOrder, PurchaseOrderItem, Quantity, NetPrice, Currency
      FOR ALL ENTRIES IN @items
      WHERE PurchaseOrder = @items-purchaseorder AND PurchaseOrderItem = @items-purchaseorderitem
      INTO CORRESPONDING FIELDS OF TABLE @all_items.
    SORT all_items BY invoice item.
    SELECT FROM ZC_AIB_DemoPurchase
      FIELDS PurchaseOrder, Item, ReceivedQuantity, NetPrice, Currency
      FOR ALL ENTRIES IN @items
      WHERE PurchaseOrder = @items-purchaseorder AND Item = @items-purchaseorderitem
      INTO CORRESPONDING FIELDS OF TABLE @purchases.
    result-json = to_json( items    = items
                           findings = NEW lcl_invoice_rules( )->check( items     = items
                                                                       purchases = purchases
                                                                       all_items = all_items ) ).
    result-row_count = 1.
  ENDMETHOD.

  METHOD read_invoice_number.
    TRY.
        DATA(value) = zcl_aib_json=>parse_string( args_json )->child( name = `invoice` )-value.
      CATCH zcx_aib_json INTO DATA(error).
        RAISE EXCEPTION NEW zcx_aib_tool( message = `The input is not a valid JSON object.` previous = error ).
    ENDTRY.
    IF value IS INITIAL OR strlen( value ) > 10.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `invoice: 1 to 10 characters expected.` ).
    ENDIF.
    IF value CO `0123456789`.
      value = repeat( val = `0` occ = 10 - strlen( value ) ) && value.
    ENDIF.
    result = value.
  ENDMETHOD.

  METHOD to_json.
    DATA entries TYPE string_table.
    LOOP AT findings INTO DATA(finding).
      APPEND |\{"item":{ zcl_aib_json=>quote( lcl_invoice_rules=>number( finding-item ) ) },|
          && |"rule":{ zcl_aib_json=>quote( finding-rule ) },|
          && |"expected":{ zcl_aib_json=>quote( finding-expected ) },|
          && |"actual":{ zcl_aib_json=>quote( finding-actual ) },|
          && |"explanation":{ zcl_aib_json=>quote( finding-explanation ) }\}| TO entries.
    ENDLOOP.
    READ TABLE items INTO DATA(first) INDEX 1.
    result = |\{"invoice":{ zcl_aib_json=>quote( lcl_invoice_rules=>number( first-invoice ) ) },|
          && |"supplier":{ zcl_aib_json=>quote( lcl_invoice_rules=>number( first-supplier ) ) },|
          && |"passed":{ COND string( WHEN findings IS INITIAL THEN `true` ELSE `false` ) },|
          && |"checkedItems":{ lines( items ) },|
          && |"findings":[{ concat_lines_of( table = entries sep = `,` ) }]\}|.
  ENDMETHOD.
ENDCLASS.
