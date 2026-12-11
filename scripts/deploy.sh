#!/usr/bin/env bash
# Build and (re)deploy every self-managed Compose stack under stacks/.
#
# Usage: ./scripts/deploy.sh [stack ...]    (default: all stacks)
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$REPO_ROOT/stacks"

stacks=("$@")
if [[ ${#stacks[@]} -eq 0 ]]; then
  for d in */; do stacks+=("${d%/}"); done
fi

for stack in "${stacks[@]}"; do
  [[ -f $stack/docker-compose.yml ]] || { echo "skip $stack: no docker-compose.yml"; continue; }
  if [[ -f $stack/.env.example && ! -f $stack/.env ]]; then
    echo "skip $stack: copy $stack/.env.example to $stack/.env and fill it in first" >&2
    continue
  fi
  echo "==> $stack"
  docker compose --project-directory "$stack" up -d --build --remove-orphans
done
