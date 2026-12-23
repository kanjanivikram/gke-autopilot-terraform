# Regional GKE Autopilot cluster with private nodes and security defaults on.

# Nodes get their own identity. Without one, GKE uses the Compute Engine default
# service account. That account often has the Editor role, and under an
# organization policy that blocks automatic grants it has no role at all, so
# the cluster can't write logs or metrics.
resource "google_service_account" "nodes" {
  project      = var.project_id
  account_id   = "${substr(var.cluster_name, 0, 24)}-nodes"
  display_name = "GKE nodes of ${var.cluster_name}"
}

resource "google_project_iam_member" "nodes" {
  project = var.project_id
  role    = "roles/container.defaultNodeServiceAccount"
  member  = google_service_account.nodes.member
}

resource "google_container_cluster" "main" {
  #checkov:skip=CKV_GCP_12:Autopilot runs Dataplane V2, which always enforces network policies
  #checkov:skip=CKV_GCP_69:Autopilot always runs the GKE metadata server
  #checkov:skip=CKV_GCP_61:Autopilot always runs Dataplane V2, and the subnet has flow logs
  #checkov:skip=CKV_GCP_65:Set rbac_security_group to turn on Google Groups for RBAC. It needs a group that only you can create

  project             = var.project_id
  name                = var.cluster_name
  location            = var.region
  enable_autopilot    = true
  network             = var.network_id
  subnetwork          = var.subnet_id
  deletion_protection = var.deletion_protection

  ip_allocation_policy {
    cluster_secondary_range_name  = var.pods_range_name
    services_secondary_range_name = var.services_range_name
  }

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = var.enable_private_endpoint
    master_ipv4_cidr_block  = var.master_ipv4_cidr_block
  }

  # Only the ranges below reach the control plane's IP address. Virtual
  # machines of other Google Cloud customers don't.
  master_authorized_networks_config {
    gcp_public_cidrs_access_enabled = false

    dynamic "cidr_blocks" {
      for_each = var.master_authorized_networks
      content {
        cidr_block   = cidr_blocks.value.cidr_block
        display_name = cidr_blocks.value.display_name
      }
    }
  }

  # Reach the control plane by DNS name instead, with IAM as the gate.
  dynamic "control_plane_endpoints_config" {
    for_each = var.enable_dns_endpoint ? [1] : []
    content {
      dns_endpoint_config {
        allow_external_traffic = true
      }
    }
  }

  # No client certificates: people and pipelines sign in through IAM.
  master_auth {
    client_certificate_config {
      issue_client_certificate = false
    }
  }

  # Without a login, only the health checks answer.
  anonymous_authentication_config {
    mode = "LIMITED"
  }

  # Nobody can grant a role to "everyone", signed in or not.
  rbac_binding_config {
    enable_insecure_binding_system_authenticated   = false
    enable_insecure_binding_system_unauthenticated = false
  }

  dynamic "authenticator_groups_config" {
    for_each = var.rbac_security_group == null ? [] : [1]
    content {
      security_group = var.rbac_security_group
    }
  }

  cluster_autoscaling {
    auto_provisioning_defaults {
      service_account   = google_service_account.nodes.email
      boot_disk_kms_key = var.node_disk_kms_key_id
    }
  }

  node_pool_auto_config {
    node_kubelet_config {
      insecure_kubelet_readonly_port_enabled = "FALSE"
    }
  }

  release_channel {
    channel = var.release_channel
  }

  # Kubernetes Secrets encrypted at the application layer with your key.
  database_encryption {
    state    = "ENCRYPTED"
    key_name = var.secrets_kms_key_id
  }

  # Only images that satisfy the Binary Authorization policy can run.
  binary_authorization {
    evaluation_mode = "PROJECT_SINGLETON_POLICY_ENFORCE"
  }

  # Audits workload configuration. Image scanning moved to Artifact Registry:
  # Google shut down vulnerability scanning in GKE.
  security_posture_config {
    mode = var.security_posture_mode
  }

  # Mount Secret Manager secrets into Pods instead of storing them in Kubernetes.
  secret_manager_config {
    enabled = true
  }

  # No monitoring_config: Autopilot always runs system monitoring and managed
  # Prometheus, and rejects a partial block.

  # Upgrades only happen inside an approved change window.
  maintenance_policy {
    recurring_window {
      start_time = var.maintenance_start_time
      end_time   = var.maintenance_end_time
      recurrence = var.maintenance_recurrence
    }
  }

  resource_labels = var.labels

  depends_on = [google_project_iam_member.nodes]
}
