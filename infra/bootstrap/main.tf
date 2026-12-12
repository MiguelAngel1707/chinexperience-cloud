# =============================================================================
# BOOTSTRAP: el sitio donde vivirá el state de Terraform.
#
# Se aplica UNA vez y no se vuelve a tocar. Vive en su propio grupo de
# recursos para que un `terraform destroy` de la app nunca pueda llevárselo:
# si se borrara, Terraform "olvidaría" toda la infraestructura.
# =============================================================================

# -----------------------------------------------------------------------------
# DATA SOURCE: no crea nada, solo LEE. Aquí: quién eres tú en Azure (tu
# object_id y tu tenant). Lo usamos abajo para darte permiso sobre el storage.
# -----------------------------------------------------------------------------
data "azurerm_client_config" "current" {}

# -----------------------------------------------------------------------------
# LOCALS: valores calculados que se repiten. Las tags se ponen en TODO:
# en Cost Management podrás filtrar por ellas y ver qué cuesta cada cosa.
# -----------------------------------------------------------------------------
locals {
  tags = {
    app        = "chinexperience"
    component  = "tfstate"
    managed_by = "terraform"
  }
}

# -----------------------------------------------------------------------------
# NOMBRES con azurecaf.
#
# azurecaf antepone la abreviatura oficial de cada tipo ("rg" para grupos,
# "st" para storage) y limpia lo que ese tipo no admita. Ejemplos:
#   grupo   -> rg-chx-tfstate
#   storage -> stchxtfstate + 5 letras al azar (sin guiones: Azure no los
#              admite en storage, y el nombre debe ser ÚNICO EN TODO AZURE,
#              por eso el sufijo aleatorio).
# El nombre generado se guarda en el state, así que no cambia en cada plan.
# -----------------------------------------------------------------------------
resource "azurecaf_name" "rg" {
  name          = "${var.project}-tfstate"
  resource_type = "azurerm_resource_group"
  clean_input   = true
}

resource "azurecaf_name" "st" {
  name          = "${var.project}tfstate"
  resource_type = "azurerm_storage_account"
  random_length = 5
  clean_input   = true
}

# -----------------------------------------------------------------------------
# 1. EL GRUPO DE RECURSOS: una "carpeta" de Azure. Todo lo de este archivo va
#    dentro, porque se crea y vive junto (mismo ciclo de vida).
# -----------------------------------------------------------------------------
resource "azurerm_resource_group" "tfstate" {
  name     = azurecaf_name.rg.result
  location = var.location
  tags     = local.tags
}

# -----------------------------------------------------------------------------
# 2. EL STORAGE ACCOUNT: el "disco" de Azure donde se guardará el state como
#    un archivo (blob).
# -----------------------------------------------------------------------------
resource "azurerm_storage_account" "tfstate" {
  name                = azurecaf_name.st.result
  resource_group_name = azurerm_resource_group.tfstate.name
  location            = azurerm_resource_group.tfstate.location

  # Standard + LRS (3 copias en el mismo centro de datos): lo más barato.
  # Para un archivo de pocos KB es más que suficiente.
  account_tier             = "Standard"
  account_replication_type = "LRS"

  # Seguridad: solo HTTPS con TLS 1.2, nada público, y SIN claves de acceso.
  # Sin claves, la única forma de entrar es con una identidad de Azure que
  # tenga permiso (tú, y más adelante GitHub Actions). Una clave filtrada
  # sería una puerta abierta; aquí esa puerta no existe.
  https_traffic_only_enabled      = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false

  blob_properties {
    # VERSIONADO: cada vez que Terraform reescribe el state, Azure guarda la
    # versión anterior. Si un apply deja el state roto, lo recuperas.
    versioning_enabled = true

    # PAPELERA: lo que se borre (un blob o un contenedor entero) se puede
    # recuperar durante 7 días.
    delete_retention_policy {
      days = 7
    }
    container_delete_retention_policy {
      days = 7
    }
  }

  tags = local.tags
}

# -----------------------------------------------------------------------------
# 3. EL CONTENEDOR: una carpeta dentro del storage. Ahí irán
#    bootstrap.tfstate y chinexperience/prod.tfstate.
# -----------------------------------------------------------------------------
resource "azurerm_storage_container" "tfstate" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.tfstate.id
  container_access_type = "private"
}

# -----------------------------------------------------------------------------
# 4. TU PERMISO: como el storage no tiene claves, hay que darte un ROL.
#    "Storage Blob Data Contributor" = leer y escribir blobs, nada más
#    (no puede borrar el storage ni cambiar su configuración).
#    Se limita a ESTE contenedor, no a toda la suscripción: mínimo privilegio.
# -----------------------------------------------------------------------------
resource "azurerm_role_assignment" "me_tfstate" {
  scope                = azurerm_storage_container.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

# -----------------------------------------------------------------------------
# 5. EL CANDADO: CanNotDelete impide borrar el grupo o cualquier cosa dentro,
#    venga de un `destroy`, del portal o de un despiste. Para borrarlo de
#    verdad habría que quitar primero el candado, a propósito.
# -----------------------------------------------------------------------------
resource "azurerm_management_lock" "tfstate" {
  name       = "no-borrar-tfstate"
  scope      = azurerm_resource_group.tfstate.id
  lock_level = "CanNotDelete"
  notes      = "Aquí vive la memoria de Terraform. Si se borra, Terraform olvida toda la infraestructura."

  # El candado va al final: si se pusiera antes, bloquearía la creación del
  # rol y del contenedor dentro del grupo.
  depends_on = [
    azurerm_storage_container.tfstate,
    azurerm_role_assignment.me_tfstate,
  ]
}
