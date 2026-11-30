#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
PROJECT_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
PRIVATE_REPO="${EMBER_PRIVATE_ASSETS_REPO:-ilonadanelan1-code/ember-private-assets}"
RELEASE_TAG="${EMBER_PRIVATE_ASSETS_TAG:-commander-art-v045}"
ARCHIVE_NAME="ember-commander-art-v045.zip"
DESTINATION="$PROJECT_ROOT/assets/combat/commanders"
TEMP_ROOT="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ember-private-commander-art"

# The workflow may run before the owner has created the private asset release.
# In that case, keep CI green and let the existing source-only packaging path run.
if [[ -z "${GH_TOKEN:-}" ]]; then
  echo "COMMANDER_ART_RESTORE|status=skipped|reason=private_token_not_configured"
  exit 0
fi

command -v gh >/dev/null 2>&1 || { echo "ERROR: GitHub CLI (gh) is required." >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "ERROR: Python 3 is required." >&2; exit 2; }

rm -rf "$TEMP_ROOT"
mkdir -p "$TEMP_ROOT"
gh api "repos/$PRIVATE_REPO/releases/tags/$RELEASE_TAG" > "$TEMP_ROOT/release.json"
gh release download "$RELEASE_TAG" \
  --repo "$PRIVATE_REPO" \
  --pattern "$ARCHIVE_NAME" \
  --dir "$TEMP_ROOT"

python3 - "$TEMP_ROOT/release.json" "$TEMP_ROOT/$ARCHIVE_NAME" "$DESTINATION" "$PROJECT_ROOT/assets/combat/commanders/commander_anim_manifest.json" <<'PY'
from __future__ import annotations

import hashlib
import json
import re
import struct
import sys
import zipfile
from pathlib import Path, PurePosixPath

release_path, archive_path, destination, manifest_path = map(Path, sys.argv[1:])
archive_name = "ember-commander-art-v045.zip"
release = json.loads(release_path.read_text(encoding="utf-8"))
assets = [item for item in release.get("assets", []) if item.get("name") == archive_name]
if len(assets) != 1:
    raise SystemExit(f"ERROR: private release must contain exactly one {archive_name}; found {len(assets)}")

expected_digest = str(assets[0].get("digest") or "")
if not re.fullmatch(r"sha256:[0-9a-f]{64}", expected_digest):
    raise SystemExit("ERROR: GitHub release asset has no valid SHA-256 digest.")
actual_digest = "sha256:" + hashlib.sha256(archive_path.read_bytes()).hexdigest()
if actual_digest != expected_digest:
    raise SystemExit(f"ERROR: private commander ZIP digest mismatch: {actual_digest}")

manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
entries = manifest.get("animations", {})
animations = {
    "idle": (8, 8.0, True),
    "run": (6, 8.0, True),
    "strike": (4, 12.0, False),
    "super_attack": (8, 12.0, False),
    "guard": (6, 8.0, True),
    "magic_cast": (8, 10.0, False),
}
expected_names = {
    f"{team}_commander_{animation}.png"
    for team in ("blue", "red")
    for animation in animations
}
if set(entries) != {Path(str(entries[key].get("file", ""))).stem for key in entries}:
    # Validate canonical manifest keys/paths without trusting archive paths.
    for key in entries:
        if key not in {f"{team}_commander_{animation}" for team in ("blue", "red") for animation in animations}:
            raise SystemExit(f"ERROR: unexpected commander manifest entry: {key}")
if set(entries) != {
    f"{team}_commander_{animation}"
    for team in ("blue", "red")
    for animation in animations
}:
    raise SystemExit("ERROR: canonical commander manifest does not describe exactly 12 strips.")

validated: dict[str, bytes] = {}
with zipfile.ZipFile(archive_path) as archive:
    for name in sorted(expected_names):
        matches = []
        suffix = f"assets/combat/commanders/{name}"
        for info in archive.infolist():
            member = PurePosixPath(info.filename)
            if info.is_dir() or ".." in member.parts or not member.as_posix().endswith(suffix):
                continue
            matches.append(info)
        if len(matches) != 1:
            raise SystemExit(f"ERROR: expected exactly one archived {name}; found {len(matches)}")
        info = matches[0]
        if info.file_size <= 26 or info.file_size > 20 * 1024 * 1024:
            raise SystemExit(f"ERROR: unreasonable file size for {name}: {info.file_size}")
        data = archive.read(info)
        if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
            raise SystemExit(f"ERROR: invalid PNG header for {name}")
        width, height = struct.unpack(">II", data[16:24])
        bit_depth, color_type = data[24], data[25]
        key = Path(name).stem
        frame_count, fps, loop = animations[key.split("_commander_", 1)[1]]
        entry = entries[key]
        if (width, height, bit_depth, color_type) != (frame_count * 96, 96, 8, 6):
            raise SystemExit(f"ERROR: {name} must be {frame_count * 96}x96 RGBA8; got {width}x{height}, depth={bit_depth}, color={color_type}")
        if (int(entry.get("frames", -1)), float(entry.get("fps", -1)), bool(entry.get("loop"))) != (frame_count, fps, loop):
            raise SystemExit(f"ERROR: manifest timing does not match expected values for {key}")
        validated[name] = data

destination.mkdir(parents=True, exist_ok=True)
for name, data in validated.items():
    (destination / name).write_bytes(data)

print(f"COMMANDER_ART_RESTORE|status=restored|strips={len(validated)}|sha256={actual_digest.removeprefix('sha256:')}")
PY
