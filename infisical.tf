resource "infisical_project" "ente" {
  name                       = "Ente"
  slug                       = "entephotos"
  should_create_default_envs = false
}

resource "infisical_project_environment" "ente_prod" {
  project_id = infisical_project.ente.id
  name       = "Production"
  slug       = var.infisical_env_slug
}

resource "infisical_secret_folder" "ente_root" {
  project_id       = infisical_project.ente.id
  environment_slug = var.infisical_env_slug
  folder_path      = "/"
  name             = "Root"

  depends_on = [infisical_project_environment.ente_prod]
}

resource "infisical_project" "bitwarden" {
  name                       = "Bitwarden"
  slug                       = "bitwarden"
  should_create_default_envs = false
}

resource "infisical_project_environment" "bitwarden_prod" {
  project_id = infisical_project.bitwarden.id
  name       = "Production"
  slug       = var.infisical_env_slug
}

resource "infisical_secret_folder" "bitwarden_root" {
  project_id       = infisical_project.bitwarden.id
  environment_slug = var.infisical_env_slug
  folder_path      = "/"
  name             = "Root"

  depends_on = [infisical_project_environment.bitwarden_prod]
}

resource "infisical_identity" "ente_reader" {
  name   = "coolify-reader-ente"
  org_id = var.infisical_org_id
  role   = "no-access"
}

resource "infisical_identity_universal_auth" "ente_reader" {
  identity_id = infisical_identity.ente_reader.id
}

resource "infisical_identity_universal_auth_client_secret" "ente_reader" {
  identity_id = infisical_identity.ente_reader.id
  description = "Coolify secret-manager integration (Ente project)"

  depends_on = [infisical_identity_universal_auth.ente_reader]
}

resource "infisical_project_identity" "ente_reader" {
  project_id     = infisical_project.ente.id
  identity_id    = infisical_identity.ente_reader.id
  adopt_existing = true

  roles = [
    { role_slug = "viewer" },
  ]
}

resource "infisical_identity" "bitwarden_reader" {
  name   = "coolify-reader-bitwarden"
  org_id = var.infisical_org_id
  role   = "no-access"
}

resource "infisical_identity_universal_auth" "bitwarden_reader" {
  identity_id = infisical_identity.bitwarden_reader.id
}

resource "infisical_identity_universal_auth_client_secret" "bitwarden_reader" {
  identity_id = infisical_identity.bitwarden_reader.id
  description = "Coolify secret-manager integration (Bitwarden project)"

  depends_on = [infisical_identity_universal_auth.bitwarden_reader]
}

resource "infisical_project_identity" "bitwarden_reader" {
  project_id     = infisical_project.bitwarden.id
  identity_id    = infisical_identity.bitwarden_reader.id
  adopt_existing = true

  roles = [
    { role_slug = "viewer" },
  ]
}
