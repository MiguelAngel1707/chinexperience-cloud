# SEGUNDA PARTE DE T1 -- no lo renombres todavía.
#
# Cuando el primer apply haya creado el storage, este archivo se renombra a
# backend.tf. Con eso le dices a Terraform: "a partir de ahora, tu memoria
# vive en Azure". Los valores concretos no van aquí sino en backend.hcl
# (configuración parcial), que genera `terraform output -raw backend_hcl_bootstrap`.
#
#   terraform output -raw backend_hcl_bootstrap > backend.hcl   # 1º: ANTES de renombrar
#   mv backend.tf.example backend.tf
#   terraform init -migrate-state -backend-config=backend.hcl
#
# El orden importa: en cuanto existe backend.tf, Terraform se niega a leer
# nada (ni siquiera `output`) hasta que corras `init`. Si renombras primero,
# backend.hcl sale vacío y `init` te pregunta los valores uno por uno.
#
# Terraform te preguntará si copia el state local al nuevo backend: "yes".

terraform {
  backend "azurerm" {}
}
