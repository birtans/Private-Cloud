locals {
  ente_api_origin  = var.ente_api_origin != "" ? var.ente_api_origin : var.museum_domain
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

  connect_to_docker_network         = true
  is_container_label_escape_enabled = true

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
          - ENTE_DB_HOST=${coolify_database_postgresql.ente.uuid}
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

resource "coolify_database_postgresql" "ente" {
  name             = "ente-db"
  project_uuid     = var.coolify_project_uuid
  server_uuid      = var.coolify_server_uuid
  environment_name = var.environment_name

  image             = "postgres:15-alpine"
  postgres_user     = var.ente_db_user
  postgres_password = random_password.ente_db_password.result
  postgres_db       = "ente_db"

  is_public      = false
  instant_deploy = true
}

resource "coolify_environment_variable" "ente" {
  for_each = {
    POSTGRES_USER                      = { value = var.ente_db_user, is_literal = true }
    ENTE_S3_B2_EU_CEN_ENDPOINT         = { value = local.b2_endpoint, is_literal = true }
    ENTE_S3_B2_EU_CEN_REGION           = { value = var.b2_bucket_region, is_literal = true }
    ENTE_S3_B2_EU_CEN_BUCKET           = { value = var.b2_bucket_name, is_literal = true }
    ENTE_INTERNAL_DISABLE_REGISTRATION = { value = var.ente_disable_registration ? "true" : "false", is_literal = true }
    POSTGRES_PASSWORD                  = { value = "{{vault.POSTGRES_PASSWORD}}", is_literal = false }
    ENTE_JWT_SECRET                    = { value = "{{vault.ENTE_JWT_SECRET}}", is_literal = false }
    ENTE_KEY_ENCRYPTION                = { value = "{{vault.ENTE_KEY_ENCRYPTION}}", is_literal = false }
    ENTE_KEY_HASH                      = { value = "{{vault.ENTE_KEY_HASH}}", is_literal = false }
    ENTE_S3_B2_EU_CEN_KEY              = { value = "{{vault.ENTE_S3_B2_EU_CEN_KEY}}", is_literal = false }
    ENTE_S3_B2_EU_CEN_SECRET           = { value = "{{vault.ENTE_S3_B2_EU_CEN_SECRET}}", is_literal = false }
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

resource "coolify_database_backup" "ente" {
  database_uuid = coolify_database_postgresql.ente.uuid

  frequency = "0 3 * * *"
  enabled   = true

  save_s3               = false
  retain_amount_locally = 14

  backup_now                       = true
  missing_backup_notification_days = 2
}
