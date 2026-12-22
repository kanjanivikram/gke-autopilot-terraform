variable "cluster_name" {
  description = "Cluster name, also used as a prefix for the network, keys and bucket."
  type        = string
  default     = "demo-autopilot"
}

variable "kms_protection_level" {
  description = "HSM for real environments. SOFTWARE costs less and is fine for a quick test."
  type        = string
  default     = "HSM"
}

variable "my_ip_cidr" {
  description = "Your public IP as a /32, allowed to reach the control plane."
  type        = string
}

variable "project_id" {
  description = "Project to deploy into."
  type        = string
}

variable "region" {
  description = "Region to deploy into."
  type        = string
  default     = "us-central1"
}
