CLASS lhc_MailSender DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS read FOR READ
       keys FOR READ MailSender RESULT result.

    METHODS lock FOR LOCK
       keys FOR LOCK MailSender.

    METHODS sendMail FOR MODIFY
       keys FOR ACTION MailSender~sendMail RESULT result.

ENDCLASS.

CLASS lhc_MailSender IMPLEMENTATION.

  METHOD read.
  ENDMETHOD.

  METHOD lock.
  ENDMETHOD.

  METHOD sendMail.
**********************************************************************
*** Classe per Behavior Definition dell'Action RAP per l'invio mail
*** Attualmente non utilizzata -> servizio HTTP /EACM/RPRIEPPRV_HTTP_HDL
**********************************************************************

**********************************************************************
*** Il metodo SEND_MAIL è diventato statico -> codice non più valido
**********************************************************************
*
*    " Qui chiameremo la classe di business
*      DATA(lo_mail_service) = NEW /EACM/CL_RPRIEPPRV_MAIL( ).
*
*    LOOP AT keys INTO DATA(ls_key).
*
*      DATA(ls_request) = ls_key-%param.
*
*      DATA(lt_results) = lo_mail_service->send_mail( is_request = ls_request ).
*
*    " Conversione dei risultati nel risultato RAP
*      LOOP AT lt_results INTO DATA(ls_result).
*        APPEND VALUE #(
*          %cid = ls_key-%cid
*          %param = VALUE #(
*            AgentCode    = ls_result-agentcode
*            AgentName    = ls_result-agentname
*            StatusCode   = ls_result-statuscode
*            LogMessage   = ls_result-logmessage
*            ProcessedObj = ls_result-processedobj
*          )
*        ) TO result.
*      ENDLOOP.
*    ENDLOOP.
**********************************************************************

  ENDMETHOD.

ENDCLASS.

CLASS lsc_R_RPRIEPPRV_MAIL DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.

    METHODS finalize REDEFINITION.

    METHODS check_before_save REDEFINITION.

    METHODS save REDEFINITION.

    METHODS cleanup REDEFINITION.

    METHODS cleanup_finalize REDEFINITION.

ENDCLASS.

CLASS lsc_R_RPRIEPPRV_MAIL IMPLEMENTATION.

  METHOD finalize.
  ENDMETHOD.

  METHOD check_before_save.
  ENDMETHOD.

  METHOD save.
  ENDMETHOD.

  METHOD cleanup.
  ENDMETHOD.

  METHOD cleanup_finalize.
  ENDMETHOD.

ENDCLASS.
