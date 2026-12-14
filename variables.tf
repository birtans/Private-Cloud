# ---------------------------------------------------------------------------
# Coolify connection
# ---------------------------------------------------------------------------

variable "coolify_endpoint" {
  description = "Coolify API endpoint, including the /api/v1 suffix."
  type        = string

  validation {
    condition     = can(regex("^https?://.+", var.coolify_endpoint))
    error_message = "The endpoint must be an absolute http(s) URL."
  }
}

variable "coolify_token" {
  description = "Coolify API token (read+write+delete, not scoped to projects/resources). Lives in terraform.tfvars — never in this repo."
  type        = string
  sensitive   = true
}

variable "coolify_server_uuid" {
  description = "UUID of the Coolify server the services are deployed to."
  type        = string
}

variable "coolify_project_uuid" {
  description = "UUID of the Coolify project the services are deployed to."
  type        = string
}

variable "environment_name" {
  description = "Coolify environment name inside the project."
  type        = string
  default     = "production"
}

variable "coolify_destination_uuid" {
  description = <<-EOT
    UUID of the Docker destination on the target server. Only needed when the
    server has more than one destination. Leave null otherwise; a wrong value
    forces replacement.
  EOT
  type        = string
  default     = null
}

# ---------------------------------------------------------------------------
# Infisical
# ---------------------------------------------------------------------------

variable "infisical_host" {
  description = "Infisical instance URL. Infisical Cloud: https://app.infisical.com. This is also the base URL Coolify uses for the secret-manager integration."
  type        = string
  default     = "https://app.infisical.com"
}

variable "infisical_client_id" {
  description = "Bootstrap machine identity client ID. Lives in terraform.tfvars."
  type        = string
}

variable "infisical_client_secret" {
  description = "Bootstrap machine identity client secret. Lives in terraform.tfvars — never in this repo."
  type        = string
  sensitive   = true
}

variable "infisical_org_id" {
  description = "Infisical organization ID (visible in the org settings URL)."
  type        = string
}

variable "infisical_env_slug" {
  description = "Environment slug created in both projects and read/written by this stack."
  type        = string
  default     = "prod"
}

# ---------------------------------------------------------------------------
# Domains (DNS-resolved to the Coolify server; Traefik handles TLS)
# ---------------------------------------------------------------------------

variable "vault_domain" {
  description = "Public hostname for Vaultwarden. Example: https://vault.example.com"
  type        = string
}

variable "museum_domain" {
  description = "Public hostname for the Ente museum (API/auth) service. Example: https://museum.example.com"
  type        = string
}

variable "photos_domain" {
  description = "Public hostname for the Ente photos web app. Example: https://photos.example.com"
  type        = string
}

variable "locker_domain" {
  description = "Public hostname for the Ente locker web app. Example: https://locker.example.com"
  type        = string
}

# ---------------------------------------------------------------------------
# LAN direct access (optional dual access)
# ---------------------------------------------------------------------------

variable "enable_direct_ports" {
  description = <<-EOT
    When true, the compose maps stable host ports for direct LAN access
    (bypassing Traefik): museum API 3001, photos UI 3002, locker UI 3003,
    Vaultwarden 3004. Leave false for cloud/domain-only deployments —
    Traefik routes by hostname and no host ports are published.
  EOT
  type        = bool
  default     = false
}

variable "ente_api_origin" {
  description = <<-EOT
    Override for ENTE_API_ORIGIN — the URL the Ente web UI calls for API
    requests. Leave empty to use var.museum_domain. For LAN dual access
    without DNS, set it to the museum's direct URL, e.g.
    http://192.168.1.50:3001.
  EOT
  type        = string
  default     = ""
}

# ---------------------------------------------------------------------------
# Backblaze B2
# ---------------------------------------------------------------------------

variable "b2_bucket_name" {
  description = "Name of the B2 bucket Ente uploads photos to. Must be globally unique in B2."
  type        = string
}

variable "b2_bucket_region" {
  description = "B2 bucket region, e.g. eu-central-003. The S3 endpoint is derived from it."
  type        = string
  default     = "eu-central-003"
}

variable "b2_key_id" {
  description = "Root B2 application key ID (the ID half of the key pair). Lives in terraform.tfvars."
  type        = string
}

variable "b2_application_key" {
  description = "Root B2 application key (the secret half). Lives in terraform.tfvars — never in this repo."
  type        = string
  sensitive   = true
}

# ---------------------------------------------------------------------------
# Ente settings (non-secret)
# ---------------------------------------------------------------------------

variable "ente_db_user" {
  description = <<-EOT
    Postgres user for Ente. Fixed on purpose: it is not a secret, and the
    compose healthcheck (pg_isready) expects a known user. The password is
    generated and stored in Infisical.
  EOT
  type        = string
  default     = "ente"
}

variable "ente_disable_registration" {
  description = "Whether new Ente registrations are disabled."
  type        = bool
  default     = true
}
