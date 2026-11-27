@EndUserText.label: 'RPRIEPPRV Send Mail Result'
define abstract entity /EACM/A_RPRIEPPRV_SND_RESP
{
    AgentCode    : /eacm/zcdaz;
    AgentName    : /eacm/zname1_gp;
    StatusCode   : abap.char(1);
    LogMessage   : abap.string;
    ProcessedObj : abap.int4;  
}
