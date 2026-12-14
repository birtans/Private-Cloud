# Bitwarden (Vaultwarden) — example service
#
# Vaultwarden is a Bitwarden-compatible server. ADMIN_TOKEN is generated into
# Infisical (if missing) and consumed here as a {{vault.ADMIN_TOKEN}}
# reference — the value never passes through Terraform state.

locals {
  # With enable_direct_ports, Vaultwarden gets a stable LAN mapping
  # (http://<host>:3004); otherwise the port stays ephemeral and
  # Traefik routes by domain.
  vaultwarden_port = var.enable_direct_ports ? "3004:80" : "80"
}

resource "coolify_service" "bitwarden" {
  name        = "Bitwarden"
  description = ""

  server_uuid      = var.coolify_server_uuid
  project_uuid     = var.coolify_project_uuid
  environment_name = var.environment_name
  destination_uuid = var.coolify_destination_uuid

  connect_to_docker_network         = false
  redact_all_env_values_in_logs     = true
  is_container_label_escape_enabled = true

  instant_deploy = false

  docker_compose_raw = <<-YAML
    services:
      vaultwarden:
        image: 'vaultwarden/server:latest'
        restart: unless-stopped
        ports:
          - "${local.vaultwarden_port}"
        volumes:
          - 'vaultwarden-data:/data'
        environment:
          DOMAIN: '${var.vault_domain}'
          DATABASE_URL: 'sqlite:///data/db.sqlite3'
          ROCKET_PORT: '80'
          SIGNUPS_ALLOWED: 'true'
          INVITATIONS_ALLOWED: 'true'
          SIGNUPS_VERIFY: 'true'
          ADMIN_TOKEN: '$${ADMIN_TOKEN}'
          PUSH_ENABLED: 'false'
          SHOW_PASSWORD_HINT: 'false'
          EXTENDED_LOGGING: 'true'
          LOG_LEVEL: warn
    volumes:
      vaultwarden-data: null
  YAML

  urls = [
    {
      name = "vaultwarden"
      url  = var.vault_domain
    },
  ]
}

resource "coolify_environment_variable" "bitwarden" {
  for_each = {
    ADMIN_TOKEN = { value = "{{vault.ADMIN_TOKEN}}" }
  }

  key          = each.key
  value        = each.value.value
  service_uuid = coolify_service.bitwarden.uuid

  is_literal    = false
  is_multiline  = false
  is_shown_once = true

  depends_on = [coolify_secret_manager_source.bitwarden]
}

resource "coolify_resource_action" "bitwarden_start" {
  action        = "restart"
  resource_type = "service"
  resource_uuid = coolify_service.bitwarden.uuid

  # Only the digest is declassified; these values are config and vault references.
  triggers = {
    service_config = nonsensitive(sha256(jsonencode({
      compose = coolify_service.bitwarden.docker_compose_raw
      urls    = coolify_service.bitwarden.urls
    })))
    environment = nonsensitive(sha256(jsonencode({
      for key, variable in coolify_environment_variable.bitwarden : key => {
        value      = variable.value
        is_literal = variable.is_literal
      }
    })))
  }
}
