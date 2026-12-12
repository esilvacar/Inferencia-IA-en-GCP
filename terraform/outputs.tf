output "gateway_url" {
  description = "URL que se configuraría en Jira."
  value       = "https://${google_api_gateway_gateway.main.default_hostname}/webhook"
}

output "api_key_id" {
  description = "Identificador de la API key; no muestra su valor secreto."
  value       = google_apikeys_key.jira.uid
}

output "receiver_service" {
  value = google_cloud_run_v2_service.receiver.name
}

output "inference_service" {
  value = google_cloud_run_v2_service.inference.name
}

output "results_bucket" {
  value = google_storage_bucket.results.name
}
