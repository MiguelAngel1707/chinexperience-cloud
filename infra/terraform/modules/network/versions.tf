# Un módulo declara qué providers necesita, pero NO los configura: la
# configuración (suscripción, features...) la hereda del proyecto que lo
# llama (infra/terraform/providers.tf). Así el módulo sirve en cualquier
# suscripción sin tocarlo.
terraform {
  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}
