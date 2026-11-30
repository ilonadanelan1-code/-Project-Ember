#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
PROJECT_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
PRIVATE_REPO="${EMBER_PRIVATE_ASSETS_REPO:-ilonadanelan1-code/ember-private-assets}"
RELEASE_TAG="${EMBER_PRIVATE_ASSETS_TAG:-commander-art-v045}"
ASSET_PATH="${1:-}"

if [[ -z "${GH_TOKEN:-}" ]]; then
  echo "ERROR: EMBER_PRIVATE_ASSETS_WRITE_TOKEN is required to publish playable builds privately." >&2
  exit 2
fi
if [[ -z "$ASSET_PATH" || ! -s "$ASSET_PATH" ]]; then
  echo "ERROR: playable release asset is missing or empty: $ASSET_PATH" >&2
  exit 3
fi

command -v gh >/dev/null 2>&1 || { echo "ERROR: GitHub CLI (gh) is required." >&2; exit 4; }
gh release view "$RELEASE_TAG" --repo "$PRIVATE_REPO" >/dev/null
gh release upload "$RELEASE_TAG" "$ASSET_PATH" --repo "$PRIVATE_REPO" --clobber
printf 'PRIVATE_PLAYABLE_RELEASE_UPLOAD|status=uploaded|repo=%s|tag=%s|asset=%s\n' \
  "$PRIVATE_REPO" "$RELEASE_TAG" "$(basename "$ASSET_PATH")"
