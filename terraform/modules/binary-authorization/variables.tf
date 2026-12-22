variable "allowlist_patterns" {
  description = "Image patterns exempt from attestation. Keep this list short."
  type        = list(string)
  default     = []
}

variable "enforcement_mode" {
  description = "DRYRUN_AUDIT_LOG_ONLY logs unsigned images; ENFORCED_BLOCK_AND_AUDIT_LOG blocks them."
  type        = string
  default     = "DRYRUN_AUDIT_LOG_ONLY"
}

variable "image_signer_key_id" {
  description = "Asymmetric Cloud KMS key that signs attestations."
  type        = string
}

variable "name_prefix" {
  description = "Prefix for the attestor and its note."
  type        = string
}

variable "project_id" {
  description = "Project that holds the Binary Authorization policy."
  type        = string
}
