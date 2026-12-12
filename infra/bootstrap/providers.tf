# -----------------------------------------------------------------------------
# QUÉ: cómo se conecta cada provider.
#
# CÓMO SE AUTENTICA: no hay ninguna clave aquí. azurerm usa la sesión que ya
# abriste con `az login` en WSL. Es lo más seguro para trabajar en tu PC.
# -----------------------------------------------------------------------------
provider "azurerm" {
  # Obligatorio desde azurerm 4.x: a qué suscripción apunta todo. Sale de una
  # variable (terraform.tfvars) para no dejar tu id escrito en el código.
  subscription_id = var.subscription_id

  # Por defecto azurerm intenta registrar decenas de "resource providers" al
  # arrancar. Ya registramos a mano los que usamos (Compute, Network,
  # Storage...), y en una cuenta de estudiante registrar otros puede fallar
  # por permisos. "none" = no toques nada que no te pida.
  resource_provider_registrations = "none"

  # Nuestro storage tendrá las claves de acceso APAGADAS (ver main.tf). Esto
  # le dice al provider que hable con el storage usando tu identidad de
  # Azure AD (Entra ID), no con una clave.
  storage_use_azuread = true

  # El bloque features es obligatorio aunque vaya vacío.
  features {
    resource_group {
      # Si algún día destruyes un grupo que todavía tiene recursos que
      # Terraform no conoce (creados a mano en el portal), que NO los borre
      # en silencio: que falle y te avise.
      prevent_deletion_if_contains_resources = true
    }
  }
}

# azurecaf no necesita ninguna configuración: no habla con Azure.
provider "azurecaf" {}
