# -----------------------------------------------------------------------------
# QUÉ: cómo se conecta cada provider. Igual que en infra/bootstrap: sin
# claves, usando tu sesión de `az login`.
# -----------------------------------------------------------------------------
provider "azurerm" {
  subscription_id = var.subscription_id

  # Ya registramos a mano Compute, Network, Storage, Insights... No dejes que
  # azurerm intente registrar otros (en Azure for Students puede fallar).
  resource_provider_registrations = "none"

  # El storage de backups (T7) también tendrá las claves apagadas.
  storage_use_azuread = true

  features {
    resource_group {
      # Si un grupo tiene recursos creados a mano en el portal, `destroy`
      # falla en vez de borrarlos sin avisar.
      prevent_deletion_if_contains_resources = true
    }
  }
}

provider "azurecaf" {}
