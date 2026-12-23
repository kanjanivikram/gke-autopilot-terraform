# ---------------------------------------------------------------------------
# Model Armor template, and the permissions that let the AI gateway in
# workloads/ai-gateway call it on every prompt and answer.
# ---------------------------------------------------------------------------

resource "google_project_service_identity" "service_extensions" {
  provider = google-beta

  project = var.project_id
  service = "networkservices.googleapis.com"
}

resource "google_model_armor_template" "llm" {
  project     = var.project_id
  location    = var.region
  template_id = "${var.name_prefix}-llm"
  labels      = var.labels

  filter_config {
    pi_and_jailbreak_filter_settings {
      filter_enforcement = "ENABLED"
      confidence_level   = var.prompt_injection_confidence
    }

    # Card numbers, national IDs, credentials and similar.
    sdp_settings {
      basic_config {
        filter_enforcement = "ENABLED"
      }
    }

    malicious_uri_filter_settings {
      filter_enforcement = "ENABLED"
    }

    rai_settings {
      dynamic "rai_filters" {
        for_each = toset(["DANGEROUS", "HARASSMENT", "HATE_SPEECH", "SEXUALLY_EXPLICIT"])
        content {
          filter_type      = rai_filters.value
          confidence_level = var.harmful_content_confidence
        }
      }
    }
  }

  template_metadata {
    enforcement_type                         = var.enforce ? "INSPECT_AND_BLOCK" : "INSPECT_ONLY"
    log_template_operations                  = true
    log_sanitize_operations                  = var.log_prompts
    ignore_partial_invocation_failures       = false
    custom_prompt_safety_error_code          = 403
    custom_prompt_safety_error_message       = "This prompt was blocked by the content policy."
    custom_llm_response_safety_error_code    = 403
    custom_llm_response_safety_error_message = "This answer was blocked by the content policy."
  }
}

# The load balancer calls Model Armor as this Google-managed account. These are
# the roles in Google's setup guide for GKE gateways.
resource "google_project_iam_member" "service_extensions" {
  #checkov:skip=CKV_GCP_42:A Google-managed service agent that nobody can sign in as. Google's guide for GKE gateways asks for container.admin

  for_each = toset([
    "roles/container.admin",
    "roles/modelarmor.calloutUser",
    "roles/modelarmor.user",
    "roles/serviceusage.serviceUsageConsumer",
  ])

  project = var.project_id
  role    = each.key
  member  = "serviceAccount:service-${var.project_number}@gcp-sa-dep.iam.gserviceaccount.com"

  depends_on = [google_project_service_identity.service_extensions]
}
