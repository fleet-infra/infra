terraform {
  backend "local" {}
}

provider "proxmox" {
  endpoint  = "https://192.168.122.10:8006/"
  api_token = var.proxmox_api_token
  insecure  = true

  ssh {
    agent    = true
    username = "root"
  }
}

locals {
  k3s_nodes = {
    k3s-1 = { node = "pve01", ip = "192.168.122.200/24", init = true }
  }
}

module "tailscale_keys" {
  source = "../../modules/tailscale-keys"

  machines  = keys(local.k3s_nodes)
  tags      = ["tag:k3s-dev"]
  ephemeral = true
}

module "k3s" {
  source = "../../modules/k3s"
  suffix = "-dev"

  k3s_nodes = local.k3s_nodes

  tailscale_authkeys = module.tailscale_keys.keys

  network = {
    gateway = "192.168.122.1"
  }

  ssh_authorized_keys = [trimspace(file("${path.root}/../../../ssh.pub"))]
}
