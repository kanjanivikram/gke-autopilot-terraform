# VPC, subnet with Pod and Service ranges, private DNS for Google APIs, and
# Cloud NAT for anything that has to come from the internet.

locals {
  # restricted.googleapis.com only serves APIs that VPC Service Controls can
  # protect, and it can't be reached from outside Google's network.
  restricted_vip_range = "199.36.153.4/30"
  restricted_vip_ips   = ["199.36.153.4", "199.36.153.5", "199.36.153.6", "199.36.153.7"]

  private_api_zones = var.private_google_apis ? {
    googleapis = { domain = "googleapis.com.", target = "restricted.googleapis.com." }
    gcr        = { domain = "gcr.io.", target = "gcr.io." }
    pkg-dev    = { domain = "pkg.dev.", target = "pkg.dev." }
  } : {}
}

resource "google_compute_network" "main" {
  #checkov:skip=CKV2_GCP_18:Autopilot manages the firewall rules for its nodes. Pod traffic is limited by the network policies in workloads/

  project                 = var.project_id
  name                    = var.network_name
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "gke" {
  project                  = var.project_id
  name                     = "${var.network_name}-${var.region}"
  region                   = var.region
  network                  = google_compute_network.main.id
  ip_cidr_range            = var.subnet_cidr
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = var.pods_cidr
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = var.services_cidr
  }

  log_config {
    aggregation_interval = "INTERVAL_5_SEC"
    flow_sampling        = 0.5
  }
}

# Internal Application Load Balancers run their proxies in this subnet.
resource "google_compute_subnetwork" "proxy_only" {
  #checkov:skip=CKV_GCP_26:Google Cloud doesn't support flow logs on proxy-only subnets
  #checkov:skip=CKV_GCP_74:Google Cloud doesn't support Private Google Access on proxy-only subnets
  #checkov:skip=CKV_GCP_76:This subnet is IPv4 only

  count = var.proxy_only_cidr == null ? 0 : 1

  project       = var.project_id
  name          = "${var.network_name}-${var.region}-proxy"
  region        = var.region
  network       = google_compute_network.main.id
  ip_cidr_range = var.proxy_only_cidr
  purpose       = "REGIONAL_MANAGED_PROXY"
  role          = "ACTIVE"
}

# ---------------------------------------------------------------------------
# Private DNS: Google APIs, gcr.io and pkg.dev resolve to the restricted VIP.
# The model server's network policy allows HTTPS to that range and nowhere else.
# ---------------------------------------------------------------------------

resource "google_dns_managed_zone" "private_apis" {
  for_each = local.private_api_zones

  project     = var.project_id
  name        = "${var.network_name}-${each.key}"
  dns_name    = each.value.domain
  description = "Sends ${each.value.domain} to the restricted Google APIs VIP"
  visibility  = "private"

  private_visibility_config {
    networks {
      network_url = google_compute_network.main.id
    }
  }
}

resource "google_dns_record_set" "restricted_vip" {
  for_each = local.private_api_zones

  project      = var.project_id
  managed_zone = google_dns_managed_zone.private_apis[each.key].name
  name         = each.value.target
  type         = "A"
  ttl          = 300
  rrdatas      = local.restricted_vip_ips
}

resource "google_dns_record_set" "wildcard" {
  for_each = local.private_api_zones

  project      = var.project_id
  managed_zone = google_dns_managed_zone.private_apis[each.key].name
  name         = "*.${each.value.domain}"
  type         = "CNAME"
  ttl          = 300
  rrdatas      = [each.value.target]
}

# ---------------------------------------------------------------------------
# Way out to the internet. Turn it off once every image is in Artifact Registry.
# ---------------------------------------------------------------------------

resource "google_compute_router" "main" {
  count = var.enable_cloud_nat ? 1 : 0

  project = var.project_id
  name    = "${var.network_name}-router"
  region  = var.region
  network = google_compute_network.main.id
}

resource "google_compute_router_nat" "main" {
  count = var.enable_cloud_nat ? 1 : 0

  project                            = var.project_id
  name                               = "${var.network_name}-nat"
  region                             = var.region
  router                             = google_compute_router.main[0].name
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

moved {
  from = google_compute_router.main
  to   = google_compute_router.main[0]
}

moved {
  from = google_compute_router_nat.main
  to   = google_compute_router_nat.main[0]
}
