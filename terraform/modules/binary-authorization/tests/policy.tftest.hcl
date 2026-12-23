mock_provider "google" {
  mock_data "google_kms_crypto_key_version" {
    defaults = {
      id         = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/image-signer/cryptoKeyVersions/1"
      public_key = [{ pem = "PEM", algorithm = "EC_SIGN_P256_SHA256" }]
    }
  }
}

variables {
  project_id          = "acme-ai"
  name_prefix         = "ai"
  image_signer_key_id = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/image-signer"
}

run "every_image_needs_a_signature" {
  command = plan

  assert {
    condition     = google_binary_authorization_policy.main.default_admission_rule[0].evaluation_mode == "REQUIRE_ATTESTATION"
    error_message = "ALWAYS_ALLOW would let any image run."
  }

  assert {
    condition     = length(google_binary_authorization_policy.main.admission_whitelist_patterns) == 0
    error_message = "Exceptions must be asked for."
  }

  assert {
    condition     = google_binary_authorization_policy.main.global_policy_evaluation_mode == "ENABLE"
    error_message = "Without the global policy, enforcement blocks GKE's own system images."
  }
}

run "blocking_mode_blocks" {
  command = plan

  variables {
    enforcement_mode = "ENFORCED_BLOCK_AND_AUDIT_LOG"
  }

  assert {
    condition     = google_binary_authorization_policy.main.default_admission_rule[0].enforcement_mode == "ENFORCED_BLOCK_AND_AUDIT_LOG"
    error_message = "The enforcement mode must reach the policy."
  }
}
