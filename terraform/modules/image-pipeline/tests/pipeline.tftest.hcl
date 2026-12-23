mock_provider "google" {
  mock_data "google_project" {
    defaults = { number = "444444444444" }
  }
  mock_resource "google_service_account" {
    defaults = {
      name   = "projects/acme-ai/serviceAccounts/builder@acme-ai.iam.gserviceaccount.com"
      member = "serviceAccount:builder@acme-ai.iam.gserviceaccount.com"
    }
  }
}
mock_provider "google-beta" {
  mock_resource "google_project_service_identity" {
    defaults = { member = "serviceAccount:service-444444444444@gcp-sa-artifactregistry.iam.gserviceaccount.com" }
  }
}
mock_provider "random" {}

variables {
  project_id           = "acme-ai"
  region               = "us-central1"
  name_prefix          = "ai"
  kms_key_id           = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/images"
  image_signer_key_id  = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/image-signer"
  attestor_name        = "ai-build-verified"
  note_id              = "ai-build-verified"
  node_service_account = "nodes@acme-ai.iam.gserviceaccount.com"
  github               = { repository_id = "555", owner_id = "777" }
}

run "only_this_repository_can_sign" {
  command = plan

  assert {
    condition = alltrue([
      for part in ["assertion.repository_id == '555'", "assertion.repository_owner_id == '777'", "assertion.ref == 'refs/heads/main'", "assertion.environment == 'images'"] :
      strcontains(google_iam_workload_identity_pool_provider.github.attribute_condition, part)
    ])
    error_message = "Repository, owner, branch and environment must all match. A pull request must never get to sign an image."
  }
}

run "registry_is_tamper_resistant" {
  command = plan

  assert {
    condition     = google_artifact_registry_repository.images.docker_config[0].immutable_tags && google_artifact_registry_repository.images.kms_key_name == var.kms_key_id
    error_message = "Tags must not move, and images must use the customer's key."
  }
}

run "pipeline_has_no_broad_roles" {
  command = apply

  assert {
    condition     = google_artifact_registry_repository_iam_member.builder.role == "roles/artifactregistry.writer" && google_kms_crypto_key_iam_member.signer.role == "roles/cloudkms.signerVerifier" && google_project_iam_member.occurrences.role == "roles/containeranalysis.occurrences.editor"
    error_message = "Push, sign and read scan results. Nothing else."
  }

  assert {
    condition     = google_artifact_registry_repository_iam_member.nodes.role == "roles/artifactregistry.reader"
    error_message = "Nodes only pull."
  }

  assert {
    condition     = endswith(google_service_account_iam_member.github.member, "/attribute.repository_id/555")
    error_message = "Only this repository may act as the service account."
  }
}

run "names_are_rejected_as_ids" {
  command = plan

  variables {
    github = { repository_id = "kanjanivikram/images", owner_id = "kanjanivikram" }
  }

  expect_failures = [var.github]
}
