# Cloud Team - Phase 2: Terraform providers and required GCP APIs.

terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }

    # Zips the Cloud Function source code (Phase 6).
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
}

# APIs used by this phase and the later ones (GKE, registry, IAM, backup, alerts).
locals {
  required_apis = toset([
    "artifactregistry.googleapis.com",
    "cloudbuild.googleapis.com",
    "cloudfunctions.googleapis.com",
    "cloudtrace.googleapis.com",
    "compute.googleapis.com",
    "container.googleapis.com",
    "eventarc.googleapis.com",
    "iam.googleapis.com",
    "iap.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "pubsub.googleapis.com",
    "run.googleapis.com",
    "storage.googleapis.com",
  ])
}

# Terraform needs this API to manage the others, so it is enabled first.
resource "google_project_service" "resource_manager" {
  service            = "cloudresourcemanager.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_service" "required" {
  for_each = local.required_apis

  service = each.value

  # Leave the APIs enabled after `terraform destroy`: other things in the
  # project may still depend on them, and an enabled API costs nothing by itself.
  disable_on_destroy = false

  depends_on = [google_project_service.resource_manager]
}
