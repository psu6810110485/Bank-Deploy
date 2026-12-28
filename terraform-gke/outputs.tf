# Cloud Team - Phase 3: values printed after `terraform apply`.

output "cluster_name" {
  description = "Name of the GKE cluster."
  value       = google_container_cluster.primary.name
}

output "get_credentials_command" {
  description = "Run this once to connect kubectl to the cluster."
  value       = "gcloud container clusters get-credentials ${google_container_cluster.primary.name} --zone=${var.zone} --project=${var.project_id}"
}

output "registry_url" {
  description = "Prefix for image names pushed to Artifact Registry."
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.docker.repository_id}"
}
