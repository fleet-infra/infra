resource "proxmox_virtual_environment_cluster_firewall" "this" {
  enabled = true

  input_policy  = "ACCEPT"
  output_policy = "ACCEPT"
}

resource "proxmox_virtual_environment_firewall_ipset" "home" {
  name    = "home"
  comment = "The home network"

  dynamic "cidr" {
    for_each = toset([for n in values(var.k3s_nodes) : "${cidrhost(n.ip, 0)}/${split("/", n.ip)[1]}"])
    content {
      name = cidr.value
    }
  }
}

resource "proxmox_virtual_environment_firewall_ipset" "lab" {
  name    = "lab"
  comment = "The lab VMs"

  dynamic "cidr" {
    for_each = toset([for n in values(var.k3s_nodes) : split("/", n.ip)[0]])
    content {
      name = cidr.value
    }
  }
}

resource "proxmox_virtual_environment_cluster_firewall_security_group" "lab" {
  name    = "lab"
  comment = "Keeps a lab VM apart from the home network"

  rule {
    type    = "in"
    action  = "ACCEPT"
    source  = "+${proxmox_virtual_environment_firewall_ipset.lab.name}"
    comment = "The other lab VMs"
  }

  rule {
    type    = "out"
    action  = "ACCEPT"
    dest    = "+${proxmox_virtual_environment_firewall_ipset.lab.name}"
    comment = "The other lab VMs"
  }

  rule {
    type    = "out"
    action  = "ACCEPT"
    dest    = var.network.gateway
    macro   = "DNS"
    comment = "The box's DNS"
  }

  rule {
    type    = "in"
    action  = "ACCEPT"
    macro   = "SSH"
    source  = "+${proxmox_virtual_environment_firewall_ipset.home.name}"
    comment = "SSH from home, for when Tailscale is down"
  }

  rule {
    type    = "in"
    action  = "ACCEPT"
    proto   = "udp"
    dport   = "41641"
    source  = "+${proxmox_virtual_environment_firewall_ipset.home.name}"
    comment = "Tailscale, direct from home"
  }

  rule {
    type    = "out"
    action  = "DROP"
    dest    = "+${proxmox_virtual_environment_firewall_ipset.home.name}"
    comment = "Nothing else at home; the internet stays open"
  }
}

resource "proxmox_virtual_environment_firewall_options" "k3s" {
  for_each = var.k3s_nodes

  node_name = each.value.node
  vm_id     = proxmox_virtual_environment_vm.k3s[each.key].vm_id

  enabled       = true
  input_policy  = "DROP"
  output_policy = "ACCEPT"
}

resource "proxmox_virtual_environment_firewall_rules" "k3s" {
  for_each = var.k3s_nodes

  node_name = each.value.node
  vm_id     = proxmox_virtual_environment_vm.k3s[each.key].vm_id

  rule {
    security_group = proxmox_virtual_environment_cluster_firewall_security_group.lab.name
  }
}
