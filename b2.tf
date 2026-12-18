locals {
  b2_endpoint = "https://s3.${var.b2_bucket_region}.backblazeb2.com"
}

resource "b2_bucket" "ente" {
  bucket_name = var.b2_bucket_name
  bucket_type = "allPrivate"
}

# ---------------------------------------------------------------------------
# B2 bucket CORS — required for browser-direct uploads/downloads
#
# Ente's web clients talk to the bucket directly from the browser (museum
# only presigns), so without bucket CORS rules every request fails preflight
# ("CORS is not enabled for this bucket"). The backblaze/b2 provider cannot
# manage bucket CORS, so this calls the B2 API directly:
#
#   1. data.http.b2_authorize — master-key auth, issues a short-lived token.
#      Read-only; safe to run at plan time.
#   2. terraform_data.b2_cors — apply-time local-exec POSTs b2_update_bucket
#      with the rules below. Idempotent: re-runs only when the bucket or the
#      rule set changes. B2 replaces the bucket's whole CORS rule set on
#      every update.
#
# The short-lived token rides in the local-exec command line; it expires
# within a day and the master key it derives from already lives in
# terraform.tfvars on the same machine.
# ---------------------------------------------------------------------------

locals {
  # Decoded b2_authorize_account response: apiUrl + short-lived token.
  b2_auth = jsondecode(data.http.b2_authorize.response_body)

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
    corsRuleName      = "ente-photos-web"
    allowedOrigins    = local.b2_cors_origins
    allowedHeaders    = ["*"]
    allowedOperations = ["S3 Get Object", "S3 Put Object", "S3 Head Object", "S3 Delete Object"]
    exposeHeaders     = ["ETag"]
    maxAgeSeconds     = 3000
  }

  b2_cors_update_body = jsonencode({
    bucketId   = b2_bucket.ente.bucket_id
    bucketName = var.b2_bucket_name
    bucketType = "allPrivate"
    corsRules  = [local.b2_cors_rule]
  })
}

data "http" "b2_authorize" {
  method = "POST"
  url    = "https://api.backblazeb2.com/b2api/v2/b2_authorize_account"

  request_headers = {
    # Master-key basic auth; the key variable is sensitive, so this header is.
    Authorization = "Basic ${base64encode("${var.b2_key_id}:${var.b2_application_key}")}"
  }
}

resource "terraform_data" "b2_cors" {
  triggers_replace = [
    b2_bucket.ente.bucket_id,
    local.b2_cors_update_body,
  ]

  provisioner "local-exec" {
    command = <<-EOT
      set -euo pipefail
      response=$(curl -sfS -X POST \
        "${local.b2_auth.apiUrl}/b2api/v2/b2_update_bucket" \
        -H "Authorization: ${sensitive(local.b2_auth.authorizationToken)}" \
        -H "Content-Type: application/json" \
        -d '${local.b2_cors_update_body}')
      if ! printf '%s' "$response" | grep -q '"bucketId"'; then
        echo "B2 CORS update failed: $response" >&2
        exit 1
      fi
    EOT
  }
}
