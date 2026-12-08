# GCP Cloud Run v2 Module
#
# Creates a single Cloud Run v2 service (google_cloud_run_v2_service - the
# current, actively-developed resource; the older google_cloud_run_service
# wraps the v1 Knative-style API and is not used here) plus, optionally,
# per-member IAM invoker bindings on that service.
#
# Secrets design decision: literal env vars (var.env_vars) are injected as
# plain container env values. For anything secret, this module deliberately
# does NOT accept a plaintext "sensitive" env var map - Cloud Run v2 supports
# referencing Secret Manager directly from the container spec
# (env.value_source.secret_key_ref), so var.secret_env_vars only ever carries
# a secret *name* and *version string* (identifiers), never secret material.
# That mirrors this catalog's outputs rule ("an identifier is almost always
# enough") applied to inputs: nothing in this module's state needs
# `sensitive = true` because nothing in it is actual secret content - the
# real secret lives in Secret Manager, managed outside this module.

resource "google_cloud_run_v2_service" "this" {
  project  = var.project_id
  name     = var.service_name
  location = var.location

  ingress             = var.ingress
  deletion_protection = var.deletion_protection
  labels              = var.labels

  template {
    service_account = var.service_account

    scaling {
      min_instance_count = var.scaling.min_instance_count
      max_instance_count = var.scaling.max_instance_count
    }

    containers {
      image = var.image

      dynamic "ports" {
        for_each = var.container_port != null ? [var.container_port] : []
        content {
          container_port = ports.value
        }
      }

      resources {
        cpu_idle          = var.resources.cpu_idle
        startup_cpu_boost = var.resources.startup_cpu_boost
        limits = {
          cpu    = var.resources.cpu
          memory = var.resources.memory
        }
      }

      dynamic "env" {
        for_each = var.env_vars
        content {
          name  = env.key
          value = env.value
        }
      }

      dynamic "env" {
        for_each = var.secret_env_vars
        content {
          name = env.key
          value_source {
            secret_key_ref {
              secret  = env.value.secret_name
              version = env.value.secret_version
            }
          }
        }
      }
    }
  }
}

# Cloud Run v2 services are private by default: a caller needs the
# roles/run.invoker role to reach them, regardless of `ingress`. This module
# keeps that default (no binding created unless var.invoker_members is set)
# rather than exposing `invoker_iam_disabled`, which would let a caller
# accidentally disable IAM enforcement entirely. To make the service public,
# pass invoker_members = ["allUsers"] explicitly.
resource "google_cloud_run_v2_service_iam_member" "invoker" {
  for_each = toset(var.invoker_members)

  project  = var.project_id
  location = var.location
  name     = google_cloud_run_v2_service.this.name
  role     = "roles/run.invoker"
  member   = each.value
}
