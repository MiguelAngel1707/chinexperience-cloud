# -----------------------------------------------------------------------------
# QUÉ: valores CALCULADOS que se usan en varios archivos.
#
# Diferencia con una variable: una variable la pones TÚ desde fuera
# (tfvars); un local lo calcula Terraform a partir de otras cosas y no se
# puede cambiar desde fuera. Es como una constante dentro del código.
# -----------------------------------------------------------------------------
locals {
  # Tags comunes: van en TODOS los recursos. En Cost Management podrás
  # filtrar por app=chinexperience y ver cuánto gasta cada cosa.
  tags = {
    app         = "chinexperience"
    environment = var.environment
    managed_by  = "terraform"
  }

  # Los grupos de recursos de la app, organizados por CICLO DE VIDA (lo que
  # se crea y se borra junto, va junto). El tfstate tiene el suyo aparte,
  # creado por el bootstrap.
  #
  # Es un mapa clave => descripción. La clave entra en el nombre del grupo;
  # la descripción queda como tag para que en el portal se entienda qué es.
  resource_groups = {
    network = "Red: VNet, subred, NSG e IP publica. Cambia poco."
    app     = "VM y disco. Se puede destruir y recrear."
    # T7: los backups NO pueden vivir en el grupo app. Si destruyes la VM
    # para recrearla, los backups son justo lo que necesitas para restaurar
    # la base de datos: tienen que durar más que la VM.
    data = "Backups de la base de datos. Sobrevive a destruir la app."
  }
}
