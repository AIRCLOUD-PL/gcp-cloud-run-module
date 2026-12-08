terraform {
  required_version = ">= 1.5.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

provider "google" {
  project = "example-project"
  region  = "europe-west1"
}

module "this" {
  source = "../../"

  project_id   = "example-project"
  service_name = "basic-api"
  location     = "europe-west1"
  image        = "europe-docker.pkg.dev/example-project/apps/basic-api:1.0.0"

  env_vars = {
    LOG_LEVEL = "info"
  }
}
