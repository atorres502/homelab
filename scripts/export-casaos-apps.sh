#!/usr/bin/env bash
# Export CasaOS-managed app definitions into this repo, with secrets redacted.
#
# CasaOS stores each installed app's compose file under /var/lib/casaos/apps/<app>/
# (root-owned). This copies them into casaos-apps/ and scrubs anything that looks
# like a credential so the result is safe to commit.
#
# Usage: sudo ./scripts/export-casaos-apps.sh
set -euo pipefail

SRC=${CASAOS_APPS_DIR:-/var/lib/casaos/apps}
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
DEST="$REPO_ROOT/casaos-apps"
OWNER=${SUDO_USER:-$(id -un)}
# Apps to leave out of the repo. Uptime Kuma runs from stacks/uptime-kuma instead.
# Any app whose folder git ignores (.gitignore or .git/info/exclude) is skipped too.
EXCLUDE_APPS=${EXCLUDE_APPS:-uptimekuma}

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo: $SRC is root-only." >&2
  exit 1
fi

# Keys whose values must never be committed (case-insensitive, matched as substrings).
SECRET_KEYS='AUTHKEY|AUTH_KEY|PASSWORD|PASSWD|SECRET|TOKEN|API_KEY|APIKEY|PRIVATE|CLAIM|WEBUI_PASS'

redact() {
  sed -E \
    -e "s/^([[:space:]]*-?[[:space:]]*[A-Za-z0-9_]*(${SECRET_KEYS})[A-Za-z0-9_]*[[:space:]]*[:=][[:space:]]*).+$/\1REDACTED/I" \
    -e 's/tskey-[A-Za-z0-9-]+/tskey-REDACTED/g' \
    -e 's/(PUID|PGID)([:=][[:space:]]*"?)[0-9]+/\1\21000/g' \
    "$1"
}

mkdir -p "$DEST"
for app_dir in "$SRC"/*/; do
  app=$(basename "$app_dir")
  compose="$app_dir/docker-compose.yml"
  [[ -f $compose ]] || continue
  [[ " $EXCLUDE_APPS " == *" $app "* ]] && { echo "skipped $app"; continue; }
  git -c safe.directory="$REPO_ROOT" -C "$REPO_ROOT" check-ignore -q "casaos-apps/$app/docker-compose.yml" \
    && { echo "skipped $app (git-ignored)"; continue; }
  mkdir -p "$DEST/$app"
  redact "$compose" > "$DEST/$app/docker-compose.yml"
  python3 -I "$REPO_ROOT/scripts/trim_casaos.py" "$DEST/$app/docker-compose.yml"
  echo "exported $app"
done

chown -R "$OWNER": "$DEST"

echo
echo "Done. Review before committing:"
echo "  grep -rniE 'REDACTED|tskey|password|token' $DEST"
