# -----------------------------------------------------------------------------
# Outputs
# -----------------------------------------------------------------------------

# VPS

output "vps_name" {
  description = "VPS hostname (e.g. vps-xxxxx.vps.ovh.ca)"
  value       = ovh_vps.bichon.name
}

output "vps_service_name" {
  description = "VPS service name (for OVH API calls)"
  value       = ovh_vps.bichon.service_name
}

output "vps_state" {
  description = "VPS state (running, stopped, etc.)"
  value       = ovh_vps.bichon.state
}

output "vps_model" {
  description = "VPS model details (CPU, RAM, disk)"
  value       = ovh_vps.bichon.model
}

# Bichon

output "bichon_url" {
  description = "Bichon web UI URL"
  value       = "https://${var.bichon_domain}"
}

# Object Storage (for manual rclone troubleshooting)

output "s3_endpoint" {
  description = "OVHcloud S3 endpoint for backups"
  value       = var.enable_object_storage ? "https://s3.${var.object_storage_region}.perf.cloud.ovh.net" : null
}

output "s3_bucket_name" {
  description = "S3 bucket name for Bichon backups"
  value       = var.enable_object_storage ? var.object_storage_bucket_name : null
}

output "s3_access_key" {
  description = "S3 access key for Bichon backup user"
  value       = var.enable_object_storage ? ovh_cloud_project_user_s3_credential.bichon_backup[0].access_key_id : null
  sensitive   = true
}

output "s3_secret_key" {
  description = "S3 secret key for Bichon backup user"
  value       = var.enable_object_storage ? ovh_cloud_project_user_s3_credential.bichon_backup[0].secret_access_key : null
  sensitive   = true
}
