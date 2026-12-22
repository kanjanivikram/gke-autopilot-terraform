output "gke_secrets_key_id" {
  description = "Key for application-layer encryption of Kubernetes Secrets. Available once GKE may use it."
  value       = google_kms_crypto_key.symmetric["gke-secrets"].id

  depends_on = [google_kms_crypto_key_iam_member.gke_secrets]
}

output "image_signer_key_id" {
  description = "Asymmetric key that CI uses to sign image attestations."
  value       = google_kms_crypto_key.image_signer.id
}

output "key_ring_id" {
  description = "ID of the key ring."
  value       = google_kms_key_ring.main.id
}

output "model_storage_key_id" {
  description = "Key for the AI model bucket. Available once Cloud Storage may use it."
  value       = google_kms_crypto_key.symmetric["model-storage"].id

  depends_on = [google_kms_crypto_key_iam_member.model_storage]
}
