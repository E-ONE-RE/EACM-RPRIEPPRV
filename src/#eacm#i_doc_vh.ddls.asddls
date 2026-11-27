@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Documenti da zprdo'
@Metadata.ignorePropagatedAnnotations: true
define view entity /EACM/I_DOC_VH
  as select distinct from /eacm/prdo
{

  key vbeln                as Vbeln,
  key belnr                as Belnr,
      fkdat                as Fkdat,
      cast(knrza as kunnr) as knrza
}
