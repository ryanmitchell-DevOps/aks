variable "subscription_id" {
  description = "Azure subscription ID to deploy into."
  type        = string
}

variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "uksouth"
}

variable "environment" {
  description = "Environment name, used in resource naming and tags."
  type        = string
  default     = "prod"
}

variable "project" {
  description = "Short project identifier, used in resource naming."
  type        = string
  default     = "aks"
}

variable "acr_name" {
  description = "Globally-unique ACR name (alphanumeric only)."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version. Leave null for the AKS regional default, but pin it for production."
  type        = string
  default     = null
}

variable "admin_group_object_ids" {
  description = "Azure AD group object IDs granted cluster-admin via AAD/Azure RBAC."
  type        = list(string)
  default     = []
}

variable "authorized_ip_ranges" {
  description = "CIDRs allowed to reach the public API server. Empty = unrestricted (not recommended for prod)."
  type        = list(string)
  default     = []
}

variable "private_cluster_enabled" {
  description = "Expose the API server only over a private endpoint. Requires private DNS / connectivity to manage."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Additional tags merged into the defaults."
  type        = map(string)
  default     = {}
}
