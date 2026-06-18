#!/bin/bash
# Bichon backup to OVHcloud Object Storage via rclone
# Deployed and scheduled by Terraform. Run via cron (e.g. nightly at 2am).
#
# Backs up email data and config/metadata. The search index (/envelope) is
# NOT backed up — Bichon can rebuild it from email data if needed.

set -euo pipefail

LOG="/var/log/bichon-backup.log"
DEPLOY_DIR="${BICHON_DEPLOY_PATH:-/home/ubuntu/bichon}"
REMOTE="${RCLONE_REMOTE:-ovhcloud-s3}"
BUCKET="${RCLONE_BUCKET:-bichon-backup}"

log() {
  echo "$(date '+%Y-%m-%d %H:%M:%S'): $1" >> "$LOG"
}

log "Starting Bichon backup"

# Sync email data (critical)
rclone sync "$DEPLOY_DIR/bichon-eml" "$REMOTE:$BUCKET/eml/" \
  --log-file="$LOG" \
  --log-level INFO

# Sync config and metadata
rclone sync "$DEPLOY_DIR/bichon-data" "$REMOTE:$BUCKET/data/" \
  --log-file="$LOG" \
  --log-level INFO

log "Backup complete"
