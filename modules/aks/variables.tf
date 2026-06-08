variable "cluster_name" {
  description = "Name of the AKS cluster."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group the cluster is created in."
  type        = string
}

variable "location" {
  description = "Azure region for the cluster."
  type        = string
}

variable "dns_prefix" {
  description = "DNS prefix used when creating the managed cluster."
  type        = string
}

variable "kubernetes_version" {
  description = "Version of Kubernetes to use. Leave null to use the AKS default for the region."
  type        = string
  default     = null
}

variable "sku_tier" {
  description = "SKU tier of the cluster. Use \"Standard\" (uptime SLA) for production, \"Free\" for dev."
  type        = string
  default     = "Free"

  validation {
    condition     = contains(["Free", "Standard", "Premium"], var.sku_tier)
    error_message = "sku_tier must be one of Free, Standard, or Premium."
  }
}

variable "subnet_id" {
  description = "Resource ID of the subnet the node pools are deployed into."
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace for Container Insights."
  type        = string
}

variable "acr_id" {
  description = "Resource ID of the ACR to grant the kubelet identity AcrPull on. Set to null to skip."
  type        = string
  default     = null
}

# ---- System (default) node pool ----

variable "system_node_pool" {
  description = "Configuration for the system (default) node pool."
  type = object({
    vm_size             = string
    node_count          = number
    min_count           = number
    max_count           = number
    os_disk_size_gb     = optional(number, 128)
    only_critical_addons = optional(bool, true)
    max_pods            = optional(number, 30)
    zones               = optional(list(string), ["1", "2", "3"])
  })
  default = {
    vm_size              = "Standard_D2s_v5"
    node_count           = 2
    min_count            = 2
    max_count            = 4
    only_critical_addons = true
  }
}

# ---- Additional user node pools ----

variable "user_node_pools" {
  description = "Map of additional user node pools keyed by pool name."
  type = map(object({
    vm_size         = string
    node_count      = number
    min_count       = number
    max_count       = number
    os_disk_size_gb = optional(number, 128)
    max_pods        = optional(number, 30)
    zones           = optional(list(string), ["1", "2", "3"])
    node_labels     = optional(map(string), {})
    node_taints     = optional(list(string), [])
  }))
  default = {}
}

# ---- Networking ----

variable "network_plugin" {
  description = "Network plugin: \"azure\" (Azure CNI) or \"kubenet\"."
  type        = string
  default     = "azure"
}

variable "network_policy" {
  description = "Network policy engine: \"azure\", \"calico\", or \"cilium\"."
  type        = string
  default     = "calico"
}

variable "service_cidr" {
  description = "CIDR for Kubernetes service IPs. Must not overlap the subnet."
  type        = string
  default     = "10.1.0.0/16"
}

variable "dns_service_ip" {
  description = "IP address within service_cidr used by kube-dns."
  type        = string
  default     = "10.1.0.10"
}

# ---- Identity / access ----

variable "admin_group_object_ids" {
  description = "List of Azure AD group object IDs granted cluster-admin via AAD integration."
  type        = list(string)
  default     = []
}

variable "azure_rbac_enabled" {
  description = "Use Azure RBAC for Kubernetes authorization."
  type        = bool
  default     = true
}

variable "private_cluster_enabled" {
  description = "Whether the cluster API server is only reachable over a private endpoint."
  type        = bool
  default     = false
}

variable "authorized_ip_ranges" {
  description = "CIDRs allowed to reach the public API server. Ignored when private_cluster_enabled is true."
  type        = list(string)
  default     = []
}

# ---- Upgrades & maintenance ----

variable "automatic_upgrade_channel" {
  description = "Automatic upgrade channel: \"patch\", \"stable\", \"rapid\", \"node-image\", or null to disable."
  type        = string
  default     = "patch"
}

variable "tags" {
  description = "Tags applied to the cluster."
  type        = map(string)
  default     = {}
}
