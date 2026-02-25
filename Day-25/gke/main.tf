# GKE regional, VPC-native, Workload Identity cluster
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

resource "google_compute_network" "vpc" {
  name                    = "prod-gke-vpc"
  auto_create_subnetworks = false
  project                 = var.project_id
}

resource "google_compute_subnetwork" "nodes" {
  name          = "prod-gke-nodes"
  region        = var.region
  network       = google_compute_network.vpc.id
  ip_cidr_range = "10.10.0.0/20"
  project       = var.project_id
  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = "10.20.0.0/14"
  }
  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = "10.30.0.0/20"
  }
  private_ip_google_access = true
}

resource "google_container_cluster" "prod" {
  name                     = "prod-gke"
  location                 = var.region
  project                  = var.project_id
  network                  = google_compute_network.vpc.id
  subnetwork               = google_compute_subnetwork.nodes.id
  remove_default_node_pool = true
  initial_node_count       = 1
  deletion_protection      = true

  release_channel { channel = "REGULAR" }

  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false
    master_ipv4_cidr_block  = "172.16.0.0/28"
  }

  workload_identity_config { workload_pool = "${var.project_id}.svc.id.goog" }

  master_authorized_networks_config {
    cidr_blocks {
      cidr_block   = "203.0.113.0/24"
      display_name = "office"
    }
  }

  network_policy { enabled = false }
  datapath_provider = "ADVANCED_DATAPATH"   # Dataplane V2 (Cilium) enforces NetworkPolicy
}

resource "google_container_node_pool" "general" {
  name     = "general"
  cluster  = google_container_cluster.prod.id
  location = var.region
  project  = var.project_id

  autoscaling {
    min_node_count = 1
    max_node_count = 6
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  node_config {
    machine_type = "e2-standard-4"
    disk_type    = "pd-ssd"
    spot         = false
    workload_metadata_config { mode = "GKE_METADATA" }
    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
    oauth_scopes = ["https://www.googleapis.com/auth/cloud-platform"]
  }
}
