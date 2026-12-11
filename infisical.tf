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
  slug                       = "entephotos" # Infisical requires >= 5 lowercase characters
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

  # The environment must exist before a folder can be created in it: the
  # slug reference below is a string, not a Terraform dependency.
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

# ---------------------------------------------------------------------------
# Reader identities for Coolify's secret-manager integration.
#
# Coolify resolves {{vault.KEY}} references at deploy time using these
# identities. The bootstrap (admin) identity that authenticates Terraform
# creates one reader per project: org role "no-access" plus "viewer" on that
# project only — it can read that project's secrets, nothing else.
#
# Each reader's client id/secret feeds straight into a Coolify integration
# token (coolify-integration.tf). The client secrets are stored (encrypted)
# in Coolify and in this stack's Terraform state — the Infisical and Coolify
# providers do not support write-only for these attributes.
#
# NOTE: wiring integration tokens to Terraform-created identities requires
# coolify provider >= 0.1.38 (the #1149 fix deferring client-id validation
# to apply time; shipped 2026-12-11). On 0.1.37 the first plan fails with
# "Missing Infisical client id" — see the README requirement note.
# ---------------------------------------------------------------------------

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
