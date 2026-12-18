locals {
  b2_endpoint = "https://s3.${var.b2_bucket_region}.backblazeb2.com"
}

resource "b2_bucket" "ente" {
  bucket_name = var.b2_bucket_name
  bucket_type = "allPrivate"

  cors_rules {
    cors_rule_name     = local.b2_cors_rule.cors_rule_name
    allowed_origins    = local.b2_cors_rule.allowed_origins
    allowed_headers    = local.b2_cors_rule.allowed_headers
    allowed_operations = local.b2_cors_rule.allowed_operations
    expose_headers     = local.b2_cors_rule.expose_headers
    max_age_seconds    = local.b2_cors_rule.max_age_seconds
  }
}

# ---------------------------------------------------------------------------
# Ente's web clients upload and download directly from B2, so the bucket's
# CORS rules must allow the Photos and Locker browser origins.
# ---------------------------------------------------------------------------

locals {
  # Host of the LAN direct-access endpoint, e.g. http://192.168.1.50 from
  # http://192.168.1.50:3001. Empty when ente_api_origin is not set.
  b2_lan_host = var.ente_api_origin != "" ? regex("^(https?://[^:/]+)", var.ente_api_origin)[0] : ""

  # Browser origins that call the bucket directly: the photos/locker domains,
  # plus the LAN direct-access UI ports (photos 3002, locker 3003) when
  # enable_direct_ports is on. Overridable per deployment.
  b2_cors_origins = length(var.b2_cors_allowed_origins) > 0 ? var.b2_cors_allowed_origins : concat(
    [var.photos_domain, var.locker_domain],
    var.enable_direct_ports && local.b2_lan_host != ""
    ? [for port in [3002, 3003] : "${local.b2_lan_host}:${port}"]
    : [],
  )

  # One rule covering the four S3 operations Ente's browser client uses.
  # B2 requires maxAgeSeconds and at least one operation per rule.
  b2_cors_rule = {
    cors_rule_name     = "ente-photos-web"
    allowed_origins    = local.b2_cors_origins
    allowed_headers    = ["*"]
    allowed_operations = ["s3_head", "s3_put", "s3_delete", "s3_get"]
    expose_headers     = ["etag"]
    max_age_seconds    = 3000
  }
}
