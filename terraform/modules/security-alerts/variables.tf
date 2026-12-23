variable "cluster_name" {
  description = "Cluster name, shown at the start of every alert."
  type        = string
}

variable "email" {
  description = "Where alerts go. A group address works best."
  type        = string

  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+$", var.email))
    error_message = "email must be an email address."
  }
}

variable "labels" {
  description = "Labels for the alert policies."
  type        = map(string)
  default     = {}
}

variable "model_bucket" {
  description = "Bucket that holds the model weights."
  type        = string
}

variable "project_id" {
  description = "Project that holds the cluster."
  type        = string
}
