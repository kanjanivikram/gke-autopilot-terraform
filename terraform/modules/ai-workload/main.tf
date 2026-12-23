# ---------------------------------------------------------------------------
# AI workload identity and model storage
# - Model weights live in a CMEK-encrypted, non-public bucket.
# - Pods authenticate with Workload Identity Federation for GKE: no service
#   account keys, and access is granted to the Kubernetes service account
#   directly.
# ---------------------------------------------------------------------------

locals {
  wi_principal = "principal://iam.googleapis.com/projects/${var.project_number}/locations/global/workloadIdentityPools/${var.workload_identity_pool}/subject/ns/${var.namespace}/sa/${var.service_account}"
}

resource "google_storage_bucket" "models" {
  #checkov:skip=CKV_GCP_62:Cloud Audit Logs record access. The landing zone turns on reads and writes, security-alerts turns on writes

  project                     = var.project_id
  name                        = "${var.project_id}-${var.name_prefix}-models"
  location                    = upper(var.region)
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.force_destroy

  versioning {
    enabled = true
  }

  encryption {
    default_kms_key_name = var.kms_key_id
  }

  labels = var.labels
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
