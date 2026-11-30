#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "${1:-$(dirname "$0")/../..}" && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
ARTIFACT_ROOT="${EMBER_QA_ARTIFACTS:-$PROJECT_ROOT/artifacts/leyline-diagnostic}"
mkdir -p "$ARTIFACT_ROOT"
LOG_FILE="$ARTIFACT_ROOT/campaign-balance-v042.log"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot executable not found: $GODOT_BIN" >&2
  exit 2
fi

set +e
timeout 900s "$GODOT_BIN" --headless --audio-driver Dummy --path "$PROJECT_ROOT" \
  --script res://tests/experiments/campaign_balance_v042_diagnostic_smoke_test.gd 2>&1 | tee "$LOG_FILE"
status=${PIPESTATUS[0]}
set -e

if [[ $status -ne 0 ]] \
  || grep -Eq 'SCRIPT ERROR:|Parse Error:|TEST FAILED:|ERROR: Failed to load|ERROR: Cannot open file' "$LOG_FILE" \
  || ! grep -Fq 'BALANCE_DIAGNOSTIC_COMPLETE|' "$LOG_FILE"; then
  echo "Leyline v0.42 diagnostic did not complete cleanly." >&2
  exit 1
fi

echo "Leyline v0.42 diagnostic log: $LOG_FILE"
