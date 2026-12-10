output "bitwarden" {
  description = "Bitwarden (Vaultwarden) service."
  value = {
    uuid   = coolify_service.bitwarden.uuid
    name   = coolify_service.bitwarden.name
    status = coolify_service.bitwarden.status
    url    = var.vault_domain
  }
}

output "ente" {
  description = "Ente Photos and Auth service."
  value = {
    uuid       = coolify_service.ente.uuid
    name       = coolify_service.ente.name
    status     = coolify_service.ente.status
    api_url    = var.museum_domain
    photo_url  = var.photos_domain
    locker_url = var.locker_domain
  }
}

output "b2_bucket_id" {
  description = "B2 bucket ID, when Terraform manages the bucket."
  value       = try(b2_bucket.backup[0].bucket_id, null)
}

output "mocked_secret_keys" {
  description = "Secret keys absent from Infisical that are running on the placeholder value. Non-empty only when seed_missing_secrets = true. Replace each by adding the real value to Infisical."
  value       = local.mocked_secret_keys
}
