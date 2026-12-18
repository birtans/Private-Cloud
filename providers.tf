provider "coolify" {
  endpoint = var.coolify_endpoint
  token    = var.coolify_token
}

provider "infisical" {
  host = var.infisical_host

  auth = {
    universal = {
      client_id     = var.infisical_client_id
      client_secret = var.infisical_client_secret
    }
  }
}

provider "b2" {
  application_key_id = var.b2_key_id
  application_key    = var.b2_application_key
}

provider "random" {}
