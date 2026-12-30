@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AI Bridge: Status'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.resultSet.sizeCategory: #XS
define view entity ZI_AIB_StatusVH
  as select from I_Language
{
      @EndUserText.label: 'Status'
      @ObjectModel.text.element: ['StatusName']
  key cast( 'D' as abap.char( 1 ) ) as Status,
      @EndUserText.label: 'Meaning'
      cast( 'Draft' as abap.char( 40 ) ) as StatusName
}
where
  Language = 'E'
union all select from I_Language
{
  key cast( 'R' as abap.char( 1 ) ) as Status,
      cast( 'Released' as abap.char( 40 ) ) as StatusName
}
where
  Language = 'E'
union all select from I_Language
{
  key cast( 'P' as abap.char( 1 ) ) as Status,
      cast( 'Deprecated' as abap.char( 40 ) ) as StatusName
}
where
  Language = 'E'
union all select from I_Language
{
  key cast( 'X' as abap.char( 1 ) ) as Status,
      cast( 'Removed' as abap.char( 40 ) ) as StatusName
}
where
  Language = 'E'
