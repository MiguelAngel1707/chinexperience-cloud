# Dónde guarda Terraform la memoria (state) de la infraestructura de la app.
# Mismo storage y contenedor que el bootstrap, pero OTRA key: cada proyecto o
# entorno tiene su propio blob, y así uno nunca pisa al otro.
#
# Sí se sube a git: no lleva ningún secreto (el acceso lo decide tu login de
# Azure, no este archivo). Los valores salen de `terraform output` en
# infra/bootstrap (backend_hcl_prod).
resource_group_name  = "rg-chx-tfstate"
storage_account_name = "stchxtfstatemvaop"
container_name       = "tfstate"
key                  = "chinexperience/prod.tfstate"
use_azuread_auth     = true
