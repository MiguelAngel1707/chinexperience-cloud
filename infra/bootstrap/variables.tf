# -----------------------------------------------------------------------------
# QUÉ: las ENTRADAS del proyecto. Sus valores reales van en terraform.tfvars
# (que está en .gitignore). En git solo va terraform.tfvars.example.
#
# POR QUÉ cada variable lleva description y type: `terraform plan` te
# pregunta por las que falten y te enseña la descripción, y el tipo hace que
# un error de escritura salte antes de tocar Azure.
# -----------------------------------------------------------------------------

variable "subscription_id" {
  description = "Id de tu suscripción de Azure for Students (az account show --query id -o tsv)."
  type        = string
}

variable "location" {
  description = "Región de Azure donde se crea todo."
  type        = string
  default     = "northcentralus"

  # Tu suscripción tiene la política "Allowed resource deployment regions",
  # que solo deja estas cinco. Sin esta validación, una región prohibida
  # fallaría A MITAD del apply (RequestDisallowedByPolicy). Con ella, falla
  # en el plan, antes de crear nada.
  validation {
    condition = contains(
      ["centralus", "canadacentral", "northcentralus", "brazilsouth", "southcentralus"],
      var.location
    )
    error_message = "Tu suscripción solo permite: centralus, canadacentral, northcentralus, brazilsouth, southcentralus."
  }
}

variable "project" {
  description = "Prefijo corto del proyecto en los nombres (chx = Chinexperience)."
  type        = string
  default     = "chx"

  validation {
    condition     = can(regex("^[a-z0-9]{2,6}$", var.project))
    error_message = "Solo minúsculas y números, de 2 a 6 caracteres (los storage accounts no admiten otra cosa)."
  }
}
