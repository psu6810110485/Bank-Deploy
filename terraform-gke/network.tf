# Cloud Team - Phase 2: dedicated VPC and subnet for GKE.

resource "google_compute_network" "vpc" {
  name        = "bank-of-anthos-vpc"
  description = "Dedicated network for the Cloud Team Bank of Anthos deployment"

  # Create only the subnet below instead of one in every region.
  auto_create_subnetworks = false

  depends_on = [google_project_service.required]
}

resource "google_compute_subnetwork" "gke" {
  name    = "bank-of-anthos-gke-subnet"
  region  = var.region
  network = google_compute_network.vpc.id

  # Node IPs (4,096 addresses).
  ip_cidr_range = "10.10.0.0/20"

  # Let nodes without an external IP reach Google APIs.
  private_ip_google_access = true

  # Pod IPs (65,536 addresses).
  secondary_ip_range {
    range_name    = "gke-pods"
    ip_cidr_range = "10.20.0.0/16"
  }

  # Service IPs (4,096 addresses).
  secondary_ip_range {
    range_name    = "gke-services"
    ip_cidr_range = "10.30.0.0/20"
  }
}

# Cloud NAT: lets nodes without a public IP download images, but nobody outside
# can connect to them. Uses one IP in total instead of one per node.
resource "google_compute_router" "nat" {
  name    = "bank-of-anthos-router"
  region  = var.region
  network = google_compute_network.vpc.id
}

resource "google_compute_router_nat" "nat" {
  name                               = "bank-of-anthos-nat"
  router                             = google_compute_router.nat.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}
