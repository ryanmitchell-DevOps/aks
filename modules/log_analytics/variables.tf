variable "name_prefix" {
  description = "Prefix applied to all resource names (e.g. \"aks-dev\")."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group the workspace is created in."
  type        = string
}

variable "location" {
  description = "Azure region for the workspace."
  type        = string
}

variable "sku" {
  description = "SKU of the Log Analytics workspace."
  type        = string
  default     = "PerGB2018"
}

variable "retention_in_days" {
  description = "Number of days to retain logs."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags applied to the workspace."
  type        = map(string)
  default     = {}
}
