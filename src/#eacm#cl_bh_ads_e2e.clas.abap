CLASS /eacm/cl_bh_ads_e2e DEFINITION
  PUBLIC FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    CONSTANTS c_pdf_magic TYPE xstring VALUE '25504446'.

    METHODS dump_exception
      IMPORTING
        io_out TYPE REF TO if_oo_adt_classrun_out
        ix_ex  TYPE REF TO cx_root.
ENDCLASS.



CLASS /EACM/CL_BH_ADS_E2E IMPLEMENTATION.


  METHOD dump_exception.
    DATA(lx) = ix_ex.
    DATA lv_level TYPE i VALUE 0.
    WHILE lx IS BOUND AND lv_level < 10.
      lv_level = lv_level + 1.
      DATA(lv_cls) = cl_abap_typedescr=>describe_by_object_ref( lx )->get_relative_name( ).
      io_out->write( |  [{ lv_level }] { lv_cls }| ).
      io_out->write( |      text    : { lx->get_text( ) }| ).
      io_out->write( |      longtext: { lx->get_longtext( ) }| ).
      lx = lx->previous.
    ENDWHILE.
  ENDMETHOD.


  METHOD if_oo_adt_classrun~main.

    DATA ls_request TYPE /eacm/cl_rpriepprv_data=>ty_rie_request.
    DATA ls_input   TYPE /eacm/cl_rpriepprv_data=>ty_riep_action_input.
    DATA lt_detail  TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lt_summary TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lt_pdf     TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lv_pdf     TYPE xstring.

    out->write( '=== REAL end-to-end render test (v7) ===' ).

    " ---- S1: seed - one real row, to build a narrow filter
    out->write( '--- S1: seed row from /EACM/I_RPRIEPPRV' ).
    SELECT Bukrs, Fkdat, Vkorg, Vbeln
      FROM /eacm/i_rpriepprv
      INTO TABLE @DATA(lt_seed)
      UP TO 1 ROWS.

    IF lt_seed IS INITIAL.
      out->write( 'S1: no data at all in /EACM/I_RPRIEPPRV - cannot run a real render' ).
      RETURN.
    ENDIF.

    DATA(ls_seed) = lt_seed[ 1 ].
    out->write( |S1: bukrs={ ls_seed-Bukrs } fkdat={ ls_seed-Fkdat } vkorg={ ls_seed-Vkorg } vbeln={ ls_seed-Vbeln }| ).

    " ---- S2: narrow request - single company / date / document
    ls_request-detail              = abap_false.
    ls_request-print_with_due_date = abap_false.
    ls_request-r_bukrs = VALUE #( ( sign = 'I' option = 'EQ' low = ls_seed-Bukrs ) ).
    ls_request-r_fkdat = VALUE #( ( sign = 'I' option = 'EQ' low = ls_seed-Fkdat ) ).
    ls_request-r_vbeln = VALUE #( ( sign = 'I' option = 'EQ' low = ls_seed-Vbeln ) ).

    out->write( '--- S2: get_data with narrow filter' ).
    TRY.
        /eacm/cl_rpriepprv_data=>get_data(
          EXPORTING is_request = ls_request
          IMPORTING et_detail  = lt_detail
                    et_summary = lt_summary ).
      CATCH cx_root INTO DATA(lx_data).
        out->write( 'S2: FAILED' ).
        dump_exception( io_out = out ix_ex = lx_data ).
        RETURN.
    ENDTRY.
    out->write( |S2: detail rows { lines( lt_detail ) }, summary rows { lines( lt_summary ) }| ).

    lt_pdf = lt_summary.
    IF lt_pdf IS INITIAL.
      out->write( 'S2: summary empty - nothing to render' ).
      RETURN.
    ENDIF.

    " ---- S3: header fields, exactly as CL_RPRIEPPRV_PDF_QRY does it
    READ TABLE lt_pdf ASSIGNING FIELD-SYMBOL(<ls_first>) INDEX 1.
    ls_input-CompanyCodeFrom     = <ls_first>-bukrs.
    ls_input-BillingDateFrom     = <ls_first>-fkdat.
    ls_input-SalesOrgFrom        = <ls_first>-vkorg.
    ls_input-CommissionClassFrom = <ls_first>-zclpr.
    ls_input-AgentFrom           = <ls_first>-zcdaz.
    ls_input-SalesDocumentFrom   = <ls_first>-vbeln.
    ls_input-PayerFrom           = <ls_first>-kunrg.
    ls_input-MaxDueDateFrom      = <ls_first>-zutmx.
    ls_input-PostingDateFrom     = <ls_first>-budat.
    ls_input-DetailPrint         = abap_false.
    ls_input-PrintWithDueDate    = abap_false.

    " ---- S4: the real render, with real data and the real XML builder
    out->write( |--- S4: get_pdf_from_data with { lines( lt_pdf ) } row(s)| ).
    TRY.
        lv_pdf = /eacm/cl_rpriepprv_form=>get_pdf_from_data(
                   is_action_input = ls_input
                   it_riepilogo    = lt_pdf ).
      CATCH cx_root INTO DATA(lx_render).
        out->write( 'RESULT: FAILED - real-data render did not succeed' ).
        dump_exception( io_out = out ix_ex = lx_render ).
        RETURN.
    ENDTRY.

    out->write( |S4: returned { xstrlen( lv_pdf ) } byte(s)| ).
    IF xstrlen( lv_pdf ) >= 4 AND lv_pdf(4) = c_pdf_magic.
      out->write( 'RESULT: OK - ADS RETURNED A VALID PDF ON REAL DATA' ).
    ELSEIF lv_pdf IS INITIAL.
      out->write( 'RESULT: FAILED - empty xstring' ).
    ELSE.
      out->write( 'RESULT: SUSPECT - payload without %PDF header' ).
    ENDIF.

    out->write( '=== end ===' ).

  ENDMETHOD.
ENDCLASS.
