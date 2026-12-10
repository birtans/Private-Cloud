terraform {
  required_version = ">= 1.6.0"

  required_providers {
    coolify = {
      source  = "coolify-terraform/coolify"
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
  }
}
