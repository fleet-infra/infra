#!/usr/bin/env bash

env="${1:?usage: pve-node.sh <dev|prod>}"
[[ $(pveversion) == pve-manager/9.* ]] || { echo "expects Proxmox VE 9" >&2; exit 1; }

ssh_key
repositories pve
updates
no_nag

log "Storage"
content=$(pvesh get /storage/local --output-format json | jq -er '.content / "," + ["snippets", "import"] | unique | join(",")')
pvesm set local --content "$content"

if [[ $env == prod ]]; then
  tailnet tag:pve
fi

log "OpenTofu"
privs=(
  Datastore.Allocate Datastore.AllocateSpace Datastore.AllocateTemplate Datastore.Audit
  SDN.Audit SDN.Use
  Sys.AccessNetwork Sys.Audit Sys.Modify
  VM.Allocate VM.Audit VM.GuestAgent.Audit VM.PowerMgmt
  VM.Config.CDROM VM.Config.CPU VM.Config.Cloudinit VM.Config.Disk
  VM.Config.HWType VM.Config.Memory VM.Config.Network VM.Config.Options
)
pveum role add OpenTofu 2>/dev/null || true
pveum role modify OpenTofu --privs "${privs[*]}"
pveum user add tofu@pve 2>/dev/null || true
pveum acl modify / --users tofu@pve --roles OpenTofu
if pveum user token list tofu@pve --output-format json | jq -e 'any(.tokenid == "infra")' >/dev/null; then
  echo "token already there"
else
  token=$(pveum user token add tofu@pve infra --privsep 0 --output-format json | jq -er .value)
  echo "TF_VAR_proxmox_api_token: tofu@pve!infra=$token"
fi

reboot_notice
log "Done"
