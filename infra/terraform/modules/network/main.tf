# =============================================================================
# MÓDULO network: la red donde vivirá la VM.
#
#   Internet
#      │
#   IP pública (pip) ── chinexperience.northcentralus.cloudapp.azure.com
#      │
#   NSG (el firewall): 80 y 443 abiertos a todos · 22 solo desde tu IP
#      │
#   VNet 10.20.0.0/16
#     └─ Subred 10.20.1.0/24  ← aquí se conectará la VM (T6)
# =============================================================================

# -----------------------------------------------------------------------------
# 1. LA RED VIRTUAL (VNet): tu red privada dentro de Azure. Nada de fuera
#    puede hablar con ella salvo por donde abramos.
# -----------------------------------------------------------------------------
resource "azurerm_virtual_network" "this" {
  name                = var.names.vnet
  resource_group_name = var.resource_group_name
  location            = var.location
  address_space       = var.address_space
  tags                = var.tags
}

# -----------------------------------------------------------------------------
# 2. LA SUBRED: un trozo de la VNet. Las VMs no se conectan a la VNet sino a
#    una subred. Ojo: azurerm_subnet no admite tags (Azure no las soporta ahí).
# -----------------------------------------------------------------------------
resource "azurerm_subnet" "this" {
  name                 = var.names.subnet
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [var.subnet_prefix]
}

# -----------------------------------------------------------------------------
# 3. EL FIREWALL (Network Security Group).
#
# Azure ya trae reglas por defecto al final de la lista (prioridad 65000+),
# y la última es "DenyAllInBound": todo lo que no abras aquí, está cerrado.
# Nosotros solo abrimos tres puertos.
#
# Las reglas se escriben como DATOS (un mapa) y un for_each las convierte en
# recursos. Añadir una regla = añadir una línea al mapa.
#
#   priority: número más bajo = se evalúa antes. Se dejan huecos (100, 110,
#             120) para poder meter una regla en medio sin renumerar todo.
# -----------------------------------------------------------------------------
locals {
  inbound_rules = {
    # SSH: solo desde tu casa. Abrir el 22 a todo internet significa recibir
    # miles de intentos de login por hora de bots.
    ssh = { priority = 100, port = "22", source = "${var.admin_ip}/32" }

    # HTTP: Caddy lo necesita para que Let's Encrypt compruebe que el dominio
    # es tuyo, y para redirigir a HTTPS a quien entre por http://.
    http = { priority = 110, port = "80", source = "Internet" }

    # HTTPS: la app en sí.
    https = { priority = 120, port = "443", source = "Internet" }
  }
}

resource "azurerm_network_security_group" "this" {
  name                = var.names.nsg
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

resource "azurerm_network_security_rule" "inbound" {
  for_each = local.inbound_rules

  name                        = "allow-${each.key}"
  priority                    = each.value.priority
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = each.value.port
  source_address_prefix       = each.value.source
  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.this.name
}

# El NSG no hace nada hasta que se asocia a algo. Asociado a la SUBRED, todo
# lo que se conecte ahí (hoy la VM, mañana lo que sea) queda protegido.
resource "azurerm_subnet_network_security_group_association" "this" {
  subnet_id                 = azurerm_subnet.this.id
  network_security_group_id = azurerm_network_security_group.this.id
}

# -----------------------------------------------------------------------------
# 4. LA IP PÚBLICA, con nombre DNS gratis.
#
# Static: la IP no cambia aunque apagues la VM (con Dynamic cambiaría, y el
#         certificado HTTPS y tus favoritos dejarían de apuntar bien).
# Standard: el SKU moderno. Es "cerrado por defecto": sin un NSG que permita
#           el tráfico, no entra nada. Por eso el NSG de arriba es obligatorio.
# domain_name_label: Azure te regala <label>.<region>.cloudapp.azure.com, así
#           que no hace falta comprar dominio para tener HTTPS.
#
# Vive en el grupo network, no en el de la app: si destruyes y recreas la VM,
# la IP (y el DNS) siguen siendo los mismos.
# -----------------------------------------------------------------------------
resource "azurerm_public_ip" "this" {
  name                = var.names.pip
  resource_group_name = var.resource_group_name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  domain_name_label   = var.domain_name_label
  tags                = var.tags
}
