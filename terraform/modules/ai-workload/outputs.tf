output "model_bucket" {
  description = "Bucket for AI model weights."
  value       = google_storage_bucket.models.name
}

output "principal" {
  description = "Workload Identity principal of the model server."
  value       = local.wi_principal
}
