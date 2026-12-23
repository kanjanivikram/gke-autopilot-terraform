mock_provider "google" {
  mock_resource "google_service_account" {
    defaults = {
      email  = "nodes@acme-ai.iam.gserviceaccount.com"
      member = "serviceAccount:nodes@acme-ai.iam.gserviceaccount.com"
    }
  }
}

variables {
  project_id          = "acme-ai"
  region              = "us-central1"
  cluster_name        = "ai"
  network_id          = "projects/acme-ai/global/networks/ai-vpc"
  subnet_id           = "projects/acme-ai/regions/us-central1/subnetworks/ai-vpc-us-central1"
  pods_range_name     = "pods"
  services_range_name = "services"
  secrets_kms_key_id  = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/gke-secrets"
}

run "nodes_have_their_own_identity" {
  command = apply

  assert {
    condition     = google_container_cluster.main.cluster_autoscaling[0].auto_provisioning_defaults[0].service_account == "nodes@acme-ai.iam.gserviceaccount.com"
    error_message = "Without this, nodes run as the Compute Engine default service account, which often has the Editor role."
  }

  assert {
    condition     = google_project_iam_member.nodes.role == "roles/container.defaultNodeServiceAccount"
    error_message = "Nodes need this one role and nothing else."
  }
}

run "cluster_is_private" {
  command = plan

  assert {
    condition     = google_container_cluster.main.private_cluster_config[0].enable_private_nodes
    error_message = "Nodes must not have public IPs."
  }

  assert {
    condition     = google_container_cluster.main.master_authorized_networks_config[0].gcp_public_cidrs_access_enabled == false && length(google_container_cluster.main.master_authorized_networks_config[0].cidr_blocks) == 0
    error_message = "The control plane must be closed to everyone who isn't listed, other Google Cloud customers included."
  }
}

run "nobody_gets_in_without_a_login" {
  command = plan

  assert {
    condition     = google_container_cluster.main.anonymous_authentication_config[0].mode == "LIMITED"
    error_message = "Anonymous requests may only reach the health checks."
  }

  assert {
    condition     = google_container_cluster.main.rbac_binding_config[0].enable_insecure_binding_system_authenticated == false && google_container_cluster.main.rbac_binding_config[0].enable_insecure_binding_system_unauthenticated == false
    error_message = "A binding to system:authenticated opens the cluster to anyone with a Google account."
  }

  assert {
    condition     = google_container_cluster.main.master_auth[0].client_certificate_config[0].issue_client_certificate == false
    error_message = "Client certificates can't be revoked."
  }

  assert {
    condition     = google_container_cluster.main.node_pool_auto_config[0].node_kubelet_config[0].insecure_kubelet_readonly_port_enabled == "FALSE"
    error_message = "Port 10255 answers without a login."
  }
}

run "secrets_and_images_are_protected" {
  command = plan

  assert {
    condition     = google_container_cluster.main.database_encryption[0].state == "ENCRYPTED"
    error_message = "Kubernetes Secrets must be encrypted with the customer's key."
  }

  assert {
    condition     = google_container_cluster.main.binary_authorization[0].evaluation_mode == "PROJECT_SINGLETON_POLICY_ENFORCE"
    error_message = "Binary Authorization must be on."
  }

  assert {
    condition     = google_container_cluster.main.deletion_protection
    error_message = "The cluster must be protected from destroy by default."
  }
}

run "optional_settings" {
  command = plan

  variables {
    enable_dns_endpoint  = true
    node_disk_kms_key_id = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/node-disks"
    rbac_security_group  = "gke-security-groups@example.com"
  }

  assert {
    condition     = google_container_cluster.main.control_plane_endpoints_config[0].dns_endpoint_config[0].allow_external_traffic && strcontains(output.get_credentials_command, "--dns-endpoint")
    error_message = "The DNS endpoint and the kubectl command must match."
  }

  assert {
    condition     = google_container_cluster.main.cluster_autoscaling[0].auto_provisioning_defaults[0].boot_disk_kms_key == var.node_disk_kms_key_id
    error_message = "Node disks must use the key that was passed in."
  }
}

run "wrong_group_name_is_rejected" {
  command = plan

  variables {
    rbac_security_group = "platform-team@example.com"
  }

  expect_failures = [var.rbac_security_group]
}
