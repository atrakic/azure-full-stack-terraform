variable "name" {
  description = "Base name used to name monitoring resources."
  type        = string
}

variable "location" {
  description = "Azure region for monitoring resources."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group where monitoring resources are deployed."
  type        = string
}

variable "tags" {
  description = "Tags applied to monitoring resources."
  type        = map(string)
  default     = {}
}

variable "monitoring_settings" {
  description = "Enables monitoring resources and configures Application Insights per application."
  type = object({
    enabled = bool
    applications = map(object({
      application_type = string
    }))
  })
}

resource "azurerm_log_analytics_workspace" "this" {
  for_each            = var.monitoring_settings.enabled ? { main = true } : {}
  name                = "${var.name}-logs"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

resource "azurerm_application_insights" "this" {
  for_each = var.monitoring_settings.enabled ? var.monitoring_settings.applications : {}

  name                = "${var.name}-${each.key}"
  location            = var.location
  resource_group_name = var.resource_group_name
  application_type    = each.value.application_type
  workspace_id        = azurerm_log_analytics_workspace.this["main"].id
  tags                = var.tags
}

output "application_insights_connection_strings" {
  description = "Application Insights connection strings, keyed by application."
  value = {
    for application, insights in azurerm_application_insights.this :
    application => insights.connection_string
  }
}
