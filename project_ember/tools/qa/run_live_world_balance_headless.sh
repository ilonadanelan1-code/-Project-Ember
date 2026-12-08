#!/usr/bin/env bash
set -euo pipefail

GODOT_BIN="${GODOT_BIN:-godot}"
if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
	echo "Godot executable not found. Set GODOT_BIN to a Godot 4.7/4.8 CLI binary." >&2
	exit 127
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
OUTPUT_DIR="${BALANCE_OUTPUT_DIR:-$PROJECT_ROOT/balance_results}"
if [[ "$OUTPUT_DIR" != /* ]]; then
	OUTPUT_DIR="$PROJECT_ROOT/$OUTPUT_DIR"
fi
mkdir -p "$OUTPUT_DIR"

TEMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/ember-live-world-balance.XXXXXX")"
TEMP_PROJECT="$TEMP_ROOT/project"
trap 'rm -rf "$TEMP_ROOT"' EXIT
mkdir -p "$TEMP_PROJECT"

# Isolate user:// storage: CampaignState may be instantiated as an autoload
# before the custom SceneTree script starts. A unique project name plus XDG
# roots prevents access to the player's normal Project Ember saves.
shopt -s dotglob nullglob
for entry in "$PROJECT_ROOT"/*; do
	name="$(basename "$entry")"
	case "$name" in
		.git|.godot|balance_results)
			continue
			;;
	esac
	cp -a "$entry" "$TEMP_PROJECT/"
done
shopt -u dotglob nullglob

APP_NAME="Project Ember Balance QA $$"
sed "s/^config\/name=\"Project Ember\"$/config\/name=\"$APP_NAME\"/" \
	"$PROJECT_ROOT/project.godot" > "$TEMP_PROJECT/project.godot"
export XDG_DATA_HOME="$TEMP_ROOT/xdg-data"
export XDG_CONFIG_HOME="$TEMP_ROOT/xdg-config"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"

VERSION_OUTPUT="$("$GODOT_BIN" --version)"
echo "Godot: $VERSION_OUTPUT"
case "$VERSION_OUTPUT" in
	4.7*|4.8*) ;;
	*)
		echo "Требуется Godot 4.7.x или 4.8.x; найдено: $VERSION_OUTPUT" >&2
		exit 2
		;;
esac

echo "Импорт проекта в изолированной временной копии…"
"$GODOT_BIN" --headless --path "$TEMP_PROJECT" --editor --quit

echo "Запуск Live World: 10 seed × 500 ходов; повторный прогон первого seed для проверки детерминизма."
"$GODOT_BIN" --headless --path "$TEMP_PROJECT" \
	--script res://tools/qa/live_world_500_turn_balance_runner.gd \
	-- --output-dir="$OUTPUT_DIR"

echo "CSV готовы: $OUTPUT_DIR"
