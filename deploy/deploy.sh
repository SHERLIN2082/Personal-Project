#!/usr/bin/env bash
# Deploys the Christmas Wonderland API next to grubbd on the VM.
#
#   deploy/deploy.sh <ssh-user>@<vm-host> [--seed]
#
#   --seed   also (re)load event content and the participant list.
#            Safe to repeat: rows are updated in place, never duplicated.
#
# Needs: ssh access with docker rights on the VM, and deploy/api.env.
set -euo pipefail

TARGET="${1:?usage: deploy/deploy.sh user@host [--seed]}"
SEED="${2:-}"
KEY="${SSH_KEY:-$HOME/.ssh/grubbd_ed25519}"
REMOTE_DIR="${REMOTE_DIR:-/opt/christmas-wonderland}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SSH=(ssh -i "$KEY" -o BatchMode=yes "$TARGET")

[ -f "$ROOT/deploy/api.env" ] || { echo "deploy/api.env is missing"; exit 1; }

echo "==> Packing the API"
BUNDLE="$ROOT/deploy/wonderland-bundle.tar.gz"
tar -czf "$BUNDLE" -C "$ROOT" \
  --exclude='node_modules' --exclude='dist' --exclude='coverage' \
  --exclude='.env' --exclude='*.log' \
  Christmas-Wonderland-Api deploy/docker-compose.vm.yml deploy/api.env

echo "==> Uploading to $TARGET:$REMOTE_DIR"
"${SSH[@]}" "sudo mkdir -p '$REMOTE_DIR' && sudo chown \"\$(id -un)\" '$REMOTE_DIR'"
scp -i "$KEY" -o BatchMode=yes "$BUNDLE" "$TARGET:$REMOTE_DIR/bundle.tar.gz"
rm -f "$BUNDLE"

echo "==> Building and starting (project 'wonderland'; grubbd is not touched)"
"${SSH[@]}" bash -s -- "$REMOTE_DIR" "$SEED" <<'REMOTE'
set -euo pipefail
cd "$1"
rm -rf Christmas-Wonderland-Api
tar -xzf bundle.tar.gz && rm bundle.tar.gz
mv -f deploy/docker-compose.vm.yml docker-compose.yml
mv -f deploy/api.env api.env && chmod 600 api.env && rmdir deploy
DC="docker compose"; docker ps >/dev/null 2>&1 || DC="sudo docker compose"
$DC up -d --build
if [ "${2:-}" = "--seed" ]; then
  echo "==> Seeding content and participants"
  $DC run --rm --no-deps api node dist/seed/seed-content.js
  $DC run --rm --no-deps api node dist/seed/seed-participants.js
  $DC restart api
fi
$DC ps
REMOTE

echo "==> Done. API: http://${TARGET#*@}:${WONDERLAND_PORT:-3100}"
