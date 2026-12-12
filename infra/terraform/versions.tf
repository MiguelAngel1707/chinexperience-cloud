# -----------------------------------------------------------------------------
# QUÉ: versiones de Terraform y de los providers, y DÓNDE vive el state.
#
# Las versiones son las mismas que en infra/bootstrap (mira allí el porqué de
# `~> 4.0`). La diferencia está abajo: este proyecto nace YA con backend
# remoto, porque el storage para guardarlo lo creó el bootstrap.
# -----------------------------------------------------------------------------
terraform {
  required_version = ">= 1.6"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    azurecaf = {
      source  = "aztfmod/azurecaf"
      version = "~> 1.2"
    }
  }

  # BACKEND REMOTO, con configuración PARCIAL.
  #
  # El bloque va vacío a propósito: los valores (grupo, storage, contenedor,
  # key) están en backend.hcl y entran con
  #
  #   terraform init -backend-config=backend.hcl
  #
  # Por qué así y no escritos aquí: Terraform no deja usar variables dentro
  # de un bloque backend (se lee antes que nada). Con un .hcl aparte, el mismo
  # código sirve para otro entorno (dev) cambiando solo de archivo.
  backend "azurerm" {}
}
