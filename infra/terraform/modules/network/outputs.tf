# Las SALIDAS del módulo: lo que el módulo "devuelve", como el return de una
# función. Desde fuera se leen como module.network.<nombre>. La VM (T6)
# necesitará subnet_id y public_ip_id para conectarse.

output "subnet_id" {
  description = "Id de la subred donde se conecta la VM."
  value       = azurerm_subnet.this.id
}

output "public_ip_id" {
  description = "Id de la IP pública (se asigna a la tarjeta de red de la VM)."
  value       = azurerm_public_ip.this.id
}

output "public_ip_address" {
  description = "La IP pública en sí."
  value       = azurerm_public_ip.this.ip_address
}

output "fqdn" {
  description = "El nombre DNS completo de la IP pública."
  value       = azurerm_public_ip.this.fqdn
}
