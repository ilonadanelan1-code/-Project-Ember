#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "\${1:-$(dirname "$0")/../..}" && pwd)"
GODOT_BIN="\${GODOT_BIN:-godot}"
ARTIFACT_ROOT="\${EMBER_QA_ARTIFACTS:-$PROJECT_ROOT/artifacts/qa}"
LOG_ROOT="$ARTIFACT_ROOT/logs"
REPORT_FILE="\${EMBER_QA_REPORT:-$ARTIFACT_ROOT/B2-HERO-ABILITY-REGRESSION.txt}"
mkdir -p "$LOG_ROOT" "$(dirname "$REPORT_FILE")"
LOG_FILE="$LOG_ROOT/hero-ability-regression.log"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot executable not found: $GODOT_BIN" >&2
  exit 2
fi

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
set +e
timeout 600s env HOME="$test_home" \
  XDG_CONFIG_HOME="$test_home/.config" \
  XDG_DATA_HOME="$test_home/.local/share" \
  GODOT_SILENCE_ROOT_WARNING=1 \
  "$GODOT_BIN" --headless --audio-driver Dummy --path "$PROJECT_ROOT" \
    --script res://tests/experiments/hero_ability_campaign_regression_smoke_test.gd \
    2>&1 | tee "$LOG_FILE"
status=\${PIPESTATUS[0]}
set -e

expected='HERO_ABILITY_REGRESSION_COMPLETE|scenarios=288|paired=288|estimators=576|auto_resolutions=576|loadouts=6|campaigns=48'
if [[ $status -ne 0 ]] \
  || grep -Eq 'SCRIPT ERROR:|Parse Error:|TEST FAILED:|ERROR: Failed to load|ERROR: Cannot open file' "$LOG_FILE" \
  || ! grep -Fq "$expected" "$LOG_FILE"; then
  echo "B2 288-pair army-composition and hero-unlock regression did not complete cleanly." >&2
  exit 1
fi

{
  echo "Project Ember v0.44-rc1 — B2 expanded paired regression"
  echo "Coverage: 6 army/hero profiles × 16 seeds × 3 world sizes = 288 pairs."
  echo "Per pair: estimator + auto-resolution with abilities OFF, then ON."
  echo
  echo "|Profile|Pairs|OFF win chance|ON win chance|Delta|Delta range|Uses (player/enemy)|"
  echo "|---|---:|---:|---:|---:|---:|---:|"
  while IFS= read -r line; do
    profile="$(sed -n 's/.*|id=\([^|]*\).*/\1/p' <<<"$line")"
    pairs="$(sed -n 's/.*|pairs=\([^|]*\).*/\1/p' <<<"$line")"
    off="$(sed -n 's/.*|avg_off=\([^|]*\).*/\1/p' <<<"$line")"
    on="$(sed -n 's/.*|avg_on=\([^|]*\).*/\1/p' <<<"$line")"
    delta="$(sed -n 's/.*|avg_delta=\([^|]*\).*/\1/p' <<<"$line")"
    min_delta="$(sed -n 's/.*|min_delta=\([^|]*\).*/\1/p' <<<"$line")"
    max_delta="$(sed -n 's/.*|max_delta=\([^|]*\).*/\1/p' <<<"$line")"
    player_uses="$(sed -n 's/.*|player_uses=\([^|]*\).*/\1/p' <<<"$line")"
    enemy_uses="$(sed -n 's/.*|enemy_uses=\([^|]*\).*/\1/p' <<<"$line")"
    echo "|$profile|$pairs|$off%|$on%|$delta pp|$min_delta…$max_delta pp|$player_uses / $enemy_uses|"
  done < <(grep -E '^HERO_ABILITY_PROFILE\|' "$LOG_FILE")
  echo
  grep -E '^HERO_ABILITY_REGRESSION_COMPLETE\|' "$LOG_FILE"
} > "$REPORT_FILE"

grep -E '^HERO_ABILITY_PROFILE\|' "$LOG_FILE"
grep -E '^HERO_ABILITY_REGRESSION_COMPLETE\|' "$LOG_FILE"
echo "B2 expanded regression report: $REPORT_FILE"
