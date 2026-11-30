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

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
set +e
timeout 900s env HOME="$test_home" \
  XDG_CONFIG_HOME="$test_home/.config" \
  XDG_DATA_HOME="$test_home/.local/share" \
  GODOT_SILENCE_ROOT_WARNING=1 \
  "$GODOT_BIN" --headless --audio-driver Dummy --path "$PROJECT_ROOT" \
    res://tests/experiments/tactical_scene_vs_auto_benchmark.tscn \
    2>&1 | tee "$LOG_FILE"
status=${PIPESTATUS[0]}
set -e

reported_errors="$(grep -En 'SCRIPT ERROR:|Parse Error:|TEST FAILED:|ERROR: Failed to load|ERROR: Cannot open file|ERROR:' "$LOG_FILE" | grep -Fv 'ERROR: Parameter "m" is null.' || true)"
expected='TACTICAL_SCENE_VS_AUTO_COMPLETE|scenarios=16|profiles=8|orientations=2|criterion=pass'
if [[ $status -ne 0 ]] || [[ -n "$reported_errors" ]] || ! grep -Fq "$expected" "$LOG_FILE"; then
  printf '%s\n' "$reported_errors" >&2
  echo "Headless real-scene versus auto-resolver benchmark failed or could not complete." >&2
  exit 1
fi

{
  echo "Project Ember v0.44-rc1 — auto-resolution vs actual tactical scene"
  echo "Scene: res://scenes/combat_test.tscn; both teams use production BattleUnit AI."
  echo "Test-only symmetry adapter: detection range 32 for both sides; team-0 mirrors team-1 AUTO retreat/re-engage and legacy Rally triggers."
  echo "This adapter is inside the benchmark only; combat_test.gd and battle_unit.gd remain unchanged."
  echo "Hero abilities OFF; legacy Rally trigger is mirrored; 8 compositions × 2 mirrored orientations = 16 live battles."
  echo "Criterion: mean auto player-survivor fraction must not exceed the actual scene."
  echo
  grep -E '^TACTICAL_SCENE_VS_AUTO_(CASE|SUMMARY|COMPLETE)\|' "$LOG_FILE"
} > "$REPORT_FILE"
echo "Headless real-battle comparison report: $REPORT_FILE"
