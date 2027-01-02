resource "random_password" "k3s_token" {
  length  = 48
  special = false
}

locals {
  k3s_init = one([for name, n in var.k3s_nodes : name if n.init])
  k3s_url  = "https://${split("/", var.k3s_nodes[local.k3s_init].ip)[0]}:6443"

  k3s_config = {
    for name, n in var.k3s_nodes : name => merge(
      { token = random_password.k3s_token.result, selinux = true },
      n.role == "server" ? { secrets-encryption = true, disable = ["traefik"] } : {},
      n.role == "server" && contains(keys(var.tailscale_authkeys), name) ? { tls-san = local.tailscale_names[name] } : {},
      name == local.k3s_init ? { cluster-init = true } : { server = local.k3s_url },
    )
  }

  tailscale_names = {
    for name, n in var.k3s_nodes : name => compact([
      "${name}${var.suffix}",
      var.tailnet_domain == null ? "" : "${name}${var.suffix}.${var.tailnet_domain}",
    ])
  }

  dns = coalesce(var.network.dns, [var.network.gateway])
}

data "ct_config" "k3s" {
  for_each = var.k3s_nodes

  strict = true
  content = templatefile("${path.module}/templates/k3s.bu.tftpl", {
    hostname            = each.key
    address             = each.value.ip
    gateway             = var.network.gateway
    dns                 = join(";", local.dns)
    service             = each.value.role == "server" ? "k3s" : "k3s-agent"
    k3s_config          = yamlencode(local.k3s_config[each.key])
    ssh_authorized_keys = var.ssh_authorized_keys
    tailscale           = contains(keys(var.tailscale_authkeys), each.key)
    tailscale_authkey   = lookup(var.tailscale_authkeys, each.key, null)
    tailscale_hostname  = local.tailscale_names[each.key][0]
  })
}

resource "proxmox_download_file" "image" {
  for_each = toset([for n in values(var.k3s_nodes) : n.node])

  node_name    = each.key
  datastore_id = "local"
  content_type = "import"
  url          = var.image_url
}

resource "proxmox_virtual_environment_file" "k3s_ignition" {
  for_each = var.k3s_nodes

  node_name    = each.value.node
  datastore_id = "local"
  content_type = "snippets"

  source_raw {
    file_name = "${each.key}.ign"
    data      = data.ct_config.k3s[each.key].rendered
  }
}

resource "proxmox_virtual_environment_vm" "k3s" {
  for_each = var.k3s_nodes

  name      = each.key
  node_name = each.value.node
  tags      = ["k3s", each.value.role]
  on_boot   = true

  protection = var.protection

  machine       = "q35"
  scsi_hardware = "virtio-scsi-single"

  cpu {
    type  = "host"
    cores = each.value.cores
  }

  memory {
    dedicated = each.value.memory
  }

  operating_system {
    type = "l26"
  }

  agent {
    enabled = true
    timeout = "15m"
  }

  disk {
    datastore_id = var.datastore
    interface    = "scsi0"
    import_from  = proxmox_download_file.image[each.value.node].id
    size         = each.value.disk
    discard      = "on"
    ssd          = true
    iothread     = true
  }

  network_device {
    bridge  = var.bridge
    vlan_id = var.vlan_id

    firewall = true
  }

  initialization {
    datastore_id      = var.datastore
    user_data_file_id = proxmox_virtual_environment_file.k3s_ignition[each.key].id

    ip_config {
      ipv4 {
        address = each.value.ip
        gateway = var.network.gateway
      }
    }
  }

  serial_device {}

  vga {
    type = "serial0"
  }

  lifecycle {
    ignore_changes = [
      disk[0].import_from,
      initialization,
    ]
  }
}
