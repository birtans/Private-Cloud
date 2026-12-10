output "ente_project_id" {
  description = "Infisical project ID for Ente secrets."
  value       = infisical_project.ente.id
}

output "bitwarden_project_id" {
  description = "Infisical project ID for Bitwarden secrets."
  value       = infisical_project.bitwarden.id
}

output "b2_bucket_name" {
  description = "B2 bucket Ente uploads to."
  value       = b2_bucket.ente.bucket_name
}

output "b2_endpoint" {
  description = "S3-compatible endpoint for the bucket (what Ente uses)."
  value       = local.b2_endpoint
}

output "ente_b2_key_id" {
  description = "B2 application key ID for Ente (the secret itself lives in Infisical). Null when the key already existed."
  value       = try(b2_application_key.ente[0].application_key_id, null)
}

output "coolify_integration_token_uuids" {
  description = "UUIDs of the Coolify↔Infisical integration tokens, per project."
  value = {
    ente      = coolify_integration_token.infisical_ente.uuid
    bitwarden = coolify_integration_token.infisical_bitwarden.uuid
  }
}

output "secrets_to_generate" {
  description = "Secret keys this run will generate into Infisical (empty once everything exists). Keys you added by hand are never touched."
  value = {
    ente      = local.ente_missing
    bitwarden = local.bitwarden_missing
  }
}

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
