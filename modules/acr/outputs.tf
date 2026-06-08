output "id" {
  description = "Resource ID of the container registry."
  value       = azurerm_container_registry.registry.id
}

output "name" {
  description = "Name of the container registry."
  value       = azurerm_container_registry.registry.name
}

output "login_server" {
  description = "Login server URL of the container registry."
  value       = azurerm_container_registry.registry.login_server
}
