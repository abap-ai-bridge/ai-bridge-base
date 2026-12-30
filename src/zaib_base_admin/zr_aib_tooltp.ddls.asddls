@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'AI Bridge: Tool'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZR_AIB_ToolTP
  as select from zaib_tool
  composition [0..*] of ZR_AIB_ToolFieldTP as _Field
  association [0..1] to ZR_AIB_ToolsetTP   as _Toolset on $projection.Toolset = _Toolset.Toolset
  association [0..1] to ZI_AIB_StatusVH    as _Status  on $projection.Status = _Status.Status
{
  key tool_name             as ToolName,
      toolset               as Toolset,
      class_name            as ClassName,
      source                as SourceView,
      status                as Status,
      max_rows              as MaxRows,
      description           as Description,
      @Semantics.user.lastChangedBy: true
      last_changed_by       as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at       as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,
      _Field,
      _Toolset,
      _Status
}
