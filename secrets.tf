resource "b2_application_key" "ente" {
  key_name     = "ente-photos"
  bucket_id    = b2_bucket.ente.id
  capabilities = ["listFiles", "readFiles", "writeFiles", "deleteFiles"]
}

resource "random_bytes" "ente_key_encryption" {
  length = 32
}

resource "random_bytes" "ente_key_hash" {
  length = 64
}

resource "random_bytes" "ente_jwt" {
  length = 32
}

locals {
  ente_jwt_secret = replace(replace(random_bytes.ente_jwt.base64, "+", "-"), "/", "_")
}

resource "random_password" "ente_db_password" {
  length  = 32
  special = false
}

resource "random_password" "bitwarden_admin_token" {
  length  = 64
  special = false
}

resource "infisical_secret" "ente_postgres_password" {
  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "POSTGRES_PASSWORD"
  value_wo         = random_password.ente_db_password.result
  value_wo_version = 1

  depends_on = [infisical_secret_folder.ente_root]
}

resource "infisical_secret" "ente_jwt_secret" {
  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_JWT_SECRET"
  value_wo         = local.ente_jwt_secret
  value_wo_version = 1

  depends_on = [infisical_secret_folder.ente_root]
}

resource "infisical_secret" "ente_key_encryption" {
  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_KEY_ENCRYPTION"
  value_wo         = random_bytes.ente_key_encryption.base64
  value_wo_version = 1

  depends_on = [infisical_secret_folder.ente_root]
}

resource "infisical_secret" "ente_key_hash" {
  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_KEY_HASH"
  value_wo         = random_bytes.ente_key_hash.base64
  value_wo_version = 1

  depends_on = [infisical_secret_folder.ente_root]
}

resource "infisical_secret" "ente_b2_key" {
  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_S3_B2_EU_CEN_KEY"
  value_wo         = b2_application_key.ente.application_key_id
  value_wo_version = 1

  depends_on = [infisical_secret_folder.ente_root]
}

resource "infisical_secret" "ente_b2_secret" {
  workspace_id     = infisical_project.ente.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ENTE_S3_B2_EU_CEN_SECRET"
  value_wo         = b2_application_key.ente.application_key
  value_wo_version = 1

  depends_on = [infisical_secret_folder.ente_root]
}

resource "infisical_secret" "bitwarden_admin_token" {
  workspace_id     = infisical_project.bitwarden.id
  env_slug         = var.infisical_env_slug
  folder_path      = "/"
  name             = "ADMIN_TOKEN"
  value_wo         = random_password.bitwarden_admin_token.result
  value_wo_version = 1

  depends_on = [infisical_secret_folder.bitwarden_root]
}
