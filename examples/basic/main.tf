terraform {
  required_version = ">= 1.9"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

variable "my_ip_cidr" {
  description = "Your public IP as a /32, allowed to reach the control plane."
  type        = string
}

variable "project_id" {
  description = "Sandbox project for the cluster."
  type        = string
}

module "gke" {
  source = "../.."

  project_id          = var.project_id
  cluster_name        = "demo-autopilot"
  deletion_protection = false

  master_authorized_networks = [
    {
      cidr_block   = var.my_ip_cidr
      display_name = "my-workstation"
    },
  ]

  # Regulated-industry settings. Start Binary Authorization in dry-run, review
  # the audit logs, then switch to ENFORCED_BLOCK_AND_AUDIT_LOG.
  kms_protection_level      = "HSM"
  binauthz_enforcement_mode = "DRYRUN_AUDIT_LOG_ONLY"
  grant_vertex_ai_user      = true
}

output "model_bucket" {
  description = "Upload model weights here, then set MODEL_BUCKET in workloads/ai-inference/deployment.yaml."
  value       = module.gke.model_bucket
}

output "get_credentials_command" {
  description = "Run this to point kubectl at the new cluster."
  value       = module.gke.get_credentials_command
}
