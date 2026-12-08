#!/usr/bin/env bash
set -euo pipefail

GODOT_BIN="${GODOT_BIN:-godot}"
if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
	echo "Godot не найден. Укажите GODOT_BIN=/путь/к/Godot_v4.7.2-stable_linux.x86_64" >&2
	exit 127
fi

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
REPORT_DIR="$PROJECT_ROOT/reports"
mkdir -p "$REPORT_DIR"
RUN_ID="$$"
TEMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/ember-headless-regression.XXXXXX")"
TEMP_PROJECT="$TEMP_ROOT/project"
mkdir -p "$TEMP_PROJECT"
trap 'rm -rf "$TEMP_ROOT"' EXIT

# Run in a disposable copy with a unique app name/XDG home. Existing player
# saves are never read, replaced, or removed by the test suite.
tar --exclude='./.git' --exclude='./.godot' -cf - -C "$PROJECT_ROOT" . | tar -xf - -C "$TEMP_PROJECT"
APP_NAME="Project Ember Headless Regression $RUN_ID"
sed "s/^config\/name=\"Project Ember\"$/config\/name=\"$APP_NAME\"/" \
	"$PROJECT_ROOT/project.godot" > "$TEMP_PROJECT/project.godot"
export XDG_DATA_HOME="$TEMP_ROOT/xdg-data"
export XDG_CONFIG_HOME="$TEMP_ROOT/xdg-config"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"

VERSION="$($GODOT_BIN --headless --version 2>&1)"
echo "Godot: $VERSION"
case "$VERSION" in
	4.*) ;;
	*) echo "Требуется Godot 4.x, получено: $VERSION" >&2; exit 2 ;;
esac

IMPORT_LOG="$REPORT_DIR/headless_simulation_regression_import.log"
RUN_LOG="$REPORT_DIR/headless_simulation_regression_console.log"
REPORT_PATH="$REPORT_DIR/HEADLESS_SIMULATION_REGRESSION_REPORT_RU.md"

set +e
"$GODOT_BIN" --headless --path "$TEMP_PROJECT" --editor --quit --audio-driver Dummy 2>&1 | tee "$IMPORT_LOG"
IMPORT_STATUS=${PIPESTATUS[0]}
set -e
if [[ "$IMPORT_STATUS" -ne 0 ]]; then
	echo "Импорт/предварительная загрузка проекта завершились с кодом $IMPORT_STATUS." >&2
	exit "$IMPORT_STATUS"
fi

set +e
"$GODOT_BIN" --headless --path "$TEMP_PROJECT" --audio-driver Dummy \
	--script res://tests/headless_simulation_regression_suite.gd \
	-- "--report-path=$REPORT_PATH" 2>&1 | tee "$RUN_LOG"
RUN_STATUS=${PIPESTATUS[0]}
set -e

if [[ -f "$REPORT_PATH" ]]; then
	echo "Отчёт записан: $REPORT_PATH"
else
	echo "ОШИБКА: тестовый раннер не создал отчёт: $REPORT_PATH" >&2
fi
exit "$RUN_STATUS"
