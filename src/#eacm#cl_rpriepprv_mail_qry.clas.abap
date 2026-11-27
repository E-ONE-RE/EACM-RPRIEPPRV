CLASS /eacm/cl_rpriepprv_mail_qry DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES if_rap_query_provider.
  PROTECTED SECTION.
    TYPES:
      BEGIN OF ty_result,
        agentcode     TYPE /eacm/zcdaz,
        agentname     TYPE /eacm/zname1_gp,
        statuscode    TYPE /eacm/zstre,
        logmessage    TYPE string,
        processedobj  TYPE i,
      END OF ty_result.
  PRIVATE SECTION.
    CLASS-METHODS set_response
      IMPORTING
        io_request  TYPE REF TO if_rap_query_request
        io_response TYPE REF TO if_rap_query_response
        it_result   TYPE ANY TABLE.
ENDCLASS.



CLASS /EACM/CL_RPRIEPPRV_MAIL_QRY IMPLEMENTATION.


  METHOD if_rap_query_provider~select.
**********************************************************************
*** Classe per la generazione PDF ed invio mail per agente
*** Attualmente non utilizzata -> servizio HTTP /EACM/RPRIEPPRV_HTTP_HDL
**********************************************************************

    " Mappa veloce del metodo:
    " 1) legge i filtri OData del List Report
    " 2) li traduce in request backend
    " 3) legge il dataset reale
    " 4) splitta il dataset per singolo codice agente
    " 5) per ogni agente chiama la classe form che restituisce il PDF
    " 6) il PDF generato viene inviato via mail all'agente
    " Questa custom entity non espone dati business "navigabili":
    " restituisce solo il log degli errori di elaborazione.
    TYPES:
      BEGIN OF ty_mailaddr,
         zcdaz       TYPE /eacm/zpraa-zcdaz,
         name1       TYPE /eacm/zpraa-name1,
         mailaddress TYPE /eacm/zpraa-mailaddress,
      END OF ty_mailaddr.

    DATA lt_result TYPE STANDARD TABLE OF ty_result WITH EMPTY KEY.
    DATA lt_ranges TYPE if_rap_query_filter=>tt_name_range_pairs.
    DATA ls_request TYPE /eacm/cl_rpriepprv_data=>ty_rie_request.
    DATA ls_input TYPE /eacm/cl_rpriepprv_data=>ty_riep_action_input.
    DATA lt_detail TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lt_summary TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lt_pdf_data TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lt_pdf_age TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lv_pdf TYPE xstring.
    DATA lv_name TYPE string.
    DATA lv_use_direct_filters TYPE abap_bool.
    DATA lv_file_name TYPE string.
    DATA lv_period TYPE /eacm/zamco.
    DATA lv_scope TYPE string.
    DATA tb_agent TYPE RANGE OF /eacm/zcdaz.
    DATA ls_agent LIKE LINE OF tb_agent.
    DATA l_sender TYPE /eacm/address.
    DATA l_receiver TYPE /eacm/address.
    DATA l_title TYPE /eacm/subject.
    DATA lt_body TYPE TABLE OF string.
    DATA ls_body LIKE LINE OF lt_body.
    DATA tb_maddr TYPE TABLE OF ty_mailaddr.
    DATA ls_maddr TYPE ty_mailaddr.
    DATA l_returncode TYPE i.
    DATA l_logmessage TYPE string.

    FIELD-SYMBOLS:
      <range_pair> LIKE LINE OF lt_ranges,
      <first_row>  TYPE /eacm/cl_rpriepprv_data=>ty_rie_detail,
      <result_row> TYPE ty_result.

**********************************************************************
**********************************************************************
    APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
    IF sy-langu EQ 'I'.
      <result_row>-logmessage = 'Funzionalità attualmente non attiva'.
    ELSE.
      <result_row>-logmessage = 'Feature currently not active'.
    ENDIF.
    <result_row>-statuscode = 'E'.
    CALL METHOD set_response
      EXPORTING
        io_request  = io_request
        io_response = io_response
        it_result   = lt_result.
    RETURN.
**********************************************************************
**********************************************************************

    " Il frontend passa i filtri attivi del List Report:
    " qui il provider li traduce nella request backend e genera il PDF.
    TRY.
        lt_ranges = io_request->get_filter( )->get_as_ranges( ).
      CATCH cx_rap_query_filter_no_range INTO DATA(lx_excp).
        DATA(lv_extx) = lx_excp->get_text( ).
        DATA(lv_exlt) = lx_excp->get_longtext( ).
        CLEAR lt_ranges.
    ENDTRY.

    LOOP AT lt_ranges ASSIGNING <range_pair>.
      lv_name = <range_pair>-name.
      TRANSLATE lv_name TO UPPER CASE.

      READ TABLE <range_pair>-range ASSIGNING FIELD-SYMBOL(<range>) INDEX 1.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      CASE lv_name.
        WHEN 'DETAILPRINT'.
          ls_input-DetailPrint = COND abap_boolean(
            WHEN <range>-low = 'true' OR <range>-low = 'X' OR <range>-low = '1'
            THEN abap_true ELSE abap_false ).

        WHEN 'PRINTWITHDUEDATE'.
          ls_input-PrintWithDueDate = COND abap_boolean(
            WHEN <range>-low = 'true' OR <range>-low = 'X' OR <range>-low = '1'
            THEN abap_true ELSE abap_false ).

        WHEN 'BUKRS'.
          lv_use_direct_filters = abap_true.
          ls_input-CompanyCodeFrom = <range>-low.
          ls_input-CompanyCodeTo = COND #(
            WHEN <range>-high IS NOT INITIAL THEN <range>-high
            ELSE <range>-low ).
          LOOP AT <range_pair>-range ASSIGNING FIELD-SYMBOL(<range_bukrs>).
            APPEND VALUE #(
              sign   = <range_bukrs>-sign
              option = <range_bukrs>-option
              low    = <range_bukrs>-low
              high   = <range_bukrs>-high ) TO ls_request-r_bukrs.
          ENDLOOP.

        WHEN 'FKDAT'.
          lv_use_direct_filters = abap_true.
          ls_input-BillingDateFrom = <range>-low.
          ls_input-BillingDateTo = COND #(
            WHEN <range>-high IS NOT INITIAL THEN <range>-high
            ELSE <range>-low ).
          LOOP AT <range_pair>-range ASSIGNING FIELD-SYMBOL(<range_fkdat>).
            APPEND VALUE #(
              sign   = <range_fkdat>-sign
              option = <range_fkdat>-option
              low    = <range_fkdat>-low
              high   = <range_fkdat>-high ) TO ls_request-r_fkdat.
          ENDLOOP.

        WHEN 'VKORG'.
          lv_use_direct_filters = abap_true.
          ls_input-SalesOrgFrom = <range>-low.
          ls_input-SalesOrgTo = COND #(
            WHEN <range>-high IS NOT INITIAL THEN <range>-high
            ELSE <range>-low ).
          LOOP AT <range_pair>-range ASSIGNING FIELD-SYMBOL(<range_vkorg>).
            APPEND VALUE #(
              sign   = <range_vkorg>-sign
              option = <range_vkorg>-option
              low    = <range_vkorg>-low
              high   = <range_vkorg>-high ) TO ls_request-r_vkorg.
          ENDLOOP.

        WHEN 'ZCLPR'.
          lv_use_direct_filters = abap_true.
          ls_input-CommissionClassFrom = <range>-low.
          ls_input-CommissionClassTo = COND #(
            WHEN <range>-high IS NOT INITIAL THEN <range>-high
            ELSE <range>-low ).
          LOOP AT <range_pair>-range ASSIGNING FIELD-SYMBOL(<range_zclpr>).
            APPEND VALUE #(
              sign   = <range_zclpr>-sign
              option = <range_zclpr>-option
              low    = <range_zclpr>-low
              high   = <range_zclpr>-high ) TO ls_request-r_zclpr.
          ENDLOOP.

        WHEN 'ZCDAZ'.
          lv_use_direct_filters = abap_true.
          ls_input-AgentFrom = <range>-low.
          ls_input-AgentTo = COND #(
            WHEN <range>-high IS NOT INITIAL THEN <range>-high
            ELSE <range>-low ).
          LOOP AT <range_pair>-range ASSIGNING FIELD-SYMBOL(<range_zcdaz>).
            APPEND VALUE #(
              sign   = <range_zcdaz>-sign
              option = <range_zcdaz>-option
              low    = <range_zcdaz>-low
              high   = <range_zcdaz>-high ) TO ls_request-r_zcdaz.
          ENDLOOP.

        WHEN 'VBELN'.
          lv_use_direct_filters = abap_true.
          ls_input-SalesDocumentFrom = <range>-low.
          ls_input-SalesDocumentTo = COND #(
            WHEN <range>-high IS NOT INITIAL THEN <range>-high
            ELSE <range>-low ).
          LOOP AT <range_pair>-range ASSIGNING FIELD-SYMBOL(<range_vbeln>).
            APPEND VALUE #(
              sign   = <range_vbeln>-sign
              option = <range_vbeln>-option
              low    = <range_vbeln>-low
              high   = <range_vbeln>-high ) TO ls_request-r_vbeln.
          ENDLOOP.

        WHEN 'KUNRG'.
          lv_use_direct_filters = abap_true.
          ls_input-PayerFrom = <range>-low.
          ls_input-PayerTo = COND #(
            WHEN <range>-high IS NOT INITIAL THEN <range>-high
            ELSE <range>-low ).
          LOOP AT <range_pair>-range ASSIGNING FIELD-SYMBOL(<range_kunrg>).
            APPEND VALUE #(
              sign   = <range_kunrg>-sign
              option = <range_kunrg>-option
              low    = <range_kunrg>-low
              high   = <range_kunrg>-high ) TO ls_request-r_kunrg.
          ENDLOOP.

        WHEN 'ZUTMX'.
          lv_use_direct_filters = abap_true.
          ls_input-MaxDueDateFrom = <range>-low.
          ls_input-MaxDueDateTo = COND #(
            WHEN <range>-high IS NOT INITIAL THEN <range>-high
            ELSE <range>-low ).
          LOOP AT <range_pair>-range ASSIGNING FIELD-SYMBOL(<range_zutmx>).
            APPEND VALUE #(
              sign   = <range_zutmx>-sign
              option = <range_zutmx>-option
              low    = <range_zutmx>-low
              high   = <range_zutmx>-high ) TO ls_request-r_zutmx.
          ENDLOOP.

        WHEN 'BUDAT'.
          lv_use_direct_filters = abap_true.
          ls_input-PostingDateFrom = <range>-low.
          ls_input-PostingDateTo = COND #(
            WHEN <range>-high IS NOT INITIAL THEN <range>-high
            ELSE <range>-low ).
          LOOP AT <range_pair>-range ASSIGNING FIELD-SYMBOL(<range_budat>).
            APPEND VALUE #(
              sign   = <range_budat>-sign
              option = <range_budat>-option
              low    = <range_budat>-low
              high   = <range_budat>-high ) TO ls_request-r_budat.
          ENDLOOP.
      ENDCASE.
    ENDLOOP.
    ls_input-isSendMail = 'X'.

    " Non inviamo PDF "a vuoto":
    " serve almeno un filtro business arrivato dalla filter bar.
    IF lv_use_direct_filters <> abap_true.
      APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
      IF sy-langu EQ 'I'.
        <result_row>-logmessage = 'Non è stato selezionato alcun filtro'.
      ELSE.
        <result_row>-logmessage = 'No filter has been selected'.
      ENDIF.
      <result_row>-statuscode = 'E'.
      CALL METHOD set_response
        EXPORTING
          io_request  = io_request
          io_response = io_response
          it_result   = lt_result.
      RETURN.
    ENDIF.

    " Il popup frontend passa il flag DetailPrint:
    " qui decidiamo quale dataset reale stampare.
    ls_request-detail = xsdbool( ls_input-DetailPrint = abap_true ).
    ls_request-print_with_due_date = ls_input-PrintWithDueDate.

    /eacm/cl_rpriepprv_data=>get_data(
      EXPORTING
        is_request = ls_request
      IMPORTING
        et_detail  = lt_detail
        et_summary = lt_summary ).

    IF ls_input-DetailPrint = abap_true.
      lt_pdf_data = lt_detail.
    ELSE.
      lt_pdf_data = lt_summary.
    ENDIF.

    IF lt_pdf_data IS INITIAL.
*     Nessun record estratto per i filtri selezionati
      CALL METHOD set_response
        EXPORTING
          io_request  = io_request
          io_response = io_response
          it_result   = lt_result.
      RETURN.
    ENDIF.

    FREE tb_agent.
    LOOP AT lt_pdf_data ASSIGNING <first_row>.
      ls_agent = 'IEQ'.
      ls_agent-low = <first_row>-zcdaz.
      APPEND ls_agent TO tb_agent.
    ENDLOOP.
    SORT tb_agent.
    DELETE DUPLICATES FROM tb_agent.

    IF tb_agent IS NOT INITIAL.
      SELECT zcdaz, name1, mailaddress FROM /eacm/zpraa
             WHERE zcdaz IN @tb_agent
              INTO TABLE @tb_maddr.
      IF sy-subrc IS INITIAL.
        LOOP AT tb_agent INTO ls_agent.
          READ TABLE tb_maddr INTO ls_maddr
               WITH KEY zcdaz = ls_agent-low.
          IF sy-subrc IS INITIAL.
            IF ls_maddr-mailaddress IS INITIAL.
*             Segnala la mancanza dell'indirizzo mail
              APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
              <result_row>-agentcode = ls_maddr-zcdaz.
              <result_row>-agentname = ls_maddr-name1.
            IF sy-langu EQ 'I'.
              <result_row>-logmessage = 'Indirizzo mail agente non presente'.
            ELSE.
              <result_row>-logmessage = 'Agent email address not present'.
            ENDIF.
              <result_row>-statuscode = 'E'.
            ENDIF.
          ELSE.
*           Segnala la mancanza dei dati anagrafici agente
            APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
            <result_row>-agentcode = ls_maddr-zcdaz.
            <result_row>-agentname = ls_maddr-name1.
            IF sy-langu EQ 'I'.
              <result_row>-logmessage = 'Dati agente non presenti in tabella'.
            ELSE.
              <result_row>-logmessage = 'Agent data not present in the table'.
            ENDIF.
            <result_row>-statuscode = 'E'.
          ENDIF.
        ENDLOOP.
        IF lt_result IS NOT INITIAL.
          CALL METHOD set_response
            EXPORTING
              io_request  = io_request
              io_response = io_response
              it_result   = lt_result.
          RETURN.
        ENDIF.
      ELSE.
        APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
        IF sy-langu EQ 'I'.
          <result_row>-logmessage = 'Non è stato trovato alcun codice agente valido'.
        ELSE.
          <result_row>-logmessage = 'No valid agent code found'.
        ENDIF.
        <result_row>-statuscode = 'E'.
        CALL METHOD set_response
          EXPORTING
            io_request  = io_request
            io_response = io_response
            it_result   = lt_result.
        RETURN.
      ENDIF.
    ELSE.
      APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
      IF sy-langu EQ 'I'.
        <result_row>-logmessage = 'Non è stato trovato alcun codice agente valido'.
      ELSE.
        <result_row>-logmessage = 'No valid agent code found'.
      ENDIF.
      <result_row>-statuscode = 'E'.
      CALL METHOD set_response
        EXPORTING
          io_request  = io_request
          io_response = io_response
          it_result   = lt_result.
      RETURN.
    ENDIF.

    READ TABLE lt_pdf_data ASSIGNING <first_row> INDEX 1.
    IF sy-subrc <> 0.
      io_response->set_total_number_of_records( 0 ).
      io_response->set_data( lt_result ).
      RETURN.
    ENDIF.

    " Il nome file e derivato dal contesto minimo leggibile per l'utente.
    lv_scope = COND string(
      WHEN ls_input-DetailPrint = abap_true
      THEN 'DETAIL'
      ELSE 'SUMMARY' ).

    " Da qui in poi la SELECT e finita:
    " il form lavora solo sul dataset gia letto e filtrato.
    LOOP AT tb_agent INTO ls_agent.
      FREE lt_pdf_age.
      LOOP AT lt_pdf_data ASSIGNING <first_row>
           WHERE zcdaz EQ ls_agent-low.
        APPEND <first_row> TO lt_pdf_age.
      ENDLOOP.
*
      READ TABLE lt_pdf_age ASSIGNING <first_row> INDEX 1.
      IF sy-subrc IS INITIAL.
        " Se qualche campo header non e arrivato dal filtro,
        " lo recuperiamo dalla prima riga dati per avere un contesto stampa coerente.
        ls_input-CompanyCodeFrom = <first_row>-bukrs.
        ls_input-BillingDateFrom = <first_row>-fkdat.
        ls_input-SalesOrgFrom = <first_row>-vkorg.
        ls_input-CommissionClassFrom = <first_row>-zclpr.
        ls_input-AgentFrom = <first_row>-zcdaz.
        ls_input-SalesDocumentFrom = <first_row>-vbeln.
        ls_input-PayerFrom = <first_row>-kunrg.
        ls_input-MaxDueDateFrom = <first_row>-zutmx.
        ls_input-PostingDateFrom = <first_row>-budat.
        lv_period = <first_row>-budat(6).
        IF lv_period IS INITIAL.
          lv_period = <first_row>-fkdat(6).
        ENDIF.
      ENDIF.
      IF sy-langu EQ 'I'.
        lv_file_name = |ListaProvvigioni_{ lv_period }_{ lv_scope }.pdf|.
      ELSE.
        lv_file_name = |CommissionDetail_{ lv_period }_{ lv_scope }.pdf|.
      ENDIF.
*
      READ TABLE tb_maddr INTO ls_maddr
            WITH KEY zcdaz = ls_agent-low.
      l_receiver = ls_maddr-mailaddress.
*
      CLEAR l_title.
*
      TRY.
          " Riusa il dataset gia filtrato, cosi il form non deve rifare la SELECT.
          lv_pdf = /eacm/cl_rpriepprv_form=>get_pdf_from_data(
            is_action_input = ls_input
            it_riepilogo    = lt_pdf_data ).
          IF lv_pdf IS NOT INITIAL.
**********************************************************************
**********************************************************************
*** Dalla RAP Action non è possibile inviare direttamente la mail  ***
*** va creato un job in backgroud che salvi in tabella gli esiti   ***
**********************************************************************
*            l_sender = 'btp.noreply@mailing.bosch.com'.
*
*            CALL METHOD /eacm/cl_send_mail_attach=>send_pdf_to_agent
*              EXPORTING
*                i_sender   = l_sender
*                i_receiver = l_receiver
*                i_title    = l_title
*                it_body    = lt_body
*                i_attach   = lv_pdf
*                i_filename = lv_file_name
*              IMPORTING
*                e_retcode  = l_returncode
*                e_message  = l_logmessage.
            l_returncode = 8.
            l_logmessage = 'NON USARE'.
**********************************************************************
**********************************************************************
            APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
            <result_row>-agentcode = ls_maddr-zcdaz.
            <result_row>-agentname = ls_maddr-name1.
            <result_row>-logmessage = l_logmessage.
            <result_row>-processedobj = lines( lt_pdf_age ).
            IF l_returncode IS INITIAL.
              <result_row>-statuscode = 'S'.
            ELSE.
              <result_row>-statuscode = 'E'.
            ENDIF.
          ELSE.
            APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
            <result_row>-agentcode = ls_maddr-zcdaz.
            <result_row>-agentname = ls_maddr-name1.
            IF sy-langu EQ 'I'.
              <result_row>-logmessage = 'Allegato PDF non generato'.
            ELSE.
              <result_row>-logmessage = 'PDF attachment not generated'.
            ENDIF.
            <result_row>-processedobj = lines( lt_pdf_age ).
            <result_row>-statuscode = 'E'.
          ENDIF.
        CATCH /eacm/cx_exception INTO DATA(lx_catch).
          DATA(lv_text) = lx_catch->get_text( ).
          DATA(lv_long) = lx_catch->get_longtext( ).
          APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
          <result_row>-agentcode = ls_maddr-zcdaz.
          <result_row>-agentname = ls_maddr-name1.
          <result_row>-logmessage = lv_long.
          <result_row>-processedobj = lines( lt_pdf_age ).
          <result_row>-statuscode = 'E'.
        CATCH cx_root INTO DATA(lx_root).
          lv_text = lx_root->get_text( ).
          lv_long = lx_root->get_longtext( ).
          APPEND INITIAL LINE TO lt_result ASSIGNING <result_row>.
          <result_row>-agentcode = ls_maddr-zcdaz.
          <result_row>-agentname = ls_maddr-name1.
          <result_row>-logmessage = lv_long.
          <result_row>-processedobj = lines( lt_pdf_age ).
          <result_row>-statuscode = 'E'.
      ENDTRY.
    ENDLOOP.

    CALL METHOD set_response
      EXPORTING
        io_request  = io_request
        io_response = io_response
        it_result   = lt_result.

  ENDMETHOD.


  METHOD set_response.

    DATA lt_paged_result TYPE STANDARD TABLE OF ty_result WITH EMPTY KEY.
    DATA lv_total_records TYPE int8.
    DATA lo_paging TYPE REF TO if_rap_query_paging.
    DATA lv_page_size TYPE i.
    DATA lv_offset TYPE i.

    FIELD-SYMBOLS:
      <result_row> TYPE ty_result.

    " RAP pretende che il query provider gestisca anche il paging,
    " anche se qui di fatto restituiamo al massimo una sola riga tecnica.
    lo_paging = io_request->get_paging( ).
    lv_page_size = lo_paging->get_page_size( ).
    lv_offset = lo_paging->get_offset( ).

    lv_total_records = lines( it_result ).

    IF io_request->is_total_numb_of_rec_requested( ).
      io_response->set_total_number_of_records( lv_total_records ).
    ENDIF.

    " rispettiamo il contratto RAP del paging.
    IF io_request->is_data_requested( ).
      IF lv_page_size >= 0.
        LOOP AT it_result ASSIGNING <result_row>.
          IF sy-tabix <= lv_offset.
            CONTINUE.
          ENDIF.

          IF lines( lt_paged_result ) >= lv_page_size.
            EXIT.
          ENDIF.

          APPEND <result_row> TO lt_paged_result.
        ENDLOOP.

        io_response->set_data( lt_paged_result ).
      ELSE.
        io_response->set_data( it_result ).
      ENDIF.
    ENDIF.

  ENDMETHOD.
ENDCLASS.
