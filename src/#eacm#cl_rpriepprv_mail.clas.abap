CLASS /eacm/cl_rpriepprv_mail DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    TYPES:
      BEGIN OF ty_result,
        agentcode     TYPE /eacm/zcdaz,
        agentname     TYPE /eacm/zname1_gp,
        statuscode(1) TYPE c,
        logmessage    TYPE string,
        processedobj  TYPE int4,
      END OF ty_result.

    TYPES tt_result TYPE STANDARD TABLE OF ty_result
      WITH EMPTY KEY.

    CLASS-METHODS send_mail
      IMPORTING
        is_request       TYPE /EACM/A_RPRIEPPRV_SND_REQU
      RETURNING
        VALUE(rt_result) TYPE tt_result.

  PROTECTED SECTION.

    "! Fixed sender imposed by the Bosch mail relay.
    "! Must match the default sender configured in the ABAP system
    "! (business config entity SMAIL_VM_DF_ADDR) and its domain must be
    "! present in the allowed sender domains (SMAIL_VM_SND_DOM).
    "!
    CONSTANTS c_sender_noreply TYPE /eacm/address VALUE `btp.noreply@mailing.bosch.com`.

    TYPES:
      BEGIN OF ty_mailaddr,
         zcdaz       TYPE /eacm/zpraa-zcdaz,
         name1       TYPE /eacm/zpraa-name1,
         mailaddress TYPE /eacm/zpraa-mailaddress,
      END OF ty_mailaddr.

    TYPES:
      BEGIN OF ty_filter_condition,
        field  TYPE string,
        sign   TYPE string,
        option TYPE string,
        low    TYPE string,
        high   TYPE string,
      END OF ty_filter_condition.

    TYPES tt_filter_condition TYPE STANDARD TABLE OF ty_filter_condition
      WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_filters_json,
        conditions TYPE tt_filter_condition,
      END OF ty_filters_json.

  PRIVATE SECTION.
ENDCLASS.



CLASS /EACM/CL_RPRIEPPRV_MAIL IMPLEMENTATION.


  METHOD send_mail.
**********************************************************************
*** Classe chiamata dal servizio HTTP /EACM/RPRIEPPRV_HTTP_HDL
**********************************************************************

*   DATA lt_result     TYPE STANDARD TABLE OF ty_result WITH EMPTY KEY.
    DATA ls_filters    TYPE ty_filters_json.
    DATA ls_request    TYPE /eacm/cl_rpriepprv_data=>ty_rie_request.
    DATA ls_input      TYPE /eacm/cl_rpriepprv_data=>ty_riep_action_input.
    DATA lt_detail     TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lt_summary    TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lt_pdf_data   TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lt_pdf_age    TYPE /eacm/cl_rpriepprv_data=>tt_rie_detail.
    DATA lv_pdf        TYPE xstring.
    DATA lv_file_name  TYPE string.
    DATA lv_period     TYPE /eacm/zamco.
    DATA lv_scope      TYPE string.
    DATA lt_agent      TYPE RANGE OF /eacm/zcdaz.
    DATA ls_agent      LIKE LINE OF lt_agent.
    DATA ls_mailaddr   TYPE ty_mailaddr.
    DATA lt_mailaddr   TYPE STANDARD TABLE OF ty_mailaddr.
    DATA lv_receiver   TYPE /eacm/address.
    DATA lv_returncode TYPE i.
    DATA lv_logmessage TYPE string.
    DATA l_title       TYPE /eacm/subject.
    DATA lt_body       TYPE TABLE OF string.
    DATA l_use_filters TYPE abap_bool.
    DATA l_address     TYPE /eacm/address.

    FIELD-SYMBOLS:
      <first_row> TYPE /eacm/cl_rpriepprv_data=>ty_rie_detail,
      <result_row> TYPE ty_result.

    IF is_request-MailTitle IS INITIAL OR
       is_request-MailBody IS INITIAL.
      APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
      IF sy-langu EQ 'I'.
        <result_row>-logmessage = 'Titolo e corpo della mail sono obbligatori'.
      ELSE.
        <result_row>-logmessage = 'Mail''s Title and Body are required.'.
      ENDIF.
      <result_row>-statuscode = 'E'.
      RETURN.
    ENDIF.
    "------------------------------------------------------------
    " 1. Parametri arrivati dalla UI5
    "------------------------------------------------------------
    DATA(lv_mail_title) = is_request-MailTitle.
    DATA(lv_mail_body) = is_request-MailBody.
    DATA(lv_detail_print) = is_request-DetailPrint.
    DATA(lv_print_with_due_date) = is_request-PrintWithDueDate.
    DATA(lv_filters_json) = is_request-FiltersJson.
    "------------------------------------------------------------
    " 2. Costruzione request per CL_RPRIEPPRV_DATA
    "------------------------------------------------------------
    ls_request-detail = xsdbool( is_request-DetailPrint = abap_true ).
    ls_request-print_with_due_date = is_request-PrintWithDueDate.
    "------------------------------------------------------------
    " 3. TODO: parsing FiltersJson
    "------------------------------------------------------------
    TRY.
        /ui2/cl_json=>deserialize(
          EXPORTING
            json = is_request-FiltersJson
          CHANGING
            data = ls_filters
        ).
      CATCH cx_root INTO DATA(lx_json).
        APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
        IF sy-langu EQ 'I'.
          <result_row>-logmessage = |Errore nella lettura dei filtri: { lx_json->get_text( ) }|.
        ELSE.
          <result_row>-logmessage = |Error during filters'reading: { lx_json->get_text( ) }|.
        ENDIF.
        <result_row>-statuscode = 'E'.
        RETURN.
    ENDTRY.
    " Trasformazione FiltersJson -> ls_request-r_*
    LOOP AT ls_filters-conditions INTO DATA(ls_condition).
      CASE to_upper( ls_condition-field ).
        WHEN 'BUKRS'.
          l_use_filters = abap_true.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_bukrs.
        WHEN 'FKDAT'.
          l_use_filters = abap_true.
          REPLACE ALL OCCURRENCES OF '-' IN ls_condition-low WITH ''.
          REPLACE ALL OCCURRENCES OF '-' IN ls_condition-high WITH ''.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_fkdat.
        WHEN 'VKORG'.
          l_use_filters = abap_true.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_vkorg.
        WHEN 'ZCLPR'.
          l_use_filters = abap_true.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_zclpr.
        WHEN 'ZTPAG'.
          l_use_filters = abap_true.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_ztpag.
        WHEN 'ZCDAZ'.
          l_use_filters = abap_true.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_zcdaz.
        WHEN 'VBELN'.
          l_use_filters = abap_true.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_vbeln.
        WHEN 'KUNRG'.
          l_use_filters = abap_true.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_kunrg.
        WHEN 'ZUTMX'.
          l_use_filters = abap_true.
          REPLACE ALL OCCURRENCES OF '-' IN ls_condition-low WITH ''.
          REPLACE ALL OCCURRENCES OF '-' IN ls_condition-high WITH ''.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_zutmx.
        WHEN 'BUDAT'.
          l_use_filters = abap_true.
          REPLACE ALL OCCURRENCES OF '-' IN ls_condition-low WITH ''.
          REPLACE ALL OCCURRENCES OF '-' IN ls_condition-high WITH ''.
          APPEND VALUE #(
            sign   = ls_condition-sign
            option = ls_condition-option
            low    = ls_condition-low
            high   = ls_condition-high
          ) TO ls_request-r_budat.
        WHEN OTHERS.
          APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
          IF sy-langu EQ 'I'.
            <result_row>-logmessage = |Filtro non supportato: { ls_condition-field }|.
          ELSE.
            <result_row>-logmessage = |Unsupported filter: { ls_condition-field }|.
          ENDIF.
          <result_row>-statuscode = 'E'.
          RETURN.
      ENDCASE.
    ENDLOOP.
    " Non inviamo PDF "a vuoto": serve almeno un filtro arrivato dalla filter bar.
    IF l_use_filters NE abap_true.
      APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
      IF sy-langu EQ 'I'.
        <result_row>-logmessage = 'Non è stato selezionato alcun filtro'.
      ELSE.
        <result_row>-logmessage = 'No filter has been selected'.
      ENDIF.
      <result_row>-statuscode = 'E'.
      RETURN.
    ENDIF.
*
    ls_request-detail = xsdbool( is_request-DetailPrint = abap_true ).
    ls_request-print_with_due_date = is_request-PrintWithDueDate.
    " Parametri della popup
    ls_input-DetailPrint      = is_request-DetailPrint.
    ls_input-PrintWithDueDate = is_request-PrintWithDueDate.
    ls_input-isSendMail       = abap_true.
    "------------------------------------------------------------
    " 4. Selezione dati
    "------------------------------------------------------------
    /eacm/cl_rpriepprv_data=>get_data(
      EXPORTING
        is_request = ls_request
      IMPORTING
        et_detail  = lt_detail
        et_summary = lt_summary ).
    "------------------------------------------------------------
    " 5. Dataset da utilizzare per il PDF
    "------------------------------------------------------------
    IF is_request-DetailPrint = abap_true.
      lt_pdf_data = lt_detail.
    ELSE.
      lt_pdf_data = lt_summary.
    ENDIF.
    IF lt_pdf_data IS INITIAL.
      APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
      IF sy-langu EQ 'I'.
        <result_row>-logmessage = 'Nessun record trovato per i filtri selezionati'.
      ELSE.
        <result_row>-logmessage = 'No record founds for defined filters'.
      ENDIF.
      <result_row>-statuscode = 'E'.
      RETURN.
    ENDIF.
    "------------------------------------------------------------
    " 6. Recupero degli agenti
    "------------------------------------------------------------
    FREE lt_agent.
    LOOP AT lt_pdf_data ASSIGNING <first_row>.
      ls_agent = 'IEQ'.
      ls_agent-low = <first_row>-zcdaz.
      APPEND ls_agent TO lt_agent.
    ENDLOOP.
    SORT lt_agent.
    DELETE DUPLICATES FROM lt_agent.
    "------------------------------------------------------------
    " 7. Recupero dati anagrafici/mail degli agenti
    "------------------------------------------------------------
    IF lt_agent IS NOT INITIAL.
      SELECT zcdaz, name1, mailaddress FROM /eacm/zpraa
             WHERE zcdaz IN @lt_agent
              INTO TABLE @lt_mailaddr.
      IF sy-subrc IS INITIAL.
        LOOP AT lt_agent INTO ls_agent.
          READ TABLE lt_mailaddr INTO ls_mailaddr
               WITH KEY zcdaz = ls_agent-low.
          IF sy-subrc IS INITIAL.
            IF ls_mailaddr-mailaddress IS INITIAL.
*             Segnala la mancanza dell'indirizzo mail
              APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
              <result_row>-agentcode = ls_mailaddr-zcdaz.
              <result_row>-agentname = ls_mailaddr-name1.
              IF sy-langu EQ 'I'.
                <result_row>-logmessage = 'Indirizzo mail agente non presente'.
              ELSE.
                <result_row>-logmessage = 'Agent email address not present'.
              ENDIF.
              <result_row>-statuscode = 'E'.
            ELSE.
              l_address = ls_mailaddr-mailaddress.
              IF /eacm/cl_send_mail_attach=>is_recipient_domain_allowed( l_address ) = abap_false.
*               Segnala che l'indirizzo mail non è previsto per l'invio
                APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
                <result_row>-agentcode = ls_mailaddr-zcdaz.
                <result_row>-agentname = ls_mailaddr-name1.
                IF sy-langu EQ 'I'.
                  <result_row>-logmessage = |Il dominio del destinatario { l_address } non è nell'elenco degli | &&
                                            |indirizzi mail ammessi (SMAIL_VM_RCV_DOM). Richiedere l'aggiunta del | &&
                                            |dominio prima dell'invio ed anche inserire nella tabella copia su SAP.|.
                ELSE.
                  <result_row>-logmessage = |Recipient domain of { l_address } is not in the outbound | &&
                                            |e-mail allowlist (SMAIL_VM_RCV_DOM). Request the domain to | &&
                                            |be added before sending and also insert into SAP shadow table.|.
                ENDIF.
                <result_row>-statuscode = 'E'.
              ENDIF.
            ENDIF.
          ELSE.
*           Segnala la mancanza dei dati anagrafici agente
            APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
            <result_row>-agentcode = ls_mailaddr-zcdaz.
            <result_row>-agentname = ls_mailaddr-name1.
            IF sy-langu EQ 'I'.
              <result_row>-logmessage = 'Dati agente non presenti in tabella'.
            ELSE.
              <result_row>-logmessage = 'Agent data not present in the table'.
            ENDIF.
            <result_row>-statuscode = 'E'.
          ENDIF.
        ENDLOOP.
        IF rt_result IS NOT INITIAL.
          RETURN.
        ENDIF.
      ELSE.
        APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
        IF sy-langu EQ 'I'.
          <result_row>-logmessage = 'Non è stato trovato alcun codice agente valido'.
        ELSE.
          <result_row>-logmessage = 'No valid agent code found'.
        ENDIF.
        <result_row>-statuscode = 'E'.
        RETURN.
      ENDIF.
    ELSE.
      APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
      IF sy-langu EQ 'I'.
        <result_row>-logmessage = 'Non è stato trovato alcun codice agente valido'.
      ELSE.
        <result_row>-logmessage = 'No valid agent code found'.
      ENDIF.
      <result_row>-statuscode = 'E'.
      RETURN.
    ENDIF.
    " Il nome file e derivato dal contesto minimo leggibile per l'utente.
    lv_scope = COND string(
      WHEN ls_input-DetailPrint = abap_true
      THEN 'DETAIL'
      ELSE 'SUMMARY' ).
    "------------------------------------------------------------
    " 8. Elaborazione agente per agente
    "------------------------------------------------------------
    LOOP AT lt_agent INTO ls_agent.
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
      ELSE.
        CONTINUE.
      ENDIF.
      IF sy-langu EQ 'I'.
        lv_file_name = |ListaProvvigioni_{ lv_period }_{ lv_scope }.pdf|.
      ELSE.
        lv_file_name = |CommissionDetail_{ lv_period }_{ lv_scope }.pdf|.
      ENDIF.
*
      READ TABLE lt_mailaddr INTO ls_mailaddr
            WITH KEY zcdaz = ls_agent-low.
      lv_receiver = ls_mailaddr-mailaddress.
*
      " aggiorna titolo e testo mail con i valori puntuali
      lv_mail_title = is_request-MailTitle.
      lv_mail_body = is_request-MailBody.
*     &AGENTE&   -> Codice Agente
      REPLACE ALL OCCURRENCES OF '&AGENTE&' IN lv_mail_title WITH <first_row>-zcdaz.
      REPLACE ALL OCCURRENCES OF '&AGENTE&' IN lv_mail_body WITH <first_row>-zcdaz.
*     &COMPET&   -> Competenza Proforma
      REPLACE ALL OCCURRENCES OF '&COMPET&' IN lv_mail_title WITH <first_row>-zamcf.
      REPLACE ALL OCCURRENCES OF '&COMPET&' IN lv_mail_body WITH <first_row>-zamcf.
*     &IDFACS&   -> ID Facsimile
      REPLACE ALL OCCURRENCES OF '&IDFACS&' IN lv_mail_title WITH <first_row>-zidfs.
      REPLACE ALL OCCURRENCES OF '&IDFACS&' IN lv_mail_body WITH <first_row>-zidfs.
*     &NOME&     -> Nome Agente
      REPLACE ALL OCCURRENCES OF '&NOME&' IN lv_mail_title WITH <first_row>-namea.
      REPLACE ALL OCCURRENCES OF '&NOME&' IN lv_mail_body WITH <first_row>-namea.
*
      l_title = lv_mail_title.
      lt_body = VALUE #( ( lv_mail_body ) ).
      TRY.
          " Riusa il dataset gia filtrato, cosi il form non deve rifare la SELECT.
          lv_pdf = /eacm/cl_rpriepprv_form=>get_pdf_from_data(
            is_action_input = ls_input
            it_riepilogo    = lt_pdf_data ).
          IF lv_pdf IS NOT INITIAL.
            CALL METHOD /eacm/cl_send_mail_attach=>send_pdf_to_agent
              EXPORTING
                i_sender   = c_sender_noreply
                i_receiver = lv_receiver
                i_title    = l_title
                it_body    = lt_body
                i_attach   = lv_pdf
                i_filename = lv_file_name
              IMPORTING
                e_retcode  = lv_returncode
                e_message  = lv_logmessage.
            APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
            <result_row>-agentcode = ls_mailaddr-zcdaz.
            <result_row>-agentname = ls_mailaddr-name1.
            <result_row>-logmessage = lv_logmessage.
            <result_row>-processedobj = lines( lt_pdf_age ).
            IF lv_returncode IS INITIAL.
              <result_row>-statuscode = 'S'.
            ELSE.
              <result_row>-statuscode = 'E'.
            ENDIF.
          ELSE.
            APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
            <result_row>-agentcode = ls_mailaddr-zcdaz.
            <result_row>-agentname = ls_mailaddr-name1.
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
          APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
          <result_row>-agentcode = ls_mailaddr-zcdaz.
          <result_row>-agentname = ls_mailaddr-name1.
          <result_row>-logmessage = lv_long.
          <result_row>-processedobj = lines( lt_pdf_age ).
          <result_row>-statuscode = 'E'.
        CATCH cx_root INTO DATA(lx_root).
          lv_text = lx_root->get_text( ).
          lv_long = lx_root->get_longtext( ).
          APPEND INITIAL LINE TO rt_result ASSIGNING <result_row>.
          <result_row>-agentcode = ls_mailaddr-zcdaz.
          <result_row>-agentname = ls_mailaddr-name1.
          <result_row>-logmessage = lv_long.
          <result_row>-processedobj = lines( lt_pdf_age ).
          <result_row>-statuscode = 'E'.
      ENDTRY.
    ENDLOOP.

  ENDMETHOD.
ENDCLASS.
