output "gke_secrets_key_id" {
  description = "Key for application-layer encryption of Kubernetes Secrets. Available once GKE may use it."
  value       = google_kms_crypto_key.symmetric["gke-secrets"].id

  depends_on = [google_kms_crypto_key_iam_member.gke_secrets]
}

output "image_key_id" {
  description = "Key for the Artifact Registry repository, or null."
  value       = one([for name, key in google_kms_crypto_key.symmetric : key.id if name == "images"])
}

output "image_signer_key_id" {
  description = "Asymmetric key that CI uses to sign image attestations."
  value       = google_kms_crypto_key.image_signer.id
}

output "key_ring_id" {
  description = "ID of the key ring."
  value       = google_kms_key_ring.main.id
}

output "node_disk_key_id" {
  description = "Key for node boot disks, or null. Available once Compute Engine may use it."
  value       = one([for name, key in google_kms_crypto_key.symmetric : key.id if name == "node-disks"])

  depends_on = [google_kms_crypto_key_iam_member.node_disks]
}

output "model_storage_key_id" {
  description = "Key for the AI model bucket. Available once Cloud Storage may use it."
  value       = google_kms_crypto_key.symmetric["model-storage"].id

  depends_on = [google_kms_crypto_key_iam_member.model_storage]
}
