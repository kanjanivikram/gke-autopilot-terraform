# Wires the modules into one platform: network, keys, cluster, image signing
# and the AI workload's identity and storage. Three more layers at the end stay
# off until you set their variable.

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
  for_each = toset(concat([
    "aiplatform.googleapis.com",
    "binaryauthorization.googleapis.com",
    "cloudkms.googleapis.com",
    "compute.googleapis.com",
    "container.googleapis.com",
    "containeranalysis.googleapis.com",
    "containerscanning.googleapis.com",
    "dns.googleapis.com",
    "iam.googleapis.com",
    "secretmanager.googleapis.com",
    "storage.googleapis.com",
    ],
    var.image_pipeline == null ? [] : ["artifactregistry.googleapis.com", "iamcredentials.googleapis.com", "sts.googleapis.com"],
    var.enable_prompt_screening ? ["certificatemanager.googleapis.com", "modelarmor.googleapis.com", "networkservices.googleapis.com"] : [],
    var.security_alert_email == null ? [] : ["logging.googleapis.com", "monitoring.googleapis.com"],
  ))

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

  private_google_apis = var.private_google_apis
  enable_cloud_nat    = var.enable_cloud_nat
  proxy_only_cidr     = var.enable_prompt_screening ? var.proxy_only_cidr : null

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

  create_node_disk_key = var.encrypt_node_disks
  create_image_key     = var.image_pipeline != null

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
  enable_dns_endpoint        = var.enable_dns_endpoint
  node_disk_kms_key_id       = module.kms.node_disk_key_id
  rbac_security_group        = var.rbac_security_group
  release_channel            = var.release_channel
  security_posture_mode      = var.security_posture_mode
  maintenance_start_time     = var.maintenance_start_time
  maintenance_end_time       = var.maintenance_end_time
  maintenance_recurrence     = var.maintenance_recurrence
  deletion_protection        = var.deletion_protection
  labels                     = local.labels

  # Nodes need DNS and Cloud NAT to pull images, so the whole network comes first.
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

# ---------------------------------------------------------------------------
# Optional layers
# ---------------------------------------------------------------------------

module "image_pipeline" {
  source = "./modules/image-pipeline"
  count  = var.image_pipeline == null ? 0 : 1

  project_id           = var.project_id
  region               = var.region
  name_prefix          = var.cluster_name
  github               = var.image_pipeline
  kms_key_id           = module.kms.image_key_id
  image_signer_key_id  = module.kms.image_signer_key_id
  attestor_name        = module.binary_authorization.attestor_name
  note_id              = module.binary_authorization.note_id
  node_service_account = module.gke.node_service_account
  labels               = local.labels
}

module "prompt_screening" {
  source = "./modules/prompt-screening"
  count  = var.enable_prompt_screening ? 1 : 0

  project_id     = var.project_id
  project_number = data.google_project.this.number
  region         = var.region
  name_prefix    = var.cluster_name
  labels         = local.labels

  depends_on = [time_sleep.apis]
}

module "security_alerts" {
  source = "./modules/security-alerts"
  count  = var.security_alert_email == null ? 0 : 1

  project_id   = var.project_id
  cluster_name = var.cluster_name
  email        = var.security_alert_email
  model_bucket = module.ai_workload.model_bucket
  labels       = local.labels

  depends_on = [time_sleep.apis]
}

check "nodes_can_pull_images" {
  assert {
    condition     = var.enable_cloud_nat || var.image_pipeline != null
    error_message = "Without Cloud NAT, nodes can only pull from Google's registries. Set image_pipeline so you have a private registry to pull from."
  }
}
