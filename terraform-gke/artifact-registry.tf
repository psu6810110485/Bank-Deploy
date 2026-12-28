# Cloud Team - Phase 3: private Docker repository for the images we build.

resource "google_artifact_registry_repository" "docker" {
  # Same name as in the Makefile and cloudbuild.yaml.
  repository_id = "bank-of-anthos"
  location      = var.region
  format        = "DOCKER"
  description   = "Cloud Team container images for Bank of Anthos"

  depends_on = [google_project_service.required]
}
