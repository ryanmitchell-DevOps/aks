variable "name" {
  description = "Name of the container registry. Must be globally unique and alphanumeric only."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9]{5,50}$", var.name))
    error_message = "ACR name must be 5-50 alphanumeric characters (no hyphens or symbols)."
  }
}

variable "resource_group_name" {
  description = "Name of the resource group the registry is created in."
  type        = string
}

variable "location" {
  description = "Azure region for the registry."
  type        = string
}

variable "sku" {
  description = "SKU of the container registry."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.sku)
    error_message = "ACR sku must be one of Basic, Standard, or Premium."
  }
}

variable "admin_enabled" {
  description = "Whether the admin user is enabled. Keep false and use managed identity / RBAC instead."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to the registry."
  type        = map(string)
  default     = {}
}
