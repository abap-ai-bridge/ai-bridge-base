@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AI Bridge: Kind of an Access Point'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.resultSet.sizeCategory: #XS
define view entity ZI_AIB_AccessKindVH
  as select from I_Language
{
      @EndUserText.label: 'Kind'
      @ObjectModel.text.element: ['KindName']
  key cast( '' as abap.char( 1 ) ) as Kind,
      @EndUserText.label: 'Meaning'
      cast( 'Server for AI clients' as abap.char( 40 ) ) as KindName
}
where
  Language = 'E'
union all select from I_Language
{
  key cast( 'P' as abap.char( 1 ) ) as Kind,
      cast( 'Process that calls a model' as abap.char( 40 ) ) as KindName
}
where
  Language = 'E'
