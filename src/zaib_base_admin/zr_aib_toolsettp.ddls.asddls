@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'AI Bridge: Toolset'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZR_AIB_ToolsetTP
  as select from zaib_toolset
  association [0..1] to ZI_AIB_StatusVH as _Status on $projection.Status = _Status.Status
{
  key toolset               as Toolset,
      status                as Status,
      responsible           as Responsible,
      description           as Description,
      @Semantics.user.lastChangedBy: true
      last_changed_by       as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at       as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,
      _Status
}
