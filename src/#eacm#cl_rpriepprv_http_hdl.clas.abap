CLASS /EACM/CL_RPRIEPPRV_HTTP_HDL DEFINITION
  PUBLIC
  CREATE PUBLIC .

PUBLIC SECTION.

  INTERFACES if_http_service_extension.

PROTECTED SECTION.
PRIVATE SECTION.

    TYPES:
      BEGIN OF ty_error,
        error TYPE string,
      END OF ty_error.

ENDCLASS.



CLASS /EACM/CL_RPRIEPPRV_HTTP_HDL IMPLEMENTATION.


  METHOD if_http_service_extension~handle_request.

    DATA:
      lv_method        TYPE string,
      lv_request_json  TYPE string,
      lv_response_json TYPE string,
      ls_request       TYPE /eacm/a_rpriepprv_snd_requ,
      lt_results       TYPE /eacm/cl_rpriepprv_mail=>tt_result,
      ls_error         TYPE ty_error.

    "----------------------------------------------------------
    " 1. Verifica metodo HTTP
    "----------------------------------------------------------
    lv_method = request->get_method( ).

    IF lv_method <> 'POST'.
      response->set_status(
        i_code   = 405
        i_reason = 'Method Not Allowed'
      ).
      response->set_header_field(
        i_name  = 'Content-Type'
        i_value = 'application/json; charset=utf-8'
      ).
      response->set_text(
        '{"error":"Only POST is supported"}'
      ).
      RETURN.
    ENDIF.

    TRY.

        "----------------------------------------------------------
        " 2. Lettura del JSON ricevuto
        "----------------------------------------------------------
        lv_request_json = request->get_text( ).

        IF lv_request_json IS INITIAL.
          response->set_status(
            i_code   = 400
            i_reason = 'Bad Request'
          ).
          response->set_header_field(
            i_name  = 'Content-Type'
            i_value = 'application/json; charset=utf-8'
          ).
          response->set_text(
            '{"error":"Empty request body"}'
          ).
          RETURN.
        ENDIF.

        "--------------------------------------------------------
        " 3. Conversione JSON -> struttura ABAP
        "--------------------------------------------------------
        /ui2/cl_json=>deserialize(
          EXPORTING
            json        = lv_request_json
            pretty_name = /ui2/cl_json=>pretty_mode-camel_case
          CHANGING
            data        = ls_request
        ).

      CATCH cx_root INTO DATA(lx_json).
        response->set_status(
          i_code   = 400
          i_reason = 'Bad Request'
        ).
        response->set_header_field(
          i_name  = 'Content-Type'
          i_value = 'application/json; charset=utf-8'
        ).
        response->set_text(
          '{"error":"Invalid JSON request"}'
        ).
        RETURN.

    ENDTRY.

    TRY.

        "--------------------------------------------------------
        " 4. Esecuzione della logica applicativa esistente
        "--------------------------------------------------------
        lt_results =
          /eacm/cl_rpriepprv_mail=>send_mail(
            is_request = ls_request
          ).

        "--------------------------------------------------------
        " 5. Conversione risultati ABAP -> JSON
        "--------------------------------------------------------
        lv_response_json = /ui2/cl_json=>serialize(
          data = lt_results
        ).

        "--------------------------------------------------------
        " 6. Risposta HTTP positiva
        "--------------------------------------------------------
        response->set_status(
          i_code   = 200
          i_reason = 'OK'
        ).
        response->set_header_field(
          i_name  = 'Content-Type'
          i_value = 'application/json; charset=utf-8'
        ).
        response->set_text( lv_response_json ).

      CATCH cx_root INTO DATA(lx_send).
        " Gestione errori tecnici
        ls_error-error = lx_send->get_text( ).
        lv_response_json = /ui2/cl_json=>serialize(
          data = ls_error
        ).
        response->set_status(
          i_code   = 500
          i_reason = 'Internal Server Error'
        ).
        response->set_header_field(
          i_name  = 'Content-Type'
          i_value = 'application/json; charset=utf-8'
        ).
        response->set_text( lv_response_json ).
        RETURN.

    ENDTRY.

  ENDMETHOD.
ENDCLASS.
