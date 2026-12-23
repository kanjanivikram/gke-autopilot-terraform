# Alerts on what an attacker, or a rushed colleague, would do to this platform.
# Each one matches audit log entries directly, so there is no metric to set up.

locals {
  pod_changes = "log_id(\"cloudaudit.googleapis.com/activity\") AND resource.type=\"k8s_cluster\" AND protoPayload.methodName=(\"io.k8s.core.v1.pods.create\" OR \"io.k8s.core.v1.pods.update\")"

  alerts = {
    unsigned-image = {
      title    = "Unsigned image started or was blocked"
      severity = "ERROR"
      filter   = "${local.pod_changes} AND (labels.\"imagepolicywebhook.image-policy.k8s.io/dry-run\"=\"true\" OR (protoPayload.response.status=\"Failure\" AND protoPayload.response.reason=\"VIOLATES_POLICY\"))"
      response = "Find out where the image came from. In dry-run mode it is running now. If it's yours, send it through the image pipeline so it gets scanned and signed."
    }
    breakglass = {
      title    = "Binary Authorization bypassed with breakglass"
      severity = "CRITICAL"
      filter   = "${local.pod_changes} AND \"image-policy.k8s.io/break-glass\""
      response = "Someone skipped the signature check on purpose. Confirm there's an open incident. If there isn't, delete the Pod and remove the person's access."
    }
    signing-policy-change = {
      title    = "Binary Authorization policy or attestor changed"
      severity = "CRITICAL"
      filter   = "log_id(\"cloudaudit.googleapis.com/activity\") AND protoPayload.serviceName=\"binaryauthorization.googleapis.com\""
      response = "Run terraform plan to see what drifted, then terraform apply to restore it."
    }
    pod-shell = {
      title    = "Someone opened a shell in a Pod"
      severity = "WARNING"
      filter   = "log_id(\"cloudaudit.googleapis.com/activity\") AND resource.type=\"k8s_cluster\" AND protoPayload.methodName=~\"^io[.]k8s[.]core[.]v1[.]pods[.](exec|attach|ephemeralcontainers)[.]\""
      response = "A shell in the model server can read prompts in memory and the model weights. Ask the person why, and check what else they did."
    }
    cluster-admin-grant = {
      title    = "cluster-admin granted"
      severity = "CRITICAL"
      filter   = "log_id(\"cloudaudit.googleapis.com/activity\") AND resource.type=\"k8s_cluster\" AND protoPayload.methodName=~\"clusterrolebindings[.](create|update|patch)$\" AND protoPayload.request.roleRef.name=\"cluster-admin\" AND NOT protoPayload.authenticationInfo.principalEmail=~\"^system:\""
      response = "Remove the binding unless it was approved: kubectl delete clusterrolebinding NAME."
    }
    guardrail-removed = {
      title    = "Network policy or quota changed"
      severity = "ERROR"
      filter   = "log_id(\"cloudaudit.googleapis.com/activity\") AND resource.type=\"k8s_cluster\" AND protoPayload.methodName=~\"(networkpolicies|resourcequotas)[.](update|patch|delete|deletecollection)$\" AND NOT protoPayload.authenticationInfo.principalEmail=~\"^system:\""
      response = "Compare the cluster with Git: kubectl diff -k workloads/ai-inference. Apply it again to restore the rules."
    }
    node-identity-change = {
      title    = "Cluster settings or a ComputeClass changed"
      severity = "WARNING"
      filter   = "log_id(\"cloudaudit.googleapis.com/activity\") AND ((protoPayload.serviceName=\"container.googleapis.com\" AND protoPayload.methodName:\"UpdateCluster\") OR (resource.type=\"k8s_cluster\" AND protoPayload.methodName=~\"computeclasses[.](create|update|patch)$\")) AND NOT protoPayload.authenticationInfo.principalEmail=~\"^system:\""
      response = "Both can attach a more powerful service account to new nodes (GKE security bulletin GCP-2026-097). Check the service account field, and update the cluster if its version isn't patched."
    }
    model-weights-change = {
      title    = "Model weights changed or deleted"
      severity = "ERROR"
      filter   = "log_id(\"cloudaudit.googleapis.com/data_access\") AND resource.type=\"gcs_bucket\" AND resource.labels.bucket_name=\"${var.model_bucket}\" AND protoPayload.methodName=~\"^storage[.]objects[.](create|delete|update|patch|compose|copy|rewrite)$\""
      response = "Expected after a planned upload. Otherwise treat the model as tampered with: restore the earlier object version and restart the model server."
    }
    model-bucket-access-change = {
      title    = "Model bucket permissions changed"
      severity = "ERROR"
      filter   = "log_id(\"cloudaudit.googleapis.com/activity\") AND resource.type=\"gcs_bucket\" AND resource.labels.bucket_name=\"${var.model_bucket}\" AND protoPayload.methodName=\"storage.setIamPermissions\""
      response = "Check who can read the weights now: gcloud storage buckets get-iam-policy gs://${var.model_bucket}."
    }
    key-destruction = {
      title    = "Encryption or signing key disabled or destroyed"
      severity = "CRITICAL"
      filter   = "log_id(\"cloudaudit.googleapis.com/activity\") AND protoPayload.serviceName=\"cloudkms.googleapis.com\" AND (protoPayload.methodName:\"DestroyCryptoKeyVersion\" OR (protoPayload.methodName:\"UpdateCryptoKeyVersion\" AND protoPayload.request.cryptoKeyVersion.state=\"DISABLED\"))"
      response = "You have 30 days before the key is gone for good, with everything it encrypts. Restore it now: gcloud kms keys versions restore."
    }
  }
}

# Cloud Storage only logs writes to objects when Data Access logs are on.
resource "google_project_iam_audit_config" "storage_writes" {
  project = var.project_id
  service = "storage.googleapis.com"

  audit_log_config {
    log_type = "DATA_WRITE"
  }
}

resource "google_monitoring_notification_channel" "security" {
  project      = var.project_id
  display_name = "Security team"
  type         = "email"
  user_labels  = var.labels

  labels = {
    email_address = var.email
  }
}

resource "google_monitoring_alert_policy" "alert" {
  for_each = local.alerts

  project               = var.project_id
  display_name          = "[${var.cluster_name}] ${each.value.title}"
  combiner              = "OR"
  severity              = each.value.severity
  notification_channels = [google_monitoring_notification_channel.security.name]
  user_labels           = var.labels

  conditions {
    display_name = each.value.title

    condition_matched_log {
      filter = each.value.filter

      label_extractors = {
        principal = "EXTRACT(protoPayload.authenticationInfo.principalEmail)"
        resource  = "EXTRACT(protoPayload.resourceName)"
      }
    }
  }

  alert_strategy {
    auto_close = "86400s"

    # At most one email every five minutes per alert.
    notification_rate_limit {
      period = "300s"
    }
  }

  documentation {
    mime_type = "text/markdown"
    subject   = each.value.title
    content   = <<-EOT
      **Who:** $${log.extracted_label.principal}
      **What:** $${log.extracted_label.resource}

      **What to do:** ${each.value.response}
    EOT
  }
}
