output "attestor_name" {
  description = "Attestor that CI uses to sign images."
  value       = google_binary_authorization_attestor.build.name
}

output "note_id" {
  description = "Note that signatures attach to."
  value       = google_container_analysis_note.attestor.name
}
