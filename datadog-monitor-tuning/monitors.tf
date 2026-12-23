# Composite monitor: page on error rate only when there is enough
# traffic for the rate to mean something.
#
# Provider auth comes from the environment (DD_API_KEY / DD_APP_KEY) —
# never put keys in tfvars that land in git. Component monitors carry
# no @handles in their message, so they evaluate silently; only the
# composite notifies. Names/tags are generic placeholders.

variable "env" {
  type    = string
  default = "prod"
}

variable "service" {
  type    = string
  default = "checkout"
}

locals {
  tags = ["env:${var.env}", "service:${var.service}", "team:platform", "managed-by:terraform"]
}

# Component A: the signal. Error rate above 5% over 10 minutes.
# On its own this pages at 03:00 when 2 of 3 requests fail.
resource "datadog_monitor" "error_rate" {
  name  = "[${var.env}] ${var.service} error rate high (component, silent)"
  type  = "metric alert"
  query = "avg(last_10m):100 * sum:trace.http.request.errors{env:${var.env},service:${var.service}}.as_rate() / sum:trace.http.request.hits{env:${var.env},service:${var.service}}.as_rate() > 5"

  # No @handle: evaluated by the composite, never pages directly.
  message = "Component of the ${var.service} composite monitor. Do not add notification handles here."

  monitor_thresholds {
    critical          = 5
    # Hysteresis: recover at 2%, not 4.9%. Without a recovery
    # threshold the monitor flaps around 5% and pages repeatedly
    # for one incident.
    critical_recovery = 2
  }

  # Dense APM metric: demand a full window so a freshly started pod
  # with two data points cannot trip the alert. For sparse metrics
  # Datadog recommends the opposite (false), or evaluations get
  # skipped entirely.
  require_full_window = true

  # New groups (pods, hosts) warm up before they are judged; HPA
  # scale-out should not page anyone.
  new_group_delay = 300

  notify_no_data = false # absence of errors is not an incident
  tags           = local.tags
  priority       = 3
}

# Component B: the guard. Enough traffic for a rate to be meaningful.
resource "datadog_monitor" "traffic" {
  name  = "[${var.env}] ${var.service} traffic present (component, silent)"
  type  = "metric alert"
  query = "sum(last_10m):sum:trace.http.request.hits{env:${var.env},service:${var.service}}.as_count() > 200"

  message = "Component of the ${var.service} composite monitor. Do not add notification handles here."

  monitor_thresholds {
    critical = 200
  }

  require_full_window = true
  new_group_delay     = 300

  # This is the monitor that should notice silence: if traffic stops
  # reporting entirely, that is an incident the error rate cannot see
  # (no requests, no errors, green dashboard, dead service).
  notify_no_data    = true
  no_data_timeframe = 15

  tags     = local.tags
  priority = 3
}

# The composite: both keys turned, then page. This is the only
# monitor with a notification handle.
resource "datadog_monitor" "error_rate_with_traffic" {
  name  = "[${var.env}] ${var.service} error rate high with real traffic"
  type  = "composite"
  query = "${datadog_monitor.error_rate.id} && ${datadog_monitor.traffic.id}"

  message = <<-EOT
    {{#is_alert}}${var.service} error rate is above 5% over 10m with
    meaningful traffic (>200 requests). Check the service dashboard
    and recent deploys first.{{/is_alert}}
    @slack-platform-alerts
  EOT

  # Re-notify hourly while it stays in alert, with a different message
  # so the second page reads as escalation, not a duplicate.
  renotify_interval  = 60
  escalation_message = "${var.service} error rate still high after 1h — escalate to the service owner."

  tags     = local.tags
  priority = 2
}
