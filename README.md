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
    Browser -.->|JavaScript SDK| WebInsights
    API -.->|OTLP| Collector
    Collector -.->|Azure Monitor OTLP| ApiInsights
    WebInsights -.-> Logs
    ApiInsights -.-> Logs

    subgraph Azure
        ACR["ACR"]
        Web["Linux Web App<br/>Static app(OIDC)"]
        API["Linux Web App<br/>API"]
        WebInsights["Web Application Insights"]
        ApiInsights["API Application Insights"]
        Logs["Log Analytics Workspace"]
        ApiPlan["API Linux App Service Plan"]
        WebPlan["Web Linux App Service Plan"]
    end

    Collector["External OTel Collector"]
    ApiPlan -.-> API
    WebPlan -.-> Web
```

### Monitoring

![](./docs/monitoring.png)

Terraform creates separate Application Insights resources for API and web telemetry, sharing one Log Analytics workspace. The Go API exports HTTP traces and metrics over OTLP. Azure Monitor uses delta metric temporality; the local Compose stack overrides this to cumulative for Prometheus. Set `monitoring_settings.otlp_collector_endpoint` to a reachable OTLP Collector; configure it with endpoints from an OTLP-enabled Application Insights resource or DCR. The collector's managed identity needs the **Monitoring Metrics Publisher** role on the DCR. Terraform does not provision this collector or the OTLP ingestion setup.

See the [Azure Monitor OTLP ingestion guide](https://learn.microsoft.com/en-us/azure/azure-monitor/containers/opentelemetry-protocol-ingestion) for details. The web dashboard uses the Application Insights JavaScript SDK for page views, fetch dependencies, and JavaScript errors. Its connection string is embedded in the static image at build time and is a public identifier, not a secret.

### Service plan
The API and web apps each use a dedicated Linux App Service Plan, configured independently through `service_plans` in the root module. This allows per-service SKU and worker-count changes and separates their compute scaling; each plan incurs separate App Service Plan costs.

## Deployment

### GitHub Actions

[.github/workflows/deploy.yml](./.github/workflows/deploy.yml) Authenticates to Azure, provisions the base resources, logs Docker in to ACR, builds tagged images, and deploys the Web Apps. Web Apps use system-assigned managed identities to pull images from ACR.

### Manual deployment

```bash
az account show || az login
terraform init
terraform plan
terraform apply
```

## Screenshot

![](./docs/screenshot.png)


## Local development

### Docker Compose deployment

Start the app and local Grafana observability stack from the repository root:

```bash
docker compose -f compose.yml -f compose.monitoring.yml up --build -d
```

| Service | URL |
|---|---|
| Web dashboard | [http://localhost:8080](http://localhost:8080) |
| API root | [http://localhost:3000/](http://localhost:3000/) |
| API system information (also proxied through web) | [http://localhost:3000/v1](http://localhost:3000/v1) or [http://localhost:8080/api/v1](http://localhost:8080/api/v1) |
| API health | [http://localhost:3000/health](http://localhost:3000/health) |
| Swagger UI | [http://localhost:3000/swagger/index.html](http://localhost:3000/swagger/index.html) |
| Swagger JSON | [http://localhost:3000/docs/swagger.json](http://localhost:3000/docs/swagger.json) |
| Grafana | [http://localhost:3001](http://localhost:3001) |
| Prometheus | [http://localhost:9090](http://localhost:9090) |
| Loki API | [http://localhost:3100](http://localhost:3100) |
| Alloy UI | [http://localhost:12345](http://localhost:12345) |
| OTLP/HTTP receiver | `http://localhost:4318` |
| OTLP/gRPC receiver | `localhost:4317` |

Grafana starts with Prometheus and Loki data sources and a **Local Observability** dashboard provisioned. It shows API request rate, API p95 response time, web request rate, active web connections, and web access/error logs. Open `http://localhost:8080` or `http://localhost:3000/v1` to generate traffic. The login form is disabled and anonymous Viewer access is enabled; Grafana is published only on localhost. In **Explore**, select Loki and query `{service="web"}` for web logs, or select Prometheus to query API and web metrics.


The web container writes Nginx access and error logs to a shared volume that Alloy reads and sends to Loki. Prometheus scrapes Nginx exporter metrics, including request rate and active connections. The Collector exports API metrics for Prometheus to scrape; traces remain available in Collector logs:


```bash
docker compose -f compose.yml -f compose.monitoring.yml logs -f otel-collector
```

Stop the stack with `docker compose -f compose.yml -f compose.monitoring.yml down`. Data is retained in named volumes; add `-v` to `down` only when you want to delete it. The Nginx status endpoint is restricted to the web container's loopback interface, and the log volume and exporter port are not published to the host. Published service ports are bound to localhost.


### Stress test
To generate local API traffic and web access logs for the dashboard with `bash ./tests/stress.sh`.


## Terraform docs

[README.TF.md](./README.TF.md)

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