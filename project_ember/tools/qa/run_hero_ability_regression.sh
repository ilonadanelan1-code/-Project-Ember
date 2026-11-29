#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "${1:-$(dirname "$0")/../..}" && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
ARTIFACT_ROOT="${EMBER_QA_ARTIFACTS:-$PROJECT_ROOT/artifacts/qa}"
LOG_ROOT="$ARTIFACT_ROOT/logs"
REPORT_FILE="${EMBER_QA_REPORT:-$ARTIFACT_ROOT/hero-ability-regression-report.txt}"
mkdir -p "$LOG_ROOT" "$(dirname "$REPORT_FILE")"
LOG_FILE="$LOG_ROOT/hero-ability-regression.log"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot executable not found: $GODOT_BIN" >&2
  exit 2
fi

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
set +e
timeout 360s env HOME="$test_home" \
  XDG_CONFIG_HOME="$test_home/.config" \
  XDG_DATA_HOME="$test_home/.local/share" \
  GODOT_SILENCE_ROOT_WARNING=1 \
  "$GODOT_BIN" --headless --audio-driver Dummy --path "$PROJECT_ROOT" \
    --script res://tests/experiments/hero_ability_campaign_regression_smoke_test.gd \
    2>&1 | tee "$LOG_FILE"
status=${PIPESTATUS[0]}
set -e

if [[ $status -ne 0 ]] \
  || grep -Eq 'SCRIPT ERROR:|Parse Error:|TEST FAILED:|ERROR: Failed to load|ERROR: Cannot open file' "$LOG_FILE" \
  || ! grep -Fq 'HERO_ABILITY_REGRESSION_COMPLETE|scenarios=48|paired=48|estimators=96|auto_resolutions=96' "$LOG_FILE"; then
  echo "B2 48-scenario forecast/auto-resolver regression did not complete cleanly." >&2
  exit 1
fi

grep -E '^HERO_ABILITY_(SCENARIO|REGRESSION_WORLD|REGRESSION_COMPLETE)\|' "$LOG_FILE" > "$REPORT_FILE"
echo "B2 regression report: $REPORT_FILE"
