variable "enable_cloud_nat" {
  description = "Give nodes and Pods a way out to the internet through Cloud NAT. Needed to pull images from Docker Hub."
  type        = bool
  default     = true
}

variable "network_name" {
  description = "Name of the VPC network."
  type        = string
}

variable "pods_cidr" {
  description = "Secondary range for Pod IPs."
  type        = string
}

variable "private_google_apis" {
  description = "Resolve googleapis.com, gcr.io and pkg.dev to the restricted Google APIs VIP inside this network."
  type        = bool
  default     = true
}

variable "project_id" {
  description = "Project to create the network in."
  type        = string
}

variable "proxy_only_cidr" {
  description = "Range for the proxies of internal load balancers, /26 or larger. Null skips the subnet."
  type        = string
  default     = null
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
