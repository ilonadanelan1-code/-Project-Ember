#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "${1:-$(dirname "$0")/../..}" && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
ARTIFACT_ROOT="${EMBER_QA_ARTIFACTS:-$PROJECT_ROOT/artifacts/qa}"
REPORT_FILE="${EMBER_QA_REPORT:-$ARTIFACT_ROOT/B2-AUTO-VS-TACTICAL-ABILITIES-ON.txt}"
LOG_FILE="${EMBER_QA_LOG:-$ARTIFACT_ROOT/logs/tactical-scene-vs-auto-abilities-on.log}"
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
    res://tests/experiments/tactical_scene_abilities_vs_auto_benchmark.tscn \
    2>&1 | tee "$LOG_FILE"
status=${PIPESTATUS[0]}
set -e

reported_errors="$(grep -En 'SCRIPT ERROR:|Parse Error:|TEST FAILED:|ERROR: Failed to load|ERROR: Cannot open file|ERROR:' "$LOG_FILE" | grep -Fv 'ERROR: Parameter "m" is null.' || true)"
expected='TACTICAL_SCENE_ABILITIES_ON_SUMMARY|pairs=16'
if [[ $status -ne 0 ]] || [[ -n "$reported_errors" ]] \
  || ! grep -Fq "$expected" "$LOG_FILE" \
  || ! grep -Fq 'player_live_uses=' "$LOG_FILE" \
  || ! grep -Fq 'enemy_live_uses=' "$LOG_FILE" \
  || ! grep -Fq 'corridor=pass' "$LOG_FILE"; then
  printf '%s\n' "$reported_errors" >&2
  echo "Ability-enabled tactical scene versus auto-resolution regression failed." >&2
  exit 1
fi

{
  echo "Project Ember v0.45-rc1 — ability-enabled tactical scene vs automatic resolution"
  echo "Mode: symmetric production auto rules with mirrored player-side ability policy."
  echo "Hero ability setting: ON. Enemy campaign turn: 31 (all four abilities unlocked)."
  echo "Eight compositions × two mirrored orientations."
  echo "Base loss multiplier: $(grep -E '^const AUTO_BATTLE_LOSS_MULTIPLIER' "$PROJECT_ROOT/scripts/battle_balance_catalog.gd" | sed -E 's/.*: float = ([0-9.]+).*/\1/')"
  echo "Spear-vs-cavalry relief: $(grep -E '^const AUTO_BATTLE_COUNTER_LOSS_RELIEF' "$PROJECT_ROOT/scripts/battle_balance_catalog.gd" | sed -E 's/.*: float = ([0-9.]+).*/\1/')"
  echo
  grep -E '^TACTICAL_SCENE_ABILITIES_ON_(START|CASE|SUMMARY)\|' "$LOG_FILE"
} > "$REPORT_FILE"
echo "Ability-enabled tactical comparison report: $REPORT_FILE"
