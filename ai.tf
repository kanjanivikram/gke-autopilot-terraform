# ---------------------------------------------------------------------------
# AI workload identity and model storage
# - Model weights live in a CMEK-encrypted, non-public bucket.
# - Pods authenticate with Workload Identity Federation for GKE: no service
#   account keys, and access is granted to the Kubernetes service account
#   directly.
# ---------------------------------------------------------------------------

locals {
  wi_principal = "principal://iam.googleapis.com/projects/${data.google_project.this.number}/locations/global/workloadIdentityPools/${var.project_id}.svc.id.goog/subject/ns/${var.ai_namespace}/sa/${var.ai_service_account}"
}

resource "google_storage_bucket" "models" {
  project                     = var.project_id
  name                        = "${var.project_id}-${var.cluster_name}-models"
  location                    = upper(var.region)
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = !var.deletion_protection

  versioning {
    enabled = true
  }

  encryption {
    default_kms_key_name = google_kms_crypto_key.model_storage.id
  }

  labels = {
    managed_by = "terraform"
    data_class = "restricted"
  }

  depends_on = [google_kms_crypto_key_iam_member.model_storage]
}

# Model server can read weights, nothing else.
resource "google_storage_bucket_iam_member" "model_reader" {
  bucket = google_storage_bucket.models.name
  role   = "roles/storage.objectViewer"
  member = local.wi_principal
}

# Optional: let the same workload call Gemini and other Vertex AI models.
resource "google_project_iam_member" "vertex_user" {
  count = var.grant_vertex_ai_user ? 1 : 0

  project = var.project_id
  role    = "roles/aiplatform.user"
  member  = local.wi_principal
}
