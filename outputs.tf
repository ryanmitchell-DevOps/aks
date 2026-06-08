output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.aks.name
}

output "aks_cluster_name" {
  description = "Name of the AKS cluster."
  value       = module.aks.name
}

output "aks_node_resource_group" {
  description = "Auto-generated resource group holding the cluster nodes."
  value       = module.aks.node_resource_group
}

output "aks_oidc_issuer_url" {
  description = "OIDC issuer URL for workload identity federation."
  value       = module.aks.oidc_issuer_url
}

output "acr_login_server" {
  description = "ACR login server."
  value       = module.acr.login_server
}

output "get_credentials_command" {
  description = "Command to fetch kubeconfig for this cluster."
  value       = "az aks get-credentials --resource-group ${azurerm_resource_group.aks.name} --name ${module.aks.name}"
}
