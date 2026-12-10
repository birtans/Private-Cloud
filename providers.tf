# ===========================================================================
# Coolify — manages the services themselves (compose, domains, flags).
# ===========================================================================
#
# Credentials come from the environment, never from this file:
#
#   export COOLIFY_TOKEN="<token with read:sensitive>"
#
# The endpoint is not sensitive and is spelled out here so the repo is
# self-documenting.

provider "coolify" {
  endpoint = var.coolify_endpoint
  token    = var.coolify_token
}

# ===========================================================================
# Infisical — the source of truth for secret VALUES.
# ===========================================================================
#
# Terraform reads secrets from Infisical at plan/apply time and writes them to
# Coolify. No secret ever appears in this repository.
#
#   export INFISICAL_UNIVERSAL_AUTH_CLIENT_ID="<machine identity id>"
#   export INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET="<machine identity secret>"
#
# The machine identity needs read access to the project/environment below.
# It is safe to commit the client ID; the secret stays in the environment.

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
# Backblaze B2 — bucket definitions only.
# ===========================================================================
#
#   export B2_APPLICATION_KEY_ID="<key id>"
#   export B2_APPLICATION_KEY="<key>"
#
# Keys appear here as credential *references* (variable names), never values.
# The values live in Infisical like every other secret.

provider "b2" {}
