output "vm_id" {
  description = "Id de la VM (para alertas y monitoreo, T11)."
  value       = azurerm_linux_virtual_machine.this.id
}

output "principal_id" {
  description = "Id de la identidad administrada de la VM (para darle permisos en T7)."
  value       = azurerm_linux_virtual_machine.this.identity[0].principal_id
}

output "private_ip" {
  description = "IP privada de la VM dentro de la subred."
  value       = azurerm_network_interface.this.private_ip_address
}
