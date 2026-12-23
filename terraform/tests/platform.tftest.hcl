# Whole platform with mocked providers: no Google Cloud account, no cost.

mock_provider "google" {
  mock_data "google_project" {
    defaults = { number = "444444444444" }
  }
  mock_data "google_storage_project_service_account" {
    defaults = { email_address = "service-444444444444@gs-project-accounts.iam.gserviceaccount.com" }
  }
  mock_data "google_kms_crypto_key_version" {
    defaults = {
      id         = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/image-signer/cryptoKeyVersions/1"
      public_key = [{ pem = "PEM", algorithm = "EC_SIGN_P256_SHA256" }]
    }
  }
  mock_resource "google_kms_key_ring" {
    defaults = { id = "projects/acme-ai/locations/us-central1/keyRings/ring" }
  }
  mock_resource "google_kms_crypto_key" {
    defaults = { id = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/key" }
  }
  mock_resource "google_service_account" {
    defaults = {
      name   = "projects/acme-ai/serviceAccounts/sa@acme-ai.iam.gserviceaccount.com"
      email  = "sa@acme-ai.iam.gserviceaccount.com"
      member = "serviceAccount:sa@acme-ai.iam.gserviceaccount.com"
    }
  }
}
mock_provider "google-beta" {
  mock_resource "google_project_service_identity" {
    defaults = { member = "serviceAccount:service-444444444444@gcp-sa-artifactregistry.iam.gserviceaccount.com" }
  }
}
mock_provider "random" {}
mock_provider "time" {}

variables {
  project_id = "acme-ai"
}

run "defaults_deploy_only_the_core" {
  command = apply

  assert {
    condition     = length(module.image_pipeline) == 0 && length(module.prompt_screening) == 0 && length(module.security_alerts) == 0
    error_message = "Optional layers must stay off until someone asks for them."
  }

  assert {
    condition     = output.image_pipeline == null && output.model_armor_template == null && length(output.security_alerts) == 0
    error_message = "Outputs of disabled layers must be empty."
  }

  assert {
    condition     = !contains(keys(google_project_service.required), "modelarmor.googleapis.com") && contains(keys(google_project_service.required), "dns.googleapis.com")
    error_message = "Turn on the APIs that are used, and no others."
  }
}

run "everything_on" {
  command = apply

  variables {
    enable_cloud_nat        = false
    enable_dns_endpoint     = true
    enable_prompt_screening = true
    encrypt_node_disks      = true
    security_alert_email    = "security@example.com"
    image_pipeline          = { repository_id = "555", owner_id = "777" }
  }

  assert {
    condition     = length(output.security_alerts) == 10
    error_message = "All 10 alerts must exist."
  }

  assert {
    condition     = output.image_pipeline.registry == "us-central1-docker.pkg.dev/acme-ai/autopilot-main-images"
    error_message = "The registry name must be ready to use in an image reference."
  }

  assert {
    condition     = output.model_armor_template != null
    error_message = "The gateway needs the template name."
  }
}

run "no_internet_and_no_registry_warns" {
  command = plan

  variables {
    enable_cloud_nat = false
  }

  expect_failures = [check.nodes_can_pull_images]
}

run "typo_in_enforcement_mode_is_rejected" {
  command = plan

  variables {
    binauthz_enforcement_mode = "ENFORCED"
  }

  expect_failures = [var.binauthz_enforcement_mode]
}
