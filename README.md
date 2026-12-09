# azure-full-stack-terraform
[![Terraform CI](https://github.com/atrakic/azure-full-stack-terraform/actions/workflows/ci.yml/badge.svg)](https://github.com/atrakic/azure-full-stack-terraform/actions/workflows/ci.yml)
[![Docker Compose CI](https://github.com/atrakic/azure-full-stack-terraform/actions/workflows/ci-docker-compose.yml/badge.svg)](https://github.com/atrakic/azure-full-stack-terraform/actions/workflows/ci-docker-compose.yml)
[![Terraform Docs](https://github.com/atrakic/azure-full-stack-terraform/actions/workflows/docs.yml/badge.svg)](https://github.com/atrakic/azure-full-stack-terraform/actions/workflows/docs.yml)
[![license](https://img.shields.io/github/license/atrakic/azure-full-stack-terraform.svg)](https://github.com/atrakic/azure-full-stack-terraform/blob/main/LICENSE)

> Highly configurable terraform module for deploying containerized workload with Azure App Service.

## Architecture

```mermaid
flowchart LR
    Browser --> Web
    Web -->|/api/v1| API
    Web -.->|pull image| ACR
    API -.->|pull image| ACR
    Web -.-> WebInsights
    API -.-> ApiInsights
    WebInsights -.-> Logs
    ApiInsights -.-> Logs

    subgraph Azure
        ACR["Container Registry"]
        Web["Linux Web App<br/>Static app(OIDC)"]
        API["Linux Web App<br/>API"]
        WebInsights["Web Application Insights"]
        ApiInsights["API Application Insights"]
        Logs["Shared Log Analytics Workspace"]
        ApiPlan["API Linux App Service Plan"]
        WebPlan["Web Linux App Service Plan"]
    end

    ApiPlan -.-> API
    WebPlan -.-> Web
```

API and web telemetry have separate Application Insights resources for service-level filtering and alerting, but share one Log Analytics workspace to keep workspace count and retention configuration simple. Workspace ingestion is the primary ongoing monitoring cost; the 30-day retention setting avoids longer-than-needed storage. The Go API and Nginx container still need application-level instrumentation to emit useful traces and metrics; setting the connection string alone does not instrument either process.

The API and web apps each use a dedicated Linux App Service Plan, configured independently through `service_plans` in the root module. This allows per-service SKU and worker-count changes and separates their compute scaling; each plan incurs separate App Service Plan costs.

## Deployment

### GitHub Actions

[.github/workflows/deploy.yml](./.github/workflows/deploy.yml) Authenticates to Azure, provisions the base resources, logs Docker in to ACR, builds tagged images, and deploys the Web Apps. Web Apps use system-assigned managed identities to pull images from ACR.


### Local

```bash
az account show || az login
terraform init
terraform plan
terraform apply
```

The GitHub Actions deployment workflow also provisions the base resources first and deploys container images tagged with the Git commit SHA.

![](./docs/screenshot.png)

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
| <a name="input_monitoring_settings"></a> [monitoring\_settings](#input\_monitoring\_settings) | Monitoring resource configuration. | <pre>object({<br/>    enabled = bool<br/>    applications = map(object({<br/>      application_type = string<br/>    }))<br/>  })</pre> | `null` | no |
| <a name="input_resource_group_name"></a> [resource\_group\_name](#input\_resource\_group\_name) | Optional existing resource group name. If omitted, a resource group is created. | `string` | `null` | no |
| <a name="input_service_plans"></a> [service\_plans](#input\_service\_plans) | Optional API and web App Service Plan overrides. When unset, root locals configure both with `B2` and 1 worker. Each app module validates its own plan settings. | <pre>object({<br/>    api = object({ sku_name = string, worker_count = number })<br/>    web = object({ sku_name = string, worker_count = number })<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_api"></a> [api](#output\_api) | API service hostname and deployment details. |
| <a name="output_azurerm_container_registry_name"></a> [azurerm\_container\_registry\_name](#output\_azurerm\_container\_registry\_name) | The name of the Azure Container Registry. |
| <a name="output_location"></a> [location](#output\_location) | The location of the resource. |
| <a name="output_web"></a> [web](#output\_web) | Web frontend hostname and deployment details. |
<!-- END_TF_DOCS -->

## Web App Authentication

The web app supports App Service Easy Auth v2 for Microsoft Entra ID, Microsoft, Google, GitHub, Facebook, Apple, Twitter, Azure Static Web Apps, and custom OIDC providers.

Use `auth_settings_v2` in `terraform.tfvars`; examples for all providers are included in [terraform.tfvars.example](./terraform.tfvars.example). Store provider secrets as App Service app settings and reference them by `*_PROVIDER_AUTHENTICATION_SECRET` setting name.

## CORS Configuration

The web frontend proxies API requests through nginx (`/api` -> API host). Cross-Origin Resource Sharing (CORS) headers are baked into the nginx config at **Docker build time** via the `CORS_ORIGIN` build argument.

### Behaviour

| `CORS_ORIGIN` value               | CORS headers emitted                                                    | Effect                                                  |
| --------------------------------- | ----------------------------------------------------------------------- | ------------------------------------------------------- |
| _(empty, default)_                | _(none)_                                                                | Most restrictive — browser blocks cross-origin requests |
| `https://myapp.azurewebsites.net` | `Access-Control-Allow-Origin: https://myapp.azurewebsites.net` (+ Methods & Headers) | Only that exact origin is allowed          |

### Setting a restricted origin via Terraform

```hcl
# terraform.tfvars
cors_origin = "https://webXXXXX.azurewebsites.net"
```

Or pass it at plan/apply time:

```bash
terraform apply -var='cors_origin=https://webXXXXX.azurewebsites.net'
```

### Setting a restricted origin at Docker build time (local)

```bash
docker build \
  --build-arg API_HOST=api:3000 \
  --build-arg API_SCHEME=http \
  --build-arg API_ENDPOINT=/api/v1 \
  --build-arg CORS_ORIGIN=https://myapp.example.com \
  src/web/
```

> **Note:** Wildcard (`*`) is intentionally not supported. To open access during local development use the Docker Compose setup, which runs both services on the same origin.
