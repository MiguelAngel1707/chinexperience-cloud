# -----------------------------------------------------------------------------
# QUÉ: los grupos de recursos de la app (network y app).
#
# Mismo for_each que en naming.tf, sobre el mismo mapa: así cada grupo encaja
# con su nombre por la clave. azurecaf_name.rg["network"] es el nombre del
# grupo "network", y así.
#
# En el state quedan como:
#   azurerm_resource_group.this["network"]
#   azurerm_resource_group.this["app"]
# (compruébalo después con `terraform state list`).
#
# Por qué "this": es la convención cuando hay un solo tipo de cosa en el
# archivo. El nombre real lo pone azurecaf; "this" es solo cómo lo llamas tú
# dentro del código.
# -----------------------------------------------------------------------------
resource "azurerm_resource_group" "this" {
  for_each = local.resource_groups

  name     = azurecaf_name.rg[each.key].result
  location = var.location

  # merge() junta dos mapas: las tags comunes + dos propias de cada grupo.
  tags = merge(local.tags, {
    component   = each.key
    description = each.value
  })
}
