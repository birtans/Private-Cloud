# ===========================================================================
# Infisical — projects, environments, identities, access.
# ===========================================================================
#
# Two projects, one per service family, so access can be scoped per app:
# a compromised Ente secret store must not reveal Bitwarden's admin token.
#
# The bootstrap machine identity that authenticates the Terraform provider
# itself is created manually (README step 2) — Terraform cannot create the
# identity it authenticates with. Because it creates the projects, Infisical
# auto-adds it to them; no explicit membership is needed for it.

resource "infisical_project" "ente" {
  name                       = "Ente"
  slug                       = "ente"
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
}

# ---------------------------------------------------------------------------
# Reader identity for Coolify's secret-manager integration.
#
# Coolify resolves {{vault.KEY}} references at deploy time using this
# identity. It is created MANUALLY in the Infisical UI (README step 3),
# because the Coolify provider validates its client id at plan time and a
# Terraform-created identity would still be unknown on the first plan.
#
# Give it org role "no-access"; project access is granted below with the
# "viewer" role — it can read secrets, nothing else. Its client secret is
# stored (encrypted) in Coolify and in this stack's Terraform state — the
# provider does not support write-only for it.
# ---------------------------------------------------------------------------

resource "infisical_project_identity" "coolify_ente" {
  project_id     = infisical_project.ente.id
  identity_id    = var.infisical_coolify_client_identity_id
  adopt_existing = true

  roles = [
    { role_slug = "viewer" },
  ]
}

resource "infisical_project_identity" "coolify_bitwarden" {
  project_id     = infisical_project.bitwarden.id
  identity_id    = var.infisical_coolify_client_identity_id
  adopt_existing = true

  roles = [
    { role_slug = "viewer" },
  ]
}
