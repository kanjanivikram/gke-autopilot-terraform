output "registry" {
  description = "Prefix for image names in the registry."
  value       = "${google_artifact_registry_repository.images.location}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"
}

output "service_account" {
  description = "Service account that GitHub acts as."
  value       = google_service_account.builder.email
}

output "workload_identity_provider" {
  description = "Provider name for google-github-actions/auth."
  value       = google_iam_workload_identity_pool_provider.github.name
}
