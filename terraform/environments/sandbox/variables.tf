variable "cluster_name" {
  description = "Cluster name, also used as a prefix for the network, keys and bucket."
  type        = string
  default     = "demo-autopilot"
}

variable "enable_prompt_screening" {
  description = "Add the Model Armor template and what the gateway in workloads/ai-gateway needs."
  type        = bool
  default     = false
}

variable "image_pipeline" {
  description = "Add a private registry that one GitHub repository can fill. Both IDs are numeric."
  type = object({
    repository_id = string
    owner_id      = string
    branch        = optional(string, "main")
    environment   = optional(string, "images")
  })
  default = null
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

variable "security_alert_email" {
  description = "Add security alerts and send them here."
  type        = string
  default     = null
}
