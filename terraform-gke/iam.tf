# Cloud Team - Phase 4: who may do what. Each identity gets only what it needs,
# and nothing uses a downloaded key file.

locals {
  # Kubernetes namespaces, one per bank. Same names as in k8s-extras/banks/.
  bank_namespaces = toset(["bank-a", "bank-b"])

  # Prefix that identifies a Kubernetes ServiceAccount in IAM (Workload Identity).
  workload_identity_prefix = "principal://iam.googleapis.com/projects/${data.google_project.current.number}/locations/global/workloadIdentityPools/${var.project_id}.svc.id.goog/subject"
}

data "google_project" "current" {
  project_id = var.project_id
}

# --- 1. GKE nodes -----------------------------------------------------------
# Replaces the default Compute Engine account, which often has the broad Editor role.

resource "google_service_account" "gke_nodes" {
  account_id   = "gke-nodes"
  display_name = "Cloud Team GKE nodes"

  depends_on = [google_project_service.required]
}

# Minimum for a node to run: write logs and metrics.
resource "google_project_iam_member" "gke_nodes" {
  project = var.project_id
  role    = "roles/container.defaultNodeServiceAccount"
  member  = google_service_account.gke_nodes.member
}

# Pull our images, from our repository only.
resource "google_artifact_registry_repository_iam_member" "gke_nodes_pull" {
  location   = google_artifact_registry_repository.docker.location
  repository = google_artifact_registry_repository.docker.name
  role       = "roles/artifactregistry.reader"
  member     = google_service_account.gke_nodes.member
}

# --- 2. Cloud Build ---------------------------------------------------------
# Used by cloudbuild.yaml to build, push and deploy the frontend.

resource "google_service_account" "cloudbuild" {
  account_id   = "cloudbuild-deployer"
  display_name = "Cloud Team Cloud Build deployer"

  depends_on = [google_project_service.required]
}

# Write build logs, and update workloads in the cluster (not the cluster itself).
resource "google_project_iam_member" "cloudbuild" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/container.developer",
  ])

  project = var.project_id
  role    = each.value
  member  = google_service_account.cloudbuild.member
}

# Push images to our repository only.
resource "google_artifact_registry_repository_iam_member" "cloudbuild_push" {
  location   = google_artifact_registry_repository.docker.location
  repository = google_artifact_registry_repository.docker.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.cloudbuild.member
}

# Read the source code that `gcloud builds submit` uploads. That bucket is created
# by gcloud, so the role is limited by name. It does not cover the backup bucket.
resource "google_project_iam_member" "cloudbuild_source" {
  project = var.project_id
  role    = "roles/storage.objectViewer"
  member  = google_service_account.cloudbuild.member

  condition {
    title      = "cloud-build-source-bucket-only"
    expression = "resource.name == \"projects/_/buckets/${var.project_id}_cloudbuild\" || resource.name.startsWith(\"projects/_/buckets/${var.project_id}_cloudbuild/\")"
  }
}

# --- 3. Application pods (Workload Identity) --------------------------------
# Lets the `bank-of-anthos` ServiceAccount of each bank send traces to Cloud Trace.

resource "google_project_iam_member" "app_trace" {
  for_each = local.bank_namespaces

  project = var.project_id
  role    = "roles/cloudtrace.agent"
  member  = "${local.workload_identity_prefix}/ns/${each.value}/sa/bank-of-anthos"

  # The identity pool only exists once a cluster with Workload Identity does.
  depends_on = [google_container_cluster.primary]
}
