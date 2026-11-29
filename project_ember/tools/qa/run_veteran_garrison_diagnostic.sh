#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "${1:-$(dirname "$0")/../..}" && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
ARTIFACT_ROOT="${EMBER_QA_ARTIFACTS:-$PROJECT_ROOT/artifacts/qa}"
LOG_ROOT="$ARTIFACT_ROOT/logs"
mkdir -p "$LOG_ROOT"
LOG_FILE="$LOG_ROOT/garrison-difficulty-180-turn.log"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot executable not found: $GODOT_BIN" >&2
  exit 2
fi

set +e
timeout 1200s "$GODOT_BIN" --headless --audio-driver Dummy --path "$PROJECT_ROOT" \
  --script res://tests/experiments/campaign_balance_garrison_difficulty_smoke_test.gd 2>&1 | tee "$LOG_FILE"
status=${PIPESTATUS[0]}
set -e

if [[ $status -ne 0 ]] \
  || grep -Eq 'SCRIPT ERROR:|Parse Error:|TEST FAILED:|ERROR: Failed to load|ERROR: Cannot open file' "$LOG_FILE" \
  || ! grep -Fq 'HERO_ABILITY_CAMPAIGN_REGRESSION_COMPLETE|' "$LOG_FILE"; then
  echo "B2 abilities-off/on paired campaign regression did not complete cleanly." >&2
  exit 1
fi

echo "Garrison difficulty diagnostic log: $LOG_FILE"
