# -----------------------------------------------------------------------------
# Las ENTRADAS del módulo vm. Igual que en network: los nombres y las piezas
# de red llegan desde fuera; el módulo solo sabe montar una VM.
# -----------------------------------------------------------------------------

variable "resource_group_name" {
  description = "Grupo donde se crean la VM, su disco y su tarjeta de red."
  type        = string
}

variable "location" {
  description = "Región (la misma que la red: una VM no puede usar una red de otra región)."
  type        = string
}

variable "tags" {
  description = "Tags para todos los recursos del módulo."
  type        = map(string)
}

variable "names" {
  description = "Nombres ya calculados por azurecaf."
  type = object({
    vm      = string
    nic     = string
    os_disk = string
  })
}

variable "subnet_id" {
  description = "Subred a la que se conecta la VM (sale de module.network)."
  type        = string
}

variable "public_ip_id" {
  description = "IP pública que se le asigna (sale de module.network)."
  type        = string
}

variable "size" {
  description = "Tamaño de la VM."
  type        = string
}

variable "admin_username" {
  description = "Usuario con el que entrarás por SSH."
  type        = string
}

variable "ssh_public_key" {
  description = "Contenido de tu clave PÚBLICA (el .pub). La privada nunca sale de tu PC."
  type        = string
}

variable "custom_data" {
  description = "El cloud-init: lo que la VM hace sola la primera vez que arranca."
  type        = string
}
