output "alert_names" {
  description = "Names of the alerts."
  value       = sort([for alert in google_monitoring_alert_policy.alert : alert.display_name])
}
