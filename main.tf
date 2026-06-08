locals {
  name_prefix = "${var.project}-${var.environment}"

  tags = merge(
    {
      environment = var.environment
      project     = var.project
      managed_by  = "terraform"
    },
    var.tags,
  )
}

resource "azurerm_resource_group" "aks" {
  name     = "${local.name_prefix}-rg"
  location = var.location
  tags     = local.tags
}

module "network" {
  source = "./modules/network"

  name_prefix         = local.name_prefix
  resource_group_name = azurerm_resource_group.aks.name
  location            = azurerm_resource_group.aks.location

  vnet_address_space          = ["10.0.0.0/16"]
  aks_subnet_address_prefixes = ["10.0.0.0/20"] # /20 = 4096 IPs for node/pod scale

  tags = local.tags
}

module "log_analytics" {
  source = "./modules/log_analytics"

  name_prefix         = local.name_prefix
  resource_group_name = azurerm_resource_group.aks.name
  location            = azurerm_resource_group.aks.location
  retention_in_days   = 90

  tags = local.tags
}

module "acr" {
  source = "./modules/acr"

  name                = var.acr_name
  resource_group_name = azurerm_resource_group.aks.name
  location            = azurerm_resource_group.aks.location
  sku                 = "Premium" # geo-replication, private endpoints, content trust

  tags = local.tags
}

module "aks" {
  source = "./modules/aks"

  cluster_name        = "${local.name_prefix}-aks"
  resource_group_name = azurerm_resource_group.aks.name
  location            = azurerm_resource_group.aks.location
  dns_prefix          = local.name_prefix
  kubernetes_version  = var.kubernetes_version
  sku_tier            = "Standard" # uptime SLA for the API server

  subnet_id                  = module.network.aks_subnet_id
  log_analytics_workspace_id = module.log_analytics.workspace_id
  acr_id                     = module.acr.id

  # System pool: tainted for critical addons only, spread across 3 zones.
  system_node_pool = {
    vm_size              = "Standard_D4s_v5"
    node_count           = 3
    min_count            = 3
    max_count            = 5
    only_critical_addons = true
    zones                = ["1", "2", "3"]
  }

  # General workload pool.
  user_node_pools = {
    workload = {
      vm_size    = "Standard_D4s_v5"
      node_count = 3
      min_count  = 3
      max_count  = 10
      zones      = ["1", "2", "3"]
    }
  }

  network_plugin = "azure"
  network_policy = "calico"

  admin_group_object_ids  = var.admin_group_object_ids
  authorized_ip_ranges    = var.authorized_ip_ranges
  private_cluster_enabled = var.private_cluster_enabled

  automatic_upgrade_channel = "patch"

  tags = local.tags
}
