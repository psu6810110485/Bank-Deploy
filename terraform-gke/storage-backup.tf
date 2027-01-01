# Cloud Team - Phase 5: where database backups and disk snapshots are kept.
# The backup job itself is k8s-extras/backup-cronjob.yaml.

# --- 1. Bucket for database dumps -------------------------------------------

resource "google_storage_bucket" "db_backup" {
  # Same name as in k8s-extras/backup-cronjob.yaml.
  name     = "${var.project_id}-db-backup"
  location = var.region

  # Permissions come from IAM only, and the bucket can never be made public.
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  # Delete backups after 7 days to keep the cost down.
  lifecycle_rule {
    condition {
      age = 7
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.required]
}

# --- 2. Permissions of the backup job (Workload Identity) -------------------
# Each bank can add and read files in its own folder only. It cannot delete or
# overwrite a backup, so a hacked pod cannot destroy them.

locals {
  # One entry per bank and role, for example "bank-a/roles/storage.objectCreator".
  db_backup_grants = {
    for pair in setproduct(local.bank_namespaces, ["roles/storage.objectCreator", "roles/storage.objectViewer"]) :
    "${pair[0]}/${pair[1]}" => { bank = pair[0], role = pair[1] }
  }
}

resource "google_storage_bucket_iam_member" "db_backup_files" {
  for_each = local.db_backup_grants

  bucket = google_storage_bucket.db_backup.name
  role   = each.value.role
  member = "${local.workload_identity_prefix}/ns/${each.value.bank}/sa/db-backup"

  condition {
    title      = "${each.value.bank}-folder-only"
    expression = "resource.name.startsWith(\"projects/_/buckets/${google_storage_bucket.db_backup.name}/objects/${each.value.bank}/\")"
  }

  # The identity pool only exists once a cluster with Workload Identity does.
  depends_on = [google_container_cluster.primary]
}

# `gcloud storage cp` also lists the bucket. This shows file names, not contents.
resource "google_storage_bucket_iam_member" "db_backup_list" {
  for_each = local.bank_namespaces

  bucket = google_storage_bucket.db_backup.name
  role   = "roles/storage.legacyBucketReader"
  member = "${local.workload_identity_prefix}/ns/${each.value}/sa/db-backup"

  depends_on = [google_container_cluster.primary]
}

# --- 3. Daily snapshots of the database disks -------------------------------
# GKE creates the disks, so this schedule is attached to them after deployment
# (see README2.md).

resource "google_compute_resource_policy" "db_snapshot" {
  name   = "db-daily-snapshot"
  region = var.region

  snapshot_schedule_policy {
    schedule {
      daily_schedule {
        days_in_cycle = 1
        start_time    = "19:00" # UTC, which is 02:00 in Bangkok.
      }
    }

    retention_policy {
      max_retention_days = 7

      # Still delete old scheduled snapshots after the disk itself is gone.
      on_source_disk_delete = "APPLY_RETENTION_POLICY"
    }

    snapshot_properties {
      storage_locations = [var.region]
    }
  }

  depends_on = [google_project_service.required]
}
