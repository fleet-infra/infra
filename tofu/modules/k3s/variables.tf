variable "suffix" {
  description = "Ends the names of the nodes on the tailnet: empty in prod."
  type        = string
  default     = ""

  validation {
    condition     = can(regex("^(-[a-z0-9]+)*$", var.suffix))
    error_message = "A suffix is a dash, then lowercase letters and digits."
  }
}

variable "tailscale_authkeys" {
  description = "Tailscale auth keys, by node: a node with one joins the tailnet at its first boot."
  type        = map(string)
  default     = {}
  sensitive   = true

  validation {
    condition     = alltrue([for name in keys(var.tailscale_authkeys) : contains(keys(var.k3s_nodes), name)])
    error_message = "A Tailscale auth key is for a k3s node."
  }
}

variable "tailnet_domain" {
  description = "The tailnet's MagicDNS domain: puts the full names in the k3s API certificate."
  type        = string
  default     = null
}

variable "k3s_nodes" {
  description = "The k3s VMs, by name."
  type = map(object({
    node   = string
    ip     = string
    role   = optional(string, "server")
    init   = optional(bool, false)
    cores  = optional(number, 2)
    memory = optional(number, 4096)
    disk   = optional(number, 16)
  }))

  validation {
    condition     = alltrue([for n in values(var.k3s_nodes) : contains(["server", "agent"], n.role)])
    error_message = "A k3s node's role is server or agent."
  }

  validation {
    condition     = alltrue([for n in values(var.k3s_nodes) : can(cidrnetmask(n.ip))])
    error_message = "A k3s node's ip has its prefix."
  }

  validation {
    condition     = length([for n in values(var.k3s_nodes) : n if n.init && n.role == "server"]) == 1
    error_message = "Exactly one k3s node has init = true, and it is a server: it starts the cluster, the others join it."
  }
}

variable "ssh_authorized_keys" {
  description = "Public SSH keys of the core user on the VMs."
  type        = list(string)
}

variable "image_url" {
  description = "Disk image of the VMs."
  type        = string
  default     = "https://atomic.houlliere.com/atomic-server-proxmoxve.qcow2"
}

variable "protection" {
  description = "Whether Proxmox refuses to delete the VMs and their disks."
  type        = bool
  default     = false
}

variable "datastore" {
  description = "Storage of the VM disks."
  type        = string
  default     = "local-lvm"
}

variable "bridge" {
  description = "Bridge of the VM network interface."
  type        = string
  default     = "vmbr0"
}

variable "vlan_id" {
  description = "VLAN of the VMs, if any."
  type        = number
  default     = null
}

variable "network" {
  description = "The home network the VMs sit on."
  type = object({
    gateway = string
    dns     = optional(list(string))
  })
}
