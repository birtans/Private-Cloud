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
