# -----------------------------------------------------------------------------
# QUÉ: usa el módulo vm.
#
# Fíjate en cómo se CONECTAN los módulos: subnet_id y public_ip_id salen de
# los outputs de module.network. Terraform ve esa referencia y sabe solo que
# tiene que crear la red ANTES que la VM. No hace falta decirle el orden.
# -----------------------------------------------------------------------------
module "vm" {
  source = "./modules/vm"

  # Va al grupo "app": lo que se destruye y recrea al practicar.
  resource_group_name = azurerm_resource_group.this["app"].name
  location            = var.location
  tags                = merge(local.tags, { component = "app" })

  names = {
    vm      = azurecaf_name.vm.results["azurerm_linux_virtual_machine"]
    nic     = azurecaf_name.vm.results["azurerm_network_interface"]
    os_disk = azurecaf_name.vm.results["azurerm_managed_disk"]
  }

  subnet_id    = module.network.subnet_id
  public_ip_id = module.network.public_ip_id

  size           = var.vm_size
  admin_username = var.admin_username

  # file() lee un archivo de TU PC en el momento del plan. pathexpand()
  # convierte "~" en /home/<tu-usuario> (file() solo no entiende "~").
  ssh_public_key = file(pathexpand(var.ssh_public_key_path))

  # templatefile() lee cloud-init.yaml y sustituye ${admin_username}.
  custom_data = templatefile("${path.module}/cloud-init.yaml", {
    admin_username = var.admin_username
  })
}
