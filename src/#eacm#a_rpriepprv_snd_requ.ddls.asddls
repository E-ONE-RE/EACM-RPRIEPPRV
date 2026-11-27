@EndUserText.label: 'RPRIEPPRV Send Mail Request'
define abstract entity /EACM/A_RPRIEPPRV_SND_REQU
{
    MailTitle        : abap.string;
    MailBody         : abap.string;
    DetailPrint      : abap_boolean;
    PrintWithDueDate : abap_boolean;
    FiltersJson      : abap.string;    
}
