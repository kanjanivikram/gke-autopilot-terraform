mock_provider "google" {}
mock_provider "google-beta" {}

variables {
  project_id     = "acme-ai"
  project_number = "444444444444"
  region         = "us-central1"
  name_prefix    = "ai"
}

run "every_filter_is_on" {
  command = plan

  assert {
    condition     = google_model_armor_template.llm.filter_config[0].pi_and_jailbreak_filter_settings[0].filter_enforcement == "ENABLED" && google_model_armor_template.llm.filter_config[0].pi_and_jailbreak_filter_settings[0].confidence_level == "LOW_AND_ABOVE"
    error_message = "Prompt injection must be caught even when Model Armor isn't sure."
  }

  assert {
    condition     = google_model_armor_template.llm.filter_config[0].sdp_settings[0].basic_config[0].filter_enforcement == "ENABLED" && google_model_armor_template.llm.filter_config[0].malicious_uri_filter_settings[0].filter_enforcement == "ENABLED"
    error_message = "Sensitive data and malicious links must be screened."
  }

  assert {
    condition     = length(google_model_armor_template.llm.filter_config[0].rai_settings[0].rai_filters) == 4
    error_message = "All four harmful content filters must be set."
  }
}

run "it_blocks_and_keeps_prompts_private" {
  command = plan

  assert {
    condition     = google_model_armor_template.llm.template_metadata[0].enforcement_type == "INSPECT_AND_BLOCK"
    error_message = "Inspect-only would let every prompt through."
  }

  assert {
    condition     = google_model_armor_template.llm.template_metadata[0].log_sanitize_operations == false
    error_message = "Prompts can hold personal data, so they must not be logged by default."
  }

  assert {
    condition     = google_model_armor_template.llm.template_metadata[0].ignore_partial_invocation_failures == false
    error_message = "If one filter breaks, the request must not slip through."
  }
}
