# Cloud Team - Phase 7: a VM outside the cluster that simulates many users.
# Its traffic enters through the Load Balancer, like that of real users.

resource "google_compute_instance" "loadtest" {
  # Same name as in the Makefile.
  name         = "loadtest-vm"
  zone         = var.zone
  machine_type = "e2-medium"
  tags         = ["loadtest"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-13"
      size  = 10
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.gke.id

    # Temporary public IP: needed to download Locust and to reach the Load Balancer.
    access_config {}
  }

  # No service_account block: this VM has no permissions on Google Cloud.

  metadata = {
    # The user behaviour script that comes with Bank of Anthos.
    locustfile = file("${path.module}/../src/loadgenerator/locustfile.py")
  }

  # Runs on every boot. Progress: sudo journalctl -u google-startup-scripts
  metadata_startup_script = <<-EOT
    #!/bin/bash
    set -euo pipefail

    mkdir -p /opt/loadtest
    curl -sSf -H "Metadata-Flavor: Google" \
      -o /opt/loadtest/locustfile.py \
      http://metadata.google.internal/computeMetadata/v1/instance/attributes/locustfile

    if [ ! -x /usr/local/bin/locust ]; then
      apt-get update
      apt-get install -y python3-venv
      python3 -m venv /opt/loadtest/venv
      /opt/loadtest/venv/bin/pip install "locust==2.48.0"
      ln -sf /opt/loadtest/venv/bin/locust /usr/local/bin/locust
    fi
  EOT
}

# SSH only through Google's Identity-Aware Proxy, so port 22 is closed to the
# internet and every login needs a Google account with permission.
resource "google_compute_firewall" "loadtest_ssh" {
  name    = "allow-iap-ssh-loadtest"
  network = google_compute_network.vpc.id

  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["loadtest"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}
