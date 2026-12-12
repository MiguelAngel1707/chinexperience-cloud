# =============================================================================
# MÓDULO vm: la máquina donde correrá Docker con la app.
#
#   IP pública (del módulo network)
#      │
#   NIC (tarjeta de red) ── conectada a la subred
#      │
#   VM Ubuntu 24.04 · Standard_B2ats_v2 (2 vCPU, 1 GB RAM)
#     ├─ disco del sistema: 64 GB Premium SSD
#     └─ identidad administrada (para subir backups sin contraseña, T7)
# =============================================================================

# -----------------------------------------------------------------------------
# 1. LA TARJETA DE RED (NIC): el "cable" que une la VM con la subred. A ella
#    se le pega la IP pública, no a la VM directamente.
#
#    Vive en el grupo app aunque la subred y la IP estén en network: Azure
#    permite conectar recursos de grupos distintos (misma región).
# -----------------------------------------------------------------------------
resource "azurerm_network_interface" "this" {
  name                = var.names.nic
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags

  ip_configuration {
    name                          = "primary"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = "Dynamic" # la IP privada (10.20.1.x) la elige Azure
    public_ip_address_id          = var.public_ip_id
  }
}

# -----------------------------------------------------------------------------
# 2. LA VM.
# -----------------------------------------------------------------------------
resource "azurerm_linux_virtual_machine" "this" {
  name                  = var.names.vm
  resource_group_name   = var.resource_group_name
  location              = var.location
  size                  = var.size
  network_interface_ids = [azurerm_network_interface.this.id]
  tags                  = var.tags

  # --- Acceso: SOLO con clave SSH ------------------------------------------
  # Sin contraseña, no hay contraseña que adivinar. Azure copia tu clave
  # PÚBLICA en /home/<admin_username>/.ssh/authorized_keys. Quien tenga la
  # PRIVADA (solo tú, en ~/.ssh/chinexperience) puede entrar.
  admin_username                  = var.admin_username
  disable_password_authentication = true

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  # --- Disco del sistema ---------------------------------------------------
  # Premium_LRS de 64 GB = un disco "P6". Los 12 meses gratis incluyen dos.
  # Ojo: aquí vivirá también la base SQLite (en /opt/chinexperience). Si la
  # VM se destruye, el disco se va con ella: por eso existen los backups (T7).
  os_disk {
    name                 = var.names.os_disk
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = 64
  }

  # --- Sistema operativo ---------------------------------------------------
  # Ubuntu 24.04 LTS oficial de Canonical. "latest" = la última imagen con
  # parches al CREAR la VM (después se actualiza sola con unattended-upgrades).
  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }

  # --- Identidad administrada ----------------------------------------------
  # Azure le da a la VM su propia "cuenta" en Entra ID. En T7 le daremos
  # permiso sobre el storage de backups, y la VM podrá subir archivos sin
  # que exista ninguna clave guardada en ningún sitio.
  identity {
    type = "SystemAssigned"
  }

  # --- Diagnóstico de arranque ---------------------------------------------
  # Guarda la salida de la consola de arranque y habilita la "Serial
  # console" del portal: tu puerta trasera si un día te quedas fuera por SSH
  # (por ejemplo, porque cambió tu IP). Vacío = almacenamiento gestionado
  # por Azure, sin crear un storage aparte.
  boot_diagnostics {}

  # --- cloud-init ----------------------------------------------------------
  # Azure se lo pasa a la VM en base64 y cloud-init lo ejecuta UNA SOLA VEZ,
  # en el primer arranque.
  custom_data = base64encode(var.custom_data)

  lifecycle {
    # Cambiar custom_data obliga a DESTRUIR y recrear la VM (Azure no deja
    # cambiarlo en una VM existente), y con ella el disco y la base de datos.
    # Como cloud-init solo corre en el primer arranque, editarlo después no
    # serviría de nada en esta VM. Así que le decimos a Terraform: ignora los
    # cambios en este campo. Si de verdad quieres una VM nueva con el
    # cloud-init nuevo: terraform apply -replace=module.vm.azurerm_linux_virtual_machine.this
    ignore_changes = [custom_data]
  }
}
