variable "project_id" {
  description = "ID of the GCP project where the Cloud Run service is created."
  type        = string
}

variable "service_name" {
  description = "Name of the Cloud Run v2 service."
  type        = string
}

variable "location" {
  description = "Region the Cloud Run service runs in, e.g. \"europe-west1\". Cloud Run v2 services are regional, not zonal."
  type        = string
}

variable "image" {
  description = "Container image to deploy, as a full reference (e.g. \"europe-docker.pkg.dev/PROJECT/REPO/IMAGE:TAG\"). This module runs a single container per revision."
  type        = string
}

variable "container_port" {
  description = "Port the container listens on. Set to null to let Cloud Run use its default (8080)."
  type        = number
  default     = 8080
}

variable "env_vars" {
  description = "Plain (non-secret) environment variables to inject into the container, as name => value. For secret material, use `secret_env_vars` instead - this module never marks a literal env var map `sensitive`, because plaintext secrets should not flow through this variable at all."
  type        = map(string)
  default     = {}
}

variable "secret_env_vars" {
  description = <<-EOT
    Environment variables sourced from Secret Manager, as name => { secret_name, secret_version }.
    Each entry only carries a Secret Manager secret *name* and *version string* - never the secret
    value itself - so Cloud Run resolves the real value at container start via
    `env.value_source.secret_key_ref`. The referenced secret (e.g. created by
    gcp-secret-manager-module) must already exist and grant the service's runtime
    service account `roles/secretmanager.secretAccessor`.

    - `secret_name`    (required) Name of the secret in Secret Manager (same-project short name, or `projects/{project}/secrets/{name}` for a secret in another project).
    - `secret_version` (optional) Secret version to use. Defaults to `"latest"`.
  EOT
  type = map(object({
    secret_name    = string
    secret_version = optional(string, "latest")
  }))
  default = {}
}

variable "resources" {
  description = <<-EOT
    Container CPU and memory allocation.

    - `cpu`                (optional) CPU limit, as a Cloud Run quantity string. Defaults to `"1"`.
    - `memory`             (optional) Memory limit, as a Cloud Run quantity string. Defaults to `"512Mi"`.
    - `cpu_idle`           (optional) Whether CPU is only allocated during request processing (request-based billing). Defaults to `true`; set `false` for an always-allocated CPU instance (needed for background work between requests).
    - `startup_cpu_boost`  (optional) Temporarily boost CPU during container startup to reduce cold-start latency. Defaults to `false`.
  EOT
  type = object({
    cpu               = optional(string, "1")
    memory            = optional(string, "512Mi")
    cpu_idle          = optional(bool, true)
    startup_cpu_boost = optional(bool, false)
  })
  default = {}
}

variable "scaling" {
  description = <<-EOT
    Autoscaling bounds for the service's revisions.

    - `min_instance_count` (optional) Minimum number of instances kept warm. Defaults to `0` (scale to zero).
    - `max_instance_count` (optional) Maximum number of instances. Defaults to `100`.
  EOT
  type = object({
    min_instance_count = optional(number, 0)
    max_instance_count = optional(number, 100)
  })
  default = {}
}

variable "ingress" {
  description = <<-EOT
    Which traffic sources can reach the service. One of:
    - "INGRESS_TRAFFIC_ALL": any source, including the public internet (still subject to IAM invoker checks unless invoker_members includes "allUsers").
    - "INGRESS_TRAFFIC_INTERNAL_ONLY": only VPC-internal and Cloud-internal traffic.
    - "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER": only traffic routed through an internal HTTP(S) load balancer.

    Defaults to "INGRESS_TRAFFIC_ALL". This only controls network reachability - it
    does not grant access; see `invoker_members` for that.
  EOT
  type        = string
  default     = "INGRESS_TRAFFIC_ALL"

  validation {
    condition = contains([
      "INGRESS_TRAFFIC_ALL",
      "INGRESS_TRAFFIC_INTERNAL_ONLY",
      "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER",
    ], var.ingress)
    error_message = "ingress must be one of \"INGRESS_TRAFFIC_ALL\", \"INGRESS_TRAFFIC_INTERNAL_ONLY\", or \"INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER\"."
  }
}

variable "deletion_protection" {
  description = "Prevents the service from being destroyed with a Terraform-level check. Must be explicitly set to false before terraform destroy will succeed against this service."
  type        = bool
  default     = true
}

variable "service_account" {
  description = "Email of the service account the container runs as. Defaults to null, which makes Cloud Run use the project's default compute service account - broadly privileged, so production services should pass a dedicated, minimally-scoped service account instead (e.g. from gcp-iam-module)."
  type        = string
  default     = null
}

variable "invoker_members" {
  description = <<-EOT
    IAM members to grant `roles/run.invoker` on this service, e.g.
    `["serviceAccount:caller@project.iam.gserviceaccount.com"]` or `["allUsers"]`
    for a fully public service. Defaults to an empty list: by default this module
    creates no invoker binding at all, so the service stays reachable only by
    identities that already hold `roles/run.invoker` through some other means
    (e.g. a project-level grant).
  EOT
  type        = list(string)
  default     = []
}

variable "labels" {
  description = "Labels to apply to the Cloud Run service."
  type        = map(string)
  default     = {}
}
