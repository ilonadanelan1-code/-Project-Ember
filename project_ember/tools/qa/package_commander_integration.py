#!/usr/bin/env python3
"""Build and verify the local Project Ember B2 + Commander Stages 1–4 ZIP."""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SKIP_DIRS = {".git", ".godot", "__pycache__", "artifacts"}
SKIP_SUFFIXES = {".pyc", ".tmp", ".bak"}
REQUIRED_REPORTS = [
    "B2-AUTO-VS-TACTICAL.txt",
    "B2-AUTO-VS-TACTICAL-ABILITIES-ON.txt",
    "B2-CAMPAIGN-180-OFF-ON.txt",
    "B2-HERO-ABILITY-REGRESSION.txt",
    "B2-V043-FEATURE-OFF-PARITY.txt",
]
ANIMATIONS = ["idle", "run", "strike", "super_attack", "guard", "magic_cast"]


def fail(message: str) -> None:
    raise SystemExit(message)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path, help="destination ZIP path")
    args = parser.parse_args()
    output = args.output.expanduser().resolve()
    output.parent.mkdir(parents=True, exist_ok=True)

    if not (ROOT / "project.godot").is_file():
        fail(f"Godot project not found: {ROOT / 'project.godot'}")
    version = (ROOT / "VERSION.txt").read_text(encoding="utf-8").splitlines()[0]
    if "v0.45-rc1" not in version:
        fail(f"Unexpected package version: {version}")

    manifest_path = ROOT / "assets/combat/commanders/commander_anim_manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    expected_entries = {
        f"{team}_commander_{animation}"
        for team in ("blue", "red")
        for animation in ANIMATIONS
    }
    if set(manifest.get("animations", {})) != expected_entries:
        fail("Commander animation manifest does not contain exactly 12 faction animation strips")
    for team in ("blue", "red"):
        for animation in ANIMATIONS:
            path = ROOT / f"assets/combat/commanders/{team}_commander_{animation}.png"
            if not path.is_file():
                fail(f"Missing commander animation strip: {path}")

    for report in REQUIRED_REPORTS:
        if not (ROOT / "B2-REPORTS" / report).is_file():
            fail(f"Missing retained B2 report: {report}")
    balance = (ROOT / "scripts/battle_balance_catalog.gd").read_text(encoding="utf-8")
    resolver = (ROOT / "scripts/battle_auto_resolver.gd").read_text(encoding="utf-8")
    if (
        "AUTO_BATTLE_LOSS_MULTIPLIER: float = 0.65" not in balance
        or "AUTO_BATTLE_COUNTER_LOSS_RELIEF: float = 0.125" not in balance
        or "_get_matchup_loss_multiplier" not in resolver
        or "anti_cavalry_weight" not in resolver
        or "player_loss_multiplier" not in resolver
        or "enemy_loss_multiplier" not in resolver
        or "apply_loss_calibration" not in resolver
    ):
        fail("B2 auto-battle calibration or spear-vs-cavalry matchup relief was not retained")

    # Run dependency-free validations before the archive is written.
    subprocess.run([sys.executable, str(ROOT / "tools/qa/static_validate.py"), str(ROOT)], check=True)
    subprocess.run([sys.executable, str(ROOT / "tools/qa/validate_visual_assets.py"), str(ROOT)], check=True)
    subprocess.run([sys.executable, "-m", "py_compile", str(ROOT / "tools/qa/static_validate.py")], check=True)

    if output.exists():
        output.unlink()
    file_count = 0
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for path in sorted(ROOT.rglob("*")):
            if not path.is_file():
                continue
            relative = path.relative_to(ROOT)
            if any(part in SKIP_DIRS for part in relative.parts):
                continue
            if path.suffix in SKIP_SUFFIXES or path.name == ".DS_Store":
                continue
            archive.write(path, Path("project_ember") / relative)
            file_count += 1

    with zipfile.ZipFile(output, "r") as archive:
        damaged = archive.testzip()
        if damaged:
            fail(f"ZIP CRC validation failed: {damaged}")
        names = set(archive.namelist())
        required = {
            "project_ember/project.godot",
            "project_ember/VERSION.txt",
            "project_ember/COMMANDER_INTEGRATION_REPORT.txt",
            "project_ember/tests/commander_gameplay_smoke_test.gd",
            "project_ember/tests/hero_ability_live_ai_smoke_test.gd",
            "project_ember/tests/commander_live_ability_integration_smoke_test.gd",
        } | {f"project_ember/B2-REPORTS/{name}" for name in REQUIRED_REPORTS}
        required |= {
            f"project_ember/assets/combat/commanders/{team}_commander_{animation}.png"
            for team in ("blue", "red")
            for animation in ANIMATIONS
        }
        missing = sorted(required - names)
        if missing:
            fail("ZIP is missing required paths: " + ", ".join(missing))
        if any("/.godot/" in name or "/__pycache__/" in name for name in names):
            fail("ZIP contains editor/cache files")

    print(f"COMMANDER_INTEGRATION_ZIP_COMPLETE|version=v0.45-rc1|stages=1,2,3,4|files={file_count}|size={output.stat().st_size}")
    print(f"SHA256 {sha256(output)}")
    print(f"OUTPUT {output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
