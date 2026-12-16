# Ente Photos and Auth — example service
#
# Three containers: museum (API/auth), web (photos + locker UI), postgres.
#
# Secret values (DB password, JWT secret, key encryption/hash, B2 key pair)
# are generated into Infisical when missing and consumed here as
# {{vault.KEY}} references. Non-secret settings (DB user, B2 endpoint/region/
# bucket, registration flag) are wired directly from variables.

locals {
  # API origin the Ente web UI calls: the museum domain by default, or an
  # explicit override (e.g. a LAN IP:port) for DNS-free dual access.
  ente_api_origin = var.ente_api_origin != "" ? var.ente_api_origin : var.museum_domain
  # Published container ports. With enable_direct_ports these are stable
  # host mappings (IP:port access); without it they stay ephemeral and
  # Traefik routes by domain.
  museum_host_port = var.enable_direct_ports ? "3001:8080" : "8080"
  web_photos_port  = var.enable_direct_ports ? "3002:3000" : "3000"
  web_locker_port  = var.enable_direct_ports ? "3003:3009" : "3009"
}

resource "coolify_service" "ente" {
  name        = "Ente Photos and Auth"
  description = ""

  server_uuid      = var.coolify_server_uuid
  project_uuid     = var.coolify_project_uuid
  environment_name = var.environment_name
  destination_uuid = var.coolify_destination_uuid

  connect_to_docker_network         = false
  is_container_label_escape_enabled = true

  # Ente stores user photos; log redaction stays off, as deployed. Revisit
  # deliberately if that trade-off changes.
  redact_all_env_values_in_logs = false

  instant_deploy = false

  docker_compose_raw = <<-YAML
    services:
      museum:
        image: 'ghcr.io/ente/server:latest'
        pull_policy: always
        ports:
          - "${local.museum_host_port}"
        dns:
          - 8.8.8.8
          - 1.1.1.1
        environment:
          - ENTE_DB_HOST=postgres
          - ENTE_DB_PORT=5432
          - ENTE_DB_NAME=ente_db
          - 'ENTE_DB_USER=$${POSTGRES_USER:?}'
          - 'ENTE_DB_PASSWORD=$${POSTGRES_PASSWORD:?}'
          - ENTE_HTTP_USE_TLS=false
          - ENTE_S3_ARE_LOCAL_BUCKETS=false
          - ENTE_S3_USE_PATH_STYLE_URLS=true
          - ENTE_S3_B2_EU_CEN_KEY=$${ENTE_S3_B2_EU_CEN_KEY:?}
          - ENTE_S3_B2_EU_CEN_SECRET=$${ENTE_S3_B2_EU_CEN_SECRET:?}
          - 'ENTE_S3_B2_EU_CEN_ENDPOINT=$${ENTE_S3_B2_EU_CEN_ENDPOINT:?}'
          - ENTE_S3_B2_EU_CEN_REGION=$${ENTE_S3_B2_EU_CEN_REGION:?}
          - ENTE_S3_B2_EU_CEN_BUCKET=$${ENTE_S3_B2_EU_CEN_BUCKET:?}
          - ENTE_KEY_ENCRYPTION=$${ENTE_KEY_ENCRYPTION:?}
          - ENTE_KEY_HASH=$${ENTE_KEY_HASH:?}
          - ENTE_JWT_SECRET=$${ENTE_JWT_SECRET:?}
          - ENTE_INTERNAL_DISABLE_REGISTRATION=$${ENTE_INTERNAL_DISABLE_REGISTRATION:?}
        depends_on:
          postgres:
            condition: service_healthy
        healthcheck:
          test:
            - CMD
            - wget
            - '--spider'
            - 'http://127.0.0.1:8080/ping'
          interval: 30s
          timeout: 10s
          retries: 3
        volumes:
          - 'museum-data:/data'
      web:
        image: 'ghcr.io/ente/web:latest'
        pull_policy: always
        ports:
          - "${local.web_photos_port}"
          - "${local.web_locker_port}"
        expose:
          - '3000'
          - '3009'
        environment:
          - 'ENTE_API_ORIGIN=${local.ente_api_origin}'
        healthcheck:
          test:
            - CMD
            - curl
            - '--fail'
            - 'http://localhost:3000'
          interval: 30s
          timeout: 10s
          retries: 3
      postgres:
        image: 'postgres:15-alpine'
        environment:
          - 'POSTGRES_USER=$${POSTGRES_USER:?}'
          - 'POSTGRES_PASSWORD=$${POSTGRES_PASSWORD:?}'
          - POSTGRES_DB=ente_db
        volumes:
          - 'postgres-data:/var/lib/postgresql/data'
        healthcheck:
          test:
            - CMD-SHELL
            - 'pg_isready -U ente -d ente_db'
          interval: 10s
          timeout: 5s
          retries: 5
  YAML

  urls = [
    {
      name = "museum"
      url  = var.museum_domain
    },
    {
      name = "web"
      url  = "${var.photos_domain},${var.locker_domain}"
    },
  ]
}

resource "coolify_environment_variable" "ente" {
  for_each = {
    # Non-secret, wired from variables:
    POSTGRES_USER                      = { value = var.ente_db_user, is_literal = true }
    ENTE_S3_B2_EU_CEN_ENDPOINT         = { value = local.b2_endpoint, is_literal = true }
    ENTE_S3_B2_EU_CEN_REGION           = { value = var.b2_bucket_region, is_literal = true }
    ENTE_S3_B2_EU_CEN_BUCKET           = { value = var.b2_bucket_name, is_literal = true }
    ENTE_INTERNAL_DISABLE_REGISTRATION = { value = var.ente_disable_registration ? "true" : "false", is_literal = true }
    # Secrets, resolved by Coolify from Infisical at deploy time:
    POSTGRES_PASSWORD        = { value = "{{vault.POSTGRES_PASSWORD}}", is_literal = false }
    ENTE_JWT_SECRET          = { value = "{{vault.ENTE_JWT_SECRET}}", is_literal = false }
    ENTE_KEY_ENCRYPTION      = { value = "{{vault.ENTE_KEY_ENCRYPTION}}", is_literal = false }
    ENTE_KEY_HASH            = { value = "{{vault.ENTE_KEY_HASH}}", is_literal = false }
    ENTE_S3_B2_EU_CEN_KEY    = { value = "{{vault.ENTE_S3_B2_EU_CEN_KEY}}", is_literal = false }
    ENTE_S3_B2_EU_CEN_SECRET = { value = "{{vault.ENTE_S3_B2_EU_CEN_SECRET}}", is_literal = false }
  }

  key          = each.key
  value        = each.value.value
  service_uuid = coolify_service.ente.uuid

  is_literal    = each.value.is_literal
  is_multiline  = false
  is_shown_once = false

  depends_on = [coolify_secret_manager_source.ente]
}

resource "coolify_resource_action" "ente_start" {
  action        = "restart"
  resource_type = "service"
  resource_uuid = coolify_service.ente.uuid

  # Only the digest is declassified; these values are config and vault references.
  triggers = {
    service_config = nonsensitive(sha256(jsonencode({
      compose = coolify_service.ente.docker_compose_raw
      urls    = coolify_service.ente.urls
    })))
    environment = nonsensitive(sha256(jsonencode({
      for key, variable in coolify_environment_variable.ente : key => {
        value      = variable.value
        is_literal = variable.is_literal
      }
    })))
  }
}

# ---------------------------------------------------------------------------
# Ente database — Coolify-managed PostgreSQL (backup migration, phase A)
#
# The compose-embedded postgres below is invisible to Coolify's backup system
# (compose named volumes are not Coolify-managed storages), so it cannot be
# backed up natively. This resource provisions the same database as a
# Coolify-managed one, which enables scheduled native backups via
# coolify_database_backup.
#
# Two-phase migration (data stays untouched until phase B):
#   A (this commit): database + backup schedule exist alongside the compose
#     postgres; Birtan dumps the old DB and restores it into the new one.
#   B (follow-up, after the restore is verified): the postgres sub-service
#     and its depends_on/healthcheck references are removed from the compose,
#     ENTE_DB_HOST points at this database, and the service joins the
#     Coolify network (connect_to_docker_network) so museum can reach it.
#
# Credentials deliberately mirror the compose postgres: same user
# (var.ente_db_user), same password (the random_password that also feeds the
# POSTGRES_PASSWORD Infisical secret), same database name — so museum's
# {{vault.POSTGRES_PASSWORD}} reference and ENTE_DB_USER keep working
# unchanged across the switch.
# ---------------------------------------------------------------------------

resource "coolify_database_postgresql" "ente" {
  name             = "ente-db"
  project_uuid     = var.coolify_project_uuid
  server_uuid      = var.coolify_server_uuid
  environment_name = var.environment_name

  image             = "postgres:15-alpine" # same major version as the compose postgres
  postgres_user     = var.ente_db_user
  postgres_password = random_password.ente_db_password.result
  postgres_db       = "ente_db"

  is_public      = false # only reachable from containers on the Coolify network
  instant_deploy = true

  # destination_uuid omitted on purpose: this server has a single
  # destination; Coolify requires the field only for multi-destination
  # servers and ignores it otherwise.
}

# Local-only backups for now (Birtan, 2026-12-17): S3/B2 offsite is a later
# step. Backups land in Coolify's backup directory on the server
# (<data dir>/backups/databases/.../pg-dump-ente_db-<ts>-<uuid>.dmp,
# pg_dump --format=custom) and are retained per the settings below. Note:
# local-only protects against data corruption/accidents, not machine loss.
resource "coolify_database_backup" "ente" {
  database_uuid = coolify_database_postgresql.ente.uuid

  frequency = "0 3 * * *" # daily at 03:00 server time
  enabled   = true

  save_s3               = false
  retain_amount_locally = 14 # two weeks of daily dumps

  backup_now                       = true # one immediate backup to verify the mechanism end to end
  missing_backup_notification_days = 2    # fires only if Coolify notification channels are configured
}
