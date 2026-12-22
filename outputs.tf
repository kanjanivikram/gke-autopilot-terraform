output "ai_workload_principal" {
  description = "Workload Identity principal of the model server's Kubernetes service account."
  value       = local.wi_principal
}

output "binauthz_attestor" {
  description = "Binary Authorization attestor that CI uses to sign images."
  value       = google_binary_authorization_attestor.build.name
}

output "cluster_endpoint" {
  description = "Control plane endpoint of the cluster."
  value       = google_container_cluster.main.endpoint
  sensitive   = true
}

output "cluster_name" {
  description = "Name of the Autopilot cluster."
  value       = google_container_cluster.main.name
}

output "get_credentials_command" {
  description = "gcloud command to configure kubectl for this cluster."
  value       = "gcloud container clusters get-credentials ${google_container_cluster.main.name} --region ${var.region} --project ${var.project_id}"
}

output "image_signing_key" {
  description = "KMS key CI uses to sign attestations (gcloud beta container binauthz attestations sign-and-create)."
  value       = google_kms_crypto_key.image_signer.id
}

output "model_bucket" {
  description = "CMEK-encrypted bucket for AI model weights."
  value       = google_storage_bucket.models.name
}

output "network_name" {
  description = "Name of the VPC network."
  value       = google_compute_network.main.name
}

output "workload_identity_pool" {
  description = "Workload Identity pool Kubernetes service accounts use to act as Google service accounts."
  value       = "${var.project_id}.svc.id.goog"
}
