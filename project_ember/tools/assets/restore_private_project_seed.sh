#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
PROJECT_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
PRIVATE_REPO="${EMBER_PRIVATE_ASSETS_REPO:-ilonadanelan1-code/ember-private-assets}"
RELEASE_TAG="${EMBER_PRIVATE_ASSETS_TAG:-ember-project-seed-v045}"
ARCHIVE_NAME="Project-Ember-v0.45-rc1-seed.zip"
TEMP_ROOT="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ember-private-project-seed"
ATLAS_DIR="$PROJECT_ROOT/assets/combat/tiny_swords"
COMMANDER_DIR="$PROJECT_ROOT/assets/combat/commanders"
COMMANDER_MANIFEST="$COMMANDER_DIR/commander_anim_manifest.json"

# A complete project ZIP keeps licensed sprites embedded in the game project.
# Do not create or store a standalone copy of the third-party sprite pack.
if [[ -z "${GH_TOKEN:-}" ]]; then
  echo "PRIVATE_PROJECT_SEED|status=skipped|reason=private_token_not_configured"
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

python3 - "$TEMP_ROOT/release.json" "$TEMP_ROOT/$ARCHIVE_NAME" "$ATLAS_DIR" "$COMMANDER_DIR" "$COMMANDER_MANIFEST" <<'PY'
from __future__ import annotations

import hashlib
import json
import re
import struct
import sys
import zipfile
from pathlib import Path, PurePosixPath

release_path, archive_path, atlas_dir, commander_dir, commander_manifest_path = map(Path, sys.argv[1:])
archive_name = "Project-Ember-v0.45-rc1-seed.zip"
release = json.loads(release_path.read_text(encoding="utf-8"))
assets = [item for item in release.get("assets", []) if item.get("name") == archive_name]
if len(assets) != 1:
    raise SystemExit(f"ERROR: private release must contain exactly one {archive_name}; found {len(assets)}")

expected_digest = str(assets[0].get("digest") or "")
if not re.fullmatch(r"sha256:[0-9a-f]{64}", expected_digest):
    raise SystemExit("ERROR: private project seed has no valid GitHub Release SHA-256 digest.")
actual_digest = "sha256:" + hashlib.sha256(archive_path.read_bytes()).hexdigest()
if actual_digest != expected_digest:
    raise SystemExit(f"ERROR: private project seed digest mismatch: {actual_digest}")

# These checks pin the existing owner-approved Tiny Swords atlas that CI has
# previously restored from the audited playable project release.
atlas_files = {
    "combat_units_atlas.png": "ee07ed04f8856859af89590f3412b5865959d9ac19bd2f669268778eed45cf00",
    "atlas_manifest.json": "ff3b8b74ccf36c4c1cbc3d800acae42a9bbf047c774689fbec39073e81e95c2b",
}
commander_manifest = json.loads(commander_manifest_path.read_text(encoding="utf-8"))
entries = commander_manifest.get("animations", {})
animations = {
    "idle": (8, 8.0, True),
    "run": (6, 8.0, True),
    "strike": (4, 12.0, False),
    "super_attack": (8, 12.0, False),
    "guard": (6, 8.0, True),
    "magic_cast": (8, 10.0, False),
}
expected_keys = {
    f"{team}_commander_{animation}"
    for team in ("blue", "red")
    for animation in animations
}
if set(entries) != expected_keys:
    raise SystemExit("ERROR: current source commander manifest does not describe exactly 12 strips.")
for key, entry in entries.items():
    if entry.get("file") != f"assets/combat/commanders/{key}.png":
        raise SystemExit(f"ERROR: non-canonical commander manifest path for {key}")

def find_single(archive: zipfile.ZipFile, suffix: str) -> zipfile.ZipInfo:
    matches = []
    for info in archive.infolist():
        member = PurePosixPath(info.filename)
        if info.is_dir() or ".." in member.parts or not member.as_posix().endswith(suffix):
            continue
        matches.append(info)
    if len(matches) != 1:
        raise SystemExit(f"ERROR: expected exactly one {suffix} in complete project seed; found {len(matches)}")
    return matches[0]

restored_atlas: dict[str, bytes] = {}
restored_commanders: dict[str, bytes] = {}
with zipfile.ZipFile(archive_path) as archive:
    for name, digest in atlas_files.items():
        data = archive.read(find_single(archive, f"assets/combat/tiny_swords/{name}"))
        actual = hashlib.sha256(data).hexdigest()
        if actual != digest:
            raise SystemExit(f"ERROR: Tiny Swords {name} checksum mismatch: {actual}")
        restored_atlas[name] = data

    for key in sorted(expected_keys):
        animation_name = key.split("_commander_", 1)[1]
        frame_count, fps, loop = animations[animation_name]
        name = f"{key}.png"
        data = archive.read(find_single(archive, f"assets/combat/commanders/{name}"))
        if len(data) <= 26 or len(data) > 20 * 1024 * 1024:
            raise SystemExit(f"ERROR: unreasonable PNG size for {name}: {len(data)}")
        if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
            raise SystemExit(f"ERROR: invalid PNG header for {name}")
        width, height = struct.unpack(">II", data[16:24])
        if (width, height, data[24], data[25]) != (frame_count * 96, 96, 8, 6):
            raise SystemExit(f"ERROR: {name} must be {frame_count * 96}x96 RGBA8; got {width}x{height}, depth={data[24]}, color={data[25]}")
        entry = entries[key]
        if (int(entry.get("frames", -1)), float(entry.get("fps", -1)), bool(entry.get("loop"))) != (frame_count, fps, loop):
            raise SystemExit(f"ERROR: commander manifest timing mismatch for {key}")
        restored_commanders[name] = data

atlas_dir.mkdir(parents=True, exist_ok=True)
commander_dir.mkdir(parents=True, exist_ok=True)
for name, data in restored_atlas.items():
    (atlas_dir / name).write_bytes(data)
for name, data in restored_commanders.items():
    (commander_dir / name).write_bytes(data)

print(
    "PRIVATE_PROJECT_SEED|status=restored|"
    f"atlas_files={len(restored_atlas)}|commander_strips={len(restored_commanders)}|"
    f"archive_sha256={actual_digest.removeprefix('sha256:')}"
)
PY
