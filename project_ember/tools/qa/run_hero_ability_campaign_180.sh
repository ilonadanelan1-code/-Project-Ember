#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "${1:-$(dirname "$0")/../..}" && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
ARTIFACT_ROOT="${EMBER_QA_ARTIFACTS:-$PROJECT_ROOT/artifacts/qa}"
REPORT_FILE="${EMBER_QA_REPORT:-$ARTIFACT_ROOT/B2-CAMPAIGN-180-OFF-ON.txt}"
LOG_ROOT="$ARTIFACT_ROOT/logs"
LOG_FILE="$LOG_ROOT/hero-ability-campaign-180.log"
mkdir -p "$(dirname "$REPORT_FILE")" "$LOG_ROOT"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot executable not found: $GODOT_BIN" >&2
  exit 2
fi

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
set +e
timeout 2400s env HOME="$test_home" \
  XDG_CONFIG_HOME="$test_home/.config" \
  XDG_DATA_HOME="$test_home/.local/share" \
  GODOT_SILENCE_ROOT_WARNING=1 \
  "$GODOT_BIN" --headless --audio-driver Dummy --path "$PROJECT_ROOT" \
    --script res://tests/experiments/hero_ability_campaign_180_smoke_test.gd \
    2>&1 | tee "$LOG_FILE"
status=${PIPESTATUS[0]}
set -e

expected='HERO_ABILITY_CAMPAIGN_180_COMPLETE|difficulty=standard|world_profiles=3|seeds=16|requested_turns=180|scenarios_per_mode=48'
if [[ $status -ne 0 ]] \
  || grep -Eq 'SCRIPT ERROR:|Parse Error:|TEST FAILED:|ERROR: Failed to load|ERROR: Cannot open file' "$LOG_FILE" \
  || ! grep -Fq "$expected" "$LOG_FILE"; then
  echo "B2 abilities OFF/ON 180-turn campaign regression did not complete cleanly." >&2
  exit 1
fi

{
  echo "Project Ember v0.44-rc1 — Standard 180-turn campaign, abilities OFF vs ON"
  echo "Matched seeds: 16; world profiles: small, standard, large; requested turns: 180 per campaign."
  echo "Both cohorts use the production CampaignBalanceExperimentRunner with the same map-placement coefficient."
  echo "The report compares AI magic victories, AI gold, gold per living realm, cleared nexuses and cleared POIs."
  echo
  grep -E '^HERO_ABILITY_CAMPAIGN_180_(WORLD|SUMMARY|COMPLETE)\|' "$LOG_FILE"
} > "$REPORT_FILE"
echo "B2 180-turn campaign report: $REPORT_FILE"
