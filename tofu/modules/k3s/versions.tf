terraform {
  required_providers {
    proxmox = {
      source = "bpg/proxmox"
    }
    ct = {
      source = "poseidon/ct"
    }
    random = {
      source = "hashicorp/random"
    }
  }
}
