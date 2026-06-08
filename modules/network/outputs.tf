output "vnet_id" {
  description = "Resource ID of the virtual network."
  value       = azurerm_virtual_network.aks_vnet.id
}

output "vnet_name" {
  description = "Name of the virtual network."
  value       = azurerm_virtual_network.aks_vnet.name
}

output "aks_subnet_id" {
  description = "Resource ID of the AKS node pool subnet."
  value       = azurerm_subnet.aks_nodes.id
}
