# ===========================================================================
# Backblaze B2 — the bucket Ente uploads photos to.
# ===========================================================================
#
# The bucket-scoped application key that Ente authenticates with is created
# in secrets.tf — but only when the corresponding Infisical secrets are
# missing, so re-running never rotates a key that is already in use.

locals {
  b2_endpoint = "https://s3.${var.b2_bucket_region}.backblazeb2.com"
}

resource "b2_bucket" "ente" {
  bucket_name = var.b2_bucket_name
  bucket_type = "allPrivate"
}
