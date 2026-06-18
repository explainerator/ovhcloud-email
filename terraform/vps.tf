# -----------------------------------------------------------------------------
# Bare Metal VPS — ordered and protected by Terraform
# -----------------------------------------------------------------------------
# lifecycle { prevent_destroy = true } ensures Terraform will NEVER delete this
# VPS. Any plan that would destroy it (including plan_code changes, which are
# ForceNew) will fail with an error instead.
#
# Deployment flow:
#   1. First apply (enable_provisioning = false):
#      - VPS is ordered and delivered by OVHcloud
#      - OVHcloud sends root/admin password by email
#   2. SSH into VPS with the emailed password, add your SSH public key
#   3. Second apply (enable_provisioning = true, ssh_private_key_path set):
#      - SSH provisioners install Docker, Caddy, Bichon, rclone, backups
# -----------------------------------------------------------------------------

data "ovh_me" "account" {}

resource "ovh_vps" "bichon" {
  display_name   = var.vps_display_name
  ovh_subsidiary = data.ovh_me.account.ovh_subsidiary

  plan {
    duration     = var.vps_plan_duration
    plan_code    = var.vps_plan_code
    pricing_mode = "default"

    configuration {
      label = "vps_datacenter"
      value = var.vps_datacenter
    }

    configuration {
      label = "vps_os"
      value = var.vps_os
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}
