variable "cluster_name" {
  description = "Name of the GKE Autopilot cluster."
  type        = string
}

variable "deletion_protection" {
  description = "Block terraform destroy on the cluster. Keep true outside of sandboxes."
  type        = bool
  default     = true
}

variable "enable_dns_endpoint" {
  description = "Also expose the control plane on its DNS name. Access is decided by IAM, not by IP address."
  type        = bool
  default     = false
}

variable "enable_private_endpoint" {
  description = "Expose the control plane only on its private IP. Needs a bastion, VPN or Cloud Shell in the VPC to run kubectl."
  type        = bool
  default     = false
}

variable "labels" {
  description = "Labels for the cluster."
  type        = map(string)
  default     = {}
}

variable "maintenance_end_time" {
  description = "End of the first maintenance window (RFC 3339, UTC). Only the time of day and duration matter."
  type        = string
  default     = "2026-01-03T11:00:00Z"
}

variable "maintenance_recurrence" {
  description = "RFC 5545 recurrence rule for the maintenance window."
  type        = string
  default     = "FREQ=WEEKLY;BYDAY=SA,SU"
}

variable "maintenance_start_time" {
  description = "Start of the first maintenance window (RFC 3339, UTC)."
  type        = string
  default     = "2026-01-03T05:00:00Z"
}

variable "master_authorized_networks" {
  description = "CIDR ranges allowed to reach the control plane endpoint."
  type = list(object({
    cidr_block   = string
    display_name = string
  }))
  default = []
}

variable "master_ipv4_cidr_block" {
  description = "/28 range for the control plane's private endpoint."
  type        = string
  default     = "172.16.0.0/28"
}

variable "network_id" {
  description = "VPC network ID."
  type        = string
}

variable "node_disk_kms_key_id" {
  description = "Cloud KMS key for node boot disks. Null uses Google's own encryption."
  type        = string
  default     = null
}

variable "pods_range_name" {
  description = "Name of the subnet's secondary range for Pods."
  type        = string
}

variable "project_id" {
  description = "Project to create the cluster in."
  type        = string
}

variable "rbac_security_group" {
  description = "Google Group that holds your RBAC groups. It must be named gke-security-groups@YOUR_DOMAIN. Null skips it."
  type        = string
  default     = null

  validation {
    condition     = var.rbac_security_group == null || can(regex("^gke-security-groups@.+$", var.rbac_security_group))
    error_message = "GKE only accepts a group named gke-security-groups@YOUR_DOMAIN."
  }
}

variable "region" {
  description = "Region of the cluster."
  type        = string
}

variable "release_channel" {
  description = "GKE release channel."
  type        = string
  default     = "REGULAR"

  validation {
    condition     = contains(["RAPID", "REGULAR", "STABLE"], var.release_channel)
    error_message = "release_channel must be RAPID, REGULAR or STABLE."
  }
}

variable "secrets_kms_key_id" {
  description = "Cloud KMS key that encrypts Kubernetes Secrets."
  type        = string
}

variable "security_posture_mode" {
  description = "GKE security posture: BASIC or ENTERPRISE."
  type        = string
  default     = "BASIC"

  validation {
    condition     = contains(["BASIC", "ENTERPRISE"], var.security_posture_mode)
    error_message = "security_posture_mode must be BASIC or ENTERPRISE."
  }
}

variable "services_range_name" {
  description = "Name of the subnet's secondary range for Services."
  type        = string
}

variable "subnet_id" {
  description = "Node subnet ID."
  type        = string
}
