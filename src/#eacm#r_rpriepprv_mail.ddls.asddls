@EndUserText.label: 'RPRIEPPRV PDF mail sender'
@ObjectModel.query.implementedBy: 'ABAP:/EACM/CL_RPRIEPPRV_MAIL_QRY'
define root custom entity /EACM/R_RPRIEPPRV_MAIL
{
  key DetailPrint         : abap_boolean;
  key PrintWithDueDate    : abap_boolean;
  key AgentCode           : /eacm/zcdaz;

  AgentName               : /eacm/zname1_gp;
  StatusCode              : abap.char(1);
  LogMessage              : abap.string;
  ProcessedObj            : abap.int4;

  // Campi business reali del List Report.
  // Restano hidden perche servono solo come contratto tecnico del PdfDownload.
  @UI.hidden: true
  Bukrs                   : bukrs;

  @UI.hidden: true
  Fkdat                   : fkdat;

  @UI.hidden: true
  Vkorg                   : vkorg;

  @UI.hidden: true
  Zclpr                   : /eacm/zclpr;

  @UI.hidden: true
  Zcdaz                   : /eacm/zcdaz;

  @UI.hidden: true
  Vbeln                   : vbeln;

  @UI.hidden: true
  Kunrg                   : kunnr;

  @UI.hidden: true
  Zutmx                   : /eacm/zutmx;

  @UI.hidden: true
  Budat                   : budat;

  PrintScope                : abap.char(10);
  ProcessedRows             : abap.int4;

}
