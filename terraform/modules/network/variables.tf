variable "network_name" {
  description = "Name of the VPC network."
  type        = string
}

variable "pods_cidr" {
  description = "Secondary range for Pod IPs."
  type        = string
}

variable "project_id" {
  description = "Project to create the network in."
  type        = string
}

variable "region" {
  description = "Region for the subnet, router and NAT."
  type        = string
}

variable "services_cidr" {
  description = "Secondary range for Service IPs."
  type        = string
}

variable "subnet_cidr" {
  description = "Primary range for the node subnet."
  type        = string
}
