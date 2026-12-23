# Customer-managed keys for Kubernetes Secrets, AI model storage, image signing
# and, when asked for, node boot disks and container images.
#
# Google Cloud never fully deletes a key ring name, so the ring gets a random
# suffix. Without it, a second deploy after "terraform destroy" would fail.

resource "random_id" "key_ring" {
  byte_length = 2
}

resource "google_kms_key_ring" "main" {
  project  = var.project_id
  name     = "${var.name_prefix}-keys-${random_id.key_ring.hex}"
  location = var.location
}

resource "google_kms_crypto_key" "symmetric" {
  #checkov:skip=CKV_GCP_82:prevent_destroy can't be a variable and would block sandbox teardown. Google keeps destroyed keys for 30 days, and an alert fires

  for_each = toset(concat(
    ["gke-secrets", "model-storage"],
    var.create_node_disk_key ? ["node-disks"] : [],
    var.create_image_key ? ["images"] : [],
  ))

  name            = each.key
  key_ring        = google_kms_key_ring.main.id
  rotation_period = var.rotation_period

  version_template {
    algorithm        = "GOOGLE_SYMMETRIC_ENCRYPTION"
    protection_level = var.protection_level
  }
}

resource "google_kms_crypto_key" "image_signer" {
  #checkov:skip=CKV_GCP_82:See above
  #checkov:skip=CKV_GCP_43:Cloud KMS can't rotate asymmetric keys on a schedule

  name     = "image-signer"
  key_ring = google_kms_key_ring.main.id
  purpose  = "ASYMMETRIC_SIGN"

  version_template {
    algorithm        = "EC_SIGN_P256_SHA256"
    protection_level = var.protection_level
  }
}

data "google_storage_project_service_account" "gcs" {
  project = var.project_id
}

resource "google_kms_crypto_key_iam_member" "gke_secrets" {
  crypto_key_id = google_kms_crypto_key.symmetric["gke-secrets"].id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:service-${var.project_number}@container-engine-robot.iam.gserviceaccount.com"
}

resource "google_kms_crypto_key_iam_member" "model_storage" {
  crypto_key_id = google_kms_crypto_key.symmetric["model-storage"].id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:${data.google_storage_project_service_account.gcs.email_address}"
}

resource "google_kms_crypto_key_iam_member" "node_disks" {
  count = var.create_node_disk_key ? 1 : 0

  crypto_key_id = google_kms_crypto_key.symmetric["node-disks"].id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:service-${var.project_number}@compute-system.iam.gserviceaccount.com"
}
