# ===========================================================================
# Coolify secret-manager integration.
# ===========================================================================
#
# Coolify (>= v4.6.0) connects directly to Infisical with the reader
# identity created in infisical.tf. Services reference secrets as
# {{vault.KEY}} environment values; Coolify resolves them at deploy time and
# never needs the values in Terraform state.
#
# Coolify encrypts environment values and integration secrets at rest in its
# database using APP_KEY (/data/coolify/source/.env). Back that key up
# separately — a Coolify DB backup does not include it.

resource "coolify_integration_token" "infisical" {
  name                 = "infisical"
  integration_provider = "infisical"
  token                = var.infisical_coolify_client_secret
  metadata_base_url    = var.infisical_host
  metadata_client_id   = var.infisical_coolify_client_id
  capabilities         = ["secrets"]
}

resource "coolify_secret_manager_source" "ente" {
  service_uuid           = coolify_service.ente.uuid
  integration_token_uuid = coolify_integration_token.infisical.uuid

  infisical_project_id  = infisical_project.ente.id
  infisical_environment = var.infisical_env_slug
  infisical_secret_path = "/"
}

resource "coolify_secret_manager_source" "bitwarden" {
  service_uuid           = coolify_service.bitwarden.uuid
  integration_token_uuid = coolify_integration_token.infisical.uuid

  infisical_project_id  = infisical_project.bitwarden.id
  infisical_environment = var.infisical_env_slug
  infisical_secret_path = "/"
}
