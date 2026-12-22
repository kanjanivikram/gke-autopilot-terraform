variable "ai_namespace" {
  description = "Kubernetes namespace of the AI model server."
  type        = string
  default     = "ai-inference"
}

variable "ai_service_account" {
  description = "Kubernetes service account of the AI model server (granted access through Workload Identity)."
  type        = string
  default     = "model-server"
}

variable "api_wait_duration" {
  description = "How long to wait after turning on APIs. Use 300s if Terraform turns them on for the first time in a new project."
  type        = string
  default     = "60s"
}

variable "binauthz_allowlist_patterns" {
  description = "Image patterns exempt from attestation, for example trusted vendor registries. Keep this list short."
  type        = list(string)
  default     = []
}

variable "binauthz_enforcement_mode" {
  description = "DRYRUN_AUDIT_LOG_ONLY logs unsigned images; ENFORCED_BLOCK_AND_AUDIT_LOG blocks them."
  type        = string
  default     = "DRYRUN_AUDIT_LOG_ONLY"

  validation {
    condition     = contains(["DRYRUN_AUDIT_LOG_ONLY", "ENFORCED_BLOCK_AND_AUDIT_LOG"], var.binauthz_enforcement_mode)
    error_message = "Use DRYRUN_AUDIT_LOG_ONLY or ENFORCED_BLOCK_AND_AUDIT_LOG."
  }
}

variable "cluster_name" {
  description = "Name of the GKE Autopilot cluster."
  type        = string
  default     = "autopilot-main"
}

variable "deletion_protection" {
  description = "Block terraform destroy on the cluster. Keep true outside of sandboxes."
  type        = bool
  default     = true
}

variable "enable_private_endpoint" {
  description = "Expose the control plane only on its private IP. Needs a bastion, VPN or Cloud Shell in the VPC to run kubectl."
  type        = bool
  default     = false
}

variable "grant_vertex_ai_user" {
  description = "Let the model server's Kubernetes service account call Vertex AI (for example Gemini) through Workload Identity."
  type        = bool
  default     = false
}

variable "kms_protection_level" {
  description = "Protection level for customer-managed keys: HSM (FIPS 140-2 Level 3) or SOFTWARE."
  type        = string
  default     = "HSM"

  validation {
    condition     = contains(["HSM", "SOFTWARE"], var.kms_protection_level)
    error_message = "kms_protection_level must be HSM or SOFTWARE."
  }
}

variable "kms_rotation_period" {
  description = "Automatic rotation period for symmetric keys, in seconds with an s suffix."
  type        = string
  default     = "7776000s"
}

variable "labels" {
  description = "Extra labels for the cluster and bucket."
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

variable "network_name" {
  description = "Name of the VPC network created for the cluster."
  type        = string
  default     = "gke-vpc"
}

variable "pods_cidr" {
  description = "Secondary range for Pod IPs."
  type        = string
  default     = "10.20.0.0/16"
}

variable "project_id" {
  description = "Project to create the network and cluster in."
  type        = string
}

variable "region" {
  description = "Region for the subnet and the regional Autopilot cluster."
  type        = string
  default     = "us-central1"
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

variable "security_posture_mode" {
  description = "GKE security posture: BASIC or ENTERPRISE."
  type        = string
  default     = "BASIC"

  validation {
    condition     = contains(["BASIC", "ENTERPRISE"], var.security_posture_mode)
    error_message = "security_posture_mode must be BASIC or ENTERPRISE."
  }
}

variable "services_cidr" {
  description = "Secondary range for Service IPs."
  type        = string
  default     = "10.30.0.0/20"
}

variable "subnet_cidr" {
  description = "Primary range for the node subnet."
  type        = string
  default     = "10.10.0.0/20"
}

variable "vulnerability_mode" {
  description = "Workload vulnerability scanning: VULNERABILITY_BASIC or VULNERABILITY_ENTERPRISE."
  type        = string
  default     = "VULNERABILITY_BASIC"

  validation {
    condition     = contains(["VULNERABILITY_BASIC", "VULNERABILITY_ENTERPRISE"], var.vulnerability_mode)
    error_message = "vulnerability_mode must be VULNERABILITY_BASIC or VULNERABILITY_ENTERPRISE."
  }
}
