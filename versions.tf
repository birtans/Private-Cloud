terraform {
  # value_wo (write-only secret values) requires Terraform >= 1.11.
  required_version = ">= 1.11.0"

  required_providers {
    coolify = {
      source = "coolify-terraform/coolify"
      # >= 0.1.38 needed for the integration-token fix (#1149: client-id
      # validation deferred to apply time). Unreleased as of 2026-12-10 —
      # see README; the constraint picks the release up automatically.
      version = "~> 0.1"
    }

    infisical = {
      source  = "Infisical/infisical"
      version = "~> 0.20"
    }

    b2 = {
      source  = "Backblaze/b2"
      version = "~> 0.14"
    }

    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }
}
