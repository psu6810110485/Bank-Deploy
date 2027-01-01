# Cloud Team - Phase 3: zonal GKE Standard cluster and its autoscaling node pool.
# This is the part that costs money for as long as it exists.

resource "google_container_cluster" "primary" {
  # Same name as in the Makefile and cloudbuild.yaml.
  name = "bank-of-anthos-cluster"

  # A zone (not a region) keeps every node in one place, which is cheaper.
  location = var.zone

  network    = google_compute_network.vpc.id
  subnetwork = google_compute_subnetwork.gke.id

  # GKE always creates a default pool. Remove it and use the pool below instead.
  remove_default_node_pool = true
  initial_node_count       = 1

  # Allow Terraform to delete the cluster, so it can be closed when not in use.
  deletion_protection = false

  # Pods and Services take their IPs from the ranges defined in network.tf.
  ip_allocation_policy {
    cluster_secondary_range_name  = "gke-pods"
    services_secondary_range_name = "gke-services"
  }

  # Workload Identity: pods can use Google Cloud without key files.
  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  release_channel {
    channel = "REGULAR"
  }

  logging_config {
    enable_components = ["SYSTEM_COMPONENTS", "WORKLOADS"]
  }

  monitoring_config {
    enable_components = ["SYSTEM_COMPONENTS"]

    # Not used by this project, and it is billed per metric sample.
    managed_prometheus {
      enabled = false
    }
  }

  depends_on = [google_project_service.required]
}

resource "google_container_node_pool" "primary" {
  name     = "primary-pool"
  location = var.zone
  cluster  = google_container_cluster.primary.name

  initial_node_count = var.node_count

  # Cluster Autoscaler: adds a node when pods do not fit, removes it when idle.
  autoscaling {
    min_node_count = var.node_count
    max_node_count = 3
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  # Nodes get no public IP. They reach the internet through Cloud NAT (network.tf).
  network_config {
    enable_private_nodes = true
  }

  node_config {
    machine_type = var.machine_type
    disk_type    = "pd-standard"
    disk_size_gb = 30

    # Our own account instead of the default one. Its roles are in iam.tf.
    service_account = google_service_account.gke_nodes.email

    # What nodes may actually do is limited by the IAM roles of that account.
    oauth_scopes = ["https://www.googleapis.com/auth/cloud-platform"]

    # Required on the nodes for Workload Identity to work.
    workload_metadata_config {
      mode = "GKE_METADATA"
    }
  }

  lifecycle {
    # Changing this value would otherwise recreate the whole pool.
    ignore_changes = [initial_node_count]
  }

  # Nodes need their roles before they start, and until they are gone.
  depends_on = [
    google_project_iam_member.gke_nodes,
    google_artifact_registry_repository_iam_member.gke_nodes_pull,
  ]
}
