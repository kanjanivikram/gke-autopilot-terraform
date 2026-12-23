output "ai_workload_principal" {
  description = "Workload Identity principal of the model server's Kubernetes service account."
  value       = module.ai_workload.principal
}

output "binauthz_attestor" {
  description = "Binary Authorization attestor that CI uses to sign images."
  value       = module.binary_authorization.attestor_name
}

output "cluster_endpoint" {
  description = "Control plane endpoint of the cluster."
  value       = module.gke.endpoint
  sensitive   = true
}

output "cluster_name" {
  description = "Name of the Autopilot cluster."
  value       = module.gke.cluster_name
}

output "get_credentials_command" {
  description = "gcloud command to configure kubectl for this cluster."
  value       = module.gke.get_credentials_command
}

output "image_pipeline" {
  description = "Values for the GitHub Actions workflow, or null."
  value = one([
    for pipeline in module.image_pipeline : {
      registry                   = pipeline.registry
      service_account            = pipeline.service_account
      workload_identity_provider = pipeline.workload_identity_provider
    }
  ])
}

output "image_signing_key" {
  description = "KMS key CI uses to sign attestations (gcloud beta container binauthz attestations sign-and-create)."
  value       = module.kms.image_signer_key_id
}

output "model_bucket" {
  description = "CMEK-encrypted bucket for AI model weights."
  value       = module.ai_workload.model_bucket
}

output "model_armor_template" {
  description = "Model Armor template for workloads/ai-gateway, or null."
  value       = one(module.prompt_screening[*].template)
}

output "network_name" {
  description = "Name of the VPC network."
  value       = module.network.network_name
}

output "node_service_account" {
  description = "Service account of the nodes."
  value       = module.gke.node_service_account
}

output "security_alerts" {
  description = "Names of the security alerts."
  value       = flatten(module.security_alerts[*].alert_names)
}

output "workload_identity_pool" {
  description = "Workload Identity pool Kubernetes service accounts use to act as Google service accounts."
  value       = module.gke.workload_identity_pool
}
