# -----------------------------------------------------------------------------
# QUÉ: TODOS los nombres de la infraestructura, en un solo archivo.
#
# POR QUÉ en un solo sitio: si mañana cambias la convención (otro prefijo,
# otro orden), lo cambias aquí y no buscando por diez archivos.
#
# CÓMO arma azurecaf el nombre:
#   prefijo oficial del tipo  +  name  +  suffixes, separados por "-"
#   "rg"                      +  "chx" +  ["network", "prod"]
#   => rg-chx-network-prod
#
# Los suffixes van del más específico al más general (qué es, en qué
# entorno). Si mañana haces environment = "dev", sale rg-chx-network-dev
# sin tocar este archivo.
# -----------------------------------------------------------------------------

# for_each = "crea uno de estos por cada elemento del mapa". Aquí, un nombre
# por cada grupo de local.resource_groups (network y app). Dentro del bloque,
# each.key es la clave actual ("network" o "app").
resource "azurecaf_name" "rg" {
  for_each = local.resource_groups

  name          = var.project
  resource_type = "azurerm_resource_group"
  suffixes      = [each.key, var.environment]
  clean_input   = true
}

# Para la red, UN solo azurecaf_name genera los cuatro nombres a la vez:
# con resource_types (en plural) devuelve un mapa tipo => nombre en .results.
# Cada tipo lleva su prefijo oficial:
#   vnet-chx-prod · snet-chx-prod · nsg-chx-prod · pip-chx-prod
resource "azurecaf_name" "network" {
  name = var.project
  resource_types = [
    "azurerm_virtual_network",
    "azurerm_subnet",
    "azurerm_network_security_group",
    "azurerm_public_ip",
  ]
  suffixes    = [var.environment]
  clean_input = true
}

# Storage de backups (T7). Como el del tfstate: el nombre tiene que ser único
# en TODO Azure y sin guiones, así que azurecaf añade 5 letras al azar:
#   stchx<5 letras>bkprod
resource "azurecaf_name" "backups" {
  name          = var.project
  resource_type = "azurerm_storage_account"
  suffixes      = ["bk", var.environment]
  random_length = 5
  clean_input   = true
}

# Lo mismo para la VM y sus piezas:
#   vm-chx-prod · nic-chx-prod · dsk-chx-prod (el disco del sistema)
resource "azurecaf_name" "vm" {
  name = var.project
  resource_types = [
    "azurerm_linux_virtual_machine",
    "azurerm_network_interface",
    "azurerm_managed_disk",
  ]
  suffixes    = [var.environment]
  clean_input = true
}
