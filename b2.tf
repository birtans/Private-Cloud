# ===========================================================================
# Backblaze B2 — optional backup bucket.
# ===========================================================================
#
# Opt-in via manage_b2_bucket. Leaving it false (the default) means Terraform
# does not touch the bucket at all, so a plan against an existing bucket does
# not try to create a duplicate.

resource "b2_bucket" "backup" {
  count = var.manage_b2_bucket ? 1 : 0

  bucket_name = var.b2_bucket_name
  bucket_type = var.b2_bucket_type

  default_server_side_encryption {
    algorithm = "AES256"
    mode      = "SSE-B2"
  }
}
