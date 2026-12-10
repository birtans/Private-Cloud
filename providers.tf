# ===========================================================================
# Coolify — services + the Infisical secret-manager integration.
#
# Credentials come from the environment, never from this file:
#
#   export COOLIFY_TOKEN="<token with read+write, NOT scoped to
#                          projects/resources — integration tokens live at
#                          instance level and scoped tokens get 403>"
# ===========================================================================

provider "coolify" {
  endpoint = var.coolify_endpoint
  token    = var.coolify_token
}

# ===========================================================================
# Infisical — secret source of truth.
#
# The provider authenticates with the BOOTSTRAP machine identity, which is
# created manually once (see README, step 2). Everything else in Infisical
# (projects, environments, the Coolify reader identity, secrets) is managed
# by this configuration.
#
#   export INFISICAL_UNIVERSAL_AUTH_CLIENT_ID="<bootstrap identity client id>"
#   export INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET="***"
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
#   export B2_APPLICATION_KEY_ID="<root bootstrap application key id>"
#   export B2_APPLICATION_KEY="***"
#
# The root key is a long-lived provider credential. Use a dedicated
# application key with the capabilities bucket/key management needs; never
# the master key.
# ===========================================================================

provider "b2" {}

# ===========================================================================
# Random — generates the secret values that are missing from Infisical.
# ===========================================================================

provider "random" {}
