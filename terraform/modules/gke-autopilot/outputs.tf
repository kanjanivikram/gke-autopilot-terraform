output "cluster_name" {
  description = "Name of the Autopilot cluster."
  value       = google_container_cluster.main.name
}

output "endpoint" {
  description = "Control plane endpoint."
  value       = google_container_cluster.main.endpoint
  sensitive   = true
}

output "get_credentials_command" {
  description = "gcloud command to configure kubectl for this cluster."
  value       = "gcloud container clusters get-credentials ${google_container_cluster.main.name} --region ${var.region} --project ${var.project_id}${var.enable_dns_endpoint ? " --dns-endpoint" : ""}"
}

output "node_service_account" {
  description = "Email of the nodes' service account. Give it Artifact Registry Reader on repositories it pulls from."
  value       = google_service_account.nodes.email
}

output "workload_identity_pool" {
  description = "Workload Identity pool. The pool only exists after the project's first GKE cluster, so anything that reads this output waits for the cluster."
  value       = "${var.project_id}.svc.id.goog"

  depends_on = [google_container_cluster.main]
}
