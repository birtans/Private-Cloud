# ===========================================================================
# Secrets — generated once, stored in Infisical, preserved forever.
# ===========================================================================
#
# Pattern per secret key:
#
#   1. Read the project's existing secrets (data source).
#   2. Key already exists (you put it there, or a previous run made it)?
#      → nothing is created and nothing is ever overwritten. Values you set
#        by hand are sacred; this stack only fills gaps.
#   3. Key missing? → generate a value and write it through `value_wo`
#      (write-only), so the Infisical resource does not keep a second copy
#      of the value in state.
#
# What DOES remain in state (provider limitations, verified 2026-12-10):
#   - random_bytes / random_password results for the generated values,
#   - b2_application_key.application_key (B2 provider has no write-only),
#   - the Coolify reader identity's client secret (Infisical provider has
#     none for it),
#   - coolify_integration_token.token (Coolify provider has none).
# Protect the state file accordingly; move it to an encrypted remote backend
# when you set one up.
#
# The Ente values replicate Ente's official generator
# (server/tools/gen-random-keys): key.encryption = 32 random bytes std-base64,
# key.hash = 64 random bytes std-base64, jwt.secret = 32 random bytes
# URL-safe base64. random_bytes.result is standard base64, so the first two
# map 1:1; the JWT secret is converted with replace().

data "infisical_secrets" "ente" {
  workspace_id = infisical_project.ente.id
  env_slug     = var.infisical_env_slug
  folder_path  = "/"
}

data "infisical_secrets" "bitwarden" {
  workspace_id = infisical_project.bitwarden.id
  env_slug     = var.infisical_env_slug
  folder_path  = "/"
}

locals {
  ente_existing      = keys(data.infisical_secrets.ente.secrets)
  bitwarden_existing = keys(data.infisical_secrets.bitwarden.secrets)

  ente_secret_keys = [
    "POSTGRES_PASSWORD",
    "ENTE_JWT_SECRET",
    "ENTE_KEY_ENCRYPTION",
    "ENTE_KEY_HASH",
    "ENTE_S3_B2_EU_CEN_KEY",
    "ENTE_S3_B2_EU_CEN_SECRET",
  ]

  bitwarden_secret_keys = [
    "ADMIN_TOKEN",
  ]

  ente_missing = [
    for k in local.ente_secret_keys : k
    if !contains(local.ente_existing, k)
  ]

  bitwarden_missing = [
    for k in local.bitwarden_secret_keys : k
    if !contains(local.bitwarden_existing, k)
  ]

  # The B2 key pair is treated as a unit: if either half is missing, a new
  # bucket-scoped application key is created and the missing half(s) are
  # written from it. If you add one half by hand, add the other too.
  ente_b2_missing = (
    contains(local.ente_missing, "ENTE_S3_B2_EU_CEN_KEY") ||
    contains(local.ente_missing, "ENTE_S3_B2_EU_CEN_SECRET")
  )
}

# ---------------------------------------------------------------------------
# Bucket-scoped B2 application key for Ente (only when missing)
# ---------------------------------------------------------------------------

resource "b2_application_key" "ente" {
  count = local.ente_b2_missing ? 1 : 0

  key_name     = "ente-photos"
  bucket_id    = b2_bucket.ente.id
  capabilities = ["listFiles", "readFiles", "writeFiles", "deleteFiles"]
}

# ---------------------------------------------------------------------------
# Generated values (only for missing keys)
# ---------------------------------------------------------------------------

resource "random_bytes" "ente_key_encryption" {
  count  = contains(local.ente_missing, "ENTE_KEY_ENCRYPTION") ? 1 : 0
  length = 32
}

resource "random_bytes" "ente_key_hash" {
  count  = contains(local.ente_missing, "ENTE_KEY_HASH") ? 1 : 0
  length = 64
}

resource "random_bytes" "ente_jwt" {
  count  = contains(local.ente_missing, "ENTE_JWT_SECRET") ? 1 : 0
  length = 32
}

locals {
  # random_bytes.result is standard base64 (A–Z a–z 0–9 + / =).
  # Go's base64.URLEncoding uses the same shape with - and _ (padding kept),
  # so a direct character swap produces the exact expected encoding.
  ente_jwt_secret = try(
    replace(replace(random_bytes.ente_jwt[0].base64, "+", "-"), "/", "_"),
    null,
  )
}

resource "random_password" "ente_db_password" {
  count   = contains(local.ente_missing, "POSTGRES_PASSWORD") ? 1 : 0
  length  = 32
  special = false # keep it URL/shell-safe; postgres and Ente both accept it
}

resource "random_password" "bitwarden_admin_token" {
  count   = contains(local.bitwarden_missing, "ADMIN_TOKEN") ? 1 : 0
  length  = 64
  special = false
}

# ---------------------------------------------------------------------------
# Secrets written to Infisical (write-only; never duplicated in state)
# ---------------------------------------------------------------------------

resource "infisical_secret" "ente_postgres_password" {
  count = contains(local.ente_missing, "POSTGRES_PASSWORD") ? 1 : 0

  workspace_id = infisical_project.ente.id
  env_slug     = var.infisical_env_slug
  folder_path  = "/"
  name         = "POSTGRES_PASSWORD"
  value_wo     = random_password.ente_db_password[0].result
  # Bump to force a re-write later (value_wo cannot be diffed against state).
  value_wo_version = 1
}

resource "infisical_secret" "ente_jwt_secret" {
  count = contains(local.ente_missing, "ENTE_JWT_SECRET") ? 1 : 0

  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_JWT_SECRET"
  value_wo         = local.ente_jwt_secret
  value_wo_version = 1
}

resource "infisical_secret" "ente_key_encryption" {
  count = contains(local.ente_missing, "ENTE_KEY_ENCRYPTION") ? 1 : 0

  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_KEY_ENCRYPTION"
  value_wo         = random_bytes.ente_key_encryption[0].base64
  value_wo_version = 1
}

resource "infisical_secret" "ente_key_hash" {
  count = contains(local.ente_missing, "ENTE_KEY_HASH") ? 1 : 0

  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_KEY_HASH"
  value_wo         = random_bytes.ente_key_hash[0].base64
  value_wo_version = 1
}

resource "infisical_secret" "ente_b2_key" {
  count = contains(local.ente_missing, "ENTE_S3_B2_EU_CEN_KEY") ? 1 : 0

  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_S3_B2_EU_CEN_KEY"
  value_wo         = b2_application_key.ente[0].application_key
  value_wo_version = 1
}

resource "infisical_secret" "ente_b2_secret" {
  count = contains(local.ente_missing, "ENTE_S3_B2_EU_CEN_SECRET") ? 1 : 0

  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_S3_B2_EU_CEN_SECRET"
  value_wo         = b2_application_key.ente[0].application_key
  value_wo_version = 1
}

resource "infisical_secret" "bitwarden_admin_token" {
  count = contains(local.bitwarden_missing, "ADMIN_TOKEN") ? 1 : 0

  workspace_id     = infisical_project.bitwarden.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ADMIN_TOKEN"
  value_wo         = random_password.bitwarden_admin_token[0].result
  value_wo_version = 1
}
