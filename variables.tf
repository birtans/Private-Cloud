# ---------------------------------------------------------------------------
# Coolify connection
# ---------------------------------------------------------------------------

variable "coolify_endpoint" {
  description = "Coolify API endpoint, including the /api/v1 suffix. Example: https://coolify.example.com/api/v1"
  type        = string

  validation {
    condition     = can(regex("^https?://.+", var.coolify_endpoint))
    error_message = "The endpoint must be an absolute http(s) URL."
  }
}

variable "coolify_token" {
  description = "Coolify API token. Prefer the COOLIFY_TOKEN environment variable."
  type        = string
  sensitive   = true
  default     = null
}

# ---------------------------------------------------------------------------
# Infisical (secret source of truth)
# ---------------------------------------------------------------------------

variable "infisical_host" {
  description = "Infisical instance URL."
  type        = string
  default     = "https://app.infisical.com"
}

variable "infisical_client_id" {
  description = "Infisical machine identity client ID. Safe to commit."
  type        = string
  default     = ""
}

variable "infisical_client_secret" {
  description = "Infisical machine identity client secret. Prefer the environment variable."
  type        = string
  sensitive   = true
  default     = null
}

variable "infisical_project_id" {
  description = "Infisical project (workspace) ID that holds the secrets for these services."
  type        = string
}

variable "infisical_env_slug" {
  description = "Infisical environment slug to read secrets from."
  type        = string
  default     = "prod"
}

variable "infisical_folder_path" {
  description = "Infisical folder path holding this stack's secrets."
  type        = string
  default     = "/"
}

variable "seed_missing_secrets" {
  description = <<-EOT
    When true, keys missing from Infisical fall back to an obvious placeholder
    instead of failing the plan, so a fresh environment can be stood up first and
    filled in afterwards. Adding the real value to Infisical takes precedence on
    the next run; nothing you set is ever overwritten. Leave false to require
    every key up front.
  EOT
  type        = bool
  default     = false
}

# ---------------------------------------------------------------------------
# Coolify platform identifiers
# ---------------------------------------------------------------------------

variable "coolify_server_uuid" {
  description = "UUID of the Coolify server the services are deployed to. Find it in the Coolify UI (Servers → your server → settings)."
  type        = string
}

variable "coolify_destination_uuid" {
  description = <<-EOT
    UUID of the Docker destination on the target server. Only needed when the
    server has more than one destination. Import cannot recover this value, so
    it is left empty by default.
  EOT
  type        = string
  default     = null
}

variable "project_uuid" {
  description = "UUID of the Coolify project the example services are deployed to."
  type        = string
}

variable "environment_name" {
  description = "Coolify environment name inside both projects."
  type        = string
  default     = "production"
}

# ---------------------------------------------------------------------------
# Domains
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
# Backblaze B2
# ---------------------------------------------------------------------------

variable "b2_bucket_name" {
  description = "Backblaze B2 bucket name. Only used when manage_b2_bucket = true."
  type        = string
  default     = "your-backup-bucket"
}

variable "b2_bucket_region" {
  description = "B2 bucket region, e.g. eu-central-003."
  type        = string
  default     = "eu-central-003"
}

variable "b2_bucket_type" {
  description = "B2 bucket type: allPrivate or allPublic."
  type        = string
  default     = "allPrivate"

  validation {
    condition     = contains(["allPrivate", "allPublic"], var.b2_bucket_type)
    error_message = "bucket_type must be allPrivate or allPublic."
  }
}

variable "manage_b2_bucket" {
  description = <<-EOT
    Whether Terraform manages the B2 bucket. Set false if the bucket already
    exists and you only want the Coolify side described (avoids a plan that
    tries to create it).
  EOT
  type        = bool
  default     = false
}
