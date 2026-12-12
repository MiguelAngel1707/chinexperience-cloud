# =============================================================================
# T11: alertas por correo cuando la VM está en problemas.
#
# Dos piezas:
#   1. Un ACTION GROUP: "a quién avisar y cómo" (aquí, tu correo). Se define
#      una vez y lo usan todas las alertas.
#   2. Tres METRIC ALERTS: reglas que Azure evalúa cada minuto sobre métricas
#      que la VM ya publica sola (no hay que instalar ningún agente).
#
# Qué NO ve esto: si la VM está prendida pero la app, Caddy o el certificado
# fallan, para Azure todo está bien. Eso lo cubre UptimeRobot desde fuera
# (mirando https://<tu-dominio>/api/health como lo haría un usuario).
#
# Costo: las alertas de métricas traen 10 series gratis al mes; aquí hay 3
# (una VM x 3 métricas). El action group por correo es gratis.
#
# Cuando un problema se resuelve solo, llega un segundo correo "Resolved"
# (auto_mitigate, que viene activado por defecto).
# =============================================================================

resource "azurerm_monitor_action_group" "email" {
  name                = "ag-${var.project}-${var.environment}"
  resource_group_name = azurerm_resource_group.this["app"].name
  # Lo que aparece como remitente en los SMS/correos. Máximo 12 caracteres.
  short_name = "chx-alertas"
  tags       = local.tags

  email_receiver {
    name                    = "dueno"
    email_address           = var.alert_email
    use_common_alert_schema = true
  }
}

# Las tres reglas se describen como datos en un mapa y se crean con for_each,
# igual que las reglas del NSG en T5: añadir una cuarta es añadir una entrada.
locals {
  vm_alerts = {
    # La VM dejó de responder (caída, reinicio, problema del host de Azure).
    # La métrica vale 1 si está disponible y 0 si no.
    caida = {
      description = "La VM no está disponible: la app está caída."
      metric      = "VmAvailabilityMetric"
      aggregation = "Average"
      operator    = "LessThan"
      threshold   = 1
      window      = "PT5M"
      severity    = 0 # 0 = crítica
    }

    # Memoria libre muy baja durante 15 minutos seguidos: la VM está tirando
    # de swap y lo siguiente es que el kernel mate procesos (OOM, el exit 137
    # que ya vimos con Paddle). Es el aviso de "antes de que se caiga".
    memoria = {
      description = "Memoria libre por debajo de 75 MB durante 15 minutos."
      metric      = "Available Memory Bytes"
      aggregation = "Average"
      operator    = "LessThan"
      threshold   = 75 * 1024 * 1024
      window      = "PT15M"
      severity    = 2 # 2 = aviso
    }

    # Las VM de la serie B son "burstable": acumulan créditos cuando están
    # tranquilas y los gastan al trabajar duro (OCR). Sin créditos, Azure las
    # frena a su velocidad base y la app se vuelve lentísima sin caerse.
    creditos_cpu = {
      description = "La VM se está quedando sin créditos de CPU: va a ir lenta."
      metric      = "CPU Credits Remaining"
      aggregation = "Average"
      operator    = "LessThan"
      threshold   = 20
      window      = "PT15M"
      severity    = 2
    }
  }
}

resource "azurerm_monitor_metric_alert" "vm" {
  for_each = local.vm_alerts

  name                = "alert-${var.project}-${var.environment}-${replace(each.key, "_", "-")}"
  resource_group_name = azurerm_resource_group.this["app"].name
  scopes              = [module.vm.vm_id]
  description         = each.value.description
  severity            = each.value.severity
  # Cada cuánto evalúa Azure la regla, y sobre qué ventana de tiempo.
  frequency   = "PT1M"
  window_size = each.value.window
  tags        = local.tags

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachines"
    metric_name      = each.value.metric
    aggregation      = each.value.aggregation
    operator         = each.value.operator
    threshold        = each.value.threshold
  }

  action {
    action_group_id = azurerm_monitor_action_group.email.id
  }
}
