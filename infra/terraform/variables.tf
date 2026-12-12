# -----------------------------------------------------------------------------
# QUÉ: las ENTRADAS. Valores reales en terraform.tfvars (gitignored); en git
# solo va terraform.tfvars.example.
#
# Aquí solo están las que hacen falta HOY. Cada paso siguiente añade las
# suyas (tu IP en T5, tu clave SSH en T6, tu correo en T8): así cada variable
# llega junto con el recurso que la usa y sabes para qué sirve.
# -----------------------------------------------------------------------------

variable "subscription_id" {
  description = "Id de tu suscripción de Azure for Students (az account show --query id -o tsv)."
  type        = string
}

variable "location" {
  description = "Región de Azure donde se crea todo."
  type        = string
  default     = "northcentralus"

  # La política de tu suscripción solo deja estas cinco. Mejor que falle en
  # el plan que a mitad del apply.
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
    error_message = "Solo minúsculas y números, de 2 a 6 caracteres."
  }
}

variable "environment" {
  description = "Entorno: prod (la app de verdad) o dev (para practicar sin miedo)."
  type        = string
  default     = "prod"

  # Una validación es la forma de decir "solo estos valores". Si escribes
  # "produccion" o "Prod", el plan falla con este mensaje en vez de crear
  # grupos con un nombre raro que luego cuesta borrar.
  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment solo puede ser dev o prod."
  }
}

# --- T5: red -----------------------------------------------------------------

variable "admin_ip" {
  description = "Tu IP pública (curl -4 -s ifconfig.me). Solo desde ella se podrá entrar por SSH."
  type        = string

  # can(cidrhost(...)) es un truco: cidrhost falla si no le das una IPv4
  # válida, y can() convierte ese fallo en false.
  validation {
    condition     = can(cidrhost("${var.admin_ip}/32", 0))
    error_message = "admin_ip debe ser una IPv4, por ejemplo 203.0.113.25 (sin /32)."
  }
}

variable "domain_name_label" {
  description = "Etiqueta DNS: la app quedará en <label>.<region>.cloudapp.azure.com"
  type        = string
  default     = "chinexperience"

  # Reglas de Azure para la etiqueta: minúsculas, números y guiones,
  # empieza por letra, 3 a 63 caracteres. Y debe estar libre EN ESA REGIÓN.
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,61}[a-z0-9]$", var.domain_name_label))
    error_message = "Solo minúsculas, números y guiones; empieza por letra; 3 a 63 caracteres."
  }
}

# --- T6: VM ------------------------------------------------------------------

variable "vm_size" {
  description = "Tamaño de la VM. B2ats_v2 = 2 vCPU, 1 GB, x86, entra en los 12 meses gratis."
  type        = string
  default     = "Standard_B2ats_v2"
}

variable "admin_username" {
  description = "Usuario para entrar por SSH."
  type        = string
  default     = "azureuser"

  # Azure rechaza nombres como root o admin. Mejor saberlo en el plan.
  validation {
    condition     = !contains(["root", "admin", "administrator", "user", "test"], var.admin_username)
    error_message = "Azure no permite ese nombre de usuario."
  }
}

variable "ssh_public_key_path" {
  description = "Ruta a tu clave PÚBLICA SSH (la .pub), en WSL."
  type        = string
  default     = "~/.ssh/chinexperience.pub"
}

# --- T8: presupuesto ---------------------------------------------------------

variable "alert_email" {
  description = "Correo donde llegan los avisos del presupuesto (y, en T11, las alertas de la app)."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.alert_email))
    error_message = "alert_email no parece un correo válido."
  }
}

variable "budget_amount" {
  description = "Presupuesto mensual en USD (la moneda del crédito de estudiante)."
  type        = number
  default     = 5

  validation {
    condition     = var.budget_amount > 0
    error_message = "El presupuesto tiene que ser mayor que 0."
  }
}

variable "budget_start_date" {
  description = "Desde cuándo cuenta el presupuesto. Azure exige el día 1 de un mes."
  type        = string
  default     = "2026-12-01T00:00:00Z"

  validation {
    condition     = can(regex("^\\d{4}-\\d{2}-01T00:00:00Z$", var.budget_start_date))
    error_message = "Debe ser el día 1 de un mes, con formato AAAA-MM-01T00:00:00Z."
  }
}
