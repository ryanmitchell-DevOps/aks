resource "azurerm_kubernetes_cluster" "aks" {
  name                = var.cluster_name
  location            = var.location
  resource_group_name = var.resource_group_name
  dns_prefix          = var.dns_prefix
  kubernetes_version  = var.kubernetes_version
  sku_tier            = var.sku_tier

  # Hardening / best practice
  local_account_disabled            = true
  role_based_access_control_enabled = true
  oidc_issuer_enabled               = true
  workload_identity_enabled         = true
  automatic_upgrade_channel         = var.automatic_upgrade_channel

  private_cluster_enabled = var.private_cluster_enabled
  # Only meaningful for public clusters; empty list = no restriction.
  api_server_access_profile {
    authorized_ip_ranges = var.private_cluster_enabled ? null : (length(var.authorized_ip_ranges) > 0 ? var.authorized_ip_ranges : null)
  }

  default_node_pool {
    name                 = "system"
    vm_size              = var.system_node_pool.vm_size
    os_disk_size_gb      = var.system_node_pool.os_disk_size_gb
    max_pods             = var.system_node_pool.max_pods
    zones                = var.system_node_pool.zones
    vnet_subnet_id       = var.subnet_id
    only_critical_addons_enabled = var.system_node_pool.only_critical_addons
    orchestrator_version = var.kubernetes_version

    auto_scaling_enabled = true
    node_count           = var.system_node_pool.node_count
    min_count            = var.system_node_pool.min_count
    max_count            = var.system_node_pool.max_count

    upgrade_settings {
      max_surge = "33%"
    }
  }

  identity {
    type = "SystemAssigned"
  }

  azure_active_directory_role_based_access_control {
    azure_rbac_enabled     = var.azure_rbac_enabled
    admin_group_object_ids = var.admin_group_object_ids
  }

  network_profile {
    network_plugin    = var.network_plugin
    network_policy    = var.network_policy
    load_balancer_sku = "standard"
    outbound_type     = "loadBalancer"
    service_cidr      = var.service_cidr
    dns_service_ip    = var.dns_service_ip
  }

  oms_agent {
    log_analytics_workspace_id = var.log_analytics_workspace_id
  }

  key_vault_secrets_provider {
    secret_rotation_enabled = true
  }

  azure_policy_enabled = true

  maintenance_window_auto_upgrade {
    frequency   = "Weekly"
    interval    = 1
    duration    = 4
    day_of_week = "Sunday"
    start_time  = "02:00"
    utc_offset  = "+00:00"
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [
      # node_count is managed by the cluster autoscaler after creation.
      default_node_pool[0].node_count,
    ]
  }
}

resource "azurerm_kubernetes_cluster_node_pool" "user" {
  for_each = var.user_node_pools

  name                  = each.key
  kubernetes_cluster_id = azurerm_kubernetes_cluster.aks.id
  vm_size               = each.value.vm_size
  os_disk_size_gb       = each.value.os_disk_size_gb
  max_pods              = each.value.max_pods
  zones                 = each.value.zones
  vnet_subnet_id        = var.subnet_id
  orchestrator_version  = var.kubernetes_version
  node_labels           = each.value.node_labels
  node_taints           = each.value.node_taints

  auto_scaling_enabled = true
  node_count           = each.value.node_count
  min_count            = each.value.min_count
  max_count            = each.value.max_count

  upgrade_settings {
    max_surge = "33%"
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [node_count]
  }
}

# Allow the cluster's kubelet identity to pull images from ACR.
resource "azurerm_role_assignment" "aks_acr_pull" {
  count = var.acr_id == null ? 0 : 1

  scope                            = var.acr_id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_kubernetes_cluster.aks.kubelet_identity[0].object_id
  skip_service_principal_aad_check = true
}
