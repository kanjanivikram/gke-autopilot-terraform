mock_provider "google" {
  mock_resource "google_kms_key_ring" {
    defaults = { id = "projects/acme-ai/locations/us-central1/keyRings/ring" }
  }
  mock_resource "google_kms_crypto_key" {
    defaults = { id = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/key" }
  }
}
mock_provider "random" {}

variables {
  project_id     = "acme-ai"
  project_number = "444444444444"
  location       = "us-central1"
  name_prefix    = "ai"
}

run "keys_live_in_hardware_and_rotate" {
  command = plan

  assert {
    condition     = alltrue([for k in google_kms_crypto_key.symmetric : k.version_template[0].protection_level == "HSM" && k.rotation_period == "7776000s"])
    error_message = "Keys must be HSM-backed and rotate every 90 days by default."
  }

  assert {
    condition     = google_kms_crypto_key.image_signer.purpose == "ASYMMETRIC_SIGN" && google_kms_crypto_key.image_signer.version_template[0].protection_level == "HSM"
    error_message = "The signing key must never leave hardware."
  }

  assert {
    condition     = toset(keys(google_kms_crypto_key.symmetric)) == toset(["gke-secrets", "model-storage"])
    error_message = "Optional keys cost money, so they must be asked for."
  }
}

run "each_service_gets_one_key" {
  command = apply

  variables {
    create_node_disk_key = true
    create_image_key     = true
  }

  assert {
    condition     = google_kms_crypto_key_iam_member.gke_secrets.member == "serviceAccount:service-444444444444@container-engine-robot.iam.gserviceaccount.com" && google_kms_crypto_key_iam_member.node_disks[0].member == "serviceAccount:service-444444444444@compute-system.iam.gserviceaccount.com"
    error_message = "Each key is for one Google service agent only."
  }

  assert {
    condition     = output.node_disk_key_id != null && output.image_key_id != null
    error_message = "Both optional keys must be passed on."
  }
}
