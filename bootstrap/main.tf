###############################################################################
# Bootstrap: remote state backend
#
# Run this ONCE per subscription before deploying any environment. It creates
# the resource group, storage account, and container that hold Terraform
# remote state. This config itself uses LOCAL state (commit bootstrap state
# somewhere safe, or treat the resources as long-lived and import if needed).
#
#   cd bootstrap
#   terraform init
#   terraform apply
#
# Then copy the output values into each environment's backend.tf.
###############################################################################

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}

variable "subscription_id" {
  description = "Azure subscription ID to deploy the backend into."
  type        = string
}

variable "location" {
  description = "Azure region for the backend resources."
  type        = string
  default     = "uksouth"
}

variable "resource_group_name" {
  description = "Name of the resource group holding the Terraform state."
  type        = string
  default     = "tfstate-rg"
}

variable "tags" {
  description = "Tags applied to the backend resources."
  type        = map(string)
  default = {
    managed_by = "terraform"
    purpose    = "terraform-remote-state"
  }
}

resource "azurerm_resource_group" "tfstate" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# Suffix keeps the globally-unique storage account name from colliding.
resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_storage_account" "tfstate" {
  name                            = "tfstate${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.tfstate.name
  location                        = azurerm_resource_group.tfstate.location
  account_tier                    = "Standard"
  account_replication_type        = "GRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = true

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 30
    }
  }

  tags = var.tags
}

resource "azurerm_storage_container" "tfstate" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.tfstate.id
  container_access_type = "private"
}

output "resource_group_name" {
  description = "Use this as backend `resource_group_name`."
  value       = azurerm_resource_group.tfstate.name
}

output "storage_account_name" {
  description = "Use this as backend `storage_account_name`."
  value       = azurerm_storage_account.tfstate.name
}

output "container_name" {
  description = "Use this as backend `container_name`."
  value       = azurerm_storage_container.tfstate.name
}
