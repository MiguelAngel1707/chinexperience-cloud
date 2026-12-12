# -----------------------------------------------------------------------------
# Las ENTRADAS del módulo: son como los parámetros de una función.
#
# Fíjate en lo que NO hay: ni azurecaf ni var.project. Los nombres llegan
# ya hechos desde fuera (naming.tf). El módulo no sabe cómo se llama el
# proyecto: solo sabe montar una red. Eso es lo que lo hace reutilizable.
# -----------------------------------------------------------------------------

variable "resource_group_name" {
  description = "Grupo donde se crea la red."
  type        = string
}

variable "location" {
  description = "Región."
  type        = string
}

variable "tags" {
  description = "Tags que se ponen en todos los recursos del módulo."
  type        = map(string)
}

# Un objeto agrupa varios valores con nombre, como un struct.
variable "names" {
  description = "Nombres ya calculados por azurecaf."
  type = object({
    vnet   = string
    subnet = string
    nsg    = string
    pip    = string
  })
}

variable "address_space" {
  description = "Rango de IPs privadas de toda la red."
  type        = list(string)
}

variable "subnet_prefix" {
  description = "Rango de la subred donde vive la VM (debe caber dentro de address_space)."
  type        = string
}

variable "domain_name_label" {
  description = "Etiqueta DNS de la IP pública: <label>.<region>.cloudapp.azure.com"
  type        = string
}

variable "admin_ip" {
  description = "Tu IP pública. Es la ÚNICA desde la que se podrá entrar por SSH."
  type        = string
}
