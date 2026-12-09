# monitoring

Creates workspace-based Application Insights resources for each configured application, connected to one shared 30-day Log Analytics workspace. The module is always called from the root module; `monitoring_settings.enabled` controls whether its resources are created.

## Inputs

| Name | Description | Type | Required |
|------|-------------|------|:--------:|
| `name` | Base name used to name monitoring resources. | `string` | yes |
| `location` | Azure region for monitoring resources. | `string` | yes |
| `resource_group_name` | Resource group where monitoring resources are deployed. | `string` | yes |
| `monitoring_settings` | Enables monitoring and maps application keys to Application Insights application types. | `object({ enabled = bool, applications = map(object({ application_type = string })) })` | yes |
| `tags` | Tags applied to monitoring resources. | `map(string)` | no |

## Outputs

| Name | Description |
|------|-------------|
| `application_insights_connection_strings` | Connection strings keyed by application name; empty when monitoring is disabled. |
