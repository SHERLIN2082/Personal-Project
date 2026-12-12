#!/usr/bin/env bash
# Deploys the Christmas Wonderland API to Google Cloud Run (the same Google
# project as Firebase), using MongoDB (such as MongoDB Atlas).
#
#   deploy/cloudrun-deploy.sh <gcp-project-id> [--seed]
#
#   --seed  first (re)load event content and the participant list into the
#           database from this PC. Safe to repeat: documents are updated in place.
#
# Needs: gcloud CLI logged in (gcloud auth login), billing enabled on the
# project, and deploy/cloudrun.env with a real MONGODB_URI (or DATABASE_URL).
set -euo pipefail

PROJECT="${1:?usage: deploy/cloudrun-deploy.sh <gcp-project-id> [--seed]}"
SEED="${2:-}"
REGION="${REGION:-asia-south1}"          # Mumbai
SERVICE="${SERVICE:-wonderland-api}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/deploy/cloudrun.env"
API="$ROOT/Christmas-Wonderland-Api"

[ -f "$ENV_FILE" ] || { echo "deploy/cloudrun.env is missing"; exit 1; }
if ! grep -qE '^(MONGODB_URI|DATABASE_URL)=mongodb(\+srv)?://' "$ENV_FILE"; then
  echo "Set MONGODB_URI (or DATABASE_URL) in deploy/cloudrun.env first (from MongoDB Atlas > Connect)"; exit 1;
fi

if [ "$SEED" = "--seed" ]; then
  echo "==> Loading collections, content and participants into the database"
  (
    cd "$API"
    # Export only what the seed scripts need; never `source` the file
    # (values contain spaces and < > that a shell would interpret).
    for k in MONGODB_URI DATABASE_URL ALLOWED_EMAIL_DOMAIN ADMIN_EMAILS; do
      v="$(grep -m1 "^$k=" "$ENV_FILE" | cut -d= -f2- || true)"
      [ -n "$v" ] && export "$k=$v"
    done
    npm run --silent seed:content
    npm run --silent seed:participants
  )
fi

echo "==> Converting settings for Cloud Run"
YAML="$(mktemp)"
trap 'rm -f "$YAML"' EXIT
node -e '
  const fs = require("fs");
  const out = [];
  for (const line of fs.readFileSync(process.argv[1], "utf8").split(/\r?\n/)) {
    const m = line.match(/^([A-Z_][A-Z0-9_]*)=(.*)$/);
    if (!m || m[1] === "PORT") continue;            // Cloud Run sets PORT itself
    let v = m[2];
    if (/^".*"$/.test(v)) v = v.slice(1, -1);
    out.push(`${m[1]}: ${JSON.stringify(v)}`);
  }
  fs.writeFileSync(process.argv[2], out.join("\n") + "\n");
' "$ENV_FILE" "$YAML"

echo "==> Enabling Cloud Run and Cloud Build on $PROJECT"
gcloud services enable run.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com \
  --project "$PROJECT"

echo "==> Building and deploying $SERVICE to $REGION"
# max-instances=1: email batching and throttles are kept in memory.
# no-cpu-throttling: background email batches keep running after a response.
gcloud run deploy "$SERVICE" \
  --project "$PROJECT" --region "$REGION" \
  --source "$API" \
  --allow-unauthenticated \
  --min-instances 0 --max-instances 1 \
  --no-cpu-throttling --cpu 1 --memory 512Mi \
  --env-vars-file "$YAML" \
  --quiet

URL="$(gcloud run services describe "$SERVICE" --project "$PROJECT" --region "$REGION" --format 'value(status.url)')"
echo
echo "==> Live at: $URL"
echo "    Build the app with: --dart-define=API_BASE_URL=$URL"
