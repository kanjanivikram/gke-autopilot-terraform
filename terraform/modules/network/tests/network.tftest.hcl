mock_provider "google" {}

variables {
  project_id    = "acme-ai"
  region        = "us-central1"
  network_name  = "ai-vpc"
  subnet_cidr   = "10.10.0.0/20"
  pods_cidr     = "10.20.0.0/16"
  services_cidr = "10.30.0.0/20"
}

run "google_apis_resolve_to_the_restricted_vip" {
  command = plan

  assert {
    condition     = toset(keys(google_dns_managed_zone.private_apis)) == toset(["googleapis", "gcr", "pkg-dev"])
    error_message = "APIs and both image registries need a private zone, or nodes can't pull images without the internet."
  }

  assert {
    condition     = alltrue([for r in google_dns_record_set.restricted_vip : toset(r.rrdatas) == toset(["199.36.153.4", "199.36.153.5", "199.36.153.6", "199.36.153.7"])])
    error_message = "The network policy only opens 199.36.153.4/30. Any other address cuts the model server off from its weights."
  }

  assert {
    condition     = google_dns_record_set.wildcard["googleapis"].name == "*.googleapis.com." && tolist(google_dns_record_set.wildcard["googleapis"].rrdatas) == tolist(["restricted.googleapis.com."])
    error_message = "*.googleapis.com must point at restricted.googleapis.com."
  }

  assert {
    condition     = alltrue([for z in google_dns_managed_zone.private_apis : z.visibility == "private"])
    error_message = "These zones must never be public."
  }
}

run "nodes_stay_private_and_logged" {
  command = plan

  assert {
    condition     = google_compute_network.main.auto_create_subnetworks == false && google_compute_subnetwork.gke.private_ip_google_access && length(google_compute_subnetwork.gke.log_config) == 1
    error_message = "Private Google Access and flow logs must be on, and no subnet may appear by itself."
  }
}

run "internet_access_can_be_removed" {
  command = plan

  variables {
    enable_cloud_nat = false
  }

  assert {
    condition     = length(google_compute_router_nat.main) == 0 && length(google_compute_router.main) == 0
    error_message = "Without Cloud NAT there must be no way out."
  }
}

run "proxy_subnet_only_when_asked" {
  command = plan

  assert {
    condition     = length(google_compute_subnetwork.proxy_only) == 0
    error_message = "The proxy subnet belongs to an optional layer."
  }
}

run "proxy_subnet_has_the_right_purpose" {
  command = plan

  variables {
    proxy_only_cidr = "10.40.0.0/23"
  }

  assert {
    condition     = google_compute_subnetwork.proxy_only[0].purpose == "REGIONAL_MANAGED_PROXY" && google_compute_subnetwork.proxy_only[0].role == "ACTIVE"
    error_message = "Internal load balancers only use an active regional proxy subnet."
  }
}
