mock_provider "google" {}

variables {
  project_id             = "acme-ai"
  project_number         = "444444444444"
  region                 = "us-central1"
  name_prefix            = "ai"
  kms_key_id             = "projects/acme-ai/locations/us-central1/keyRings/ring/cryptoKeys/model-storage"
  workload_identity_pool = "acme-ai.svc.id.goog"
  namespace              = "ai-inference"
  service_account        = "model-server"
}

run "weights_are_locked_down" {
  command = plan

  assert {
    condition     = google_storage_bucket.models.public_access_prevention == "enforced" && google_storage_bucket.models.uniform_bucket_level_access && google_storage_bucket.models.versioning[0].enabled && google_storage_bucket.models.force_destroy == false
    error_message = "Weights must be private, versioned and hard to delete."
  }

  assert {
    condition     = google_storage_bucket.models.encryption[0].default_kms_key_name == var.kms_key_id
    error_message = "Weights must be encrypted with the customer's key."
  }
}

run "model_server_can_only_read" {
  command = plan

  assert {
    condition     = google_storage_bucket_iam_member.model_reader.role == "roles/storage.objectViewer"
    error_message = "A hijacked model server must not be able to swap the weights."
  }

  assert {
    condition     = endswith(google_storage_bucket_iam_member.model_reader.member, "/subject/ns/ai-inference/sa/model-server")
    error_message = "Only this one Kubernetes service account gets access, not the whole cluster."
  }

  assert {
    condition     = length(google_project_iam_member.vertex_user) == 0
    error_message = "Vertex AI access must be asked for."
  }
}
