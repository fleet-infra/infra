terraform {
  required_providers {
    tailscale = {
      source  = "tailscale/tailscale"
      version = "~> 0.30"
    }
  }
}

variable "machines" {
  description = "The machines that get a key."
  type        = set(string)
}

variable "tags" {
  description = "The tags of the machines, owned in the tailnet policy."
  type        = list(string)
}

variable "ephemeral" {
  description = "Whether the tailnet drops a machine soon after it goes offline: for throwaway environments."
  type        = bool
  default     = false
}

resource "tailscale_tailnet_key" "this" {
  for_each = var.machines

  reusable      = false
  ephemeral     = var.ephemeral
  preauthorized = true
  expiry        = 86400
  tags          = var.tags

  recreate_if_invalid = "always"
}

output "keys" {
  description = "The auth keys, by machine."
  value       = { for name, k in tailscale_tailnet_key.this : name => k.key }
  sensitive   = true
}
