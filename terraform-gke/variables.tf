# Cloud Team - Phase 2: input variables. Set real values in terraform.tfvars.

variable "project_id" {
  description = "GCP project ID to deploy into."
  type        = string

  validation {
    condition     = var.project_id != "your-gcp-project-id"
    error_message = "Set project_id in terraform.tfvars to your real GCP project ID."
  }
}

variable "region" {
  description = "Region for the subnet and regional resources."
  type        = string
  default     = "asia-southeast1"
}

variable "zone" {
  description = "Zone for the GKE cluster. Must be inside var.region."
  type        = string
  default     = "asia-southeast1-a"
}

# The two variables below are used by the GKE node pool in Phase 3.

variable "machine_type" {
  description = "Machine type of the GKE nodes."
  type        = string
  default     = "e2-standard-2"
}

variable "node_count" {
  description = "Number of GKE nodes to start with."
  type        = number
  default     = 2

  validation {
    condition     = var.node_count >= 1 && var.node_count <= 3
    error_message = "node_count must be between 1 and 3 to keep costs under control."
  }
}
