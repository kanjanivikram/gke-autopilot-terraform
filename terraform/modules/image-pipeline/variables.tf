variable "attestor_name" {
  description = "Binary Authorization attestor to sign for."
  type        = string
}

variable "github" {
  description = "The one GitHub repository that may push and sign images, and the branch and environment it has to run in."
  type = object({
    repository_id = string
    owner_id      = string
    branch        = optional(string, "main")
    environment   = optional(string, "images")
  })

  validation {
    condition     = can(regex("^[0-9]+$", var.github.repository_id)) && can(regex("^[0-9]+$", var.github.owner_id))
    error_message = "Use the numeric IDs: gh api repos/OWNER/REPO --jq '.id, .owner.id'. Names can be taken over by someone else."
  }
}

variable "image_signer_key_id" {
  description = "Asymmetric Cloud KMS key that signs attestations."
  type        = string
}

variable "kms_key_id" {
  description = "Cloud KMS key that encrypts the repository."
  type        = string
}

variable "labels" {
  description = "Labels for the repository."
  type        = map(string)
  default     = {}
}

variable "name_prefix" {
  description = "Prefix for the repository and service account."
  type        = string
}

variable "node_service_account" {
  description = "Email of the nodes' service account, which gets read access."
  type        = string
}

variable "note_id" {
  description = "Container Analysis note of the attestor."
  type        = string
}

variable "project_id" {
  description = "Project to create the registry in."
  type        = string
}

variable "region" {
  description = "Location of the registry. Must match the key ring location."
  type        = string
}
