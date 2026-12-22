# ---------------------------------------------------------------------------
# Software supply chain: Binary Authorization with a KMS-backed attestor.
# CI signs images it built and scanned; the cluster only runs signed images.
# ---------------------------------------------------------------------------

resource "google_container_analysis_note" "attestor" {
  project = var.project_id
  name    = "${var.cluster_name}-build-verified"

  attestation_authority {
    hint {
      human_readable_name = "Images built and scanned by trusted CI"
    }
  }

  depends_on = [google_project_service.required]
}

data "google_kms_crypto_key_version" "image_signer" {
  crypto_key = google_kms_crypto_key.image_signer.id
}

resource "google_binary_authorization_attestor" "build" {
  project = var.project_id
  name    = "${var.cluster_name}-build-verified"

  attestation_authority_note {
    note_reference = google_container_analysis_note.attestor.name

    public_keys {
      id = data.google_kms_crypto_key_version.image_signer.id

      pkix_public_key {
        public_key_pem      = data.google_kms_crypto_key_version.image_signer.public_key[0].pem
        signature_algorithm = data.google_kms_crypto_key_version.image_signer.public_key[0].algorithm
      }
    }
  }
}

resource "google_binary_authorization_policy" "main" {
  project                       = var.project_id
  global_policy_evaluation_mode = "ENABLE"

  dynamic "admission_whitelist_patterns" {
    for_each = var.binauthz_allowlist_patterns
    content {
      name_pattern = admission_whitelist_patterns.value
    }
  }

  default_admission_rule {
    evaluation_mode         = "REQUIRE_ATTESTATION"
    enforcement_mode        = var.binauthz_enforcement_mode
    require_attestations_by = [google_binary_authorization_attestor.build.name]
  }
}
