# -----------------------------------------------------------------------------
# QUÉ: las SALIDAS. Lo que Terraform te enseña al terminar el apply, y lo que
# puedes volver a pedir con `terraform output`.
# -----------------------------------------------------------------------------

output "resource_group_name" {
  description = "Grupo donde vive el state."
  value       = azurerm_resource_group.tfstate.name
}

output "storage_account_name" {
  description = "Storage account del state (nombre único generado por azurecaf)."
  value       = azurerm_storage_account.tfstate.name
}

output "container_name" {
  description = "Contenedor donde van los archivos .tfstate."
  value       = azurerm_storage_container.tfstate.name
}

# Este output escribe por ti el contenido de los archivos backend.hcl: así no
# copias nombres a mano (y no te equivocas en una letra del sufijo aleatorio).
# Uso: terraform output -raw backend_hcl_prod > ../terraform/backend.hcl
output "backend_hcl_prod" {
  description = "Contenido de infra/terraform/backend.hcl (state de la app)."
  value       = <<-EOT
    resource_group_name  = "${azurerm_resource_group.tfstate.name}"
    storage_account_name = "${azurerm_storage_account.tfstate.name}"
    container_name       = "${azurerm_storage_container.tfstate.name}"
    key                  = "chinexperience/prod.tfstate"
    use_azuread_auth     = true
  EOT
}

output "backend_hcl_bootstrap" {
  description = "Contenido de infra/bootstrap/backend.hcl (state de este mismo bootstrap, al migrarlo)."
  value       = <<-EOT
    resource_group_name  = "${azurerm_resource_group.tfstate.name}"
    storage_account_name = "${azurerm_storage_account.tfstate.name}"
    container_name       = "${azurerm_storage_container.tfstate.name}"
    key                  = "bootstrap.tfstate"
    use_azuread_auth     = true
  EOT
}
