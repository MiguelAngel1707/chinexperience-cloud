# -----------------------------------------------------------------------------
# QUÉ: las versiones de Terraform y de los providers que usa este proyecto.
#
# POR QUÉ: un provider es un plugin que se descarga en `terraform init`. Si no
# fijas la versión, cada init podría traer una distinta y el mismo código
# haría cosas diferentes en tu PC y en GitHub Actions.
#
# `~> 4.0` significa "cualquier 4.x, pero nunca 5.0": acepta arreglos y
# novedades, no cambios que rompen. La versión EXACTA que se descargó queda
# apuntada en `.terraform.lock.hcl`, que sí se sube a git (como el
# package-lock.json de npm).
# -----------------------------------------------------------------------------
terraform {
  required_version = ">= 1.6"

  required_providers {
    # azurerm: el que CREA cosas en Azure (grupos, storage, VMs...).
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }

    # azurecaf: NO crea nada en Azure. Solo CALCULA nombres que cumplen la
    # convención de Microsoft (Cloud Adoption Framework) y las reglas de cada
    # tipo de recurso (largo máximo, minúsculas, sin guiones...).
    azurecaf = {
      source  = "aztfmod/azurecaf"
      version = "~> 1.2"
    }
  }

  # Este proyecto nace SIN backend remoto: todavía no existe el storage
  # donde guardar el state, porque es justo lo que vamos a crear. Su state
  # empieza local y en la segunda parte de T1 lo mudamos al storage
  # (terraform init -migrate-state). Ver backend.tf.example.
}
