#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "${1:-$(dirname "$0")/../..}" && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
ARTIFACT_ROOT="${EMBER_QA_ARTIFACTS:-$PROJECT_ROOT/artifacts/qa}"
REPORT_FILE="${EMBER_QA_REPORT:-$ARTIFACT_ROOT/B2-AUTO-VS-TACTICAL.txt}"
LOG_FILE="${EMBER_QA_LOG:-$ARTIFACT_ROOT/logs/tactical-scene-vs-auto.log}"
mkdir -p "$(dirname "$REPORT_FILE")" "$(dirname "$LOG_FILE")"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot executable not found: $GODOT_BIN" >&2
  exit 2
fi

REQUIRE_ASYMMETRIC_PASS="${EMBER_REQUIRE_ASYMMETRIC_PASS:-0}"
test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
set +e
timeout 900s env HOME="$test_home" \
  XDG_CONFIG_HOME="$test_home/.config" \
  XDG_DATA_HOME="$test_home/.local/share" \
  EMBER_REQUIRE_ASYMMETRIC_PASS="$REQUIRE_ASYMMETRIC_PASS" \
  GODOT_SILENCE_ROOT_WARNING=1 \
  "$GODOT_BIN" --headless --audio-driver Dummy --path "$PROJECT_ROOT" \
    res://tests/experiments/tactical_scene_vs_auto_benchmark.tscn \
    2>&1 | tee "$LOG_FILE"
status=${PIPESTATUS[0]}
set -e

reported_errors="$(grep -En 'SCRIPT ERROR:|Parse Error:|TEST FAILED:|ERROR: Failed to load|ERROR: Cannot open file|ERROR:' "$LOG_FILE" | grep -Fv 'ERROR: Parameter "m" is null.' || true)"
symmetric_expected='TACTICAL_SCENE_VS_AUTO_SYMMETRIC_COMPLETE|pairs=16'
asymmetric_expected='TACTICAL_SCENE_VS_AUTO_ASYMMETRIC_COMPLETE|pairs=16'
asymmetric_pass='TACTICAL_SCENE_VS_AUTO_ASYMMETRIC_COMPLETE|pairs=16|profiles=8|orientations=2|criterion=pass'
asymmetric_corridor='TACTICAL_SCENE_FORECAST_CORRIDOR|mode=asymmetric'
if [[ $status -ne 0 ]] || [[ -n "$reported_errors" ]] \
  || ! grep -Fq "$symmetric_expected" "$LOG_FILE" \
  || ! grep -Fq "$asymmetric_expected" "$LOG_FILE" \
  || { [[ "$REQUIRE_ASYMMETRIC_PASS" == "1" ]] && { \
       ! grep -Fq "$asymmetric_pass" "$LOG_FILE" \
       || ! grep -Fq "$asymmetric_corridor" "$LOG_FILE" \
       || ! grep -Fq 'corridor=pass' "$LOG_FILE"; \
     }; }; then
  printf '%s\n' "$reported_errors" >&2
  echo "Headless real-scene versus auto-resolver benchmark failed or could not complete." >&2
  exit 1
fi

{
  echo "Project Ember v0.45-rc1 — calibrated auto-resolution vs actual tactical scene"
  echo "Base loss multiplier: AUTO_BATTLE_LOSS_MULTIPLIER=$(
    grep -E '^const AUTO_BATTLE_LOSS_MULTIPLIER' "$PROJECT_ROOT/scripts/battle_balance_catalog.gd" | sed -E 's/.*: float = ([0-9.]+).*/\1/'
  )"
  echo "Spear-vs-cavalry relief: AUTO_BATTLE_COUNTER_LOSS_RELIEF=$(
    grep -E '^const AUTO_BATTLE_COUNTER_LOSS_RELIEF' "$PROJECT_ROOT/scripts/battle_balance_catalog.gd" | sed -E 's/.*: float = ([0-9.]+).*/\1/'
  )"
  echo "Both modes use production combat_test.tscn and production BattleUnit scripts."
  echo "Symmetric mode: test-only adapter equalizes detection, retreat/re-engage and legacy Rally."
  echo "Asymmetric mode: ordinary player-side rules vs ordinary team-1 AI; no adapter."
  echo "Each mode: 8 compositions × 2 mirrored orientations = 16 pairs."
  echo "The report compares raw and calibrated auto survivors; spear-vs-cavalry relief is proportional to both army shares."
  echo "Asymmetric cases must stay within a 0.25 survival-fraction error; the average auto result must not over-retain."
  echo "Strict gate: EMBER_REQUIRE_ASYMMETRIC_PASS=$REQUIRE_ASYMMETRIC_PASS"
  echo
  grep -E '^TACTICAL_SCENE_(VS_AUTO_(CASE|SUMMARY|SYMMETRIC_COMPLETE|ASYMMETRIC_COMPLETE|ALL_COMPLETE)|FORECAST_CORRIDOR|CALIBRATION_CANDIDATE)\|' "$LOG_FILE"
} > "$REPORT_FILE"
echo "Headless real-battle comparison report: $REPORT_FILE"
