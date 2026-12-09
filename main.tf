terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">=3.86.0"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = "3.6.2"
    }
  }
}

# https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs
provider "azurerm" {
  # OpenID Connect is an authentication method that uses short-lived tokens
  #use_oidc = true
  #resource_provider_registrations = "none" # This is only required when the User, Service Principal, or Identity running Terraform lacks the permissions to register Azure Resource Providers.
  features {
    #resource_group {
    #  prevent_deletion_if_contains_resources = true
    #}
  }
}

# variables
variable "location" {
  description = "The Azure region where all resources will be deployed."
  type        = string
  default     = "northeurope"
}

variable "resource_group_name" {
  description = "Optional existing resource group name. If omitted, a resource group is created."
  type        = string
  default     = null
}

variable "container_registry" {
  description = "Container Registry configuration."
  type = object({
    sku_name                  = string
    geo_replication_location = string
  })
  default = {
    sku_name                  = "Standard"
    geo_replication_location = null
  }

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.container_registry.sku_name)
    error_message = "container_registry.sku_name must be Basic, Standard, or Premium."
  }
}

variable "cors_origin" {
  description = "Allowed CORS origin for the web frontend (e.g. https://myapp.azurewebsites.net). Leave empty to emit no Access-Control-Allow-Origin header (most restrictive)."
  type        = string
  default     = ""
  validation {
    condition     = var.cors_origin == "" || can(regex("^https://[^/]+$", var.cors_origin))
    error_message = "cors_origin must be empty or an exact HTTPS origin without a path."
  }
}

variable "image_tag" {
  description = "Immutable container image tag used for deployments."
  type        = string
  default     = "latest"
}

variable "service_plan" {
  description = "App Service Plan configuration."
  type = object({
    sku_name      = string
    worker_count = number
  })
  default = {
    sku_name      = "B2"
    worker_count = 1
  }

  validation {
    condition     = var.service_plan.worker_count >= 1 && var.service_plan.worker_count <= 10
    error_message = "service_plan.worker_count must be between 1 and 10."
  }
}

variable "auth_settings_v2" {
  description = "App Service Easy Auth v2 settings for the web app."
  type        = map(any)
  default     = {}
}

variable "monitoring_settings" {
  description = "Monitoring resource configuration."
  type = object({
    enabled = bool
    applications = map(object({
      application_type = string
    }))
  })
  default = null

  validation {
    condition = var.monitoring_settings == null ? true : (
      !var.monitoring_settings.enabled || alltrue([
        for app in ["api", "web"] : contains(keys(var.monitoring_settings.applications), app)
      ])
    )
    error_message = "When monitoring is enabled, applications must include api and web entries."
  }
}

locals {
  name = module.naming.resource_group.name_unique
  monitoring_settings = var.monitoring_settings == null ? {
    enabled = true
    applications = {
      api = {
        application_type = "web"
      }
      web = {
        application_type = "web"
      }
    }
  } : var.monitoring_settings
  tags = merge(
    {
      Environment = terraform.workspace
      Owner       = "atrakic"
      Project     = "azure-linux-web-app"
      ManagedBy   = "terraform"
    },
  )
}

# main

# This ensures we have unique CAF compliant names for our resources.
module "naming" {
  source = "git::https://github.com/Azure/terraform-azurerm-naming.git?ref=75d5afae4cb01f4446025e81f76af6b60c1f927b" # commit hash of version 5.0.0
}

module "base" {
  source = "./modules/base"

  location                     = var.location
  name                         = local.name
  tags                         = local.tags
  resource_group_name          = var.resource_group_name
  acr_geo_replication_location = var.container_registry.geo_replication_location
  acr_sku_name                 = var.container_registry.sku_name
  service_plan_sku_name        = var.service_plan.sku_name
  service_plan_worker_count    = var.service_plan.worker_count
}

module "monitoring" {
  source = "./modules/monitoring"

  name                = local.name
  location            = var.location
  resource_group_name = module.base.azurerm_resource_group_name
  tags                = local.tags
  monitoring_settings = local.monitoring_settings
}

module "api" {
  source = "./modules/app"

  location            = var.location
  name                = "api${local.name}"
  resource_group_name = module.base.azurerm_resource_group_name
  image_context       = path.module
  docker_image_name   = "${module.base.azurerm_container_registry_login_server}/${local.name}-api:${var.image_tag}"
  dockerfile          = "${path.module}/src/api/Dockerfile"
  service_plan_id     = module.base.azurerm_service_plan_id
  acr_id              = module.base.azurerm_container_registry_id
  site_config = {
    docker_registry_url = "https://${module.base.azurerm_container_registry_login_server}"
    health_check_path   = "/health"
  }
  app_settings = merge(
    {
      "WEBSITES_PORT" = "3000"
    },
    local.monitoring_settings.enabled ? {
      "APPLICATIONINSIGHTS_CONNECTION_STRING" = module.monitoring.application_insights_connection_strings["api"]
    } : {}
  )
  tags = merge({ api = module.naming.function_app.name_unique }, local.tags)
}

module "web" {
  source = "./modules/app"

  location            = var.location
  name                = "web${local.name}"
  resource_group_name = module.base.azurerm_resource_group_name
  image_context       = path.module
  docker_image_name   = "${module.base.azurerm_container_registry_login_server}/${local.name}-web:${var.image_tag}"
  dockerfile          = "${path.module}/src/web/Dockerfile"
  service_plan_id     = module.base.azurerm_service_plan_id
  acr_id              = module.base.azurerm_container_registry_id
  site_config = {
    docker_registry_url = "https://${module.base.azurerm_container_registry_login_server}"
    health_check_path   = "/health"
  }
  app_settings = merge(
    {
      "WEBSITES_PORT" = "8080"
    },
    local.monitoring_settings.enabled ? {
      "APPLICATIONINSIGHTS_CONNECTION_STRING" = module.monitoring.application_insights_connection_strings["web"]
    } : {}
  )
  auth_settings_v2 = var.auth_settings_v2
  build_args = {
    API_HOST     = module.api.default_hostname
    API_SCHEME   = "https"
    API_ENDPOINT = "/api/v1"
    CORS_ORIGIN  = var.cors_origin
  }
  tags = merge({ app = module.naming.function_app.name_unique }, local.tags)
}

output "location" {
  description = "The location of the resource."
  value       = var.location
}

output "azurerm_container_registry_name" {
  description = "The name of the Azure Container Registry."
  value       = module.base.azurerm_container_registry_name
}

output "api" {
  description = "API service hostname and deployment details."
  value = {
    tags             = local.tags
    default_hostname = module.api.default_hostname
  }
}

output "web" {
  description = "Web frontend hostname and deployment details."
  value = {
    tags             = local.tags
    default_hostname = module.web.default_hostname
    cors             = var.cors_origin
  }
}
