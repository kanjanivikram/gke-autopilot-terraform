mock_provider "google" {}

variables {
  project_id   = "acme-ai"
  cluster_name = "ai"
  email        = "security@example.com"
  model_bucket = "acme-ai-ai-models"
}

run "all_ten_alerts_exist" {
  command = plan

  assert {
    condition     = length(google_monitoring_alert_policy.alert) == 10
    error_message = "The README promises 10 alerts."
  }

  assert {
    condition = length(setsubtract(
      ["unsigned-image", "breakglass", "pod-shell", "cluster-admin-grant", "guardrail-removed", "model-weights-change", "key-destruction"],
      keys(google_monitoring_alert_policy.alert),
    )) == 0
    error_message = "One of the core alerts is missing."
  }
}

run "alerts_are_specific_and_useful" {
  command = plan

  assert {
    condition     = alltrue([for a in google_monitoring_alert_policy.alert : strcontains(a.conditions[0].condition_matched_log[0].filter, "log_id(\"cloudaudit.googleapis.com/")])
    error_message = "Every alert must read a named audit log. Without it, an application log could trigger or hide one."
  }

  assert {
    condition     = strcontains(google_monitoring_alert_policy.alert["model-weights-change"].conditions[0].condition_matched_log[0].filter, "acme-ai-ai-models")
    error_message = "The weights alert must watch the model bucket."
  }

  assert {
    condition     = alltrue([for a in google_monitoring_alert_policy.alert : strcontains(a.documentation[0].content, "What to do")])
    error_message = "Every alert must tell the person on call what to do."
  }
}

run "bucket_writes_are_logged" {
  command = plan

  assert {
    condition     = contains(google_project_iam_audit_config.storage_writes.audit_log_config[*].log_type, "DATA_WRITE")
    error_message = "Cloud Storage doesn't log writes by default, so the weights alert would never fire."
  }
}
