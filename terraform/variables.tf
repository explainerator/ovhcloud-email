# -----------------------------------------------------------------------------
# OVHcloud credentials
# -----------------------------------------------------------------------------

variable "ovh_endpoint" {
  description = "OVHcloud API endpoint (ovh-ca for Canada)"
  type        = string
  default     = "ovh-ca"
}

variable "ovh_application_key" {
  description = "OVHcloud API application key"
  type        = string
  sensitive   = true
}

variable "ovh_application_secret" {
  description = "OVHcloud API application secret"
  type        = string
  sensitive   = true
}

variable "ovh_consumer_key" {
  description = "OVHcloud API consumer key"
  type        = string
  sensitive   = true
}

variable "ovh_project_id" {
  description = "OVHcloud Public Cloud project ID (for Object Storage)"
  type        = string
}

# -----------------------------------------------------------------------------
# VPS ordering
# -----------------------------------------------------------------------------
# The plan block is ForceNew — changing plan_code would normally destroy and
# recreate the VPS. lifecycle { prevent_destroy = true } in vps.tf guards
# against this: the apply will fail instead of destroying.
#
# To find valid plan_code values, query the OVH catalog API:
#   GET /order/catalog/public/vps?ovhSubsidiary=CA
# To find valid datacenter values:
#   GET /vps/order/rule/datacenter
# -----------------------------------------------------------------------------

variable "vps_plan_code" {
  description = "OVHcloud VPS plan code (e.g. 'vps-comfort-4-8-160'). Query /order/catalog/public/vps for available plans."
  type        = string
}

variable "vps_plan_duration" {
  description = "Billing duration in ISO 8601 (P1M = 1 month)"
  type        = string
  default     = "P1M"
}

variable "vps_datacenter" {
  description = "OVHcloud datacenter for the VPS (e.g. 'BHS' for Beauharnois, Canada)"
  type        = string
  default     = "BHS"
}

variable "vps_os" {
  description = "Operating system for the VPS (e.g. 'Ubuntu 24.04')"
  type        = string
  default     = "Ubuntu 24.04"
}

variable "vps_display_name" {
  description = "Display name for the VPS in OVHcloud Manager"
  type        = string
  default     = "bichon-email-archiver"
}

# -----------------------------------------------------------------------------
# VPS SSH connection (set after VPS is delivered and SSH key is added)
# -----------------------------------------------------------------------------

variable "vps_user" {
  description = "SSH user on the VPS"
  type        = string
  default     = "ubuntu"
}

variable "ssh_private_key_path" {
  description = "Path to SSH private key file for VPS access"
  type        = string
  default     = null
}

variable "ssh_private_key" {
  description = "SSH private key content (alternative to ssh_private_key_path)"
  type        = string
  default     = null
  sensitive   = true
}

variable "enable_provisioning" {
  description = "Enable SSH provisioners (Docker, Bichon, Caddy, backups). Set to false for first apply when VPS has no SSH key yet."
  type        = bool
  default     = false
}

# -----------------------------------------------------------------------------
# Bichon deployment
# -----------------------------------------------------------------------------

variable "bichon_deploy_path" {
  description = "Directory on the VPS where Bichon is deployed"
  type        = string
  default     = "/home/ubuntu/bichon"
}

variable "bichon_domain" {
  description = "Domain for Bichon web UI with HTTPS via Caddy (e.g. bichon.kenduck.ca)"
  type        = string
}

# -----------------------------------------------------------------------------
# DNS
# -----------------------------------------------------------------------------

variable "bichon_dns_zone" {
  description = "OVHcloud DNS zone for the Bichon CNAME record (e.g. kenduck.ca). Set to null to skip DNS."
  type        = string
  default     = null
}

variable "bichon_dns_subdomain" {
  description = "Subdomain for the Bichon CNAME record (e.g. 'bichon' for bichon.kenduck.ca)"
  type        = string
  default     = "bichon"
}

# -----------------------------------------------------------------------------
# Object Storage (for Bichon backups)
# -----------------------------------------------------------------------------

variable "enable_object_storage" {
  description = "Create an OVHcloud S3 bucket for Bichon backups"
  type        = bool
  default     = true
}

variable "object_storage_region" {
  description = "OVHcloud region for the backup bucket"
  type        = string
  default     = "BHS"
}

variable "object_storage_bucket_name" {
  description = "Name of the S3 bucket for Bichon backups"
  type        = string
  default     = "bichon-email-backup"
}

# -----------------------------------------------------------------------------
# Backup schedule
# -----------------------------------------------------------------------------

variable "backup_cron_schedule" {
  description = "Cron expression for the Bichon backup job"
  type        = string
  default     = "0 2 * * *"
}

# -----------------------------------------------------------------------------
# Firewall
# -----------------------------------------------------------------------------

variable "enable_firewall" {
  description = "Configure UFW firewall on the VPS (SSH + HTTPS only)"
  type        = bool
  default     = true
}
