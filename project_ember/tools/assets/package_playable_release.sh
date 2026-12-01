#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
PROJECT_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
VERSION_FILE="$PROJECT_ROOT/VERSION.txt"
ATLAS="$PROJECT_ROOT/assets/combat/tiny_swords/combat_units_atlas.png"
MANIFEST="$PROJECT_ROOT/assets/combat/tiny_swords/atlas_manifest.json"
COMMANDER_ROOT="$PROJECT_ROOT/assets/combat/commanders"
COMMANDER_MANIFEST="$COMMANDER_ROOT/commander_anim_manifest.json"
BATTLE_UNIT="$PROJECT_ROOT/scripts/battle_unit.gd"
COMBAT_TEST="$PROJECT_ROOT/scripts/combat_test.gd"

if [[ ! -s "$ATLAS" || ! -s "$MANIFEST" ]]; then
  if [[ -v TINY_SWORDS_SOURCE_ZIP && -s "$TINY_SWORDS_SOURCE_ZIP" ]]; then
    python3 "$SCRIPT_DIR/build_tiny_swords_atlas.py" "$TINY_SWORDS_SOURCE_ZIP" --output-dir "$PROJECT_ROOT/assets/combat/tiny_swords"
  else
    echo "ERROR: required Tiny Swords pixel-art atlas or manifest is missing." >&2
    echo "Restore them with tools/assets/build_tiny_swords_atlas.py before packaging." >&2
    exit 2
  fi
fi

if [[ ! -f "$VERSION_FILE" ]]; then
  echo "ERROR: VERSION.txt is missing." >&2
  exit 3
fi
VERSION_ID="$(sed -n 's/^Project Ember \(v[0-9][^ ]*\).*/\1/p' "$VERSION_FILE" | head -n 1)"
if [[ -z "$VERSION_ID" ]]; then
  echo "ERROR: unable to determine Project Ember version." >&2
  exit 4
fi

python3 - "$ATLAS" "$MANIFEST" "$BATTLE_UNIT" "$COMMANDER_ROOT" "$COMMANDER_MANIFEST" "$COMBAT_TEST" <<'PY'
import json
import struct
import sys
from pathlib import Path
atlas_path, manifest_path, battle_unit_path, commander_root, commander_manifest_path, combat_test_path = map(Path, sys.argv[1:])
raw = atlas_path.read_bytes()
if len(raw) < 26 or raw[:8] != b"\x89PNG\r\n\x1a\n" or raw[12:16] != b"IHDR":
    raise SystemExit("ERROR: combat pixel atlas is not a valid PNG.")
width, height = struct.unpack(">II", raw[16:24])
if (width, height) != (1152, 2304) or raw[25] != 6:
    raise SystemExit("ERROR: combat atlas must be a 1152x2304 RGBA PNG.")
manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
if manifest.get("cell_size") != 96 or manifest.get("rows_per_team") != 12:
    raise SystemExit("ERROR: manifest does not match the 96x96 / 12-row atlas layout.")
animations = manifest.get("animations", {})
required = ["blue_warrior_idle", "blue_warrior_run", "blue_warrior_attack_a", "blue_archer_idle", "blue_archer_shoot", "blue_lancer_idle", "red_warrior_idle", "red_warrior_run", "red_warrior_attack_a", "red_archer_idle", "red_archer_shoot", "red_lancer_idle"]
missing = [name for name in required if name not in animations]
if missing:
    raise SystemExit("ERROR: sprite manifest is missing animations: " + ", ".join(missing))
unit_script = battle_unit_path.read_text(encoding="utf-8")
if "BattleUnitVisualsScript.build(" in unit_script:
    raise SystemExit("ERROR: procedural low-poly fallback is forbidden for combat units.")
if "CombatSpriteLibraryScript.get_frames(team, role)" not in unit_script:
    raise SystemExit("ERROR: BattleUnit does not use the primary pixel-art sprite library.")
if not commander_manifest_path.is_file():
    raise SystemExit("ERROR: commander animation manifest is missing.")
if "CommanderSpriteLibraryScript.get_frames(team)" not in unit_script or "CombatSpriteLibraryScript.get_frames(team, UnitRole.MELEE)" not in unit_script:
    raise SystemExit("ERROR: BattleUnit must prefer dedicated commander strips and provide the same-faction warrior fallback.")
if 'return _play_sprite_one_shot(&"guard", 1.0)' not in unit_script or 'return _play_sprite_one_shot(&"attack_b", 1.0)' not in unit_script:
    raise SystemExit("ERROR: commander ability animation fallback is incomplete.")
if "play_commander_ability_animation(ability_id)" not in combat_test_path.read_text(encoding="utf-8"):
    raise SystemExit("ERROR: tactical abilities do not trigger commander animations.")
commander_manifest = json.loads(commander_manifest_path.read_text(encoding="utf-8"))
expected = {"idle": (8, 8.0, True), "run": (6, 8.0, True), "strike": (4, 12.0, False), "super_attack": (8, 12.0, False), "guard": (6, 8.0, True), "magic_cast": (8, 10.0, False)}
entries = commander_manifest.get("animations", {})
if len(entries) != 12:
    raise SystemExit("ERROR: commander manifest must contain twelve faction/animation entries.")
strip_paths = []
for team in ("blue", "red"):
    for animation, (frame_count, fps, loop) in expected.items():
        key = f"{team}_commander_{animation}"
        image_path = commander_root / f"{key}.png"
        entry = entries.get(key)
        if not isinstance(entry, dict):
            raise SystemExit(f"ERROR: missing commander manifest row: {key}")
        if (entry.get("frames"), float(entry.get("fps", 0)), bool(entry.get("loop"))) != (frame_count, fps, loop):
            raise SystemExit(f"ERROR: commander metadata mismatch: {key}")
        if image_path.is_file():
            raw_image = image_path.read_bytes()
            if len(raw_image) < 26 or raw_image[:8] != b"\x89PNG\r\n\x1a\n" or raw_image[12:16] != b"IHDR":
                raise SystemExit(f"ERROR: invalid commander PNG: {key}")
            image_width, image_height = struct.unpack(">II", raw_image[16:24])
            if (image_width, image_height, raw_image[25]) != (frame_count * 96, 96, 6):
                raise SystemExit(f"ERROR: incorrect dimensions or channel format: {key}")
            strip_paths.append(image_path)
if strip_paths and len(strip_paths) != 12:
    raise SystemExit(f"ERROR: commander art is incomplete: found {len(strip_paths)} of 12 strips.")
mode = "dedicated commander strips" if len(strip_paths) == 12 else "same-faction warrior fallback"
print("Pixel-art release assets OK: %dx%d base atlas, %d base animations; commander mode: %s." % (width, height, len(animations), mode))
PY

if ! command -v zip >/dev/null 2>&1 || ! command -v unzip >/dev/null 2>&1; then
  echo "ERROR: install zip and unzip (Termux: pkg install zip unzip)." >&2
  exit 5
fi

if [[ $# -gt 0 ]]; then OUTPUT="$1"; else OUTPUT="$PROJECT_ROOT/../Project-Ember-$VERSION_ID.zip"; fi
mkdir -p "$(dirname -- "$OUTPUT")"
OUTPUT="$(cd -- "$(dirname -- "$OUTPUT")" && pwd)/$(basename -- "$OUTPUT")"
case "$OUTPUT" in
  "$PROJECT_ROOT"/*)
    echo "ERROR: ZIP output cannot be inside the project directory." >&2
    exit 6
    ;;
esac
TEMP_OUTPUT="$OUTPUT.tmp.$$"
trap 'rm -f "$TEMP_OUTPUT"' EXIT
(
  cd "$PROJECT_ROOT"
  zip -q -r -X "$TEMP_OUTPUT" * .[^.]* -x ".godot/*" ".git/*" ".import/*" "artifacts/*" "*.tmp" "*.bak"
)
unzip -tq "$TEMP_OUTPUT"
ZIP_LIST="$(unzip -Z1 "$TEMP_OUTPUT")"
grep -Fqx "assets/combat/tiny_swords/combat_units_atlas.png" <<<"$ZIP_LIST"
grep -Fqx "assets/combat/tiny_swords/atlas_manifest.json" <<<"$ZIP_LIST"
grep -Fqx "assets/combat/commanders/commander_anim_manifest.json" <<<"$ZIP_LIST"
if [[ -f "$COMMANDER_ROOT/blue_commander_idle.png" ]]; then
  for team in blue red; do
    for animation in idle run strike super_attack guard magic_cast; do
      grep -Fqx "assets/combat/commanders/${team}_commander_${animation}.png" <<<"$ZIP_LIST"
    done
  done
fi
grep -Fqx "project.godot" <<<"$ZIP_LIST"
mv -f "$TEMP_OUTPUT" "$OUTPUT"
trap - EXIT
echo "READY: $OUTPUT"
echo "Project Ember $VERSION_ID — playable pixel-art archive."
echo "PNG CRC, atlas dimensions, manifest, sprite runtime and ZIP contents: OK."
if [[ ! -f "$COMMANDER_ROOT/blue_commander_idle.png" ]]; then
  echo "Commander rendering: same-faction Tiny Swords warrior fallback (dedicated strips not supplied)."
fi
