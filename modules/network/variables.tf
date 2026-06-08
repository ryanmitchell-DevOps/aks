variable "name_prefix" {
  description = "Prefix applied to all resource names (e.g. \"aks-dev\")."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group the network resources are created in."
  type        = string
}

variable "location" {
  description = "Azure region for the network resources."
  type        = string
}

variable "vnet_address_space" {
  description = "Address space for the virtual network."
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "aks_subnet_address_prefixes" {
  description = "Address prefix(es) for the subnet hosting the AKS node pools."
  type        = list(string)
  default     = ["10.0.1.0/24"]
}

variable "tags" {
  description = "Tags applied to all network resources."
  type        = map(string)
  default     = {}
}
