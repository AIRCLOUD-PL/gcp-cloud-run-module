<p align="center">
  <a href="https://aircloud.com.pl"><img src=".github/assets/banner.png" alt="AIRCLOUD: DevOps, cloud and AI engineering" width="100%"></a>
</p>

# gcp-cloud-run-module

**GCP Cloud Run v2 service Terraform module — single-container, google 8.x, CI-validated.**

[![CI](https://github.com/AIRCLOUD-PL/gcp-cloud-run-module/actions/workflows/ci.yml/badge.svg)](https://github.com/AIRCLOUD-PL/gcp-cloud-run-module/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/AIRCLOUD-PL/gcp-cloud-run-module?sort=semver)](https://github.com/AIRCLOUD-PL/gcp-cloud-run-module/releases)

This Terraform module creates a single [Cloud Run v2](https://cloud.google.com/run/docs) service (`google_cloud_run_v2_service` — the current resource; the older `google_cloud_run_service` wraps the legacy v1 Knative-style API and is intentionally not used here), plus optional per-member IAM invoker bindings.

## Features

- **Single-container Cloud Run v2 service**: configurable image, container port, CPU/memory limits, and CPU allocation mode (request-based `cpu_idle` vs. always-allocated)
- **Two-tier environment variables**: plain `env_vars` (map of literal values) and `secret_env_vars` (map of Secret Manager `secret_name`/`secret_version` references, resolved by Cloud Run via `value_source.secret_key_ref` — the module never handles actual secret material, only identifiers)
- **Autoscaling bounds**: `min_instance_count` / `max_instance_count`, scale-to-zero by default
- **Configurable ingress**: public, VPC-internal, or internal-load-balancer-only traffic reachability
- **Explicit, opt-in IAM invoker bindings**: `invoker_members` creates `roles/run.invoker` bindings per member (including `"allUsers"` for a public service); when left empty, no binding is created at all and the service stays private
- **`deletion_protection` on by default**, mirroring this catalog's GKE module
- **Enterprise ready**: pinned provider version, no credential/secret outputs

## Usage

Pin the module to a release tag:

```hcl
module "cloud_run" {
  source = "git::https://github.com/AIRCLOUD-PL/gcp-cloud-run-module.git?ref=v1.0.0"

  project_id   = "my-gcp-project"
  service_name = "api"
  location     = "europe-west1"
  image        = "europe-docker.pkg.dev/my-gcp-project/apps/api:1.0.0"

  env_vars = {
    LOG_LEVEL = "info"
  }

  secret_env_vars = {
    DATABASE_URL = {
      secret_name = "api-database-url"
    }
  }

  # Grant public access explicitly - omit invoker_members to keep the
  # service private (callers need roles/run.invoker through some other grant).
  invoker_members = ["allUsers"]
}
```

All inputs and outputs are listed below ([Inputs](#inputs), [Outputs](#outputs)). Worked examples live in [`examples/`](examples/):
[`basic`](examples/basic) (minimal service, defaults) and [`complete`](examples/complete) (dedicated service account, Secret Manager-backed env var, custom scaling/resources, public invoker binding).

## Security Features

- **No secret material in Terraform state via this module's own inputs**: `secret_env_vars` carries only a Secret Manager secret name and version string. The actual secret value lives in Secret Manager, managed separately (e.g. by [`gcp-secret-manager-module`](https://github.com/AIRCLOUD-PL/gcp-secret-manager-module)) — this module intentionally has no plaintext "sensitive env var" input, so there is no secret-handling footgun to mark `sensitive = true` on in the first place.
- **Private by default**: Cloud Run v2 services require `roles/run.invoker` regardless of `ingress`. This module creates zero IAM bindings unless `invoker_members` is set — public access (`"allUsers"`) is always an explicit, visible opt-in in the caller's own configuration, never a module default.
- **`deletion_protection = true` by default**, requiring a deliberate `terraform apply` with it set to `false` before `terraform destroy` can remove the service.
- **No default service account override**: when `service_account` is left `null`, Cloud Run falls back to the project's default compute service account, which is broadly privileged. Production usage should pass a dedicated, minimally-scoped service account (e.g. from [`gcp-iam-module`](https://github.com/AIRCLOUD-PL/gcp-iam-module)).

## Contributing

See the [catalog-wide contribution guide](https://github.com/AIRCLOUD-PL/.github/blob/main/.github/CONTRIBUTING.md) — this repo inherits it automatically and doesn't need its own copy.

## License

MIT — see [LICENSE](LICENSE).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.5.0 |
| <a name="requirement_google"></a> [google](#requirement\_google) | ~> 8.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_google"></a> [google](#provider\_google) | 8.12.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [google_cloud_run_v2_service.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/cloud_run_v2_service) | resource |
| [google_cloud_run_v2_service_iam_member.invoker](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/cloud_run_v2_service_iam_member) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_container_port"></a> [container\_port](#input\_container\_port) | Port the container listens on. Set to null to let Cloud Run use its default (8080). | `number` | `8080` | no |
| <a name="input_deletion_protection"></a> [deletion\_protection](#input\_deletion\_protection) | Prevents the service from being destroyed with a Terraform-level check. Must be explicitly set to false before terraform destroy will succeed against this service. | `bool` | `true` | no |
| <a name="input_env_vars"></a> [env\_vars](#input\_env\_vars) | Plain (non-secret) environment variables to inject into the container, as name => value. For secret material, use `secret_env_vars` instead - this module never marks a literal env var map `sensitive`, because plaintext secrets should not flow through this variable at all. | `map(string)` | `{}` | no |
| <a name="input_image"></a> [image](#input\_image) | Container image to deploy, as a full reference (e.g. "europe-docker.pkg.dev/PROJECT/REPO/IMAGE:TAG"). This module runs a single container per revision. | `string` | n/a | yes |
| <a name="input_ingress"></a> [ingress](#input\_ingress) | Which traffic sources can reach the service. One of:<br/>- "INGRESS\_TRAFFIC\_ALL": any source, including the public internet (still subject to IAM invoker checks unless invoker\_members includes "allUsers").<br/>- "INGRESS\_TRAFFIC\_INTERNAL\_ONLY": only VPC-internal and Cloud-internal traffic.<br/>- "INGRESS\_TRAFFIC\_INTERNAL\_LOAD\_BALANCER": only traffic routed through an internal HTTP(S) load balancer.<br/><br/>Defaults to "INGRESS\_TRAFFIC\_ALL". This only controls network reachability - it<br/>does not grant access; see `invoker_members` for that. | `string` | `"INGRESS_TRAFFIC_ALL"` | no |
| <a name="input_invoker_members"></a> [invoker\_members](#input\_invoker\_members) | IAM members to grant `roles/run.invoker` on this service, e.g.<br/>`["serviceAccount:caller@project.iam.gserviceaccount.com"]` or `["allUsers"]`<br/>for a fully public service. Defaults to an empty list: by default this module<br/>creates no invoker binding at all, so the service stays reachable only by<br/>identities that already hold `roles/run.invoker` through some other means<br/>(e.g. a project-level grant). | `list(string)` | `[]` | no |
| <a name="input_labels"></a> [labels](#input\_labels) | Labels to apply to the Cloud Run service. | `map(string)` | `{}` | no |
| <a name="input_location"></a> [location](#input\_location) | Region the Cloud Run service runs in, e.g. "europe-west1". Cloud Run v2 services are regional, not zonal. | `string` | n/a | yes |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | ID of the GCP project where the Cloud Run service is created. | `string` | n/a | yes |
| <a name="input_resources"></a> [resources](#input\_resources) | Container CPU and memory allocation.<br/><br/>- `cpu`                (optional) CPU limit, as a Cloud Run quantity string. Defaults to `"1"`.<br/>- `memory`             (optional) Memory limit, as a Cloud Run quantity string. Defaults to `"512Mi"`.<br/>- `cpu_idle`           (optional) Whether CPU is only allocated during request processing (request-based billing). Defaults to `true`; set `false` for an always-allocated CPU instance (needed for background work between requests).<br/>- `startup_cpu_boost`  (optional) Temporarily boost CPU during container startup to reduce cold-start latency. Defaults to `false`. | <pre>object({<br/>    cpu               = optional(string, "1")<br/>    memory            = optional(string, "512Mi")<br/>    cpu_idle          = optional(bool, true)<br/>    startup_cpu_boost = optional(bool, false)<br/>  })</pre> | `{}` | no |
| <a name="input_scaling"></a> [scaling](#input\_scaling) | Autoscaling bounds for the service's revisions.<br/><br/>- `min_instance_count` (optional) Minimum number of instances kept warm. Defaults to `0` (scale to zero).<br/>- `max_instance_count` (optional) Maximum number of instances. Defaults to `100`. | <pre>object({<br/>    min_instance_count = optional(number, 0)<br/>    max_instance_count = optional(number, 100)<br/>  })</pre> | `{}` | no |
| <a name="input_secret_env_vars"></a> [secret\_env\_vars](#input\_secret\_env\_vars) | Environment variables sourced from Secret Manager, as name => { secret\_name, secret\_version }.<br/>Each entry only carries a Secret Manager secret *name* and *version string* - never the secret<br/>value itself - so Cloud Run resolves the real value at container start via<br/>`env.value_source.secret_key_ref`. The referenced secret (e.g. created by<br/>gcp-secret-manager-module) must already exist and grant the service's runtime<br/>service account `roles/secretmanager.secretAccessor`.<br/><br/>- `secret_name`    (required) Name of the secret in Secret Manager (same-project short name, or `projects/{project}/secrets/{name}` for a secret in another project).<br/>- `secret_version` (optional) Secret version to use. Defaults to `"latest"`. | <pre>map(object({<br/>    secret_name    = string<br/>    secret_version = optional(string, "latest")<br/>  }))</pre> | `{}` | no |
| <a name="input_service_account"></a> [service\_account](#input\_service\_account) | Email of the service account the container runs as. Defaults to null, which makes Cloud Run use the project's default compute service account - broadly privileged, so production services should pass a dedicated, minimally-scoped service account instead (e.g. from gcp-iam-module). | `string` | `null` | no |
| <a name="input_service_name"></a> [service\_name](#input\_service\_name) | Name of the Cloud Run v2 service. | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_latest_ready_revision"></a> [latest\_ready\_revision](#output\_latest\_ready\_revision) | Name of the most recent revision that became ready to serve traffic. |
| <a name="output_service_id"></a> [service\_id](#output\_service\_id) | Fully-qualified ID of the Cloud Run service. |
| <a name="output_service_name"></a> [service\_name](#output\_service\_name) | Name of the Cloud Run service. |
| <a name="output_uri"></a> [uri](#output\_uri) | HTTPS URL at which the Cloud Run service is reachable. |
<!-- END_TF_DOCS -->
