#!/usr/bin/env bash

set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
log() { printf '\n==> %s\n' "$*"; }

ssh_key() {
  log "SSH key"
  mkdir -p /root/.ssh
  grep -qxF "$SSH_KEY" /root/.ssh/authorized_keys || printf '\n%s\n' "$SSH_KEY" >>/root/.ssh/authorized_keys
}

repositories() {
  log "Repositories"
  for f in $(grep -l enterprise.proxmox.com /etc/apt/sources.list.d/*.sources || true); do
    sed -i -e '/^Enabled:/d' -e '/^Types:/i Enabled: no' "$f"
  done
  cat >/etc/apt/sources.list.d/proxmox.sources <<EOF
Types: deb
URIs: http://download.proxmox.com/debian/$1
Suites: trixie
Components: $1-no-subscription
Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg
EOF
}

updates() {
  log "Updates"
  apt-get update
  apt-get -y -o Dpkg::Options::=--force-confold full-upgrade
  apt-get -y install jq curl
}

no_nag() {
  log "Web UI"
  cat >/usr/local/sbin/pve-no-nag <<'EOF'
#!/bin/sh
sed -i "s/status\.toLowerCase() !== 'active'/status.toLowerCase() == 'NoMoreNagging'/" \
  /usr/share/javascript/proxmox-widget-toolkit/proxmoxlib.js
EOF
  chmod 755 /usr/local/sbin/pve-no-nag
  echo 'DPkg::Post-Invoke { "/usr/local/sbin/pve-no-nag || true"; };' >/etc/apt/apt.conf.d/no-nag
  pve-no-nag
  grep -q NoMoreNagging /usr/share/javascript/proxmox-widget-toolkit/proxmoxlib.js || echo "popup NOT patched: proxmoxlib.js changed, check the sed of /usr/local/sbin/pve-no-nag"
}

tailnet() {
  log "Tailscale"
  command -v tailscale >/dev/null || curl -fsSL https://tailscale.com/install.sh | sh
  if ! tailscale status >/dev/null 2>&1; then
    : "${TS_OAUTH_SECRET:?run this with mise run node}"
    tailscale up --hostname="$(hostname -s)" --advertise-tags="$1" --auth-key=file:<(printf '%s?ephemeral=false&preauthorized=true' "$TS_OAUTH_SECRET")
  elif ! tailscale status --json | jq -e --arg tag "$1" '.Self.Tags // [] | index($tag)' >/dev/null; then
    echo "NOT tagged $1, so its key expires: disable the expiry in the Tailscale console"
  fi
}

reboot_notice() {
  newest=$(find /boot -maxdepth 1 -name 'vmlinuz-*' -printf '%f\n' | sed 's/^vmlinuz-//' | sort -V | tail -n1)
  [[ $newest == "$(uname -r)" ]] || log "You need to reboot"
}
