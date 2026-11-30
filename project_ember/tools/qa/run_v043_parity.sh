#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "\${1:-$(dirname "$0")/../..}" && pwd)"
GODOT_BIN="\${GODOT_BIN:-godot}"
ARTIFACT_ROOT="\${EMBER_QA_ARTIFACTS:-$PROJECT_ROOT/artifacts/qa}"
REPORT_FILE="\${EMBER_QA_REPORT:-$ARTIFACT_ROOT/B2-V043-FEATURE-OFF-PARITY.txt}"
LOG_FILE="\${EMBER_QA_LOG:-$ARTIFACT_ROOT/logs/v043-parity.log}"
mkdir -p "$(dirname "$REPORT_FILE")" "$(dirname "$LOG_FILE")"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot executable not found: $GODOT_BIN" >&2
  exit 2
fi

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
set +e
timeout 120s env HOME="$test_home" \
  XDG_CONFIG_HOME="$test_home/.config" \
  XDG_DATA_HOME="$test_home/.local/share" \
  GODOT_SILENCE_ROOT_WARNING=1 \
  "$GODOT_BIN" --headless --audio-driver Dummy --path "$PROJECT_ROOT" \
    --script res://tests/battle_v043_parity_smoke_test.gd \
    2>&1 | tee "$LOG_FILE"
status=\${PIPESTATUS[0]}
set -e

if [[ $status -ne 0 ]] \
  || grep -Eq 'SCRIPT ERROR:|Parse Error:|TEST FAILED:|ERROR: Failed to load|ERROR: Cannot open file' "$LOG_FILE" \
  || ! grep -Fq 'BATTLE_V043_PARITY_COMPLETE|scenarios=6' "$LOG_FILE"; then
  echo "v0.43-rc1 feature-off estimator/auto-resolver parity failed." >&2
  exit 1
fi

{
  echo "Project Ember v0.44-rc1 — abilities-OFF parity vs v0.43-rc1"
  echo "Frozen oracle: PR #23, commit bdbc6b11343b205ec06fe402516e6e918819cf9a."
  echo "Common forecast and auto-resolution fields must match within numeric tolerance 1e-6."
  echo
  grep -E '^BATTLE_V043_PARITY_(CASE|COMPLETE)\|' "$LOG_FILE"
} > "$REPORT_FILE"
echo "v0.43-rc1 parity report: $REPORT_FILE"
