# ===========================================================================
# Secrets — read from Infisical, never written to this repository.
# ===========================================================================
#
# `local.secrets` is the one place secret values enter this configuration.
# Values are read from Infisical at plan time and referenced by the service
# resources; this configuration never writes them back. No value is spelled out
# anywhere in this directory.
#
# When `var.seed_missing_secrets` is true, keys missing from Infisical fall back
# to an obvious placeholder so a fresh environment can be stood up first. Adding
# the real value to Infisical takes precedence on the next run, so nothing you
# set is ever overwritten.

data "infisical_secrets" "stack" {
  workspace_id = var.infisical_project_id
  env_slug     = var.infisical_env_slug
  folder_path  = var.infisical_folder_path
}

locals {
  # Raw values as they exist in Infisical right now.
  infisical_secrets = {
    for key, secret in data.infisical_secrets.stack.secrets : key => secret.value
  }

  # Every key the compose files reference. Keep in sync with the ${VAR}
  # references in the service files — a missing key fails plan instead of
  # deploying a container with an empty password.
  required_secret_keys = [
    # Bitwarden
    "ADMIN_TOKEN",
    # Ente
    "POSTGRES_USER",
    "POSTGRES_PASSWORD",
    "ENTE_JWT_SECRET",
    "ENTE_KEY_ENCRYPTION",
    "ENTE_KEY_HASH",
    "ENTE_S3_B2_EU_CEN_KEY",
    "ENTE_S3_B2_EU_CEN_SECRET",
    "ENTE_S3_B2_EU_CEN_ENDPOINT",
    "ENTE_S3_B2_EU_CEN_REGION",
    "ENTE_S3_B2_EU_CEN_BUCKET",
    "ENTE_INTERNAL_DISABLE_REGISTRATION",
  ]

  missing_secret_keys = [
    for key in local.required_secret_keys : key
    if !contains(keys(local.infisical_secrets), key)
  ]

  # Placeholder for keys that are absent from Infisical while seeding is on.
  # Deliberately obvious and never a valid secret, so it cannot be mistaken for
  # a real value.
  mock_secret_value = "SET_ME_IN_INFISICAL"

  # Effective values handed to the services: the Infisical value wins whenever
  # the key exists; a missing key falls back to the placeholder.
  secrets = {
    for key in local.required_secret_keys : key => (
      contains(keys(local.infisical_secrets), key)
      ? local.infisical_secrets[key]
      : local.mock_secret_value
    )
  }

  # Keys currently backed by the placeholder (non-empty only when seeding).
  mocked_secret_keys = var.seed_missing_secrets ? local.missing_secret_keys : []
}

# With seeding disabled, a missing key fails the plan with the full list rather
# than letting a container start with an unset variable. With seeding enabled,
# missing keys fall back to the placeholder instead of failing.
resource "terraform_data" "secret_keys_present" {
  lifecycle {
    precondition {
      condition     = length(local.missing_secret_keys) == 0 || var.seed_missing_secrets
      error_message = "Missing keys in Infisical (${var.infisical_env_slug}${var.infisical_folder_path}): ${join(", ", local.missing_secret_keys)}. Add them to Infisical, or set seed_missing_secrets = true to stand up with placeholders."
    }
  }
}
