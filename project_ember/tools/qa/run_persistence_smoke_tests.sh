#!/usr/bin/env bash
set -euo pipefail

GODOT_BIN="${GODOT_BIN:-godot}"
if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
	echo "Godot executable not found. Set GODOT_BIN to Godot 4.7/4.8." >&2
	exit 127
fi

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TEMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/ember-persistence-tests.XXXXXX")"
TEMP_PROJECT="$TEMP_ROOT/project"
mkdir -p "$TEMP_PROJECT"
trap 'rm -rf "$TEMP_ROOT"' EXIT

# Run against an isolated copy with a unique application name. Tests exercise
# user:// saves but must never read, overwrite, or remove the player's real saves.
shopt -s dotglob nullglob
for entry in "$PROJECT_ROOT"/*; do
	name="$(basename "$entry")"
	case "$name" in
		.git|.godot)
			continue
			;;
	esac
	cp -a "$entry" "$TEMP_PROJECT/"
done
shopt -u dotglob nullglob

APP_NAME="Project Ember Smoke Tests $$"
sed "s/^config\/name=\"Project Ember\"$/config\/name=\"$APP_NAME\"/" \
	"$PROJECT_ROOT/project.godot" > "$TEMP_PROJECT/project.godot"
export XDG_DATA_HOME="$TEMP_ROOT/xdg-data"
export XDG_CONFIG_HOME="$TEMP_ROOT/xdg-config"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"

"$GODOT_BIN" --headless --path "$TEMP_PROJECT" --editor --quit
"$GODOT_BIN" --headless --path "$TEMP_PROJECT" --script res://tests/save_load_validation_smoke_test.gd
"$GODOT_BIN" --headless --path "$TEMP_PROJECT" --script res://tests/campaign_determinism_100_turns_smoke_test.gd
"$GODOT_BIN" --headless --path "$TEMP_PROJECT" --script res://tests/empty_world_simulation_smoke_test.gd
"$GODOT_BIN" --headless --path "$TEMP_PROJECT" --script res://tests/atomic_save_smoke_test.gd

echo "All Project Ember persistence smoke tests passed."
