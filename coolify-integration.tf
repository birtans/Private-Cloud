# ===========================================================================
# Coolify secret-manager integration.
# ===========================================================================
#
# Coolify (>= v4.6.0) connects directly to Infisical through the per-project
# reader identities created in infisical.tf. Services reference secrets as
# {{vault.KEY}} environment values; Coolify resolves them at deploy time and
# never needs the values in Terraform state.
#
# Coolify encrypts environment values and integration secrets at rest in its
# database using APP_KEY (/data/coolify/source/.env). Back that key up
# separately — a Coolify DB backup does not include it.
#
# REQUIREMENT: coolify provider >= 0.1.38. Referencing a not-yet-created
# identity's client id needs the #1149 fix (validation deferred to apply
# time); on 0.1.37 the first plan fails with "Missing Infisical client id".
# See the README for interim options (build from main / dev overrides).

resource "coolify_integration_token" "infisical_ente" {
  name                 = "infisical-ente"
  integration_provider = "infisical"
  token                = infisical_identity_universal_auth_client_secret.ente_reader.client_secret
  metadata_base_url    = var.infisical_host
  metadata_client_id   = infisical_identity_universal_auth_client_secret.ente_reader.client_id
  capabilities         = ["secrets"]
}

resource "coolify_integration_token" "infisical_bitwarden" {
  name                 = "infisical-bitwarden"
  integration_provider = "infisical"
  token                = infisical_identity_universal_auth_client_secret.bitwarden_reader.client_secret
  metadata_base_url    = var.infisical_host
  metadata_client_id   = infisical_identity_universal_auth_client_secret.bitwarden_reader.client_id
  capabilities         = ["secrets"]
}

resource "coolify_secret_manager_source" "ente" {
  service_uuid           = coolify_service.ente.uuid
  integration_token_uuid = coolify_integration_token.infisical_ente.uuid

  infisical_project_id  = infisical_project.ente.id
  infisical_environment = var.infisical_env_slug
  infisical_secret_path = "/"
}

resource "coolify_secret_manager_source" "bitwarden" {
  service_uuid           = coolify_service.bitwarden.uuid
  integration_token_uuid = coolify_integration_token.infisical_bitwarden.uuid

  infisical_project_id  = infisical_project.bitwarden.id
  infisical_environment = var.infisical_env_slug
  infisical_secret_path = "/"
}
