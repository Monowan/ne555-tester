#!/usr/bin/env bash
# ci_run.sh — local orchestration for hw_pipeline via GitHub Actions.
#
# Reads .env, pushes to main, polls Actions runs via curl+jwt/jq,
# downloads final-bundle artifact, prints report paths.
#
# Requirements: bash, git, curl, jq (no python3, no KiCad locally).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ENV_FILE="$ROOT_DIR/.env"

# --- load .env ---------------------------------------------------------------
if [[ ! -f "$ENV_FILE" ]]; then
  echo "ERROR: $ENV_FILE not found. Copy .env.example to .env and fill it." >&2
  exit 1
fi
# shellcheck disable=SC1090
set -a; . "$ENV_FILE"; set +a

: "${GITHUB_OWNER:?Set GITHUB_OWNER in .env}"
: "${GITHUB_REPO:?Set GITHUB_REPO in .env}"
: "${GITHUB_TOKEN:?Set GITHUB_TOKEN in .env (fine-grained PAT: Contents RW, Actions R)}"

API="https://api.github.com/repos/$GITHUB_OWNER/$GITHUB_REPO"
AUTH_HEADER="Authorization: Bearer $GITHUB_TOKEN"
ACCEPT_HEADER="Accept: application/vnd.github+json"

# --- git / remote ------------------------------------------------------------
cd "$ROOT_DIR"

if [[ ! -d .git ]]; then
  git init -q
  git add -A
  git commit -qm "chore: initial hw_pipeline scaffold"
fi

REMOTE_URL="https://x-access-token:$GITHUB_TOKEN@github.com/$GITHUB_OWNER/$GITHUB_REPO.git"

if ! git remote get-url origin >/dev/null 2>&1; then
  git remote add origin "$REMOTE_URL"
else
  git remote set-url origin "$REMOTE_URL"
fi

git add -A
if git diff --cached --quiet; then
  echo "No changes to commit."
else
  git commit -qm "chore: hw_pipeline update $(date -u +%Y%m%d%H%M%Z)"
fi

echo "Pushing to main..."
git push -u origin main

# --- find latest workflow run ------------------------------------------------
echo "Waiting for Actions run to complete..."
RUN_ID=""
for attempt in $(seq 1 60); do
  RUN_ID=$(curl -sS -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" \
    "$API/actions/workflows/build.yml/runs?branch=main&per_page=1" \
    | jq -r '.workflow_runs[0].id // empty')

  if [[ -n "$RUN_ID" ]]; then
    STATUS=$(curl -sS -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" \
      "$API/actions/runs/$RUN_ID" | jq -r '.status // ""')
    CONCLUSION=$(curl -sS -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" \
      "$API/actions/runs/$RUN_ID" | jq -r '.conclusion // ""')
    echo "attempt $attempt: run $RUN_ID status=$STATUS conclusion=$CONCLUSION"
    if [[ "$STATUS" == "completed" ]]; then
      break
    fi
  fi
  sleep 10
done

if [[ -z "$RUN_ID" ]]; then
  echo "ERROR: no workflow run found" >&2
  exit 1
fi

if [[ "$CONCLUSION" != "success" && "$CONCLUSION" != "" ]]; then
  echo "WARNING: run conclusion=$CONCLUSION (check logs on GitHub)" >&2
fi

# --- download final-bundle artifact ------------------------------------------
ARTIFACT_NAME="final-bundle"
DOWNLOAD_DIR="$ROOT_DIR/out"
mkdir -p "$DOWNLOAD_DIR"

ARTIFACT_ID=$(curl -sS -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" \
  "$API/actions/runs/$RUN_ID/artifacts" \
  | jq -r --arg name "$ARTIFACT_NAME" '.artifacts[] | select(.name==$name) | .id // empty')

if [[ -z "$ARTIFACT_ID" ]]; then
  echo "ERROR: artifact '$ARTIFACT_NAME' not found in run $RUN_ID" >&2
  exit 1
fi

curl -sS -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" \
  -o "$DOWNLOAD_DIR/final-bundle.zip" \
  "$API/actions/artifacts/$ARTIFACT_ID/zip"

unzip -o -q "$DOWNLOAD_DIR/final-bundle.zip" -d "$DOWNLOAD_DIR"
rm -f "$DOWNLOAD_DIR/final-bundle.zip"

# --- print results -----------------------------------------------------------
echo ""
echo "=== Pipeline complete. Run ID: $RUN_ID ==="
echo "Artifacts extracted to: $DOWNLOAD_DIR"

echo ""
echo "--- Reports ---"
find "$DOWNLOAD_DIR/reports" -type f 2>/dev/null | sort || true

echo ""
echo "--- PCB outputs ---"
find "$DOWNLOAD_DIR/pcb" -type f 2>/dev/null | sort || true

echo ""
echo "--- Enclosure ---"
find "$DOWNLOAD_DIR/enclosure" -type f 2>/dev/null | sort || true

echo ""
echo "--- Docs ---"
find "$DOWNLOAD_DIR/docs" -type f 2>/dev/null | sort || true

echo ""
echo "Key outputs:"
echo "  ERC:    $DOWNLOAD_DIR/reports/erc.json"
echo "  DRC:    $DOWNLOAD_DIR/reports/drc.json"
echo "  Layer:  $DOWNLOAD_DIR/reports/single_layer.json"
echo "  OpenSCAD log: $DOWNLOAD_DIR/reports/openscad.log"
echo "  STL:    $DOWNLOAD_DIR/enclosure/box.stl"
echo "  PNG:    $DOWNLOAD_DIR/enclosure/box_iso.png"
echo "  PDF:    $DOWNLOAD_DIR/docs/report.pdf"
