# ===========================================================================
# Coolify — services + the Infisical secret-manager integration.
#
# The API token comes from terraform.tfvars (var.coolify_token); this repo
# never contains it. Use a read+write+delete token that is NOT scoped to
# projects/resources — instance-level endpoints (integration tokens) reject
# scoped tokens with a 403.
# ===========================================================================

provider "coolify" {
  endpoint = var.coolify_endpoint
  token    = var.coolify_token
}

# ===========================================================================
# Infisical — secret source of truth.
#
# The provider authenticates with the BOOTSTRAP machine identity (client
# id/secret from terraform.tfvars), which is created manually once (see
# README, step 2). Everything else in Infisical (projects, environments,
# access grants, secrets) is managed by this configuration.
# ===========================================================================

provider "infisical" {
  host = var.infisical_host

  auth = {
    universal = {
      client_id     = var.infisical_client_id
      client_secret = var.infisical_client_secret
    }
  }
}

# ===========================================================================
# Backblaze B2 — buckets and bucket-scoped application keys.
#
# The root key pair comes from terraform.tfvars (var.b2_key_id /
# var.b2_application_key). It is a long-lived provider credential — use a
# dedicated application key with the capabilities bucket/key management
# needs; never the master key.
# ===========================================================================

provider "b2" {
  application_key_id = var.b2_key_id
  application_key    = var.b2_application_key
}

# ===========================================================================
# Random — generates the secret values that are missing from Infisical.
# ===========================================================================

provider "random" {}
