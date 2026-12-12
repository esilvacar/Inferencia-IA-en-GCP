# -----------------------------------------------------------------------------
# 1. Configuración general y APIs
# -----------------------------------------------------------------------------

data "google_project" "current" {
  project_id = var.project_id
}

locals {
  prefix = "ai-${var.environment}"

  required_apis = toset([
    "apikeys.googleapis.com",
    "apigateway.googleapis.com",
    "billingbudgets.googleapis.com",
    "cloudtasks.googleapis.com",
    "compute.googleapis.com",
    "firestore.googleapis.com",
    "monitoring.googleapis.com",
    "run.googleapis.com",
    "secretmanager.googleapis.com",
    "servicecontrol.googleapis.com",
    "servicemanagement.googleapis.com",
    "storage.googleapis.com",
  ])
}

resource "google_project_service" "required" {
  for_each = local.required_apis

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# -----------------------------------------------------------------------------
# 2. Red y salida controlada
# -----------------------------------------------------------------------------

resource "google_compute_network" "main" {
  project                 = var.project_id
  name                    = "${local.prefix}-vpc"
  auto_create_subnetworks = false

  depends_on = [google_project_service.required]
}

resource "google_compute_subnetwork" "serverless" {
  project                  = var.project_id
  name                     = "${local.prefix}-subnet"
  region                   = var.region
  network                  = google_compute_network.main.id
  ip_cidr_range            = "10.20.0.0/24"
  private_ip_google_access = true
}

resource "google_compute_router" "main" {
  project = var.project_id
  name    = "${local.prefix}-router"
  region  = var.region
  network = google_compute_network.main.id
}

resource "google_compute_router_nat" "main" {
  project                            = var.project_id
  name                               = "${local.prefix}-nat"
  router                             = google_compute_router.main.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}

# -----------------------------------------------------------------------------
# 3. Cuentas de servicio
# -----------------------------------------------------------------------------

resource "google_service_account" "gateway" {
  project      = var.project_id
  account_id   = "${local.prefix}-gateway"
  display_name = "API Gateway"
}

resource "google_service_account" "receiver" {
  project      = var.project_id
  account_id   = "${local.prefix}-receiver"
  display_name = "Cloud Run Receiver"
}

resource "google_service_account" "tasks" {
  project      = var.project_id
  account_id   = "${local.prefix}-tasks"
  display_name = "Cloud Tasks OIDC"
}

resource "google_service_account" "inference" {
  project      = var.project_id
  account_id   = "${local.prefix}-inference"
  display_name = "Cloud Run Inference"
}

# -----------------------------------------------------------------------------
# 4. Persistencia, cola y secreto
# -----------------------------------------------------------------------------

resource "google_firestore_database" "state" {
  project     = var.project_id
  name        = "${local.prefix}-state"
  location_id = var.region
  type        = "FIRESTORE_NATIVE"

  deletion_policy = "DELETE"

  depends_on = [google_project_service.required]
}

resource "google_storage_bucket" "results" {
  project                     = var.project_id
  name                        = substr("${var.project_id}-${local.prefix}-results", 0, 63)
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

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

resource "google_secret_manager_secret" "jira" {
  project   = var.project_id
  secret_id = "${local.prefix}-jira-token"

  replication {
    auto {}
  }

  depends_on = [google_project_service.required]
}

resource "google_cloud_tasks_queue" "inference" {
  project  = var.project_id
  name     = "${local.prefix}-queue"
  location = var.region

  rate_limits {
    max_dispatches_per_second = 5
    max_concurrent_dispatches = 5
  }

  retry_config {
    max_attempts = 5
    min_backoff  = "5s"
    max_backoff  = "300s"
  }

  depends_on = [google_project_service.required]
}

# -----------------------------------------------------------------------------
# 5. Cloud Run Receiver e inferencia con GPU
# -----------------------------------------------------------------------------

resource "google_cloud_run_v2_service" "inference" {
  provider = google-beta

  project  = var.project_id
  name     = "${local.prefix}-inference"
  location = var.region
  ingress  = "INGRESS_TRAFFIC_INTERNAL_ONLY"

  deletion_protection = false

  template {
    service_account                  = google_service_account.inference.email
    timeout                          = "900s"
    max_instance_request_concurrency = 1
    gpu_zonal_redundancy_disabled    = true

    scaling {
      min_instance_count = 0
      max_instance_count = 5
    }

    node_selector {
      accelerator = "nvidia-l4"
    }

    vpc_access {
      egress = "ALL_TRAFFIC"
      network_interfaces {
        network    = google_compute_network.main.name
        subnetwork = google_compute_subnetwork.serverless.name
      }
    }

    containers {
      image = var.inference_image

      resources {
        cpu_idle = false
        limits = {
          cpu              = "4"
          memory           = "32Gi"
          "nvidia.com/gpu" = "1"
        }
      }

      env {
        name  = "FIRESTORE_DATABASE"
        value = google_firestore_database.state.name
      }

      env {
        name  = "RESULTS_BUCKET"
        value = google_storage_bucket.results.name
      }

      env {
        name  = "JIRA_SECRET_ID"
        value = google_secret_manager_secret.jira.secret_id
      }
    }
  }

  depends_on = [google_compute_router_nat.main]
}

resource "google_cloud_run_v2_service" "receiver" {
  provider = google-beta

  project  = var.project_id
  name     = "${local.prefix}-receiver"
  location = var.region
  ingress  = "INGRESS_TRAFFIC_ALL"

  deletion_protection = false

  template {
    service_account                  = google_service_account.receiver.email
    timeout                          = "30s"
    max_instance_request_concurrency = 80

    scaling {
      min_instance_count = 0
      max_instance_count = 3
    }

    vpc_access {
      egress = "ALL_TRAFFIC"
      network_interfaces {
        network    = google_compute_network.main.name
        subnetwork = google_compute_subnetwork.serverless.name
      }
    }

    containers {
      image = var.receiver_image

      resources {
        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
      }

      env {
        name  = "QUEUE_NAME"
        value = google_cloud_tasks_queue.inference.name
      }

      env {
        name  = "INFERENCE_URL"
        value = google_cloud_run_v2_service.inference.uri
      }

      env {
        name  = "TASKS_SERVICE_ACCOUNT"
        value = google_service_account.tasks.email
      }
    }
  }

  depends_on = [google_compute_router_nat.main]
}

# -----------------------------------------------------------------------------
# 6. Permisos IAM principales
# -----------------------------------------------------------------------------

resource "google_cloud_run_v2_service_iam_member" "gateway_invokes_receiver" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.receiver.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.gateway.email}"
}

resource "google_cloud_run_v2_service_iam_member" "tasks_invokes_inference" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.inference.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.tasks.email}"
}

resource "google_project_iam_member" "receiver_enqueues_tasks" {
  project = var.project_id
  role    = "roles/cloudtasks.enqueuer"
  member  = "serviceAccount:${google_service_account.receiver.email}"
}

resource "google_service_account_iam_member" "receiver_uses_tasks_identity" {
  service_account_id = google_service_account.tasks.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.receiver.email}"
}

resource "google_service_account_iam_member" "tasks_creates_oidc_tokens" {
  service_account_id = google_service_account.tasks.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "serviceAccount:service-${data.google_project.current.number}@gcp-sa-cloudtasks.iam.gserviceaccount.com"
}

resource "google_project_iam_member" "receiver_firestore" {
  project = var.project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${google_service_account.receiver.email}"
}

resource "google_project_iam_member" "inference_firestore" {
  project = var.project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${google_service_account.inference.email}"
}

resource "google_storage_bucket_iam_member" "inference_results" {
  bucket = google_storage_bucket.results.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.inference.email}"
}

resource "google_secret_manager_secret_iam_member" "inference_jira_secret" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.jira.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.inference.email}"
}

# -----------------------------------------------------------------------------
# 7. API Gateway y API key
# -----------------------------------------------------------------------------

locals {
  openapi_document = templatefile("${path.module}/openapi.yaml.tftpl", {
    receiver_uri = google_cloud_run_v2_service.receiver.uri
  })
}

resource "google_api_gateway_api" "main" {
  provider = google-beta
  project  = var.project_id
  api_id   = "${local.prefix}-api"

  depends_on = [google_project_service.required]
}

resource "google_api_gateway_api_config" "main" {
  provider      = google-beta
  project       = var.project_id
  api           = google_api_gateway_api.main.api_id
  api_config_id = "${local.prefix}-config-${substr(sha256(local.openapi_document), 0, 8)}"

  gateway_config {
    backend_config {
      google_service_account = google_service_account.gateway.email
    }
  }

  openapi_documents {
    document {
      path     = "openapi.yaml"
      contents = base64encode(local.openapi_document)
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "google_api_gateway_gateway" "main" {
  provider   = google-beta
  project    = var.project_id
  region     = var.region
  gateway_id = "${local.prefix}-gateway"
  api_config = google_api_gateway_api_config.main.id
}

resource "google_apikeys_key" "jira" {
  provider     = google-beta
  project      = var.project_id
  name         = "${local.prefix}-jira-key"
  display_name = "Jira API key"

  restrictions {
    api_targets {
      service = google_api_gateway_api.main.managed_service
    }
  }
}

# -----------------------------------------------------------------------------
# 8. Observabilidad y control de coste simplificados
# -----------------------------------------------------------------------------

resource "google_monitoring_dashboard" "main" {
  project = var.project_id

  dashboard_json = jsonencode({
    displayName = "AI Inference Platform - ${var.environment}"
    mosaicLayout = {
      columns = 12
      tiles = [
        {
          width  = 12
          height = 4
          widget = {
            title = "Solicitudes del Receiver"
            xyChart = {
              dataSets = [{
                plotType = "LINE"
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "metric.type=\"run.googleapis.com/request_count\" resource.type=\"cloud_run_revision\" resource.label.\"service_name\"=\"${google_cloud_run_v2_service.receiver.name}\""
                    aggregation = {
                      alignmentPeriod  = "60s"
                      perSeriesAligner = "ALIGN_RATE"
                    }
                  }
                }
              }]
              yAxis = {
                label = "solicitudes/s"
                scale = "LINEAR"
              }
            }
          }
        }
      ]
    }
  })
}

resource "google_billing_budget" "academic" {
  count = var.billing_account_id == "" ? 0 : 1

  billing_account = var.billing_account_id
  display_name    = "${local.prefix}-budget"

  budget_filter {
    projects = ["projects/${data.google_project.current.number}"]
  }

  amount {
    specified_amount {
      currency_code = "USD"
      units         = tostring(var.monthly_budget_usd)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
  }

  threshold_rules {
    threshold_percent = 0.8
  }

  threshold_rules {
    threshold_percent = 1.0
  }
}
