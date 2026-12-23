variable "create_image_key" {
  description = "Add a key for the Artifact Registry repository."
  type        = bool
  default     = false
}

variable "create_node_disk_key" {
  description = "Add a key for node boot disks and let Compute Engine use it."
  type        = bool
  default     = false
}

variable "location" {
  description = "Location of the key ring. Must match the region of the cluster and bucket."
  type        = string
}

variable "name_prefix" {
  description = "Prefix for the key ring name."
  type        = string
}

variable "project_id" {
  description = "Project to create the keys in."
  type        = string
}

variable "project_number" {
  description = "Number of the same project, used in service agent and principal names."
  type        = string
}

variable "protection_level" {
  description = "HSM (FIPS 140-2 Level 3) or SOFTWARE."
  type        = string
  default     = "HSM"
}

variable "rotation_period" {
  description = "Automatic rotation period for symmetric keys, in seconds with an s suffix."
  type        = string
  default     = "7776000s"
}
