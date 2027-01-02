terraform {
  backend "s3" {
    bucket       = "fleet-infra"
    key          = "tailscale/tailnet.tfstate"
    region       = "auto"
    use_lockfile = true

    use_path_style              = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }

  required_providers {
    tailscale = {
      source  = "tailscale/tailscale"
      version = "~> 0.30"
    }
  }
}

provider "tailscale" {}

resource "tailscale_acl" "this" {
  acl = file("${path.module}/policy.hujson")
}
