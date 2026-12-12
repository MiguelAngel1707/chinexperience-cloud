# -----------------------------------------------------------------------------
# QUÉ: las SALIDAS. Lo que Terraform te enseña al final del apply y lo que
# puedes pedir después con `terraform output`.
#
# Este "for" recorre los grupos y arma un mapa clave => nombre real:
#   { app = "rg-chx-app-prod", network = "rg-chx-network-prod" }
# Más adelante aquí irán la IP, el dominio y el comando ssh de la VM.
# -----------------------------------------------------------------------------
output "resource_group_names" {
  description = "Nombre real de cada grupo de recursos."
  value       = { for key, rg in azurerm_resource_group.this : key => rg.name }
}

# Los outputs de un módulo no salen solos en pantalla: hay que "reexportarlos"
# aquí si quieres verlos con `terraform output`.
output "public_ip" {
  description = "IP pública de la app."
  value       = module.network.public_ip_address
}

output "fqdn" {
  description = "Dirección de la app."
  value       = module.network.fqdn
}

# El comando exacto para entrar a la VM. Úsalo con:
#   $(terraform output -raw ssh_command)
output "ssh_command" {
  description = "Cómo entrar a la VM por SSH."
  # Ruta completa (/home/...) y no "~": dentro de $(...) bash ya no expande
  # el "~", y ssh buscaría una carpeta llamada literalmente "~".
  value = "ssh -i ${trimsuffix(pathexpand(var.ssh_public_key_path), ".pub")} ${var.admin_username}@${module.network.fqdn}"
}

output "backups_storage_account" {
  description = "Storage donde la VM sube los backups."
  value       = azurerm_storage_account.backups.name
}

output "backups_container_url" {
  description = "URL del contenedor de backups (solo accesible con una identidad con permiso)."
  value       = "${azurerm_storage_account.backups.primary_blob_endpoint}${azurerm_storage_container.backups.name}"
}

output "vm_principal_id" {
  description = "Identidad de la VM (se usa en T7 para darle permiso sobre los backups)."
  value       = module.vm.principal_id
}
