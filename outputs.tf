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

output "network_name" {
  description = "Name of the VPC network."
  value       = google_compute_network.main.name
}

output "workload_identity_pool" {
  description = "Workload Identity pool Kubernetes service accounts use to act as Google service accounts."
  value       = "${var.project_id}.svc.id.goog"
}
