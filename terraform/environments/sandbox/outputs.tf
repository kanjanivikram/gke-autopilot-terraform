output "binauthz_attestor" {
  description = "Attestor that CI uses to sign images."
  value       = module.platform.binauthz_attestor
}

output "get_credentials_command" {
  description = "Run this to point kubectl at the new cluster."
  value       = module.platform.get_credentials_command
}

output "image_signing_key" {
  description = "Cloud KMS key that CI uses to sign images."
  value       = module.platform.image_signing_key
}

output "model_bucket" {
  description = "Upload model weights here, then set MODEL_BUCKET in workloads/ai-inference/deployment.yaml."
  value       = module.platform.model_bucket
}
