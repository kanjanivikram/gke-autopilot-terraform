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
