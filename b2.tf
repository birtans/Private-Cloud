locals {
  b2_endpoint = "https://s3.${var.b2_bucket_region}.backblazeb2.com"
}

resource "b2_bucket" "ente" {
  bucket_name = var.b2_bucket_name
  bucket_type = "allPrivate"
}
