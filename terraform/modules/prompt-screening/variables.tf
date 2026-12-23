variable "enforce" {
  description = "Block prompts and answers that match a filter. False only records them."
  type        = bool
  default     = true
}

variable "harmful_content_confidence" {
  description = "How sure Model Armor must be before the harmful content filters match."
  type        = string
  default     = "MEDIUM_AND_ABOVE"

  validation {
    condition     = contains(["LOW_AND_ABOVE", "MEDIUM_AND_ABOVE", "HIGH"], var.harmful_content_confidence)
    error_message = "Use LOW_AND_ABOVE, MEDIUM_AND_ABOVE or HIGH."
  }
}

variable "labels" {
  description = "Labels for the template."
  type        = map(string)
  default     = {}
}

variable "log_prompts" {
  description = "Write screened prompts and answers to Cloud Logging. They can hold personal data, so this is off."
  type        = bool
  default     = false
}

variable "name_prefix" {
  description = "Prefix for the template name."
  type        = string
}

variable "project_id" {
  description = "Project to create the template in."
  type        = string
}

variable "project_number" {
  description = "Number of the same project, used in the service agent's name."
  type        = string
}

variable "prompt_injection_confidence" {
  description = "How sure Model Armor must be before the prompt injection and jailbreak filter matches."
  type        = string
  default     = "LOW_AND_ABOVE"

  validation {
    condition     = contains(["LOW_AND_ABOVE", "MEDIUM_AND_ABOVE", "HIGH"], var.prompt_injection_confidence)
    error_message = "Use LOW_AND_ABOVE, MEDIUM_AND_ABOVE or HIGH."
  }
}

variable "region" {
  description = "Location of the template. Must match the cluster's region."
  type        = string
}
