# -----------------------------------------------------------------------------
# QUÉ: usa el módulo de red.
#
# `module` es como LLAMAR A UNA FUNCIÓN: source dice dónde está su código y
# el resto son sus argumentos (las variables de modules/network/variables.tf).
#
# Después de cambiar `source` o añadir un módulo nuevo hay que correr
# `terraform init` otra vez: init es quien "instala" los módulos.
# -----------------------------------------------------------------------------
module "network" {
  source = "./modules/network"

  # Va al grupo "network", el que cambia poco.
  resource_group_name = azurerm_resource_group.this["network"].name
  location            = var.location
  tags                = merge(local.tags, { component = "network" })

  # Los nombres los calcula naming.tf; el módulo solo los usa.
  names = {
    vnet   = azurecaf_name.network.results["azurerm_virtual_network"]
    subnet = azurecaf_name.network.results["azurerm_subnet"]
    nsg    = azurecaf_name.network.results["azurerm_network_security_group"]
    pip    = azurecaf_name.network.results["azurerm_public_ip"]
  }

  # 10.20.0.0/16 = 65 536 IPs privadas para toda la red (de sobra, y deja
  # sitio para más subredes). La subred /24 = 256 IPs, de las que Azure
  # reserva 5. Para una VM sobra, pero es el tamaño habitual.
  address_space = ["10.20.0.0/16"]
  subnet_prefix = "10.20.1.0/24"

  domain_name_label = var.domain_name_label
  admin_ip          = var.admin_ip
}
