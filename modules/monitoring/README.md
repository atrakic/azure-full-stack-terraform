# monitoring

Creates separate workspace-based Application Insights resources for the API and web apps, connected to one shared 30-day Log Analytics workspace.

## Inputs

| Name | Description | Type | Required |
|------|-------------|------|:--------:|
| `name` | Base name used to name monitoring resources. | `string` | yes |
| `location` | Azure region for monitoring resources. | `string` | yes |
| `resource_group_name` | Resource group where monitoring resources are deployed. | `string` | yes |
| `tags` | Tags applied to monitoring resources. | `map(string)` | no |

## Outputs

| Name | Description |
|------|-------------|
| `api_application_insights_connection_string` | Connection string for API telemetry. |
| `web_application_insights_connection_string` | Connection string for web telemetry. |
