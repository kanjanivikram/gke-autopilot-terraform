# ---------------------------------------------------------------------------
# A private registry, and one GitHub repository that may fill it. GitHub signs
# in with Workload Identity Federation, copies or builds an image, waits for
# the vulnerability scan, then signs the digest. There is no key to store.
# ---------------------------------------------------------------------------

data "google_project" "this" {
  project_id = var.project_id
}

# ---------------------------------------------------------------------------
# Registry
# ---------------------------------------------------------------------------

resource "google_project_service_identity" "artifact_registry" {
  provider = google-beta

  project = var.project_id
  service = "artifactregistry.googleapis.com"
}

resource "google_kms_crypto_key_iam_member" "artifact_registry" {
  crypto_key_id = var.kms_key_id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = google_project_service_identity.artifact_registry.member
}

resource "google_artifact_registry_repository" "images" {
  project       = var.project_id
  location      = var.region
  repository_id = "${var.name_prefix}-images"
  description   = "Images that passed the scan and got signed"
  format        = "DOCKER"
  kms_key_name  = var.kms_key_id
  labels        = var.labels

  # A tag can never move to another image.
  docker_config {
    immutable_tags = true
  }

  vulnerability_scanning_config {
    enablement_config = "INHERITED"
  }

  depends_on = [google_kms_crypto_key_iam_member.artifact_registry]
}

resource "google_artifact_registry_repository_iam_member" "nodes" {
  project    = var.project_id
  location   = google_artifact_registry_repository.images.location
  repository = google_artifact_registry_repository.images.name
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${var.node_service_account}"
}

# ---------------------------------------------------------------------------
# GitHub sign-in
# ---------------------------------------------------------------------------

# Deleted pools keep their name for 30 days, so a redeploy needs a new one.
resource "random_id" "pool" {
  byte_length = 2
}

resource "google_iam_workload_identity_pool" "github" {
  project                   = var.project_id
  workload_identity_pool_id = "github-${random_id.pool.hex}"
  display_name              = "GitHub image pipeline"
}

resource "google_iam_workload_identity_pool_provider" "github" {
  #checkov:skip=CKV_GCP_125:The check only accepts assertion.sub, which holds reusable names. The condition uses the numeric repository and owner IDs

  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github"
  display_name                       = "GitHub Actions"

  # GitHub signs tokens for every repository there is. This line keeps the
  # others out.
  attribute_condition = join(" && ", [
    "assertion.repository_id == '${var.github.repository_id}'",
    "assertion.repository_owner_id == '${var.github.owner_id}'",
    "assertion.ref == 'refs/heads/${var.github.branch}'",
    "assertion.environment == '${var.github.environment}'",
  ])

  attribute_mapping = {
    "google.subject"          = "assertion.sub"
    "attribute.repository_id" = "assertion.repository_id"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account" "builder" {
  project      = var.project_id
  account_id   = "${substr(var.name_prefix, 0, 22)}-builder"
  display_name = "Copies, scans and signs images"
}

resource "google_service_account_iam_member" "github" {
  service_account_id = google_service_account.builder.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/projects/${data.google_project.this.number}/locations/global/workloadIdentityPools/${google_iam_workload_identity_pool.github.workload_identity_pool_id}/attribute.repository_id/${var.github.repository_id}"
}

# ---------------------------------------------------------------------------
# What the pipeline may do: push to this registry, read the scan, sign.
# ---------------------------------------------------------------------------

resource "google_artifact_registry_repository_iam_member" "builder" {
  project    = var.project_id
  location   = google_artifact_registry_repository.images.location
  repository = google_artifact_registry_repository.images.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.builder.member
}

resource "google_kms_crypto_key_iam_member" "signer" {
  crypto_key_id = var.image_signer_key_id
  role          = "roles/cloudkms.signerVerifier"
  member        = google_service_account.builder.member
}

resource "google_container_analysis_note_iam_member" "attacher" {
  project = var.project_id
  note    = var.note_id
  role    = "roles/containeranalysis.notes.attacher"
  member  = google_service_account.builder.member
}

resource "google_binary_authorization_attestor_iam_member" "viewer" {
  project  = var.project_id
  attestor = var.attestor_name
  role     = "roles/binaryauthorization.attestorsViewer"
  member   = google_service_account.builder.member
}

resource "google_project_iam_member" "occurrences" {
  project = var.project_id
  role    = "roles/containeranalysis.occurrences.editor"
  member  = google_service_account.builder.member
}
