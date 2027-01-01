# Cloud Team - Phase 6: Cloud Run function (2nd gen) triggered by Pub/Sub alerts.
# Providers (including `archive`) and required APIs are managed in providers.tf.

# --- 1. Dedicated source bucket (separate from the database backup bucket) --

resource "google_storage_bucket" "alert_handler_source" {
  name     = "${var.project_id}-alert-handler-source"
  location = var.region

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  # Keep only recent source archives.
  lifecycle_rule {
    condition {
      age = 30
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.required]
}

# Package functions/alert-handler/ into a zip inside .terraform/, which is
# already ignored by .gitignore so build artifacts are never committed.
data "archive_file" "alert_handler" {
  type        = "zip"
  source_dir  = "${path.module}/../functions/alert-handler"
  output_path = "${path.module}/.terraform/build/alert-handler.zip"

  excludes = [
    "__pycache__",
    "*.pyc",
    ".pytest_cache",
  ]
}

resource "google_storage_bucket_object" "alert_handler_source" {
  # Including the MD5 hash triggers a redeploy whenever the source code changes.
  name   = "alert-handler-${data.archive_file.alert_handler.output_md5}.zip"
  bucket = google_storage_bucket.alert_handler_source.name
  source = data.archive_file.alert_handler.output_path
}

# --- 2. Dedicated service accounts (least privilege) ------------------------

# Build-time identity used by Cloud Build when packaging the function image.
resource "google_service_account" "alert_handler_build" {
  account_id   = "alert-handler-build"
  display_name = "Cloud Team alert-handler build service account"

  depends_on = [google_project_service.required]
}

# Read source archive only from the dedicated function source bucket.
resource "google_storage_bucket_iam_member" "alert_handler_build_source" {
  bucket = google_storage_bucket.alert_handler_source.name
  role   = "roles/storage.objectViewer"
  member = google_service_account.alert_handler_build.member
}

resource "google_project_iam_member" "alert_handler_build_gcf_source" {
  project = var.project_id
  role    = "roles/storage.objectViewer"
  member  = google_service_account.alert_handler_build.member

  condition {
    title      = "function-source-buckets-only"
    expression = "resource.name.startsWith(\"projects/_/buckets/gcf-v2-sources-\") || resource.name.startsWith(\"projects/_/buckets/gcf-v2-uploads-\")"
  }
}

# Write build logs and push the built function image into the managed
# gcf-artifacts Artifact Registry repository created by Cloud Functions.
resource "google_project_iam_member" "alert_handler_build_roles" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/artifactregistry.writer",
  ])

  project = var.project_id
  role    = each.value
  member  = google_service_account.alert_handler_build.member
}

# Runtime and Eventarc trigger identity for the function.
resource "google_service_account" "alert_handler_run" {
  account_id   = "alert-handler-run"
  display_name = "Cloud Team alert-handler runtime service account"

  depends_on = [google_project_service.required]
}

# Write structured JSON logs and receive Pub/Sub events via Eventarc.
resource "google_project_iam_member" "alert_handler_run_roles" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/eventarc.eventReceiver",
  ])

  project = var.project_id
  role    = each.value
  member  = google_service_account.alert_handler_run.member
}

# --- 3. Cloud Run function (2nd gen) ----------------------------------------

resource "google_cloudfunctions2_function" "alert_handler" {
  # Same name as in README2.md.
  name        = "alert-handler"
  location    = var.region
  description = "Receives Cloud Monitoring alerts from Pub/Sub and writes structured JSON logs."

  build_config {
    runtime         = "python312"
    entry_point     = "handle_alert"
    service_account = google_service_account.alert_handler_build.id

    source {
      storage_source {
        bucket = google_storage_bucket.alert_handler_source.name
        object = google_storage_bucket_object.alert_handler_source.name
      }
    }
  }

  service_config {
    # 256Mi is the minimum memory supported by 2nd gen Cloud Run functions.
    available_memory      = "256Mi"
    timeout_seconds       = 60
    min_instance_count    = 0
    max_instance_count    = 1
    service_account_email = google_service_account.alert_handler_run.email
    ingress_settings      = "ALLOW_INTERNAL_ONLY"
  }

  event_trigger {
    trigger_region        = var.region
    event_type            = "google.cloud.pubsub.topic.v1.messagePublished"
    pubsub_topic          = google_pubsub_topic.bank_alerts.id
    retry_policy          = "RETRY_POLICY_DO_NOT_RETRY"
    service_account_email = google_service_account.alert_handler_run.email
  }

  depends_on = [
    google_project_service.required,
    google_storage_bucket_iam_member.alert_handler_build_source,
    google_project_iam_member.alert_handler_build_gcf_source,
    google_project_iam_member.alert_handler_build_roles,
    google_project_iam_member.alert_handler_run_roles,
  ]
}

# Allow the trigger identity to invoke only this function's Cloud Run service.
resource "google_cloud_run_v2_service_iam_member" "alert_handler_invoker" {
  project  = var.project_id
  location = var.region
  name     = google_cloudfunctions2_function.alert_handler.name
  role     = "roles/run.invoker"
  member   = google_service_account.alert_handler_run.member
}
