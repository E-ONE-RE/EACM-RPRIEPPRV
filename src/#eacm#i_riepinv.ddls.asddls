@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Riepilogo per fattura'
@Metadata.ignorePropagatedAnnotations: true
define root view entity /EACM/I_RIEPINV
  as select from /eacm/prdo  as do

    inner join   /eacm/zpr48 as sign on do.vbtyp = sign.vbtyp
{
  key  do.vbeln                  as Vbeln,
  key  do.belnr                  as Belnr,
  key  do.zcdaz                  as Zcdaz,
       do.fkdat                  as Fkdat,
       cast( do.knrza as kunnr ) as Knrza,
       do.waerk                  as Waerk,
       @Semantics.amount.currencyCode: 'waerk'
       do.zlord                  as Zlord,
       @Semantics.amount.currencyCode: 'waerk'
       do.zimiidd                as Zimiidd,
       @Semantics.amount.currencyCode: 'waerk'
       //       cast( sum( do.zimco ) as /eacm/zimco ) as Zimco,
       cast(
         cast(
           sum(
             get_numeric_value( do.zimco ) *
             case sign.zsegn
               when '-1' then -1
               else 1
             end
           )
           as abap.dec(23,2)
         )
         as /eacm/zimco
       )                         as Zimco,
       @Semantics.amount.currencyCode: 'waerk'
       //       cast( sum( do.zimmg ) as /eacm/zimmg ) as Zimmg
       cast(
         cast(
           sum(
             get_numeric_value( do.zimmg ) *
             case sign.zsegn
               when '-1' then -1
               else 1
             end
           )
           as abap.dec(23,2)
         )
         as /eacm/zimmg
       )                         as Zimmg
}
group by
  do.vbeln,
  do.belnr,
  do.zcdaz,
  do.fkdat,
  do.knrza,
  do.waerk,
  do.zlord,
  do.zimiidd,
  sign.zsegn
