# Cloud Team - Phase 6: Pub/Sub topic, CPU alert policy, and GKE dashboard.
# Uses only SYSTEM_COMPONENTS metrics because managed Prometheus is disabled in gke.tf.

locals {
  monitoring_service_agent = "service-${data.google_project.current.number}@gcp-sa-monitoring-notification.iam.gserviceaccount.com"
}

# --- 1. Pub/Sub topic for alerts --------------------------------------------

resource "google_pubsub_topic" "bank_alerts" {
  # Same name as in README2.md.
  name = "bank-alerts"

  depends_on = [google_project_service.required]
}

# --- 2. Notification channel & Monitoring service agent IAM -----------------
# Creating the first Pub/Sub notification channel in a new project provisions
# the Cloud Monitoring notification service agent:
#   service-<PROJECT_NUMBER>@gcp-sa-monitoring-notification.iam.gserviceaccount.com
# Creating the channel before binding IAM avoids a "service account does not
# exist" error on a fresh project. The IAM binding only grants publish rights
# on this single topic (least privilege).

resource "google_monitoring_notification_channel" "pubsub" {
  display_name = "CloudBankOps Pub/Sub Alerts (bank-alerts)"
  type         = "pubsub"

  labels = {
    topic = google_pubsub_topic.bank_alerts.id
  }

  depends_on = [google_project_service.required]
}

resource "google_pubsub_topic_iam_member" "monitoring_publisher" {
  topic  = google_pubsub_topic.bank_alerts.id
  role   = "roles/pubsub.publisher"
  member = "serviceAccount:${local.monitoring_service_agent}"

  # Ensure the Pub/Sub channel exists first so GCP has created the service agent.
  depends_on = [google_monitoring_notification_channel.pubsub]
}

# --- 3. Alert policy: GKE node CPU > 70% for 5 minutes ----------------------

resource "google_monitoring_alert_policy" "node_cpu_high" {
  display_name = "GKE Node CPU Utilization > 70% (5m)"
  combiner     = "OR"

  documentation {
    mime_type = "text/markdown"
    content   = "Node CPU allocatable utilization in cluster `${google_container_cluster.primary.name}` exceeded 70% for 5 minutes. Check HPA status, pod usage, and node autoscaling."
  }

  conditions {
    display_name = "Node allocatable CPU > 70% for 5 minutes"

    condition_threshold {
      filter = join(" AND ", [
        "resource.type = \"k8s_node\"",
        "resource.labels.cluster_name = \"${google_container_cluster.primary.name}\"",
        "metric.type = \"kubernetes.io/node/cpu/allocatable_utilization\"",
      ])

      comparison      = "COMPARISON_GT"
      threshold_value = 0.7
      duration        = "300s"

      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_MEAN"
      }

      trigger {
        count = 1
      }
    }
  }

  notification_channels = [
    google_monitoring_notification_channel.pubsub.name,
  ]

  alert_strategy {
    auto_close = "1800s"
  }

  # Wait until the Monitoring service agent can publish to bank-alerts.
  depends_on = [
    google_pubsub_topic_iam_member.monitoring_publisher,
  ]
}

# --- 4. Monitoring dashboard (SYSTEM_COMPONENTS metrics only) ---------------

resource "google_monitoring_dashboard" "cloudbankops" {
  dashboard_json = jsonencode({
    displayName = "CloudBankOps GKE Overview (bank-a & bank-b)"
    mosaicLayout = {
      columns = 12
      tiles = [
        {
          xPos   = 0
          yPos   = 0
          width  = 6
          height = 4
          widget = {
            title = "Node CPU Allocatable Utilization"
            xyChart = {
              dataSets = [
                {
                  plotType = "LINE"
                  timeSeriesQuery = {
                    timeSeriesFilter = {
                      filter = "resource.type=\"k8s_node\" resource.label.cluster_name=\"${google_container_cluster.primary.name}\" metric.type=\"kubernetes.io/node/cpu/allocatable_utilization\""
                      aggregation = {
                        alignmentPeriod    = "60s"
                        perSeriesAligner   = "ALIGN_MEAN"
                        crossSeriesReducer = "REDUCE_MEAN"
                        groupByFields      = ["resource.label.node_name"]
                      }
                    }
                  }
                  legendTemplate = "$${resource.labels.node_name}"
                }
              ]
              thresholds = [
                {
                  value      = 0.7
                  color      = "RED"
                  label      = "Alert threshold (70%)"
                  targetAxis = "Y1"
                }
              ]
              yAxis = {
                label = "Utilization (0-1)"
                scale = "LINEAR"
              }
            }
          }
        },
        {
          xPos   = 6
          yPos   = 0
          width  = 6
          height = 4
          widget = {
            title = "Node Memory Allocatable Utilization (Non-Evictable)"
            xyChart = {
              dataSets = [
                {
                  plotType = "LINE"
                  timeSeriesQuery = {
                    timeSeriesFilter = {
                      filter = "resource.type=\"k8s_node\" resource.label.cluster_name=\"${google_container_cluster.primary.name}\" metric.type=\"kubernetes.io/node/memory/allocatable_utilization\" metric.label.memory_type=\"non-evictable\""
                      aggregation = {
                        alignmentPeriod    = "60s"
                        perSeriesAligner   = "ALIGN_MEAN"
                        crossSeriesReducer = "REDUCE_MEAN"
                        groupByFields      = ["resource.label.node_name"]
                      }
                    }
                  }
                  legendTemplate = "$${resource.labels.node_name}"
                }
              ]
              yAxis = {
                label = "Utilization (0-1)"
                scale = "LINEAR"
              }
            }
          }
        },
        {
          xPos   = 0
          yPos   = 4
          width  = 12
          height = 4
          widget = {
            title = "GKE Node Count"
            xyChart = {
              dataSets = [
                {
                  plotType = "LINE"
                  timeSeriesQuery = {
                    timeSeriesFilter = {
                      filter = "resource.type=\"k8s_node\" resource.label.cluster_name=\"${google_container_cluster.primary.name}\" metric.type=\"kubernetes.io/node/cpu/allocatable_utilization\""
                      aggregation = {
                        alignmentPeriod    = "60s"
                        perSeriesAligner   = "ALIGN_MEAN"
                        crossSeriesReducer = "REDUCE_COUNT"
                        groupByFields      = ["resource.label.cluster_name"]
                      }
                    }
                  }
                  legendTemplate = "$${resource.labels.cluster_name}"
                }
              ]
              yAxis = {
                label = "Nodes"
                scale = "LINEAR"
              }
            }
          }
        },
        {
          xPos   = 0
          yPos   = 8
          width  = 6
          height = 4
          widget = {
            title = "Container Restarts — bank-a"
            xyChart = {
              dataSets = [
                {
                  plotType = "STACKED_BAR"
                  timeSeriesQuery = {
                    timeSeriesFilter = {
                      filter = "resource.type=\"k8s_container\" resource.label.cluster_name=\"${google_container_cluster.primary.name}\" resource.label.namespace_name=\"bank-a\" metric.type=\"kubernetes.io/container/restart_count\""
                      aggregation = {
                        alignmentPeriod    = "60s"
                        perSeriesAligner   = "ALIGN_DELTA"
                        crossSeriesReducer = "REDUCE_SUM"
                        groupByFields      = ["resource.label.container_name"]
                      }
                    }
                  }
                  legendTemplate = "$${resource.labels.container_name}"
                }
              ]
              yAxis = {
                label = "Restarts / min"
                scale = "LINEAR"
              }
            }
          }
        },
        {
          xPos   = 6
          yPos   = 8
          width  = 6
          height = 4
          widget = {
            title = "Container Restarts — bank-b"
            xyChart = {
              dataSets = [
                {
                  plotType = "STACKED_BAR"
                  timeSeriesQuery = {
                    timeSeriesFilter = {
                      filter = "resource.type=\"k8s_container\" resource.label.cluster_name=\"${google_container_cluster.primary.name}\" resource.label.namespace_name=\"bank-b\" metric.type=\"kubernetes.io/container/restart_count\""
                      aggregation = {
                        alignmentPeriod    = "60s"
                        perSeriesAligner   = "ALIGN_DELTA"
                        crossSeriesReducer = "REDUCE_SUM"
                        groupByFields      = ["resource.label.container_name"]
                      }
                    }
                  }
                  legendTemplate = "$${resource.labels.container_name}"
                }
              ]
              yAxis = {
                label = "Restarts / min"
                scale = "LINEAR"
              }
            }
          }
        }
      ]
    }
  })

  depends_on = [google_project_service.required]
}
