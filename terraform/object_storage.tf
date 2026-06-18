# -----------------------------------------------------------------------------
# Object Storage for Bichon backups
# -----------------------------------------------------------------------------
# Creates an S3-compatible bucket on OVHcloud with a dedicated user and
# credentials. rclone on the VPS uses these to sync email archives nightly.
# -----------------------------------------------------------------------------

resource "ovh_cloud_project_user" "bichon_backup" {
  count        = var.enable_object_storage ? 1 : 0
  service_name = var.ovh_project_id
  role_name    = "objectstore_operator"
  description  = "Bichon email archiver backup user"
}

resource "ovh_cloud_project_user_s3_credential" "bichon_backup" {
  count      = var.enable_object_storage ? 1 : 0
  service_name = var.ovh_project_id
  user_id      = ovh_cloud_project_user.bichon_backup[0].id
}

resource "ovh_cloud_project_storage" "bichon_backup" {
  count        = var.enable_object_storage ? 1 : 0
  service_name = var.ovh_project_id
  region       = var.object_storage_region
  name         = var.object_storage_bucket_name
}

resource "ovh_cloud_project_user_s3_policy" "bichon_backup" {
  count        = var.enable_object_storage ? 1 : 0
  service_name = var.ovh_project_id
  user_id      = ovh_cloud_project_user.bichon_backup[0].id

  policy = jsonencode({
    Statement = [
      {
        Sid      = "BichonBackupFullAccess"
        Effect   = "Allow"
        Action   = ["s3:*"]
        Resource = [
          "arn:aws:s3:::${var.object_storage_bucket_name}",
          "arn:aws:s3:::${var.object_storage_bucket_name}/*"
        ]
      }
    ]
  })
}
