terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.125"
    }
    ct = {
      source  = "poseidon/ct"
      version = "~> 0.14"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }
}

variable "proxmox_api_token" {
  description = "API token of tofu@pve on this environment's Proxmox."
  type        = string
  sensitive   = true
}
