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
}

output "get_credentials_command" {
  description = "Run this to point kubectl at the new cluster."
  value       = module.gke.get_credentials_command
}
