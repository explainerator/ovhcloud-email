# -----------------------------------------------------------------------------
# DNS record for Bichon web UI
# -----------------------------------------------------------------------------
# Creates a CNAME pointing the Bichon subdomain to the VPS hostname. Using a
# CNAME instead of an A record means DNS follows automatically if the VPS IP
# ever changes.
# Only created when bichon_dns_zone is set — skip if DNS is managed elsewhere.
# -----------------------------------------------------------------------------

resource "ovh_domain_zone_record" "bichon" {
  count     = var.bichon_dns_zone != null ? 1 : 0
  zone      = var.bichon_dns_zone
  subdomain = var.bichon_dns_subdomain
  fieldtype = "CNAME"
  ttl       = 300
  target    = "${ovh_vps.bichon.name}."
}
