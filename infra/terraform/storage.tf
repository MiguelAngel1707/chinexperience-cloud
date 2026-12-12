# =============================================================================
# T7: dónde se guardan los backups de la base de datos.
#
#   VM (identidad administrada) ──"Storage Blob Data Contributor"──►
#   Storage stchx…bkprod  (grupo rg-chx-data-prod)
#     └─ contenedor "backups"   (se borran solos a los 30 días)
#
# La VM sube los backups SIN contraseña: Azure sabe quién es la VM por su
# identidad (la creó el bloque identity de modules/vm) y este archivo le da
# permiso solo sobre este contenedor.
# =============================================================================

# Tú, para darte permiso de leer los backups (y probar una restauración).
data "azurerm_client_config" "current" {}

resource "azurerm_storage_account" "backups" {
  name                = azurecaf_name.backups.result
  resource_group_name = azurerm_resource_group.this["data"].name
  location            = var.location
  tags                = merge(local.tags, { component = "data" })

  # La opción más barata: Standard (disco normal), LRS (3 copias dentro de un
  # mismo datacenter). Para una base SQLite pequeña son céntimos al mes.
  account_tier             = "Standard"
  account_replication_type = "LRS"

  # Lo mismo que en el storage del tfstate: solo HTTPS, nada público y sin
  # claves de acceso. Únicamente se entra con una identidad de Entra ID.
  https_traffic_only_enabled      = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false

  blob_properties {
    # Si un backup se borra (por error o por la regla de 30 días), se puede
    # recuperar durante 7 días más.
    delete_retention_policy {
      days = 7
    }
  }

  lifecycle {
    # prevent_destroy: Terraform se NIEGA a destruir este recurso, aunque se
    # lo pidas con `terraform destroy`. Es el seguro de vida de los backups.
    # Para borrarlo de verdad algún día, primero hay que quitar esta línea.
    prevent_destroy = true
  }
}

resource "azurerm_storage_container" "backups" {
  name                  = "backups"
  storage_account_id    = azurerm_storage_account.backups.id
  container_access_type = "private"
}

# -----------------------------------------------------------------------------
# Regla de ciclo de vida: Azure borra SOLO los backups de más de 30 días.
# Así el storage no crece para siempre y el costo se queda en céntimos.
# -----------------------------------------------------------------------------
resource "azurerm_storage_management_policy" "backups" {
  storage_account_id = azurerm_storage_account.backups.id

  rule {
    name    = "borrar-backups-viejos"
    enabled = true

    filters {
      blob_types   = ["blockBlob"]
      prefix_match = ["backups/"]
    }

    actions {
      base_blob {
        delete_after_days_since_modification_greater_than = 30
      }
    }
  }
}

# -----------------------------------------------------------------------------
# PERMISOS (RBAC). Un role assignment es una frase con tres partes:
#   QUIÉN (principal_id)  puede hacer  QUÉ (role)  DÓNDE (scope).
#
# El scope es el CONTENEDOR, no el storage entero ni el grupo: el mínimo
# necesario. Si mañana creas otro contenedor ahí, la VM no podrá tocarlo.
# -----------------------------------------------------------------------------

# La VM puede subir, leer y borrar backups.
resource "azurerm_role_assignment" "vm_backups" {
  scope                = azurerm_storage_container.backups.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = module.vm.principal_id

  # La identidad de la VM es una "service principal" recién nacida. Decirlo
  # evita un error de Azure que a veces aún no la encuentra.
  principal_type = "ServicePrincipal"
}

# Tú también: ser Owner de la suscripción NO te deja leer el contenido de los
# blobs (eso es el "plano de datos" y va con roles aparte).
resource "azurerm_role_assignment" "me_backups" {
  scope                = azurerm_storage_container.backups.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}
