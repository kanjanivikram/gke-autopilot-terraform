variable "force_destroy" {
  description = "Delete the bucket even if it still holds model weights."
  type        = bool
  default     = false
}

variable "grant_vertex_ai_user" {
  description = "Let the workload call Vertex AI (for example Gemini)."
  type        = bool
  default     = false
}

variable "kms_key_id" {
  description = "Cloud KMS key that encrypts the model bucket."
  type        = string
}

variable "labels" {
  description = "Labels for the bucket."
  type        = map(string)
  default     = {}
}

variable "name_prefix" {
  description = "Prefix for the bucket name."
  type        = string
}

variable "namespace" {
  description = "Kubernetes namespace of the model server."
  type        = string
}

variable "project_id" {
  description = "Project to create the bucket in."
  type        = string
}

variable "project_number" {
  description = "Number of the same project, used in service agent and principal names."
  type        = string
}

variable "region" {
  description = "Bucket location. Must match the key ring location."
  type        = string
}

variable "service_account" {
  description = "Kubernetes service account of the model server."
  type        = string
}

variable "workload_identity_pool" {
  description = "Workload Identity pool from the gke-autopilot module, so IAM grants wait for the cluster."
  type        = string
}
