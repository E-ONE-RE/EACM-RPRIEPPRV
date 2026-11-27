@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Riepilogo per fattura'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define root view entity /EACM/C_RIEPINV
  provider contract transactional_query
  as projection on /EACM/I_RIEPINV
{
  key Vbeln,
  key Belnr,
  key Zcdaz,
      Fkdat,
      Knrza,
      Waerk,
      @Semantics.amount.currencyCode: 'Waerk'
      Zlord,
      @Semantics.amount.currencyCode: 'Waerk'
      Zimiidd,
      @Semantics.amount.currencyCode: 'Waerk'
      Zimco,
      @Semantics.amount.currencyCode: 'Waerk'
      Zimmg
}
 