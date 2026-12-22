output "network_id" {
  description = "ID of the VPC network."
  value       = google_compute_network.main.id
}

output "network_name" {
  description = "Name of the VPC network."
  value       = google_compute_network.main.name
}

output "pods_range_name" {
  description = "Name of the secondary range for Pods."
  value       = "pods"
}

output "services_range_name" {
  description = "Name of the secondary range for Services."
  value       = "services"
}

output "subnet_id" {
  description = "ID of the node subnet."
  value       = google_compute_subnetwork.gke.id
}
