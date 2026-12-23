# A cheap, easy to delete copy of the platform. Copy this folder for each new
# environment (for example environments/production) and change the settings.

provider "google" {
  project = var.project_id
  region  = var.region
}

module "platform" {
  source = "../.."

  project_id   = var.project_id
  region       = var.region
  cluster_name = var.cluster_name
  network_name = "${var.cluster_name}-vpc"

  master_authorized_networks = [
    {
      cidr_block   = var.my_ip_cidr
      display_name = "my-workstation"
    },
  ]

  # Sandbox only: lets "terraform destroy" remove the cluster and the bucket.
  deletion_protection = false

  # Start Binary Authorization in dry-run, review the audit logs, then switch
  # to ENFORCED_BLOCK_AND_AUDIT_LOG.
  binauthz_enforcement_mode = "DRYRUN_AUDIT_LOG_ONLY"
  kms_protection_level      = var.kms_protection_level
  grant_vertex_ai_user      = true

  # Optional layers. Each one stays off until you set it in terraform.tfvars.
  security_alert_email    = var.security_alert_email
  image_pipeline          = var.image_pipeline
  enable_prompt_screening = var.enable_prompt_screening
}
