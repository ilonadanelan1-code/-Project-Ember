#!/usr/bin/env python3
"""Validate Project Ember's native Godot visual atlas, sprite metadata and licences."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "scripts"
ASSETS = ROOT / "assets/visuals"
checks = 0
failures: list[str] = []


def check(condition: bool, message: str) -> None:
    global checks
    checks += 1
    if condition:
        print(f"PASS: {message}")
    else:
        failures.append(message)
        print(f"FAIL: {message}")


atlas_path = ASSETS / "project_ember_visual_atlas.webp"
metadata_path = ASSETS / "visual_assets_runtime.json"
atlas_bytes = atlas_path.read_bytes() if atlas_path.is_file() else b""
check(atlas_path.is_file(), "native Godot WebP visual atlas exists")
check(len(atlas_bytes) > 20000, "lossless WebP atlas payload is complete")
check(atlas_bytes.startswith(b"RIFF") and atlas_bytes[8:12] == b"WEBP", "atlas file has a valid RIFF/WebP signature")
try:
    metadata = json.loads(metadata_path.read_text(encoding="utf-8")) if metadata_path.is_file() else {}
    check(bool(metadata), "visual atlas metadata is valid JSON")
except json.JSONDecodeError as exc:
    metadata = {}
    check(False, f"visual atlas metadata is valid JSON ({exc})")

check(metadata_path.is_file(), "runtime sprite metadata resource exists")
expected_size = metadata.get("image_size", [])
check(expected_size == [1024, 960], "runtime atlas uses the expected 1024x960 canvas")

atlas_regions = metadata.get("atlas_regions", {})
expected_regions = {
    "monsters": ([0, 0], [256, 960]),
    "castle": ([256, 0], [384, 320]),
    "factions": ([640, 0], [320, 288]),
    "red_knight": ([256, 320], [710, 162]),
}
for atlas_id, (offset, size) in expected_regions.items():
    region = atlas_regions.get(atlas_id, {})
    check(region.get("offset") == offset and region.get("size") == size, f"{atlas_id} atlas region is present and correctly placed")
    check(offset[0] >= 0 and offset[1] >= 0 and offset[0] + size[0] <= 1024 and offset[1] + size[1] <= 960, f"{atlas_id} atlas region stays inside the texture")

monster_meta = metadata.get("monsters", {})
monsters = monster_meta.get("monsters", {})
expected_monsters = {
    "bat", "eyeball", "ghost", "goblin", "golem", "imp", "mushroom", "pumpkin",
    "skeleton", "slime_blue", "slime_green", "slime_red", "snake", "spider", "wyrm",
    "boar", "dark_knight", "demon", "fire_elemental", "ice_elemental", "lich", "mimic",
    "mummy", "orc", "scorpion", "storm_elemental", "vampire", "water_elemental", "wolf",
    "zombie",
}
check(set(monsters) == expected_monsters, "all 30 monster sprites are indexed")
check(all(0 <= int(value.get("row", -1)) < 30 for value in monsters.values()), "all monster sprite rows fit the 30-row atlas")

castle = metadata.get("castle", {})
castle_frames = castle.get("frames", {})
expected_props = {
    "castle_tower", "castle_gate", "cottage", "market_stall", "windmill", "stone_well",
    "signpost", "campfire", "gravestone", "statue", "torch", "banner_blue", "banner_red",
    "knight", "king", "archer", "guard", "wizard", "merchant", "blacksmith", "horse",
    "dragon", "oak_tree", "pine_tree", "rock", "wood_fence", "barrel", "crate",
}
check(expected_props.issubset(set(castle_frames)), "all required Pixel Castle buildings, props and unit portraits are indexed")
check(all(int(frame.get("x", -1)) >= 0 and int(frame.get("y", -1)) >= 0 and int(frame.get("w", 0)) > 0 and int(frame.get("h", 0)) > 0 and int(frame.get("x", 0)) + int(frame.get("w", 0)) <= 384 and int(frame.get("y", 0)) + int(frame.get("h", 0)) <= 320 for frame in castle_frames.values()), "Pixel Castle frame rectangles stay inside their atlas")

factions = metadata.get("factions", {})
faction_order = factions.get("order", [])
check(len(faction_order) == 15 and len(faction_order) == len(set(faction_order)), "all 15 unique faction banners are indexed")
red_knight = metadata.get("red_knight", {})
animations = red_knight.get("animations", {})
check(red_knight.get("cell") == [71, 54] and all(animations.get(key, {}).get("frames") == count for key, count in {"idle": 8, "run": 8, "attack": 10}.items()), "red knight animation metadata matches the 71x54 frame sheet")

for source, tokens, label in [
    (SCRIPTS / "visual_asset_catalog.gd", ["ATLAS_PATH", "load_webp_from_buffer", "visual_assets_runtime.json", "get_monster_frames", "get_faction_banner"], "runtime atlas loader"),
    (SCRIPTS / "game_icon_catalog.gd", ["medieval_prop_icon", "faction_banner_icon", "VisualAssetCatalogScript"], "game icon integration"),
    (SCRIPTS / "strategy_map.gd", ["faction_settlement_icon", "faction_standard_icon", "kingdom_standard_icon", "world_location_icon", "neutral_guard_icon", "func _draw_army_marker", "standard: Texture2D = null", "var target_long_side := 32.0 * _map_zoom", "var target_long_side := maxf(14.0, 26.0 * _map_zoom * stage_scale)"], "strategic map faction and neutral-site visual integration"),
    (SCRIPTS / "battle_unit.gd", ["visual_override_id", "get_monster_frames", "get_red_knight_frames"], "battle unit visual overrides"),
    (SCRIPTS / "combat_test.gd", ["get_guard_visual_ids", "get_guardian_visual_id"], "neutral encounter sprite assignment"),
    (SCRIPTS / "world_location_catalog.gd", ["get_map_icon", "get_guard_visual_ids", "get_guardian_visual_id"], "neutral site visual catalog"),
]:
    source_text = source.read_text(encoding="utf-8") if source.is_file() else ""
    check(source.is_file() and all(token in source_text for token in tokens), f"{label} is wired into the game")

check((ROOT / "tests/visual_asset_catalog_smoke_test.gd").is_file(), "visual asset runtime smoke test is included")
campaign_state = (SCRIPTS / "campaign_state.gd").read_text(encoding="utf-8")
check("const SAVE_VERSION := 1" in campaign_state, "visual integration leaves campaign save version 1 unchanged")
credits_path = ASSETS / "ASSET_CREDITS.md"
credits = credits_path.read_text(encoding="utf-8") if credits_path.is_file() else ""
check(credits_path.is_file() and all(name in credits for name in ["reodesuxz", "Antahonist", "Scrython"]), "visual asset creators and licence notes are credited")
check("coa-shields.zip" in credits and "9 Heraldry constructor.zip" in credits, "unlicensed heraldry archives are documented as excluded")

# Faction-native map graphics are stored in one compact lossless texture so the
# Android runtime opens a single image and creates cached AtlasTexture regions.
faction_root = ROOT / "assets/faction_biomes"
faction_atlas_path = faction_root / "faction_map_atlas.webp"
faction_manifest_path = faction_root / "asset_manifest.json"
faction_atlas_bytes = faction_atlas_path.read_bytes() if faction_atlas_path.is_file() else b""
check(faction_atlas_path.is_file(), "faction-specific map atlas exists")
check(faction_atlas_bytes.startswith(b"RIFF") and faction_atlas_bytes[8:12] == b"WEBP", "faction map atlas has a valid WebP signature")
try:
    faction_manifest = json.loads(faction_manifest_path.read_text(encoding="utf-8")) if faction_manifest_path.is_file() else {}
    check(bool(faction_manifest), "faction map atlas manifest is valid JSON")
except json.JSONDecodeError as exc:
    faction_manifest = {}
    check(False, f"faction map atlas manifest is valid JSON ({exc})")
check(faction_manifest.get("atlas_size") == [512, 512], "faction map atlas is exactly 512x512")
check(__import__("hashlib").sha256(faction_atlas_bytes).hexdigest() == faction_manifest.get("atlas_sha256"), "faction map atlas checksum matches the manifest")
faction_sprites = faction_manifest.get("sprites", {})
check(isinstance(faction_sprites, dict) and len(faction_sprites) == 33, "all 33 faction and map sprites are indexed")
for sprite_id, entry in faction_sprites.items() if isinstance(faction_sprites, dict) else []:
    region = entry.get("region", []) if isinstance(entry, dict) else []
    source_size = entry.get("source_size", []) if isinstance(entry, dict) else []
    check(isinstance(region, list) and len(region) == 4 and region[0] >= 0 and region[1] >= 0 and region[2] > 0 and region[3] > 0 and region[0] + region[2] <= 512 and region[1] + region[3] <= 512, f"{sprite_id} remains inside the faction atlas")
    check(source_size == region[2:4], f"{sprite_id} keeps native source dimensions")
faction_people = faction_manifest.get("factions", {})
check(set(faction_people) == {"riverfolk", "stoneborn", "steppe_clans", "woodland_kin"}, "four playable peoples have faction-specific building sets")
for people_id, variants in faction_people.items():
    for variant in ("capital", "town", "banner"):
        sprite_id = variants.get(variant, "")
        check(sprite_id in faction_sprites, f"{people_id} {variant} sprite is packed into the atlas")
check(len(faction_manifest.get("ai_kingdom_banners", [])) == 9, "nine AI kingdom banners are indexed")
all_banner_sprites = [entry.get("banner", "") for entry in faction_people.values()] + [entry.get("sprite", "") for entry in faction_manifest.get("ai_kingdom_banners", [])]
check(len(all_banner_sprites) == 13 and len(set(all_banner_sprites)) == 13, "13 player and AI banners use unique sprite entries")
for sprite_id in all_banner_sprites:
    dimensions = faction_sprites.get(sprite_id, {}).get("source_size", [])
    check(dimensions == [16, 32], f"{sprite_id} retains native 16x32 heraldry ratio")
for category, expected in [
    ("world_locations", {"ancient_ruins": [32, 32], "monster_lair": [32, 32], "abandoned_mine": [32, 32], "forgotten_shrine": [32, 32], "mercenary_camp": [32, 32], "leyline_nexus": [32, 32]}),
    ("province_improvements", {"farm_plot": [32, 32], "trade_post": [32, 32], "woodland_camp": [40, 40], "stone_quarry": [24, 20], "watchtower": [32, 64], "arcane_conduit": [32, 32]}),
]:
    mapping = faction_manifest.get(category, {})
    for marker_id, expected_size in expected.items():
        sprite_id = mapping.get(marker_id, "") if isinstance(mapping, dict) else ""
        actual_size = faction_sprites.get(sprite_id, {}).get("source_size", []) if sprite_id in faction_sprites else []
        check(actual_size == expected_size, f"{category} native dimensions are correct for {marker_id}")
check(faction_manifest.get("filter") == "nearest" and faction_manifest.get("scale_policy") == "aspect_ratio_preserved_fit_by_longest_side", "faction graphics use nearest filtering and aspect-preserving sizing")
faction_catalog = (SCRIPTS / "game_icon_catalog.gd").read_text(encoding="utf-8") if (SCRIPTS / "game_icon_catalog.gd").is_file() else ""
check(all(token in faction_catalog for token in ["_FACTION_MAP_ATLAS", "asset_manifest.json", "AtlasTexture.new", "_get_faction_map_sprite", "texture.filter_clip = true"]), "faction map atlas loads through cached native Godot AtlasTexture regions")
check((faction_root / "LICENSES/WILD_LANDS_LICENSE.txt").is_file() and (faction_root / "LICENSES/ANDEL_RODIS_BANNER_PACK_LICENSE.txt").is_file() and (faction_root / "ASSET_CREDITS.md").is_file(), "new faction atlas ships both upstream licences and asset credits")

print(f"\nVisual atlas validation: {checks - len(failures)}/{checks} checks passed")
if failures:
    print("Failures:")
    for failure in failures:
        print(" - " + failure)
    sys.exit(1)
