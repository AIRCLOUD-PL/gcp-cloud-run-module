output "service_id" {
  description = "Fully-qualified ID of the Cloud Run service."
  value       = google_cloud_run_v2_service.this.id
}

output "service_name" {
  description = "Name of the Cloud Run service."
  value       = google_cloud_run_v2_service.this.name
}

output "uri" {
  description = "HTTPS URL at which the Cloud Run service is reachable."
  value       = google_cloud_run_v2_service.this.uri
}

output "latest_ready_revision" {
  description = "Name of the most recent revision that became ready to serve traffic."
  value       = google_cloud_run_v2_service.this.latest_ready_revision
}
