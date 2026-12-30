@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AI Bridge: Kind of Filter'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.resultSet.sizeCategory: #XS
define view entity ZI_AIB_FilterKindVH
  as select from I_Language
{
      @EndUserText.label: 'Filter'
      @ObjectModel.text.element: ['FilterKindName']
  key cast( '' as abap.char( 1 ) ) as FilterKind,
      @EndUserText.label: 'Meaning'
      cast( 'One value' as abap.char( 40 ) ) as FilterKindName
}
where
  Language = 'E'
union all select from I_Language
{
  key cast( 'R' as abap.char( 1 ) ) as FilterKind,
      cast( 'Range (From and To)' as abap.char( 40 ) ) as FilterKindName
}
where
  Language = 'E'
union all select from I_Language
{
  key cast( 'L' as abap.char( 1 ) ) as FilterKind,
      cast( 'List of values' as abap.char( 40 ) ) as FilterKindName
}
where
  Language = 'E'
