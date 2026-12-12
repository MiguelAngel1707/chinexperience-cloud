# Igual que en modules/network: el módulo declara el provider, pero la
# configuración la hereda de quien lo llama.
terraform {
  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}
