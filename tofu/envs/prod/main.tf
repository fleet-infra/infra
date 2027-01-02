terraform {
  backend "s3" {
    bucket       = "fleet-infra"
    key          = "proxmox/prod.tfstate"
    region       = "auto"
    use_lockfile = true

    use_path_style              = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }
}

provider "proxmox" {
  endpoint  = "https://192.168.1.10:8006/"
  api_token = var.proxmox_api_token
  insecure  = true

  ssh {
    agent    = true
    username = "root"
  }
}

locals {
  k3s_nodes = {
    k3s-1 = { node = "pve01", ip = "192.168.1.70/24", init = true, disk = 64 }
  }
}

module "tailscale_keys" {
  source = "../../modules/tailscale-keys"

  machines = keys(local.k3s_nodes)
  tags     = ["tag:k3s-prod"]
}

module "k3s" {
  source = "../../modules/k3s"
  env    = "prod"

  k3s_nodes  = local.k3s_nodes
  protection = true

  tailscale_authkeys = module.tailscale_keys.keys

  network = {
    gateway = "192.168.1.254"
  }

  ssh_authorized_keys = [trimspace(file("${path.root}/../../../ssh.pub"))]
}
