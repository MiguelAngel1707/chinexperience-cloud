# =============================================================================
# T8: presupuesto con aviso por correo.
#
# Un budget NO apaga nada ni pone un tope: solo AVISA. Es la alarma que te
# dice "este mes llevas gastado X" antes de que el crédito se acabe sin que
# te enteres. Crear un budget es gratis.
#
# Con 100 USD para 12 meses, 5 USD al mes deja margen: lo esperado es
# 2-6 USD/mes (sobre todo la IP pública), y si un mes se dispara lo sabrás
# al 50 %, no al final.
# =============================================================================
resource "azurerm_consumption_budget_subscription" "monthly" {
  name            = "budget-${var.project}-${var.environment}-mensual"
  subscription_id = "/subscriptions/${var.subscription_id}"

  amount     = var.budget_amount
  time_grain = "Monthly"

  # Desde cuándo cuenta. Azure exige que sea el día 1 de un mes. Va fijo en
  # una variable (y no calculado con timestamp()) porque una fecha que cambia
  # en cada plan haría que Terraform quisiera modificar el budget siempre.
  time_period {
    start_date = var.budget_start_date
  }

  # Tres avisos. "Actual" = lo que ya gastaste; "Forecasted" = lo que Azure
  # PREDICE que gastarás a fin de mes al ritmo actual. El de pronóstico es el
  # más útil: avisa ANTES de pasarte.
  notification {
    enabled        = true
    operator       = "GreaterThanOrEqualTo"
    threshold      = 50
    threshold_type = "Actual"
    contact_emails = [var.alert_email]
  }

  notification {
    enabled        = true
    operator       = "GreaterThanOrEqualTo"
    threshold      = 90
    threshold_type = "Actual"
    contact_emails = [var.alert_email]
  }

  notification {
    enabled        = true
    operator       = "GreaterThanOrEqualTo"
    threshold      = 100
    threshold_type = "Forecasted"
    contact_emails = [var.alert_email]
  }
}
