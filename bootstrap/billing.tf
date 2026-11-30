# Cost guardrails: a monthly budget with staged alerts, plus ML-based
# anomaly detection that catches sudden spikes (e.g. a forgotten NAT Gateway).

locals {
  budget_alerts = {
    actual_50    = { threshold = 50, type = "ACTUAL" }
    actual_80    = { threshold = 80, type = "ACTUAL" }
    actual_100   = { threshold = 100, type = "ACTUAL" }
    forecast_100 = { threshold = 100, type = "FORECASTED" }
  }
}

resource "aws_budgets_budget" "monthly" {
  count        = var.enable_billing_resources ? 1 : 0
  name         = "${var.project}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = local.budget_alerts
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value.threshold
      threshold_type             = "PERCENTAGE"
      notification_type          = notification.value.type
      subscriber_email_addresses = var.alert_emails
    }
  }
}

resource "aws_ce_anomaly_monitor" "services" {
  count             = var.enable_billing_resources ? 1 : 0
  name              = "${var.project}-services"
  monitor_type      = "DIMENSIONAL"
  monitor_dimension = "SERVICE"
}

resource "aws_ce_anomaly_subscription" "daily" {
  count            = var.enable_billing_resources ? 1 : 0
  name             = "${var.project}-daily-anomalies"
  frequency        = "DAILY"
  monitor_arn_list = [aws_ce_anomaly_monitor.services[0].arn]

  dynamic "subscriber" {
    for_each = var.alert_emails
    content {
      type    = "EMAIL"
      address = subscriber.value
    }
  }

  threshold_expression {
    dimension {
      key           = "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
      match_options = ["GREATER_THAN_OR_EQUAL"]
      values        = [tostring(var.anomaly_threshold_usd)]
    }
  }
}
