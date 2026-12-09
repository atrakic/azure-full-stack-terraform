<!-- BEGIN_TF_DOCS -->


## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >=3.86.0 |
| <a name="requirement_docker"></a> [docker](#requirement\_docker) | 3.6.2 |

## Providers

No providers.

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_api"></a> [api](#module\_api) | ./modules/app | n/a |
| <a name="module_base"></a> [base](#module\_base) | ./modules/base | n/a |
| <a name="module_monitoring"></a> [monitoring](#module\_monitoring) | ./modules/monitoring | n/a |
| <a name="module_naming"></a> [naming](#module\_naming) | git::https://github.com/Azure/terraform-azurerm-naming.git | 75d5afae4cb01f4446025e81f76af6b60c1f927b |
| <a name="module_web"></a> [web](#module\_web) | ./modules/app | n/a |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_auth_settings_v2"></a> [auth\_settings\_v2](#input\_auth\_settings\_v2) | App Service Easy Auth v2 settings for the web app. | `map(any)` | `{}` | no |
| <a name="input_container_registry"></a> [container\_registry](#input\_container\_registry) | Container Registry configuration. | <pre>object({<br/>    sku_name                  = string<br/>    geo_replication_location = string<br/>  })</pre> | <pre>{<br/>  "geo_replication_location": null,<br/>  "sku_name": "Standard"<br/>}</pre> | no |
| <a name="input_cors_origin"></a> [cors\_origin](#input\_cors\_origin) | Allowed CORS origin for the web frontend (e.g. https://myapp.azurewebsites.net). Leave empty to emit no Access-Control-Allow-Origin header (most restrictive). | `string` | `""` | no |
| <a name="input_image_tag"></a> [image\_tag](#input\_image\_tag) | Immutable container image tag used for deployments. | `string` | `"latest"` | no |
| <a name="input_location"></a> [location](#input\_location) | The Azure region where all resources will be deployed. | `string` | `"northeurope"` | no |
| <a name="input_monitoring_settings"></a> [monitoring\_settings](#input\_monitoring\_settings) | Monitoring resource configuration and optional OTLP Collector endpoint for API telemetry. | <pre>object({<br/>    enabled = bool<br/>    applications = map(object({<br/>      application_type = string<br/>    }))<br/>    otlp_collector_endpoint = optional(string)<br/>  })</pre> | `null` | no |
| <a name="input_resource_group_name"></a> [resource\_group\_name](#input\_resource\_group\_name) | Optional existing resource group name. If omitted, a resource group is created. | `string` | `null` | no |
| <a name="input_service_plans"></a> [service\_plans](#input\_service\_plans) | Optional per-app App Service Plan overrides; defaults are composed in root locals. | <pre>object({<br/>    api = object({<br/>      sku_name     = string<br/>      worker_count = number<br/>    })<br/>    web = object({<br/>      sku_name     = string<br/>      worker_count = number<br/>    })<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_api"></a> [api](#output\_api) | API service hostname and deployment details. |
| <a name="output_azurerm_container_registry_name"></a> [azurerm\_container\_registry\_name](#output\_azurerm\_container\_registry\_name) | The name of the Azure Container Registry. |
| <a name="output_location"></a> [location](#output\_location) | The location of the resource. |
| <a name="output_web"></a> [web](#output\_web) | Web frontend hostname and deployment details. |
<!-- END_TF_DOCS -->