#!/usr/bin/env bash

[[ $(proxmox-backup-manager version) == "proxmox-backup-server 4."* ]] || { echo "expects Proxmox Backup Server 4" >&2; exit 1; }

log "Nothing to do yet"
