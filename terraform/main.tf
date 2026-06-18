# -----------------------------------------------------------------------------
# Bichon email archiver — VPS software deployment
# -----------------------------------------------------------------------------
# All resources here are gated by enable_provisioning. Set to false for the
# first apply (VPS creation only), then true after SSH access is configured.
#
# Deployment chain:
#   firewall → docker_install → transfer_files → caddy → docker_start
#   (+ rclone_install → rclone_config → backup_cron)
# -----------------------------------------------------------------------------

locals {
  vps_hostname = ovh_vps.bichon.name
  ssh_private_key = (
    var.ssh_private_key != null
    ? var.ssh_private_key
    : (var.ssh_private_key_path != null ? file(var.ssh_private_key_path) : null)
  )
}

# -----------------------------------------------------------------------------
# Firewall (UFW)
# -----------------------------------------------------------------------------

resource "null_resource" "firewall" {
  count = var.enable_provisioning && var.enable_firewall ? 1 : 0

  triggers = {
    vps_host = local.vps_hostname
    config   = "v1_bichon_ssh_https"
  }

  connection {
    type        = "ssh"
    host        = local.vps_hostname
    user        = var.vps_user
    private_key = local.ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "command -v ufw >/dev/null 2>&1 || (sudo apt-get update && sudo apt-get install -y ufw)",
      "sudo ufw allow 22/tcp || true",
      "sudo ufw allow 443/tcp || true",
      "sudo ufw deny 15630/tcp || true",
      "sudo ufw delete allow 80/tcp 2>/dev/null || true",
      "sudo ufw delete allow 80 2>/dev/null || true",
      "sudo ufw status | grep -q 'Status: active' || echo y | sudo ufw enable || true"
    ]
  }
}

# -----------------------------------------------------------------------------
# Docker installation
# -----------------------------------------------------------------------------

resource "null_resource" "docker_install" {
  count = var.enable_provisioning ? 1 : 0

  triggers = {
    vps_host = local.vps_hostname
  }

  connection {
    type        = "ssh"
    host        = local.vps_hostname
    user        = var.vps_user
    private_key = local.ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "command -v docker >/dev/null 2>&1 || (curl -fsSL https://get.docker.com -o /tmp/get-docker.sh && sudo sh /tmp/get-docker.sh && rm /tmp/get-docker.sh)",
      "sudo usermod -aG docker ${var.vps_user} || true",
      "mkdir -p ${var.bichon_deploy_path}"
    ]
  }

  depends_on = [null_resource.firewall]
}

# -----------------------------------------------------------------------------
# Transfer Bichon files
# -----------------------------------------------------------------------------

resource "null_resource" "transfer_files" {
  count = var.enable_provisioning ? 1 : 0

  triggers = {
    docker_compose_hash = filemd5("${path.module}/files/docker-compose.yml")
    backup_script_hash  = filemd5("${path.module}/files/backup_bichon.sh")
    vps_host            = local.vps_hostname
  }

  connection {
    type        = "ssh"
    host        = local.vps_hostname
    user        = var.vps_user
    private_key = local.ssh_private_key
  }

  provisioner "file" {
    source      = "${path.module}/files/docker-compose.yml"
    destination = "${var.bichon_deploy_path}/docker-compose.yml"
  }

  provisioner "file" {
    source      = "${path.module}/files/backup_bichon.sh"
    destination = "${var.bichon_deploy_path}/backup_bichon.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x ${var.bichon_deploy_path}/backup_bichon.sh",
      "mkdir -p ${var.bichon_deploy_path}/bichon-data ${var.bichon_deploy_path}/bichon-envelope ${var.bichon_deploy_path}/bichon-eml",
      "sudo chown -R 1000:1000 ${var.bichon_deploy_path}/bichon-data ${var.bichon_deploy_path}/bichon-envelope ${var.bichon_deploy_path}/bichon-eml"
    ]
  }

  depends_on = [null_resource.docker_install]
}

# -----------------------------------------------------------------------------
# Caddy reverse proxy (HTTPS for Bichon web UI)
# -----------------------------------------------------------------------------

resource "null_resource" "caddy" {
  count = var.enable_provisioning ? 1 : 0

  triggers = {
    bichon_domain  = var.bichon_domain
    vps_host       = local.vps_hostname
    config_version = "v1_bichon"
  }

  connection {
    type        = "ssh"
    host        = local.vps_hostname
    user        = var.vps_user
    private_key = local.ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "command -v caddy >/dev/null 2>&1 || (curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg && curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | sudo tee /etc/apt/sources.list.d/caddy-stable.list && sudo apt-get update && sudo apt-get install -y caddy)",

      <<-EOT
      sudo tee /etc/caddy/Caddyfile > /dev/null <<'EOF'
      # Bichon email archiver (HTTPS via Let's Encrypt)
      ${var.bichon_domain} {
          reverse_proxy localhost:15630
      }
      EOF
      EOT
      ,

      "sudo caddy validate --config /etc/caddy/Caddyfile",
      "sudo systemctl reload caddy || sudo systemctl restart caddy"
    ]
  }

  depends_on = [null_resource.transfer_files]
}

# -----------------------------------------------------------------------------
# Start Bichon
# -----------------------------------------------------------------------------

resource "null_resource" "docker_start" {
  count = var.enable_provisioning ? 1 : 0

  triggers = {
    docker_compose_hash = filemd5("${path.module}/files/docker-compose.yml")
    vps_host            = local.vps_hostname
  }

  connection {
    type        = "ssh"
    host        = local.vps_hostname
    user        = var.vps_user
    private_key = local.ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "cd ${var.bichon_deploy_path} && docker compose pull",
      "cd ${var.bichon_deploy_path} && docker compose up -d --remove-orphans",
      "sleep 5",
      "cd ${var.bichon_deploy_path} && docker compose ps"
    ]
  }

  depends_on = [null_resource.caddy, null_resource.transfer_files]
}

# -----------------------------------------------------------------------------
# rclone installation and backup cron
# -----------------------------------------------------------------------------

resource "null_resource" "rclone_install" {
  count = var.enable_provisioning && var.enable_object_storage ? 1 : 0

  triggers = {
    vps_host = local.vps_hostname
  }

  connection {
    type        = "ssh"
    host        = local.vps_hostname
    user        = var.vps_user
    private_key = local.ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "command -v rclone >/dev/null 2>&1 || (curl -fsSL https://rclone.org/install.sh | sudo bash)"
    ]
  }

  depends_on = [null_resource.docker_install]
}

resource "null_resource" "rclone_config" {
  count = var.enable_provisioning && var.enable_object_storage ? 1 : 0

  triggers = {
    vps_host    = local.vps_hostname
    s3_endpoint = "https://s3.${var.object_storage_region}.perf.cloud.ovh.net"
    access_key  = ovh_cloud_project_user_s3_credential.bichon_backup[0].access_key_id
  }

  connection {
    type        = "ssh"
    host        = local.vps_hostname
    user        = var.vps_user
    private_key = local.ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "mkdir -p ~/.config/rclone",
      <<-EOT
      cat > ~/.config/rclone/rclone.conf <<'RCLONEEOF'
      [ovhcloud-s3]
      type = s3
      provider = Other
      env_auth = false
      access_key_id = ${ovh_cloud_project_user_s3_credential.bichon_backup[0].access_key_id}
      secret_access_key = ${ovh_cloud_project_user_s3_credential.bichon_backup[0].secret_access_key}
      endpoint = https://s3.${var.object_storage_region}.perf.cloud.ovh.net
      acl = private
      RCLONEEOF
      EOT
    ]
  }

  depends_on = [
    null_resource.rclone_install,
    ovh_cloud_project_user_s3_credential.bichon_backup
  ]
}

resource "null_resource" "backup_cron" {
  count = var.enable_provisioning && var.enable_object_storage ? 1 : 0

  triggers = {
    vps_host      = local.vps_hostname
    cron_schedule = var.backup_cron_schedule
    backup_hash   = filemd5("${path.module}/files/backup_bichon.sh")
    bucket_name   = var.object_storage_bucket_name
    deploy_path   = var.bichon_deploy_path
  }

  connection {
    type        = "ssh"
    host        = local.vps_hostname
    user        = var.vps_user
    private_key = local.ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "sudo touch /var/log/bichon-backup.log && sudo chown ${var.vps_user}:${var.vps_user} /var/log/bichon-backup.log",
      "crontab -l 2>/dev/null | grep -v 'backup_bichon.sh' | crontab - || true",
      "(crontab -l 2>/dev/null; echo '${var.backup_cron_schedule} BICHON_DEPLOY_PATH=${var.bichon_deploy_path} RCLONE_BUCKET=${var.object_storage_bucket_name} ${var.bichon_deploy_path}/backup_bichon.sh') | crontab -"
    ]
  }

  depends_on = [null_resource.rclone_config, null_resource.transfer_files]
}

# -----------------------------------------------------------------------------
# Cleanup on destroy — stops containers only, never touches the VPS itself
# -----------------------------------------------------------------------------

resource "null_resource" "cleanup" {
  count = var.enable_provisioning ? 1 : 0

  triggers = {
    vps_host             = local.vps_hostname
    vps_user             = var.vps_user
    ssh_private_key      = var.ssh_private_key
    ssh_private_key_path = var.ssh_private_key_path
    deploy_path          = var.bichon_deploy_path
  }

  provisioner "remote-exec" {
    when = destroy
    inline = [
      "cd ${self.triggers.deploy_path} && docker compose down --remove-orphans || true"
    ]

    connection {
      type        = "ssh"
      host        = self.triggers.vps_host
      user        = self.triggers.vps_user
      private_key = self.triggers.ssh_private_key != null ? self.triggers.ssh_private_key : (self.triggers.ssh_private_key_path != null ? file(self.triggers.ssh_private_key_path) : null)
    }
  }
}
