variable "tags" {
  description = "A map of tags to assign to the resources."
  type        = map(any)
  default     = {}
}

variable "location" {
  description = "The Azure region where resources will be deployed."
  type        = string
}

variable "name" {
  description = "The base name used for naming Azure resources."
  type        = string
}

variable "resource_group_name" {
  description = "Optional existing resource group name. If omitted, a resource group is created."
  type        = string
  default     = null
}

variable "acr_geo_replication_location" {
  description = "Optional secondary Azure region for Container Registry geo-replication."
  type        = string
  default     = null
}

variable "acr_sku_name" {
  description = "The Azure Container Registry SKU."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.acr_sku_name)
    error_message = "acr_sku_name must be Basic, Standard, or Premium."
  }
}

variable "service_plan_sku_name" {
  description = "The App Service Plan SKU."
  type        = string
  default     = "B2"

  validation {
    condition     = length(trimspace(var.service_plan_sku_name)) > 0
    error_message = "service_plan_sku_name must not be empty."
  }
}

variable "service_plan_worker_count" {
  description = "The number of App Service Plan workers."
  type        = number
  default     = 1

  validation {
    condition     = var.service_plan_worker_count >= 1 && var.service_plan_worker_count <= 10
    error_message = "service_plan_worker_count must be between 1 and 10."
  }
}

locals {
  azurerm_resource_group_name = coalesce(var.resource_group_name, "${var.name}-rg")
  azurerm_resource_group_location = var.resource_group_name == null ? var.location : data.azurerm_resource_group.existing[0].location
  azurerm_resource_group_id       = var.resource_group_name == null ? azurerm_resource_group.this[0].id : data.azurerm_resource_group.existing[0].id
}

data "azurerm_resource_group" "existing" {
  count = var.resource_group_name == null ? 0 : 1
  name  = var.resource_group_name
}

resource "azurerm_resource_group" "this" {
  count    = var.resource_group_name == null ? 1 : 0
  name     = local.azurerm_resource_group_name
  location = var.location
  tags     = var.tags
}

resource "azurerm_container_registry" "this" {
  # checkov:skip=CKV_AZURE_139: "GitHub-hosted runners require public ACR access until private networking is deployed."
  # checkov:skip=CKV_AZURE_167: "Standard SKU is intentionally used for this demo."
  # checkov:skip=CKV_AZURE_233: "Standard SKU does not support zone redundancy."
  # checkov:skip=CKV_AZURE_165: "Standard SKU does not support geo-replication."
  # checkov:skip=CKV_AZURE_237: "Standard SKU does not support dedicated data endpoints."
  # checkov:skip=CKV_AZURE_164: "Content trust is unavailable on Standard SKU."
  # checkov:skip=CKV_AZURE_166: "Quarantine and image verification are unavailable on Standard SKU."
  name                          = "${var.name}reg" # alpha numeric characters only are allowed
  resource_group_name           = local.azurerm_resource_group_name
  location                      = local.azurerm_resource_group_location
  sku                           = var.acr_sku_name
  admin_enabled                 = false
  public_network_access_enabled = true
  data_endpoint_enabled         = var.acr_sku_name == "Premium" ? true : null
  zone_redundancy_enabled       = var.acr_sku_name == "Premium" ? true : null
  quarantine_policy_enabled     = var.acr_sku_name == "Premium" ? true : null

  dynamic "retention_policy" {
    for_each = var.acr_sku_name == "Premium" ? [1] : []
    content {
      days    = 7
      enabled = true
    }
  }

  dynamic "trust_policy" {
    for_each = var.acr_sku_name == "Premium" ? [1] : []
    content {
      enabled = true
    }
  }

  dynamic "georeplications" {
    for_each = var.acr_sku_name == "Premium" && var.acr_geo_replication_location != null ? [1] : []
    content {
      location                = var.acr_geo_replication_location
      zone_redundancy_enabled = true
    }
  }

  tags = var.tags
}

resource "azurerm_service_plan" "this" {
  name                = "${var.name}-plan"
  resource_group_name = local.azurerm_resource_group_name
  location            = local.azurerm_resource_group_location
  os_type             = "Linux"
  # checkov:skip=CKV_AZURE_225:"Ensure the App Service Plan is zone redundant"
  # checkov:skip=CKV_AZURE_233: "Ensure Azure Container Registry (ACR) is zone redundant"
  # checkov:skip=CKV_AZURE_211:"Ensure App Service plan suitable for production use"
  sku_name = var.service_plan_sku_name
  # checkov:skip=CKV_AZURE_212:"Ensure App Service has a minimum number of instances for failover"
  worker_count = var.service_plan_worker_count
  tags         = var.tags
}

resource "azurerm_application_insights" "this" {
  name                = "${var.name}-appinsights"
  location            = local.azurerm_resource_group_location
  resource_group_name = local.azurerm_resource_group_name
  application_type    = "other"
}

# Outputs

output "azurerm_resource_group_id" {
  description = "The ID of the Azure Resource Group."
  value       = local.azurerm_resource_group_id
}

output "azurerm_resource_group_name" {
  description = "The name of the Azure Resource Group."
  value       = local.azurerm_resource_group_name
}

output "azurerm_container_registry_id" {
  description = "The ID of the Azure Container Registry."
  value       = azurerm_container_registry.this.id
}

output "azurerm_container_registry_login_server" {
  description = "The login server URL of the Azure Container Registry."
  value       = azurerm_container_registry.this.login_server
}

output "azurerm_container_registry_name" {
  description = "The name of the Azure Container Registry."
  value       = azurerm_container_registry.this.name
}

output "azurerm_service_plan_id" {
  description = "The ID of the Azure App Service Plan."
  value       = azurerm_service_plan.this.id
}

output "application_insights_connection_string" {
  description = "The connection string for Application Insights."
  value       = azurerm_application_insights.this.connection_string
}

output "application_insights_instrumentation_key" {
  description = "The instrumentation key for Application Insights."
  value       = azurerm_application_insights.this.instrumentation_key
}
