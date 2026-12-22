# Wires the modules into one platform: network, keys, cluster, image signing
# and the AI workload's identity and storage.

locals {
  labels = merge({
    managed_by = "terraform"
    data_class = "restricted"
  }, var.labels)
}

data "google_project" "this" {
  project_id = var.project_id
}

resource "google_project_service" "required" {
  for_each = toset([
    "aiplatform.googleapis.com",
    "binaryauthorization.googleapis.com",
    "cloudkms.googleapis.com",
    "compute.googleapis.com",
    "container.googleapis.com",
    "containeranalysis.googleapis.com",
    "containerscanning.googleapis.com",
    "secretmanager.googleapis.com",
    "storage.googleapis.com",
  ])

  project            = var.project_id
  service            = each.key
  disable_on_destroy = false
}

# APIs that were just turned on can refuse calls for a few minutes.
resource "time_sleep" "apis" {
  create_duration = var.api_wait_duration

  depends_on = [google_project_service.required]
}

module "network" {
  source = "./modules/network"

  project_id    = var.project_id
  region        = var.region
  network_name  = var.network_name
  subnet_cidr   = var.subnet_cidr
  pods_cidr     = var.pods_cidr
  services_cidr = var.services_cidr

  depends_on = [time_sleep.apis]
}

module "kms" {
  source = "./modules/kms"

  project_id       = var.project_id
  project_number   = data.google_project.this.number
  location         = var.region
  name_prefix      = var.cluster_name
  protection_level = var.kms_protection_level
  rotation_period  = var.kms_rotation_period

  depends_on = [time_sleep.apis]
}

module "gke" {
  source = "./modules/gke-autopilot"

  project_id                 = var.project_id
  region                     = var.region
  cluster_name               = var.cluster_name
  network_id                 = module.network.network_id
  subnet_id                  = module.network.subnet_id
  pods_range_name            = module.network.pods_range_name
  services_range_name        = module.network.services_range_name
  secrets_kms_key_id         = module.kms.gke_secrets_key_id
  master_authorized_networks = var.master_authorized_networks
  master_ipv4_cidr_block     = var.master_ipv4_cidr_block
  enable_private_endpoint    = var.enable_private_endpoint
  release_channel            = var.release_channel
  security_posture_mode      = var.security_posture_mode
  vulnerability_mode         = var.vulnerability_mode
  maintenance_start_time     = var.maintenance_start_time
  maintenance_end_time       = var.maintenance_end_time
  maintenance_recurrence     = var.maintenance_recurrence
  deletion_protection        = var.deletion_protection
  labels                     = local.labels

  # Nodes pull images through Cloud NAT, so the whole network comes first.
  depends_on = [module.network]
}

module "binary_authorization" {
  source = "./modules/binary-authorization"

  project_id          = var.project_id
  name_prefix         = var.cluster_name
  image_signer_key_id = module.kms.image_signer_key_id
  enforcement_mode    = var.binauthz_enforcement_mode
  allowlist_patterns  = var.binauthz_allowlist_patterns

  depends_on = [time_sleep.apis]
}

module "ai_workload" {
  source = "./modules/ai-workload"

  project_id             = var.project_id
  project_number         = data.google_project.this.number
  region                 = var.region
  name_prefix            = var.cluster_name
  kms_key_id             = module.kms.model_storage_key_id
  workload_identity_pool = module.gke.workload_identity_pool
  namespace              = var.ai_namespace
  service_account        = var.ai_service_account
  grant_vertex_ai_user   = var.grant_vertex_ai_user
  force_destroy          = !var.deletion_protection
  labels                 = local.labels
}
