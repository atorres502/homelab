#!/usr/bin/env bash
# Provision a fresh Debian host into the media server described in this repo.
# Idempotent: safe to re-run; each step checks state before changing it.
#
# Usage: sudo ./scripts/bootstrap.sh
#   SERVICE_USER   user that owns the tunnel/VPN services (default: the sudo caller)
#   PLAYIT_BIN     path to the playit.gg agent binary (default: ~/playit)
#   SKIP_VPN=1     don't install the ProtonVPN boot unit
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SERVICE_USER=${SERVICE_USER:-${SUDO_USER:-}}

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

[[ $EUID -eq 0 ]] || { echo "Run with sudo." >&2; exit 1; }
[[ -n $SERVICE_USER ]] || { echo "Set SERVICE_USER." >&2; exit 1; }
grep -q '^ID=debian' /etc/os-release || echo "Warning: only tested on Debian 13." >&2

SERVICE_HOME=$(getent passwd "$SERVICE_USER" | cut -d: -f6)
SERVICE_UID=$(id -u "$SERVICE_USER")
PLAYIT_BIN=${PLAYIT_BIN:-$SERVICE_HOME/playit}

# 1. Headless box: never suspend.
log "Masking sleep targets"
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target >/dev/null

# 2. Base packages.
log "Installing base packages"
apt-get update -qq
apt-get install -y -qq curl screen samba >/dev/null

# 3. CasaOS (installs Docker + Compose plugin as a dependency).
if ! command -v casaos >/dev/null; then
  log "Installing CasaOS"
  curl -fsSL https://get.casaos.io | bash
else
  log "CasaOS already installed ($(casaos -v))"
fi

# 4. Samba: global settings + CasaOS-managed shares.
log "Installing Samba config"
install -m 644 "$REPO_ROOT/host/samba/smb.conf" /etc/samba/smb.conf
sed "s|@USER@|$SERVICE_USER|g" "$REPO_ROOT/host/samba/smb.casa.conf.tmpl" > /etc/samba/smb.casa.conf
testparm -s >/dev/null 2>&1 || { echo "Samba config failed testparm" >&2; exit 1; }
systemctl restart smbd
pdbedit -L 2>/dev/null | grep -q "^$SERVICE_USER:" \
  || echo "Note: run 'smbpasswd -a $SERVICE_USER' to give $SERVICE_USER write access to the shares." >&2

# 5. systemd units, rendered from templates.
render_unit() {
  local tmpl=$1 name
  name=$(basename "$tmpl" .tmpl)
  sed -e "s|@USER@|$SERVICE_USER|g" \
      -e "s|@HOME@|$SERVICE_HOME|g" \
      -e "s|@UID@|$SERVICE_UID|g" \
      -e "s|@PLAYIT_BIN@|$PLAYIT_BIN|g" \
      "$tmpl" > "/etc/systemd/system/$name"
  log "Installed $name"
}

render_unit "$REPO_ROOT/host/systemd/playit.service.tmpl"
[[ ${SKIP_VPN:-0} == 1 ]] || render_unit "$REPO_ROOT/host/systemd/protonvpn-boot.service.tmpl"

systemctl daemon-reload
systemctl enable playit.service >/dev/null
[[ ${SKIP_VPN:-0} == 1 ]] || systemctl enable protonvpn-boot.service >/dev/null
[[ -x $PLAYIT_BIN ]] || echo "Note: playit agent not found at $PLAYIT_BIN; download it before starting playit.service." >&2

# 6. Self-managed Compose stacks.
log "Deploying stacks"
"$REPO_ROOT/scripts/deploy.sh"

log "Done. Install the CasaOS apps from the UI or import casaos-apps/*/docker-compose.yml."
