terraform {
  required_providers {
    google = { source = "hashicorp/google", version = "~> 6.14" }
  }
}

variable "project_id" { type = string }
variable "region" {
  type    = string
  default = "us-central1"
}
variable "image" {
  type    = string
  default = "us-docker.pkg.dev/my-project/apps/api:1.0.0"
}

provider "google" {
  project = var.project_id
  region  = var.region
}

resource "google_service_account" "run" {
  account_id   = "api-run-sa"
  display_name = "Cloud Run api runtime"
}

resource "google_vpc_access_connector" "conn" {
  name          = "run-connector"
  region        = var.region
  network       = "default"
  ip_cidr_range = "10.8.0.0/28"
  min_instances = 2
  max_instances = 3
}

resource "google_cloud_run_v2_service" "api" {
  name                = "api"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  deletion_protection = false

  template {
    service_account                  = google_service_account.run.email
    max_instance_request_concurrency = 80
    timeout                          = "30s"

    scaling {
      min_instance_count = 1
      max_instance_count = 50
    }

    vpc_access {
      connector = google_vpc_access_connector.conn.id
      egress    = "PRIVATE_RANGES_ONLY"
    }

    containers {
      image = var.image
      ports { container_port = 8080 }
      resources {
        limits            = { cpu = "1", memory = "512Mi" }
        cpu_idle          = true
        startup_cpu_boost = true
      }
      startup_probe {
        http_get { path = "/healthz" }
        period_seconds    = 3
        failure_threshold = 10
      }
      liveness_probe {
        http_get { path = "/healthz" }
        period_seconds = 15
      }
      env {
        name  = "APP_ENV"
        value = "production"
      }
    }
  }

  traffic {
    type    = "TRAFFIC_TARGET_ALLOCATION_TYPE_LATEST"
    percent = 100
  }
}

resource "google_cloud_run_v2_service_iam_member" "public" {
  name     = google_cloud_run_v2_service.api.name
  location = var.region
  role     = "roles/run.invoker"
  member   = "allUsers"      # remove for private services; use IAP / API Gateway instead
}

output "url" { value = google_cloud_run_v2_service.api.uri }
