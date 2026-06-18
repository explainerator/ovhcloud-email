# -----------------------------------------------------------------------------
# OVHcloud provider for email infrastructure
# -----------------------------------------------------------------------------
# This Terraform root manages Bichon email archiver deployment and supporting
# infrastructure (DNS, object storage for backups). The VPS itself is a Bare
# Metal Cloud VPS ordered through the OVHcloud Control Panel — Terraform does
# NOT manage VPS lifecycle (create/destroy) to avoid accidental deletion
# (monthly billing minimum).
# -----------------------------------------------------------------------------

terraform {
  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = "~> 2.0"
    }
  }
}

provider "ovh" {
  endpoint           = var.ovh_endpoint
  application_key    = var.ovh_application_key
  application_secret = var.ovh_application_secret
  consumer_key       = var.ovh_consumer_key
}
