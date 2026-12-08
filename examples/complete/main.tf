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
  service_name = "complete-api"
  location     = "europe-west1"
  image        = "europe-docker.pkg.dev/example-project/apps/complete-api:1.0.0"

  container_port  = 8080
  service_account = "complete-api-runtime@example-project.iam.gserviceaccount.com"

  env_vars = {
    LOG_LEVEL = "info"
    APP_ENV   = "production"
  }

  secret_env_vars = {
    DATABASE_URL = {
      secret_name    = "complete-api-database-url"
      secret_version = "latest"
    }
  }

  resources = {
    cpu               = "2"
    memory            = "1Gi"
    cpu_idle          = true
    startup_cpu_boost = true
  }

  scaling = {
    min_instance_count = 1
    max_instance_count = 10
  }

  ingress = "INGRESS_TRAFFIC_ALL"

  # Public, unauthenticated access - only safe because the service itself
  # authenticates requests at the application layer.
  invoker_members = ["allUsers"]

  labels = {
    environment = "production"
    team        = "platform"
  }
}
