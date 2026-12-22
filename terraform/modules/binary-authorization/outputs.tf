output "attestor_name" {
  description = "Attestor that CI uses to sign images."
  value       = google_binary_authorization_attestor.build.name
}
