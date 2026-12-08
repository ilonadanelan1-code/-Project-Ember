#!/usr/bin/env python3
"""Fast, dependency-free checks for a Project Ember source tree."""
from __future__ import annotations

import hashlib
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[2]
failures: list[str] = []
checks = 0


def check(condition: bool, message: str) -> None:
    global checks
    checks += 1
    if condition:
        print(f"PASS: {message}")
    else:
        failures.append(message)
        print(f"FAIL: {message}")


check((ROOT / "project.godot").is_file(), "project.godot exists")
check((ROOT / "scenes/strategy_map.tscn").is_file(), "strategic map scene exists")
check((ROOT / "assets/hex_terrain/tileset_64.tres").is_file(), "combined 64px Hex Terrain TileSet exists")
check((ROOT / "assets/hex_terrain/LICENSE.txt").is_file(), "Hex Terrain Bundle license is included")
check(len(list((ROOT / "assets/hex_terrain").glob("*_64.webp"))) == 6, "six lossless WebP terrain atlases are included")
tileset_path = ROOT / "assets/hex_terrain/tileset_64.tres"
tileset_text = tileset_path.read_text(encoding="utf-8") if tileset_path.is_file() else ""
tile_names = re.findall(r'custom_data_0 = "([^"]+)"', tileset_text)
check(len(tile_names) == 448 and len(set(tile_names)) == 448, "TileSet contains 448 uniquely named authored hex tiles")
atlas_paths = re.findall(r'\[ext_resource type="Texture2D" path="([^"]+)"', tileset_text)
check(len(atlas_paths) == 2
    and set(atlas_paths) == {
        "res://assets/hex_terrain/hex_terrain_combined_a_64.png",
        "res://assets/hex_terrain/hex_terrain_combined_b_64.png",
    }
    and all((ROOT / path[6:]).is_file() for path in atlas_paths), "all six TileSet sources share two resolved mobile-safe combined atlas pages")
check("tile_size = Vector2i(64, 64)" in tileset_text and "tile_shape = 3" in tileset_text and "tile_offset_axis = 0" in tileset_text, "TileSet uses 64px pointy-top horizontal-offset hex cells")
renderer_path = ROOT / "scripts/hex_terrain_tilemap_renderer.gd"
renderer_text = renderer_path.read_text(encoding="utf-8") if renderer_path.is_file() else ""
check("atlas.get_tiles_count()" in renderer_text and "atlas.get_tile_id(tile_index)" in renderer_text and not re.search(r"\batlas\.get_tiles\s*\(", renderer_text), "atlas enumeration uses the supported TileSetSource index API")
feature_block = renderer_text.split("const FEATURE_RULES :=", 1)[1].split("\n}", 1)[0] if "const FEATURE_RULES :=" in renderer_text else ""
feature_tiles = re.findall(r'"([a-z0-9_]+)"', re.sub(r'"(?:plain|forest|hills|water|marsh|tiles|chance)"', "", feature_block))
check(bool(feature_tiles) and all(any(name.endswith("/" + tile) for name in tile_names) for tile in feature_tiles), "all deterministic feature placements reference authored TileSet tiles")
check((ROOT / "VERSION.txt").is_file(), "version metadata exists")
project_config_text = (ROOT / "project.godot").read_text(encoding="utf-8") if (ROOT / "project.godot").is_file() else ""
version_text = (ROOT / "VERSION.txt").read_text(encoding="utf-8") if (ROOT / "VERSION.txt").is_file() else ""
export_preset_text = (ROOT / "export_presets.cfg").read_text(encoding="utf-8") if (ROOT / "export_presets.cfg").is_file() else ""
release_readiness_test_text = (ROOT / "tests/android_release_readiness_smoke_test.gd").read_text(encoding="utf-8") if (ROOT / "tests/android_release_readiness_smoke_test.gd").is_file() else ""
project_version_match = re.search(r'^config/version="([^"]+)"', project_config_text, re.MULTILINE)
project_version = project_version_match.group(1) if project_version_match else ""
export_version_match = re.search(r'^version/name="([^"]+)"', export_preset_text, re.MULTILINE)
export_code_match = re.search(r'^version/code=(\d+)$', export_preset_text, re.MULTILINE)
export_version = export_version_match.group(1) if export_version_match else ""
export_code = export_code_match.group(1) if export_code_match else ""
check(bool(project_version)
    and project_version in version_text.splitlines()[0]
    and export_version == project_version
    and bool(export_code)
    and f'== "{project_version}"' in release_readiness_test_text
    and f'== {export_code}' in release_readiness_test_text,
    "project version, VERSION.txt, Android export preset and release smoke test stay synchronized")
build_info_text = (ROOT / "BUILD_INFO.txt").read_text(encoding="utf-8") if (ROOT / "BUILD_INFO.txt").is_file() else ""
check(bool(project_version) and project_version in build_info_text and ("versionCode " + export_code) in build_info_text,
    "BUILD_INFO release version and Android versionCode match project metadata")

# Pixel battlefield and mounted cavalry asset integrity checks.
cavalry_root = ROOT / "assets/combat/cavalry"
cavalry_manifest_path = cavalry_root / "animation_manifest.json"
try:
    cavalry_manifest = json.loads(cavalry_manifest_path.read_text(encoding="utf-8"))
except Exception as exc:
    cavalry_manifest = {}
    check(False, f"cavalry animation manifest parses ({exc})")
else:
    check(True, "cavalry animation manifest parses")
for faction in ("blue", "red"):
    atlas_path = cavalry_root / f"{faction}_animations.png"
    check(atlas_path.is_file(), f"{faction} cavalry runtime atlas exists")
    dims = None
    if atlas_path.is_file():
        raw_atlas = atlas_path.read_bytes()
        if len(raw_atlas) >= 24 and raw_atlas[:8] == b"\x89PNG\r\n\x1a\n" and raw_atlas[12:16] == b"IHDR":
            dims = struct.unpack(">II", raw_atlas[16:24])
    check(dims == (1408, 328), f"{faction} cavalry atlas uses normalized 88x82 cells")
    animation_data = cavalry_manifest.get("teams", {}).get(faction, {})
    expected_frames = {"idle": 11, "run": 8, "attack": 12, "charge": 16}
    check(all(animation_data.get(name, {}).get("frames") == count for name, count in expected_frames.items()), f"{faction} cavalry manifest records verified animation frame counts")

battlefield_text = (ROOT / "scripts/battlefield_visuals.gd").read_text(encoding="utf-8")
check('"visual_style": "pixel_isometric_terrain"' in battlefield_text and "TRANSPARENCY_ALPHA_SCISSOR" in battlefield_text and "TEXTURE_FILTER_NEAREST" in battlefield_text, "battlefield uses crisp pixel-isometric ground tiles")

# Tactical terrain, flanking and role-aware combat AI additions.
battlefield_rules_path = ROOT / "scripts/battlefield_rules.gd"
battlefield_rules_text = battlefield_rules_path.read_text(encoding="utf-8") if battlefield_rules_path.is_file() else ""
zone_visuals_path = ROOT / "scripts/battlefield_zone_visuals.gd"
zone_visuals_text = zone_visuals_path.read_text(encoding="utf-8") if zone_visuals_path.is_file() else ""
flanking_path = ROOT / "scripts/battle_flanking.gd"
flanking_text = flanking_path.read_text(encoding="utf-8") if flanking_path.is_file() else ""
status_path = ROOT / "scripts/combat_status_catalog.gd"
status_text = status_path.read_text(encoding="utf-8") if status_path.is_file() else ""
ai_tactics_path = ROOT / "scripts/battle_ai_tactics.gd"
ai_tactics_text = ai_tactics_path.read_text(encoding="utf-8") if ai_tactics_path.is_file() else ""
battle_unit_text = (ROOT / "scripts/battle_unit.gd").read_text(encoding="utf-8")
combat_test_text = (ROOT / "scripts/combat_test.gd").read_text(encoding="utf-8")

# Combat pixel art is mandatory in every playable release, never a low-poly fallback.
combat_sprite_library_path = ROOT / "scripts/combat_sprite_library.gd"
combat_sprite_library_text = combat_sprite_library_path.read_text(encoding="utf-8") if combat_sprite_library_path.is_file() else ""
sprite_policy_path = ROOT / "SPRITE_ART_POLICY.md"
sprite_policy_text = sprite_policy_path.read_text(encoding="utf-8") if sprite_policy_path.is_file() else ""
sprite_integration_path = ROOT / "TINY_SWORDS_INTEGRATION.md"
sprite_integration_text = sprite_integration_path.read_text(encoding="utf-8") if sprite_integration_path.is_file() else ""
sprite_packager_path = ROOT / "tools/assets/package_playable_release.sh"
sprite_packager_text = sprite_packager_path.read_text(encoding="utf-8") if sprite_packager_path.is_file() else ""
sprite_gitignore = (ROOT / ".gitignore").read_text(encoding="utf-8") if (ROOT / ".gitignore").is_file() else ""
check(all(token in combat_sprite_library_text for token in ["combat_units_atlas.png", "CELL_SIZE := 96", "ROWS_PER_TEAM := 12", "get_frames"]), "Tiny Swords pixel sprite library retains its required atlas layout")
check(all(token in battle_unit_text for token in ["AnimatedSprite3D.new()", "TEXTURE_FILTER_NEAREST", "BILLBOARD_ENABLED", "ALPHA_CUT_DISABLED", "CombatSpriteLibraryScript.get_frames(team, role)"]) and "BILLBOARD_FIXED_Y" not in battle_unit_text and "ALPHA_CUT_DISCARD" not in battle_unit_text and "BattleUnitVisualsScript.build(" not in battle_unit_text, "active battle units use mobile-safe full-camera pixel billboards with ordinary alpha and never fall back to polygon 3D models")
check('_visual_root.name = "VisualRoot"' in battle_unit_text and "VisualRoot_MissingPixelArtAtlas" not in battle_unit_text and "No low-poly substitute" in combat_sprite_library_text, "source-only checkouts report missing pixel art without silently substituting low-poly soldiers")
check(all(token in sprite_policy_text for token in ["Non-negotiable visual rule", "pixel art", "package_playable_release.sh"]), "combat sprite policy documents the permanent pixel-art requirement")
check(all(token in sprite_integration_text for token in ["required in every playable release", "combat_units_atlas.png", "package_playable_release.sh"]), "Tiny Swords guide requires the atlas in every playable release")
check(sprite_packager_path.is_file() and all(token in sprite_packager_text for token in ["combat_units_atlas.png", "atlas_manifest.json", "1152x2304", "unzip -tq"]), "playable release packager validates required pixel art before creating a ZIP")
check(all(token in sprite_gitignore for token in ["assets/combat/tiny_swords/combat_units_atlas.png", "assets/combat/tiny_swords/atlas_manifest.json"]), "licensed sprite binaries remain excluded from the public source repository")
check(all(token in battlefield_rules_text for token in ["FOREST_RANGED_TAKEN_MULTIPLIER := 0.82", "HIGHLANDS_RANGED_DEALT_MULTIPLIER := 1.10", "MARSH_INFANTRY_MOVE_MULTIPLIER := 0.82", "MARSH_CAVALRY_MOVE_MULTIPLIER := 0.65"]), "terrain rules contain forest, high-ground and marsh modifiers")
check("BattlefieldZoneVisualsScript.add_to" in battlefield_text and "terrain_zone_count" in battlefield_text and "BattlefieldZone" in zone_visuals_text, "terrain zones have visible non-colliding markers")
check(all(token in flanking_text for token in ["SIDE_DAMAGE_MULTIPLIER := 1.10", "REAR_DAMAGE_MULTIPLIER := 1.20", "EXPOSED_DURATION := 1.8"]), "flanking rules contain side, rear and exposed values")
check("incoming_damage_multiplier" in status_text and "exposed" in status_text, "combat status catalog defines exposed vulnerability")
check("get_target_score" in ai_tactics_text and "1.45" in ai_tactics_text and "1.35" in ai_tactics_text, "role-aware AI target preferences are defined")
check(all(token in battle_unit_text for token in ["get_terrain_effects()", "apply_exposed", "effective_armor += 1.0", "charge_allowed"]), "battle units apply terrain, flanking, exposed and hold mechanics")
check("player_flank_attacks" in combat_test_text and "enemy_flank_attacks" in combat_test_text, "battle report and campaign results include flank statistics")
check(all((ROOT / "tests" / name).is_file() for name in ["battlefield_rules_smoke_test.gd", "battle_flanking_smoke_test.gd", "battle_ai_tactics_smoke_test.gd"]), "terrain, flank and AI smoke-test sources are present")
campaign_state_text = (ROOT / "scripts/campaign_state.gd").read_text(encoding="utf-8")
unit_catalog_text = (ROOT / "scripts/unit_catalog.gd").read_text(encoding="utf-8")
role_ids_preserved = all(
    f'const {role_name} := UNIT_CATALOG_SCRIPT.{role_name}' in campaign_state_text
    and f'const {role_name} := "{role_value}"' in unit_catalog_text
    for role_name, role_value in (
        ("ROLE_MELEE", "melee"),
        ("ROLE_RANGED", "ranged"),
        ("ROLE_SPEAR", "spear"),
        ("ROLE_CAVALRY", "cavalry"),
    )
)
check(role_ids_preserved, "all existing campaign unit role IDs remain unchanged via UnitCatalog aliases")
check("const ARMY_CAPACITY := 24" in campaign_state_text, "existing 24-unit army capacity remains unchanged")
check("const SAVE_VERSION := 1" in campaign_state_text, "campaign save schema remains version 1")
campaign_startup_join_text = campaign_state_text
campaign_join_start = campaign_startup_join_text.find("func _join_startup_worker_tasks() -> void:")
campaign_join_end = campaign_startup_join_text.find("\n\nfunc ", campaign_join_start + 1)
campaign_join_body = campaign_startup_join_text[campaign_join_start:campaign_join_end] if campaign_join_start >= 0 and campaign_join_end > campaign_join_start else ""
check(all(token in campaign_join_body for token in [
    "var campaign_read_task_id := _startup_campaign_read_task_id",
    "_startup_campaign_read_task_id = -1",
    "wait_for_task_completion(campaign_read_task_id)",
    "var world_prewarm_task_id := _startup_world_prewarm_task_id",
    "_startup_world_prewarm_task_id = -1",
    "wait_for_task_completion(world_prewarm_task_id)",
]) and campaign_join_body.index("_startup_campaign_read_task_id = -1") < campaign_join_body.index("wait_for_task_completion(campaign_read_task_id)")
    and campaign_join_body.index("_startup_world_prewarm_task_id = -1") < campaign_join_body.index("wait_for_task_completion(world_prewarm_task_id)"),
    "CampaignState claims and clears both startup task IDs before waiting so interrupted startup cannot join the same task twice")

# Stage IV: persistent player hero roster and recruitable lords.
lord_catalog_path = ROOT / "scripts/lord_catalog.gd"
lord_catalog_text = lord_catalog_path.read_text(encoding="utf-8") if lord_catalog_path.is_file() else ""
hero_roster_test_path = ROOT / "tests/hero_progression_smoke_test.gd"
hero_roster_test_text = hero_roster_test_path.read_text(encoding="utf-8") if hero_roster_test_path.is_file() else ""
check(lord_catalog_path.is_file(), "recruitable lord catalog exists")
check(all(token in lord_catalog_text for token in ['"lord_ragnar"', '"lord_mirena"', '"lord_torvald"']), "three stable recruitable lord IDs are defined")
check(all(token in lord_catalog_text for token in ['"cost": 100', '"leadership"', '"tactics"', '"might"', "MAX_HERO_ROSTER_SIZE := 4"]), "lord catalog defines the hire cost, distinct specializations and roster cap")
check(all(token in campaign_state_text for token in ["hero_roster: Array[Dictionary]", "active_hero_id: String", "func can_recruit_lord(", "func recruit_lord(", "func activate_hero(", "_read_hero_roster("]), "campaign state supports hiring, selecting and migrating persistent player heroes")
check(all(token in campaign_state_text for token in ['"hero_roster": hero_roster', '"active_hero_id": active_hero_id', 'data.get("hero_roster", [])', 'data.get("active_hero_id"']), "hero roster and active commander persist as additive save fields")
check("_sync_active_hero_to_roster()" in campaign_state_text and "_recover_hero_record(player_record)" in campaign_state_text, "active hero changes sync to legacy player_hero and inactive lords recover between turns")
hero_ui_text = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
check(all(token in hero_ui_text for token in ["РОСТЕР КОМАНДИРОВ", "НАЗНАЧИТЬ КОМАНДИРОМ АРМИИ", "НАЙМ ЛОРДОВ", "_recruit_lord", "_activate_selected_hero"]), "city UI exposes roster management, commander switching and lord recruitment")
check(hero_roster_test_path.is_file(), "hero roster smoke-test source exists")
check(all(token in hero_roster_test_text for token in ["lord_ragnar", "lord_mirena", "lord_torvald", "cannot be purchased twice", "inactive lord experience survives save and load", "one-entry roster"]), "hero smoke tests cover lord recruitment, identity, persistence and legacy-save migration")

load_campaign_block = campaign_state_text.split("func load_campaign() -> bool:", 1)[1].split("\nfunc _read_city_queue", 1)[0] if "func load_campaign() -> bool:" in campaign_state_text and "\nfunc _read_city_queue" in campaign_state_text else ""
check(load_campaign_block.count("var loaded_buildings") == 1 and "loaded_buildings is Array" in load_campaign_block, "city loading uses one validated loaded_buildings local and avoids the duplicate-variable parser error")
make_city_record_block = campaign_state_text.split("func _make_city_record(", 1)[1].split("\nfunc _save_active_city", 1)[0] if "func _make_city_record(" in campaign_state_text and "\nfunc _save_active_city" in campaign_state_text else ""
check("city_display_name: String" in make_city_record_block and '"name": city_display_name' in make_city_record_block and not re.search(r"(?<![A-Za-z0-9_])name\s*:\s*String", make_city_record_block), "city record parameter no longer shadows Node.name")
world_owner_block = campaign_state_text.split("func get_world_owner_at(", 1)[1].split("\nfunc _sync_primary_kingdom", 1)[0] if "func get_world_owner_at(" in campaign_state_text and "\nfunc _sync_primary_kingdom" in campaign_state_text else ""
check("TerritoryCatalogScript.get_owner_at(cell, cities, player_cell, player_units, kingdoms, player_armies, outposts)" in world_owner_block and "_sync_selected_player_army_from_legacy()" in world_owner_block, "world ownership lookup delegates to the deterministic territory catalog for every player army and outpost")
check("WorldGeneratorScript.hex_distance(cell, c)" in campaign_state_text and "WorldGeneratorScript.hex_distance(cell, other)" in campaign_state_text, "city distance checks reuse the typed hex-distance helper instead of integer-division expressions")
city_queue_reader = campaign_state_text.split("func _read_city_queue(", 1)[1].split("\nfunc _read_unit_records", 1)[0] if "func _read_city_queue(" in campaign_state_text and "\nfunc _read_unit_records" in campaign_state_text else ""
check("var province_cell_value: Variant" in city_queue_reader and "var province_cell_array: Array" in city_queue_reader and "var valid_province: bool" in city_queue_reader, "province queue validation uses explicit Variant, Array and bool types")

# Battle estimate: read-only forecast before entering tactical combat.
battle_estimator_path = ROOT / "scripts/battle_estimator.gd"
battle_estimator_text = battle_estimator_path.read_text(encoding="utf-8") if battle_estimator_path.is_file() else ""
battle_estimator_test_path = ROOT / "tests/battle_estimator_smoke_test.gd"
battle_estimator_test_text = battle_estimator_test_path.read_text(encoding="utf-8") if battle_estimator_test_path.is_file() else ""
battle_estimator_ui_text = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
check(battle_estimator_path.is_file(), "non-mutating tactical battle estimator module exists")
check(all(token in battle_estimator_text for token in ["UnitCatalogScript.get_data", "get_veterancy_data", "ArmyUpgradeCatalogScript.get_bonuses", "BattleAITacticsScript.get_target_score", "anti_cavalry_multiplier", "player_win_chance", "confidence_low", "estimate_note"]), "battle estimate uses unit roles, veterancy, upgrades, counters and visible uncertainty")
check("func get_battle_estimate(" in campaign_state_text and "BattleEstimatorScript.estimate(" in campaign_state_text, "campaign state builds a read-only forecast from the selected player army and target kingdom")
check(all(token in battle_estimator_ui_text for token in ["BattleEstimatePanel", "_open_battle_estimate(", "_start_battle_from_estimate(", "НАЧАТЬ ТАКТИЧЕСКИЙ БОЙ"]), "strategy map requires explicit forecast confirmation before launching a kingdom battle")
check(battle_estimator_test_path.is_file() and all(token in battle_estimator_test_text for token in ["anti-cavalry multiplier", "veterancy damage", "woodland cover", "marsh terrain", "does not modify unit health"]), "battle estimator regression tests cover deterministic forecasts, counters, terrain and non-mutation")

# Founded city list and safe quick switching.
city_switch_test_path = ROOT / "tests/city_development_smoke_test.gd"
city_switch_test_text = city_switch_test_path.read_text(encoding="utf-8") if city_switch_test_path.is_file() else ""
city_switch_ui_text = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
check("func select_city_by_id(" in campaign_state_text and "func select_city_at(" in campaign_state_text, "campaign state exposes validated city-index switching and preserves map-cell selection")
check(all(token in city_switch_ui_text for token in ["_city_list_container", "_refresh_city_selector()", "_select_city_from_list(", "ОСНОВАННЫЕ ГОРОДА"]), "mobile city panel displays founded cities and quick-switch controls")
check(city_switch_test_path.is_file() and all(token in city_switch_test_text for token in ["select_city_by_id", "independent treasury", "invalid city index", "map-based city selection"]), "city-switch regression tests cover city activation, independent data and invalid indices")

# Player-built roads and city-to-city trade routes.
trade_route_test_path = ROOT / "tests/trade_routes_smoke_test.gd"
trade_route_test_text = trade_route_test_path.read_text(encoding="utf-8") if trade_route_test_path.is_file() else ""
trade_route_state_text = campaign_state_text
trade_route_ui_text = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
check("var trade_routes: Array[Dictionary]" in trade_route_state_text and '"trade_routes": trade_routes' in trade_route_state_text and '_read_trade_routes(_remap_saved_trade_route_city_indices(data.get("trade_routes", []), saved_city_index_map))' in trade_route_state_text, "trade routes persist as additive campaign data, remap legacy city IDs, and default old saves to an empty route list")
check(all(token in trade_route_state_text for token in ["func get_trade_route_quote(", "func create_trade_route(", "func is_trade_route_operational(", "func get_city_trade_income(", "MAX_TRADE_ROUTES_PER_CITY"]), "campaign state validates, builds and suspends roads while limiting per-city route connections")
check(all(token in trade_route_ui_text for token in ["ДОРОГИ И ТОРГОВЫЕ МАРШРУТЫ", "_refresh_trade_route_controls()", "_build_trade_route()", "_draw_trade_route_roads()"]), "mobile city panel can build trade routes and strategic map renders their physical road paths")
check(trade_route_test_path.is_file() and all(token in trade_route_test_text for token in ["route quote accepts", "build a road and activate a trade route", "both connected cities gain one gold", "trade route record survives save and load", "enemy-controlled corridor suspends"]), "trade route regression tests cover path legality, costs, income, persistence and hostile interruption")
check("const SAVE_VERSION := 1" in trade_route_state_text, "trade route data leaves the existing save version unchanged")

# Pass45: every range-based player interaction must reject malformed map positions.
location_battle_block = campaign_state_text.split("func begin_location_battle(location_id: String) -> bool:", 1)[1].split("\nfunc ", 1)[0] if "func begin_location_battle(location_id: String) -> bool:" in campaign_state_text else ""
location_bounds_test_text = (ROOT / "tests/campaign_location_battle_bounds_smoke_test.gd").read_text(encoding="utf-8") if (ROOT / "tests/campaign_location_battle_bounds_smoke_test.gd").is_file() else ""
check("Vector2i(9999, 9999)" in location_battle_block
    and "is_inside_world(player_cell)" in location_battle_block
    and "is_inside_world(location_cell)" in location_battle_block
    and "neutral battle rejects a location record with a missing cell coordinate" in location_bounds_test_text,
    "neutral-location battle validates both world positions and rejects missing saved coordinates")
leyline_assault_guard_block = campaign_state_text.split("func get_leyline_nexus_assault_block_reason(location_id: String) -> String:", 1)[1].split("\nfunc ", 1)[0] if "func get_leyline_nexus_assault_block_reason(location_id: String) -> String:" in campaign_state_text else ""
check("is_inside_world(player_cell)" in leyline_assault_guard_block
    and "is_inside_world(location_cell)" in leyline_assault_guard_block
    and "does not consume its casus belli" in location_bounds_test_text
    and "does not declare war" in location_bounds_test_text,
    "leyline assault rejects invalid coordinates before consuming a claim or declaring war")
check("is_inside_world(player_cell)" in campaign_state_text.split("func capture_kingdom_city(", 1)[1].split("\nfunc ", 1)[0]
    and "is_inside_world(player_cell)" in campaign_state_text.split("func can_manage_active_city_garrison() -> bool:", 1)[1].split("\nfunc ", 1)[0]
    and "is_inside_world(node_cell)" in campaign_state_text.split("func can_manage_leyline_garrison(location_id: String) -> bool:", 1)[1].split("\nfunc ", 1)[0]
    and "army movement rejects an out-of-world origin" in location_bounds_test_text,
    "city capture, army movement and garrison permissions reject out-of-world positions")
simulator_capital_text = (ROOT / "scripts/live_world_simulator.gd").read_text(encoding="utf-8")
simulator_capital_test_text = (ROOT / "tests/live_world_simulation_smoke_test.gd").read_text(encoding="utf-8")
check('if not WorldGeneratorScript.is_inside_world(capital_cell):' in simulator_capital_text
    and 'WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999)) == capital_cell' in simulator_capital_text
    and 'foreign capital flag cannot prevent the observer from recording loss' in simulator_capital_test_text
    and 'observer capital ownership is resolved by its stable coordinate' in simulator_capital_test_text,
    "observer capital-loss detection is owner-specific and uses the persistent coordinate rather than foreign flags")

# Army veterancy, role-specific upgrades and legacy-save compatibility.
unit_catalog_text = (ROOT / "scripts/unit_catalog.gd").read_text(encoding="utf-8")
army_upgrade_path = ROOT / "scripts/army_upgrade_catalog.gd"
army_upgrade_text = army_upgrade_path.read_text(encoding="utf-8") if army_upgrade_path.is_file() else ""
kingdom_ai_text = (ROOT / "scripts/kingdom_ai.gd").read_text(encoding="utf-8")
strategy_map_text_for_upgrades = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
progression_test_path = ROOT / "tests/unit_progression_smoke_test.gd"
check(all(token in unit_catalog_text for token in ['"xp_required": 0', '"xp_required": 40', '"xp_required": 100', '"xp_required": 180']), "unit veterancy defines recruit, trained, veteran and elite thresholds")
check("get_battle_experience" in unit_catalog_text and "clampi(" in unit_catalog_text, "unit battle experience uses a capped deterministic formula")
check(all(role_id in army_upgrade_text for role_id in ['"melee"', '"ranged"', '"spear"', '"cavalry"']) and "const MAX_RANK := 2" in army_upgrade_text, "army upgrade catalog covers all four stable roles with two ranks")
check(all(token in battle_unit_text for token in ["var experience: int", "var army_upgrade_rank: int", "get_veterancy_data(experience)", "ArmyUpgradeCatalogScript.get_bonuses"]), "battle units apply per-unit veterancy and campaign upgrade bonuses")
check(all(token in campaign_state_text for token in ["army_upgrades", "battle_xp_gained", "_read_army_upgrades", "get_army_veterancy_summary", '"army_upgrades": primary_upgrades', '"player_armies": player_armies']), "campaign records and root save preserve per-unit XP plus primary and independent army upgrades")
check('var experience := clampi(int(unit_value.get("experience", 0))' in kingdom_ai_text, "AI kingdom normalization preserves veterancy experience")
check(all(token in strategy_map_text_for_upgrades for token in ["ВОЕННАЯ ПОДГОТОВКА", "_city_upgrade_buttons", "purchase_army_upgrade", "get_army_veterancy_summary"]), "city UI exposes army training, upgrade purchase and veteran ranks")
check(progression_test_path.is_file(), "unit progression smoke test is included")

# City levels, specialization, province development, building upgrades and upkeep.
city_development_path = ROOT / "scripts/city_development_catalog.gd"
city_development_text = city_development_path.read_text(encoding="utf-8") if city_development_path.is_file() else ""
city_development_test_path = ROOT / "tests/city_development_smoke_test.gd"
check(city_development_path.is_file(), "city development data catalog exists")
check(all(token in city_development_text for token in ["population_min", "population_max", "province_slots", "get_city_level", "get_province_slots"]), "three city levels define population thresholds and province capacity")
check(all(token in city_development_text for token in ['"agriculture"', '"commerce"', '"industry"', '"military"']), "four city specializations are data-driven")
check(all(token in city_development_text for token in ['"farm_plot"', '"trade_post"', '"woodland_camp"', '"stone_quarry"', '"watchtower"', '"arcane_conduit"']), "six terrain-bound province improvements include the magical arcane conduit")
check(all(token in city_development_text for token in ['"farm"', '"market"', '"workshop"', '"barracks"', '"archery_range"', '"stable"']) and "2: {" in city_development_text and "3: {" in city_development_text, "all six existing buildings have level-two and level-three upgrades")
check("get_city_income" in city_development_text and "food_multiplier" in city_development_text and "gold_multiplier" in city_development_text and "production_multiplier" in city_development_text, "city specialization and province improvements modify only the three existing incomes")
check("static func get_army_upkeep" in unit_catalog_text and "ceili(total)" in unit_catalog_text, "army upkeep is calculated in the unit catalog and rounded up to whole gold")
check(all(token in unit_catalog_text for token in ['"upkeep": 0.8', '"upkeep": 0.9', '"upkeep": 1.4']), "all existing unit roles have upkeep values in the central unit catalog")
check(all(token in campaign_state_text for token in ["city_specialization", "city_building_levels", "city_province_improvements", "_charge_army_upkeep", "army_upkeep_last_paid", '"specialization": specialization', '"cities": cities']), "player city development and upkeep results are persisted in existing save schema")
check(all(token in campaign_state_text for token in ["queue_city_building_upgrade", "queue_province_improvement", "get_city_level", "get_city_income"]), "campaign state exposes city upgrade, province and income APIs")
check(all(token in kingdom_ai_text for token in ["CityDevelopment.get_city_income", "FactionCatalog.get_upkeep_multiplier", "FactionCatalog.apply_income_modifiers", "world_seed, world_generation_version", "building_upgrade", "province_improvement"]), "AI kingdoms use city specializations, faction-aware upkeep, improvements and upgrades")
ai_order_block = kingdom_ai_text.split("static func _queue_next_order", 1)[1].split("static func _get_ai_building_upgrade_id", 1)[0] if "static func _queue_next_order" in kingdom_ai_text else ""
check("strategic_plan" in ai_order_block and "desired_army_size" in ai_order_block and "recruit_unlock" in ai_order_block and ai_order_block.find('city_index == 0 and not buildings.has("market")') < ai_order_block.find('elif should_recruit and buildings.has(recruit_unlock)'), "AI city orders use strategic priorities and protect the capital market before recruitment")
check(all(token in strategy_map_text_for_upgrades for token in ["РАЗВИТИЕ ГОРОДА И СПЕЦИАЛИЗАЦИЯ", "_city_specialization_buttons", "_city_province_buttons", "_city_building_upgrade_buttons", "_city_upkeep_label"]), "mobile city panel exposes specialization, provinces, building upgrades and upkeep")
check(city_development_test_path.is_file(), "city development smoke test is included")
check('"arcane_conduit"' in city_development_text and "arcane_victory" not in city_development_text, "arcane province infrastructure remains separate from food, gold and production income")
check("CityDevelopmentCatalogScript.normalize_building_levels" in campaign_state_text and "CityDevelopmentCatalogScript.normalize_province_improvements" in campaign_state_text, "old city records receive safe level-one and empty-province defaults")

# The owner-supplied Mythryl 2D Pixel Terrain pack is integrated only as part of
# this playable project; its source licence and attribution are kept in place.
mythryl_root = ROOT / "assets/combat/mythryl_pixel_terrain"
mythryl_atlas = mythryl_root / "ground_atlas_64.png"
mythryl_manifest_path = mythryl_root / "ground_atlas_manifest.json"
check((mythryl_root / "LICENSE.txt").is_file(), "Mythryl Pixel Terrain licence is included")
check((mythryl_root / "README.txt").is_file(), "Mythryl Pixel Terrain asset notes are included")
check(mythryl_atlas.is_file(), "Mythryl 64px isometric ground atlas exists")
mythryl_dims = None
if mythryl_atlas.is_file():
    raw_mythryl = mythryl_atlas.read_bytes()
    if len(raw_mythryl) >= 24 and raw_mythryl[:8] == b"\x89PNG\r\n\x1a\n" and raw_mythryl[12:16] == b"IHDR":
        mythryl_dims = struct.unpack(">II", raw_mythryl[16:24])
check(mythryl_dims == (512, 512), "Mythryl ground atlas is 512x512 and pixel aligned")
try:
    mythryl_manifest = json.loads(mythryl_manifest_path.read_text(encoding="utf-8"))
except Exception as exc:
    mythryl_manifest = {}
    check(False, f"Mythryl ground atlas manifest parses ({exc})")
else:
    check(True, "Mythryl ground atlas manifest parses")
mythryl_slots = mythryl_manifest.get("slots", {})
mythryl_coasts = mythryl_manifest.get("coast_masks", {})
check(len(mythryl_slots) == 74 and len(mythryl_coasts) == 46, "Mythryl atlas packs four grass, four dirt, sixteen blends, four water and forty-six coast shapes")
mythryl_assets = [
    "64px/godot/ground-grass.tres",
    "64px/godot/water-grass.tres",
    "64px/godot/cliffs.tres",
    "64px/nature/trees/common-tree-1/common-tree-1_0.png",
    "64px/nature/trees/pine-1/pine-1_0.png",
    "64px/nature/bushes/bush-common/bush-common_0.png",
    "64px/nature/rocks/rock-medium-1/rock-medium-1_0.png",
    "64px/nature/flowers/flower-patch-mixed/flower-patch-mixed_0.png",
    "64px/cliffs/crags/grass/crags-grass_full_1.png",
]
check(all((mythryl_root / item).is_file() for item in mythryl_assets), "Mythryl ground, cliff, tree, bush, rock and flower resources are present")
check("PixelIsometricGroundTiles" in battlefield_text and "SurfaceTool.new()" in battlefield_text, "battlefield ground is assembled as a single isometric mesh batch")
sprite_filter_values = re.findall(r"sprite\.texture_filter\s*=\s*([A-Za-z0-9_.]+)", battlefield_text)
check(
    len(sprite_filter_values) == 2 and all(value == "BaseMaterial3D.TEXTURE_FILTER_NEAREST" for value in sprite_filter_values),
    "billboard Sprite3D props use the BaseMaterial3D nearest-filter enum",
)

# Supplied strategy icon packs are bundled only as part of the finished game project.
icons_root = ROOT / "assets/icons"
gridwright_root = icons_root / "gridwright"
pixel_fantasy_root = icons_root / "pixel_fantasy"
gridwright_pngs = list((gridwright_root / "PNG").rglob("*.png"))
pixel_fantasy_pngs = list((pixel_fantasy_root / "PNG").rglob("*.png"))
check((gridwright_root / "LICENSE.txt").is_file(), "Gridwright Strategy UI licence is included")
check((pixel_fantasy_root / "LICENSE.txt").is_file(), "Pixel Fantasy Map Icons licence is included")
check(len(gridwright_pngs) >= 280, f"Gridwright PNG variants are present ({len(gridwright_pngs)} found)")
check(len(pixel_fantasy_pngs) >= 100, f"Pixel Fantasy map and settlement PNG variants are present ({len(pixel_fantasy_pngs)} found)")
icon_catalog_path = ROOT / "scripts/game_icon_catalog.gd"
icon_catalog_text = icon_catalog_path.read_text(encoding="utf-8") if icon_catalog_path.is_file() else ""
check(icon_catalog_path.is_file(), "central GameIconCatalog script exists")
check(all(token in icon_catalog_text for token in ["_RESOURCE_GOLD", "_RESOURCE_FOOD", "_UNIT_INFANTRY", "_UNIT_ARCHER", "_UNIT_CAVALRY", "_MAP_CASTLE_BLUE", "_MAP_CASTLE_RED", "_MAP_CROSSED_SWORDS"]), "icon catalog covers current resource, unit and strategic marker roles")
strategy_map_text = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
terrain_renderer_path = ROOT / "scripts" / "hex_terrain_tilemap_renderer.gd"
terrain_renderer_text = terrain_renderer_path.read_text(encoding="utf-8") if terrain_renderer_path.is_file() else ""
cached_map_layer_path = ROOT / "scripts" / "live_world_cached_map_layer.gd"
cached_map_layer_text = cached_map_layer_path.read_text(encoding="utf-8") if cached_map_layer_path.is_file() else ""
perf_overlay_path = ROOT / "scripts" / "perf_overlay.gd"
perf_overlay_text = perf_overlay_path.read_text(encoding="utf-8") if perf_overlay_path.is_file() else ""
benchmark_path = ROOT / "scripts" / "performance_benchmark.gd"
benchmark_text = benchmark_path.read_text(encoding="utf-8") if benchmark_path.is_file() else ""
diplomacy_text = (ROOT / "scripts" / "diplomacy_catalog.gd").read_text(encoding="utf-8")
check(("GameIconCatalogScript.medieval_prop_icon(\"castle_tower\")" in strategy_map_text or "GameIconCatalogScript.settlement_icon(sprite_id, true)" in strategy_map_text) and "GameIconCatalogScript.map_marker_icon(\"crossed_swords\")" in strategy_map_text, "strategic city and army markers use the supplied map icon pack")
check("_add_icon_value(hud_resources" in strategy_map_text and "_add_icon_value(city_resources" in strategy_map_text, "HUD and city panel use iconized live resource values")
check("button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST" in strategy_map_text, "pixel UI button icons explicitly use nearest-neighbour filtering")
check((ROOT / "tests/icon_integration_smoke_test.gd").is_file(), "icon integration smoke test exists")
unit_visual_text = (ROOT / "scripts/battle_unit.gd").read_text(encoding="utf-8")
check("CombatSpriteLibraryScript.get_frames(team, role)" in unit_visual_text and "AnimatedSprite3D.new()" in unit_visual_text, "combat units use billboarded sprite animations when local art is present")

project_text = (ROOT / "project.godot").read_text(encoding="utf-8") if (ROOT / "project.godot").exists() else ""
check('"4.7"' in project_text and '"GL Compatibility"' in project_text, "project is tagged for Godot 4.7 and GL Compatibility")

manifest_path = ROOT / "assets/map/world_surface_manifest.json"
try:
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
except Exception as exc:
    manifest = {}
    failures.append(f"world surface manifest cannot be parsed: {exc}")
    print(f"FAIL: world surface manifest cannot be parsed: {exc}")
else:
    check(True, "world surface manifest parses")

for key, expected_size in (("world_surface_atlas.png", (4096, 4096)), ("world_detail_atlas.png", (3072, 2048))):
    image_path = ROOT / "assets/map" / key
    check(image_path.is_file(), f"{key} exists")
    if not image_path.is_file():
        continue
    raw = image_path.read_bytes()
    dims = None
    if len(raw) >= 24 and raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[12:16] == b"IHDR":
        dims = struct.unpack(">II", raw[16:24])
    check(dims == expected_size, f"{key} dimensions are {expected_size[0]}x{expected_size[1]}")
    resource_meta = manifest.get("resources", {}).get(key, {})
    expected_hash = resource_meta.get("sha256")
    actual_hash = hashlib.sha256(raw).hexdigest()
    check(bool(expected_hash) and actual_hash == expected_hash, f"{key} SHA-256 matches manifest")

surface = manifest.get("surface_atlas", {})
detail = manifest.get("detail_atlas", {})
check(surface.get("independent_scenes") == 24, "surface atlas manifest records 24 independent scene crops")
check(detail.get("sprites") == 24, "detail atlas manifest records 24 detail sprites")

# Validate literal local resource paths referenced by project source and scenes.
resource_ext = {".gd", ".tscn", ".tres", ".res", ".import", ".theme", ".gdshader", ".svg", ".json", ".png", ".webp", ".wav", ".ogg", ".ttf", ".otf"}
# Tiny Swords is a locally generated licensed asset and is deliberately not
# committed to the public source repository. Runtime code checks it optionally.
optional_local_resources = {"assets/combat/tiny_swords/combat_units_atlas.png"}
path_pattern = re.compile(r"res://[A-Za-z0-9_./-]+")
missing: set[str] = set()
scanned = 0
for folder in ("scripts", "scenes", "tests", "ui", "assets"):
    base = ROOT / folder
    if not base.exists():
        continue
    for source in base.rglob("*"):
        if not source.is_file() or source.suffix.lower() not in {".gd", ".tscn", ".tres", ".import", ".gdshader", ".theme", ".json"}:
            continue
        scanned += 1
        try:
            content = source.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        for token in path_pattern.findall(content):
            rel = token[6:]
            candidate = ROOT / rel
            if candidate.suffix.lower() not in resource_ext:
                continue
            if rel.startswith(".godot/"):
                continue  # generated by the editor import pass
            if not candidate.is_file() and rel not in optional_local_resources:
                missing.add(f"{source.relative_to(ROOT)} -> {token}")
check(not missing, f"all literal res:// references resolve ({scanned} source/resource files scanned)")
for item in sorted(missing):
    failures.append("missing resource: " + item)
    print("  " + item)

smoke_tests = sorted((ROOT / "tests").glob("*_smoke_test.gd")) if (ROOT / "tests").exists() else []
check(len(smoke_tests) >= 24, f"at least 24 smoke tests are present ({len(smoke_tests)} found)")
check((ROOT / "scripts/hex_terrain_tilemap_renderer.gd").is_file(), "native Hex TileSet renderer exists")
check((ROOT / "tests/hex_tileset_renderer_smoke_test.tscn").is_file(), "Hex TileSet smoke-test scene exists")
check((ROOT / "tools/qa/visual_capture.gd").is_file(), "visual screenshot runner exists")
check((ROOT / "tools/qa/run_smoke_tests.sh").is_file(), "smoke test runner exists")
check((ROOT / "tools/qa/parse_all_scripts.gd").is_file(), "project-context GDScript parser exists")
check((ROOT / "tools/qa/parse_all_scripts.tscn").is_file(), "project-context parser scene exists")
check((ROOT / ".github/workflows/ember-qa.yml").is_file(), "GitHub Actions QA workflow exists")
check(not (ROOT / ".godot").exists(), "editor cache is not packaged in the source tree")

# Live World autosave cadence while detached snapshots are written asynchronously.
autosave_test_path = ROOT / "tests/live_world_autosave_cadence_smoke_test.gd"
autosave_test_text = autosave_test_path.read_text(encoding="utf-8") if autosave_test_path.is_file() else ""
autosave_live_text = (ROOT / "scripts/live_world.gd").read_text(encoding="utf-8") if (ROOT / "scripts/live_world.gd").is_file() else ""
autosave_success_body = autosave_live_text.split("func _complete_live_world_save_task() -> void:", 1)[1].split("\nfunc ", 1)[0] if "func _complete_live_world_save_task() -> void:" in autosave_live_text else ""
autosave_helper_body = autosave_live_text.split("static func _get_turns_since_saved_snapshot(", 1)[1].split("\n\n", 1)[0] if "static func _get_turns_since_saved_snapshot(" in autosave_live_text else ""
check("_save_snapshot_turn_number: int = -1" in autosave_live_text and "_save_snapshot_turn_number = CampaignState.turn_number" in autosave_live_text,
    "Live World records the campaign turn represented by each detached save snapshot")
check("mini(current_turn - snapshot_turn, AUTOSAVE_TURN_INTERVAL)" in autosave_helper_body and "snapshot_turn < 1 or current_turn < snapshot_turn" in autosave_helper_body
    and "_turns_since_save = _get_turns_since_saved_snapshot(" in autosave_success_body,
    "successful asynchronous saves preserve turns advanced after the captured snapshot")
check(autosave_test_path.is_file() and all(token in autosave_test_text for token in [
    "(19, 10) == 9", "(20, 10) == 10", "(26, 10) == 10", "restored lower campaign turn",
]), "Live World autosave cadence regression covers pending turns and interval boundary")
lifecycle_flush_path = ROOT / "tests/live_world_lifecycle_result_flush_smoke_test.gd"
lifecycle_flush_text = lifecycle_flush_path.read_text(encoding="utf-8") if lifecycle_flush_path.is_file() else ""
lifecycle_boundary_body = autosave_live_text.split("func _save_live_world_at_lifecycle_boundary() -> void:", 1)[1].split("\n\nfunc ", 1)[0] if "func _save_live_world_at_lifecycle_boundary() -> void:" in autosave_live_text else ""
lifecycle_exit_body = autosave_live_text.split("func _exit_tree() -> void:", 1)[1].split("\n\nfunc ", 1)[0] if "func _exit_tree() -> void:" in autosave_live_text else ""
lifecycle_flush_body = autosave_live_text.split("func _flush_pending_turn_result_commit_for_lifecycle() -> void:", 1)[1].split("\n\nfunc ", 1)[0] if "func _flush_pending_turn_result_commit_for_lifecycle() -> void:" in autosave_live_text else ""
check("_flush_pending_turn_result_commit_for_lifecycle()" in lifecycle_boundary_body
    and lifecycle_boundary_body.find("_flush_pending_turn_result_commit_for_lifecycle()") < lifecycle_boundary_body.find("_save_live_world()")
    and "_flush_pending_turn_result_commit_for_lifecycle()" in lifecycle_exit_body
    and lifecycle_exit_body.find("_flush_pending_turn_result_commit_for_lifecycle()") < lifecycle_exit_body.find("_save_live_world()"),
    "application background and scene teardown drain deferred Live World result commits before capturing the save")
check(all(token in lifecycle_flush_body for token in [
    "while not _pending_turn_result_items.is_empty()", "_process_turn_result_item(",
    "_finish_turn_result_side_effects()", "_finalize_pending_turn_result_commit(",
]), "lifecycle result flush drains queued messages and battle reports and finalizes the completed turn exactly once")
check(lifecycle_flush_path.is_file() and all(token in lifecycle_flush_text for token in [
    "_flush_pending_turn_result_commit_for_lifecycle", "event history", "random-event", "battle report", "repeated lifecycle flush",
]), "Live World lifecycle regression verifies event and battle persistence and idempotent repeated flush")

# Strategic world exploration: neutral sites and lightweight campaign events.
world_location_path = ROOT / "scripts/world_location_catalog.gd"
world_location_text = world_location_path.read_text(encoding="utf-8") if world_location_path.is_file() else ""
world_event_path = ROOT / "scripts/world_event_catalog.gd"
world_event_text = world_event_path.read_text(encoding="utf-8") if world_event_path.is_file() else ""
world_ai_text = (ROOT / "scripts/kingdom_ai.gd").read_text(encoding="utf-8")
check(world_location_path.is_file(), "deterministic neutral location catalog exists")
check(all(token in world_location_text for token in ["ancient_ruins", "monster_lair", "abandoned_mine", "forgotten_shrine", "mercenary_camp", "leyline_nexus"]), "neutral locations include the magical leyline nexus objective")
check("MAX_LOCATIONS := 72" in world_location_text and "MIN_LOCATION_DISTANCE := 5" in world_location_text, "neutral location count and spacing are bounded")
check("_cell_hash" in world_location_text and "generate_locations" in world_location_text and "normalize_locations" in world_location_text, "location generation is deterministic and save-normalized")
check('"preferred": is_local_candidate' in world_location_text and "local_candidates.sort_custom" in world_location_text, "starting exploration targets have a deterministic fallback to preserve minimum local density")
check('LOCATION_TYPES["forgotten_shrine"]["terrain"].has(terrain)' in world_location_text and 'LOCATION_TYPES["ancient_ruins"]["terrain"].has(terrain)' in world_location_text, "location type selection respects its terrain catalog")
check(all(token in world_location_text for token in ["ROLE_MELEE", "ROLE_RANGED", "ROLE_SPEAR", "ROLE_CAVALRY", "guard_tier", "guardian_health", "base_reward"]), "neutral guard rosters, guardian health and rewards are data-driven")
check(world_event_path.is_file(), "lightweight campaign event catalog exists")
check("EVENT_INTERVAL := 5" in world_event_text and all(token in world_event_text for token in ["merchant_caravan", "refugees", "scout_report", "abandoned_wagon", "veteran_instructor", "workshop_wagon"]), "six campaign events use a five-turn cadence")
check("get_event_by_id" in world_event_text and "normalize_event" in world_event_text and "get_choice" in world_event_text, "events have lookup, choice validation and legacy normalization APIs")
check(all(token in campaign_state_text for token in ["neutral_locations", "pending_world_event", "world_events_resolved", "begin_location_battle", "_grant_neutral_location_reward", "guardian_health", "resolve_world_event", "city_population >= 20"]), "campaign state integrates persistent location battles, rewards, event effects and population-cap validation")
check(all(token in campaign_state_text for token in ['"neutral_locations": neutral_locations', '"pending_world_event": pending_world_event', '"world_events_resolved": world_events_resolved', 'SAVE_VERSION := 1']), "world exploration data persists without changing save schema version")
check(all(token in world_ai_text for token in ["neutral_location_cells", "_try_found_ai_city", "_move_army"]), "AI expansion and army movement avoid neutral location tiles")
check(all(token in world_ai_text for token in ["neutral_target_id", "_choose_neutral_expedition_target", "_resolve_ai_neutral_battle", "_grant_ai_location_reward", "_apply_ai_mine_income"]), "AI kingdoms reserve neutral-site expeditions, resolve strategic battles and collect persistent rewards")
check(all(token in world_ai_text for token in ["_estimate_force_strength", "_estimate_location_strength", "_damage_weakest_unit", "neutral_locations: Array[Dictionary] = []"]), "AI neutral expeditions use bounded force estimates and deterministic damage resolution")
check(all(token in world_location_text for token in ['"cleared_by"', '"cleared_turn"', 'saved.get("cleared_by"']), "neutral site ownership and capture turn persist with legacy-player defaults")
check("posmod(score, 23) == 0" in world_location_text and "nexus_count < 2" in world_location_text, "leyline nexus placement is deterministic and guarantees at least two race objectives")
arcane_catalog_path = ROOT / "scripts/arcane_victory_catalog.gd"
arcane_catalog_text = arcane_catalog_path.read_text(encoding="utf-8") if arcane_catalog_path.is_file() else ""
arcane_test_path = ROOT / "tests/arcane_victory_smoke_test.gd"
arcane_test_text = arcane_test_path.read_text(encoding="utf-8") if arcane_test_path.is_file() else ""
check(arcane_catalog_path.is_file(), "magical ascension victory catalog exists")
check(all(token in arcane_catalog_text for token in ["VICTORY_THRESHOLD := 120", "CONTAINMENT_THRESHOLD := 72", "NEXUS_POWER_PER_TURN := 4", "CONDUIT_POWER_PER_TURN := 2", "calculate_turn_power", "advance_progress", "needs_containment"]), "magical race defines bounded output, victory threshold and containment rules")
check(all(token in campaign_state_text for token in ["arcane_victory_progress", "campaign_winner_id", "_advance_arcane_victory_race", "_apply_arcane_containment_pressure", '"campaign_winner_id": campaign_winner_id']), "campaign state advances and persists magical progress, winner and containment claims")
check(all(token in kingdom_ai_text for token in ["arcane_victory_progress", "_get_ai_arcane_conduit_order", "ArcaneVictory.count_arcane_conduits"]), "AI kingdoms pursue magical progress and can construct arcane conduits")
check(all(token in strategy_map_text for token in ['CampaignState.get_arcane_victory_summary()', "МАГИЧЕСКАЯ ПОБЕДА", 'top_panel.offset_bottom = UiMetrics.dp(78.0)']), "compact strategic HUD displays magical progress, leader and victory state without expanding the mobile top bar")
check("func get_arcane_victory_race_status() -> Dictionary:" in campaign_state_text
    and all(token in campaign_state_text for token in [
        '"leader_progress"', '"player_progress"', '"containment_active"',
        '"player_containment_claim_active"', '"containment_hint"',
        "CONTAINMENT_LEAD_MARGIN",
    ]), "arcane race status exposes leader, both progress values and accurate containment state without changing saved fields")
check(all(token in strategy_map_text for token in [
    "ArcaneVictoryRaceCard", "ProgressBar.new()", "_refresh_arcane_victory_race_card",
    "CampaignState.get_arcane_victory_race_status()", "_arcane_race_hint_label.text",
]), "kingdoms overview shows arcane leader, progress to victory and a contextual containment hint in a separate mobile card")
check(arcane_test_path.is_file() and all(token in arcane_test_text for token in [
    "magical leader", "player can complete the magical ascension race",
    "AI kingdoms can win the magical race", "at least two magical nexus objectives",
    "player is shown as the magical leader", "active containment threshold and lead margin",
    "active containment claim", "final victory threshold",
]), "arcane victory tests cover site generation, player/AI leadership, progress display, containment claim and victory")


check(all(token in strategy_map_text for token in ["_draw_neutral_locations", "get_neutral_location_index_at", "begin_location_battle", "is_cell_explored", "cleared_by", "принадлежит королевству", "под контролем твоей державы", "_open_leyline_garrison"]), "strategic map identifies owned sites and opens garrison controls only for player-owned nodes while battles remain limited to neutral sites")
check(all(token in strategy_map_text for token in ["_create_world_event_panel", "_refresh_world_event_panel", "_resolve_world_event_choice", "touch_target(52.0)"]), "mobile map includes two large event choice buttons")
check((ROOT / "tests/world_location_smoke_test.gd").is_file(), "neutral location smoke test is included")
check((ROOT / "tests/world_event_smoke_test.gd").is_file(), "campaign event smoke test is included")
check('"reveal_distance": 12' in world_event_text and "_find_scout_reveal_origin" in campaign_state_text, "scouting events reveal a distant region beyond the army's normal vision")
check(all(token in campaign_state_text for token in ["_apply_neutral_location_special_reward", "_apply_neutral_mine_income", "abandoned_mine", "forgotten_shrine", "mercenary_camp"]), "neutral location types provide distinct victory rewards and persistent mine income")

# Cleared points remain visible as map history even when the winning army occupies their hex.
location_test_text = (ROOT / "tests/world_location_smoke_test.gd").read_text(encoding="utf-8")
event_test_text = (ROOT / "tests/world_event_smoke_test.gd").read_text(encoding="utf-8")
check('not bool(location.get("cleared", false))' in campaign_state_text and 'state.get_neutral_location_by_id(target_id)' in location_test_text, "cleared neutral sites remain in map history under the victorious army")
check(all(token in location_test_text for token in ["neutral_target_id", "peaceful AI assigns and moves", "AI expedition defeats neutral guards", "AI ownership and turn survive"]), "neutral-site smoke tests cover AI targeting, battle capture, rewards and saved ownership")
check('location["cleared_by"] = -1' in campaign_state_text and 'int(location.get("cleared_by", -1)) != -1' in campaign_state_text, "player passive mine income is isolated from AI-owned mines")
check('"keep_food"' in event_test_text and '"sell_goods"' in event_test_text, "abandoned wagon validates both food and gold reward branches")

# Faction creation: people, culture, two traits, campaign start UI and AI kingdoms.
faction_catalog_path = ROOT / "scripts/faction_catalog.gd"
faction_catalog_text = faction_catalog_path.read_text(encoding="utf-8") if faction_catalog_path.is_file() else ""
faction_test_path = ROOT / "tests/faction_setup_smoke_test.gd"
faction_test_text = faction_test_path.read_text(encoding="utf-8") if faction_test_path.is_file() else ""
check(faction_catalog_path.is_file(), "data-driven faction catalog exists")
check(all(token in faction_catalog_text for token in ['"riverfolk"', '"stoneborn"', '"steppe_clans"', '"woodland_kin"']), "four distinct starter peoples are catalogued")
check(all(token in faction_catalog_text for token in ['"agrarian"', '"mercantile"', '"artisan"', '"warrior"']), "four distinct starter cultures are catalogued")
check(all(token in faction_catalog_text for token in ['"disciplined"', '"veteran_cadre"', '"frontier_guides"', '"provincial_charters"', '"guild_charters"', '"public_granaries"']), "six selectable faction traits are catalogued")
check("MAX_TRAITS := 2" in faction_catalog_text and "traits.size() != MAX_TRAITS" in faction_catalog_text, "faction data requires exactly two distinct selected traits")
check(all(token in faction_catalog_text for token in ["get_effects", "apply_income_modifiers", "get_recruit_multiplier", "get_upkeep_multiplier", "apply_starting_bonus"]), "faction effects are resolved through shared data helpers")
check("clampf(multiplier, 0.75, 1.0)" in faction_catalog_text, "stacked recruitment bonuses are capped at 25 percent")
check(all(token in faction_catalog_text for token in ["farm_food_bonus", "market_gold_bonus", "workshop_production_bonus", "army_upkeep_multiplier", "province_slot_bonus", "army_vision_bonus"]), "faction bonuses modify only existing economy, army and province systems")
check("get_legacy_selection" in faction_catalog_text and "normalize_selection" in faction_catalog_text, "old saves can receive a neutral legacy faction identity")
check(all(token in campaign_state_text for token in ["player_faction", "faction_setup_pending", "prepare_new_campaign", "apply_player_faction", '"player_faction": player_faction']), "campaign state owns faction selection and persists it as an optional save field")
check("const SAVE_VERSION := 1" in campaign_state_text and 'data.get("player_faction", {})' in campaign_state_text, "faction data loads with a legacy fallback without changing save schema version")
check(all(token in campaign_state_text for token in ["FactionCatalogScript.apply_starting_bonus", "FactionCatalogScript.apply_income_modifiers", "FactionCatalogScript.get_recruit_multiplier", "FactionCatalogScript.get_upkeep_multiplier", "province_slot_bonus"]), "selected faction affects starting reserves, income, recruitment, upkeep and province capacity")
check("FactionCatalogScript.get_effects(player_faction)" in campaign_state_text and "army_vision" in campaign_state_text, "faction scouting traits modify fog-of-war vision")
check(all(token in world_ai_text for token in ["FactionCatalog.make_ai_selection", '"faction": kingdom_faction', "FactionCatalog.apply_income_modifiers", "FactionCatalog.get_recruit_multiplier", "FactionCatalog.get_upkeep_multiplier"]), "nine AI kingdoms use faction identities and matching economy/army modifiers")
check(all(token in world_ai_text for token in ["FactionCatalog.apply_starting_bonus", "starting_resources", "starting_army"]), "AI kingdoms receive one-time faction starting reserves and veteran traits")
check(all(token in strategy_map_text for token in ["FactionFoundingPanel", "_create_faction_setup_panel", "_confirm_faction_setup", "_faction_people_option", "_faction_culture_option", "_faction_trait_a_option", "_faction_trait_b_option"]), "mobile faction founding panel exposes people, culture and two trait choices")
check(all(token in strategy_map_text for token in ["touch_target(50.0)", "touch_target(56.0)", "_get_faction_option_id", "_refresh_faction_setup_default_name"]), "faction setup controls use mobile-sized targets and show a derived kingdom name")
check(all(token in strategy_map_text for token in ["ScrollContainer.new()", "SCROLL_MODE_DISABLED", "_faction_confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL"]), "faction setup content scrolls on short landscape screens while confirmation stays fixed")
check("CampaignState.faction_setup_pending or CampaignState.battle_in_progress" in strategy_map_text and "CampaignState.prepare_new_campaign(false)" in strategy_map_text, "new campaign blocks map actions until the faction is confirmed")
check(all(token in strategy_map_text for token in ["var _bottom_panel: PanelContainer", "_bottom_panel = PanelContainer.new()", "root.add_child(_bottom_panel)", "is_instance_valid(_bottom_panel)", "_bottom_panel.visible = false", "_bottom_panel.visible = true"]), "faction setup hides a persistent map-command panel until the founding choice is confirmed")
check("player_faction" in strategy_map_text and "get_player_faction_summary" in strategy_map_text, "selected kingdom identity is shown in city and kingdom information panels")
check(faction_test_path.is_file(), "faction creation smoke-test source is included")
check("not state.apply_player_faction(river_selection)" in faction_test_text and "AI kingdoms apply the Veteran Cadre starting experience trait" in faction_test_text, "faction smoke test guards against duplicate bonuses and checks AI starting XP")


# Diplomacy: relationship matrix, personalities, treaties, peace offers and AI war logic.
diplomacy_catalog_path = ROOT / "scripts/diplomacy_catalog.gd"
diplomacy_catalog_text = diplomacy_catalog_path.read_text(encoding="utf-8") if diplomacy_catalog_path.is_file() else ""
diplomacy_test_path = ROOT / "tests/diplomacy_smoke_test.gd"
diplomacy_test_text = diplomacy_test_path.read_text(encoding="utf-8") if diplomacy_test_path.is_file() else ""
check(diplomacy_catalog_path.is_file(), "data-driven diplomacy catalog exists")
check(all(token in diplomacy_catalog_text for token in ['"aggressor"', '"merchant"', '"isolationist"', '"honorable"', '"expansionist"']), "five deterministic AI diplomatic personalities are defined")
check(all(token in diplomacy_catalog_text for token in ["create_leader_profile", "normalize_leader_profile", "ALIGNMENTS", "AFFINITY_IDS", '"likes"', '"dislikes"']), "diplomatic leader profiles persist alignment, affinities and personality preferences")
check(all(token in diplomacy_catalog_text for token in ["calculate_relationship_modifiers", "refresh_relationship_modifiers", "shared_enemies", "shared_allies"]), "relationship score includes explainable profile compatibility and common allies or enemies")
check(all(token in diplomacy_catalog_text for token in ["RELATION_MIN := -100", "RELATION_MAX := 100", "TRADE_DURATION := 6", "ALLIANCE_DURATION := 8", "TRIBUTE_DURATION := 5", "VASSAL_DURATION := 10", "TRUCE_DURATION := 4"]), "diplomacy relationship range and treaty durations are data-driven")
check("create_initial_relations" in diplomacy_catalog_text and "pair_key" in diplomacy_catalog_text and '"-1:%d"' not in diplomacy_catalog_text, "diplomacy stores canonical player and AI pair records")
check(all(token in diplomacy_catalog_text for token in ["normalize_relations", "RELATION_MIN", "RELATION_MAX", '"war_reason"']), "legacy relationship records are normalized with bounded values and explicit war causes")
check(all(token in diplomacy_catalog_text for token in ["acceptance_chance", "deterministic_acceptance", "process_turn"]), "AI negotiation uses explainable weighted and deterministic decision logic")
check(all(token in diplomacy_catalog_text for token in ["BORDER_TENSION_DISTANCE", "_nearest_sources_to_cities", "_nearest_city_distance", "border_tension"]), "border proximity creates bounded deterministic diplomatic tension")
check(all(token in diplomacy_catalog_text for token in ["war_exhaustion", "OFFER_LIFETIME", "offer_peace", "MAX_PENDING_OFFERS", "ai_peace"]), "war exhaustion can produce expiring AI peace proposals")
check(all(token in diplomacy_catalog_text for token in ["TRADE_DURATION", "ALLIANCE_DURATION", "tribute", "vassal"]), "AI-AI and player diplomacy supports trade, alliances, tribute and vassalage")
check("set_record(relations, first_id, second_id, record)" in diplomacy_catalog_text and "Persist the just-ticked record" in diplomacy_catalog_text, "AI treaty creation preserves same-turn relation changes")
check(all(token in diplomacy_catalog_text for token in ["player_sources: Array[Vector2i] = []", "player_outpost_sources: Array[Vector2i] = []"]), "diplomacy distinguishes strategic map sources from player outposts")
check(all(token in diplomacy_catalog_text for token in ["CASUS_BELLI_LIFETIME := 8", "CASUS_BELLI_CAUSES", "create_casus_belli", "get_active_casus_belli", "consume_casus_belli", "_normalize_casus_belli"]), "casus belli claims are bounded, typed, expiring and normalized for legacy saves")
check(all(token in diplomacy_catalog_text for token in ["WAR_CALL_RESPONSE_TURNS := 3", "WAR_CALL_REFUSAL_PENALTY := 12", "_maybe_create_player_war_call", "_apply_war_call_refusal", '"call_to_war"']), "allied war calls have a three-turn deadline and explicit refusal consequences")
check(all(token in diplomacy_catalog_text for token in ['"war_initiator_id"', '"war_target_id"', '"war_join_reason"', '"casus_belli"', '"last_war_call_turn"']), "pair diplomacy records persist the war cause, participants, claims and allied entry reason")
check(all(token in diplomacy_catalog_text for token in ["_normalize_kingdom_reference_id", "SaveDataValidatorScript.is_integer_number", "normalized_overlord_id not in [int(pair_parts[0]), int(pair_parts[1])]", 'var war_initiator_id := _normalize_kingdom_reference_id', 'var war_target_id := _normalize_kingdom_reference_id', 'record["war_initiator_id"] = war_initiator_id', 'record["war_target_id"] = war_target_id', 'var claimant_id := _normalize_kingdom_reference_id', 'var coalition_target := _normalize_kingdom_reference_id']) and all(token in diplomacy_test_text for token in ["out-of-range war participant IDs are cleared instead of redirected", "invalid or unrelated overlord IDs are cleared instead of redirecting tribute", "non-integer diplomatic references are rejected without coercion", "preserves the player sentinel", "casus belli rejects string and non-integer kingdom references", "containment coalition rejects a string kingdom target", "filters non-integer allies", "diplomacy normalization clears a war whose attacker and target are the same realm", "eliminating a third-party war initiator clears stale references without cancelling the surviving bilateral war"]), "diplomacy normalization preserves valid sentinels and clears malformed treaty, war, claim and coalition references")
check(all(token in campaign_state_text for token in ["get_active_casus_belli", "consume_casus_belli", "WAR_CALL_REFUSAL_PENALTY", 'action_id == "call_to_war"', '"enemy_kingdom_id"']), "campaign actions use war claims and resolve allied war calls")
check(all(token in campaign_state_text for token in ['"call_to_war"].has(offer_action)', "SAVE_VERSION := 1"]), "pending war calls migrate through existing save data without a schema version bump")
check('offer_action == "call_to_war"' in strategy_map_text, "diplomacy UI renders allied calls to war as a separate response request")
check(all(token in strategy_map_text for token in ["Ответ нужен за 3 хода", "Действующие поводы для войны", "пограничное расширение", "спор из-за аванпоста"]), "diplomacy UI warns about casus belli and displays the three-turn allied call")
check(all(token in diplomacy_test_text for token in ["casus belli remains active through its eighth turn", "casus belli expires after its eight-turn window", "AI ally sends a formal call to war", "three turns to answer", "explicitly decline a formal allied war call", "accept an allied war call"]), "diplomacy tests cover claims, their expiry and both responses to allied war calls")

check(all(token in campaign_state_text for token in ["diplomacy_relations", "pending_diplomacy_offers", "perform_diplomacy_action", "respond_to_diplomacy_offer", "_apply_diplomacy_economy"]), "campaign state integrates diplomatic actions, offers and contract income")
check(all(token in campaign_state_text for token in ['"diplomacy_relations": diplomacy_relations', '"pending_diplomacy_offers": pending_diplomacy_offers', '"player_diplomacy_profile": player_diplomacy_profile', 'data.get("player_diplomacy_profile", {})', 'SAVE_VERSION := 1', "normalize_relations"]), "diplomatic profile fields migrate through optional save data without changing schema version")
check(all(token in campaign_state_text for token in ["player_declaration", "battle_provocation", 'peace_record["war_reason"] = "resolved"', "offer_still_valid"]), "war causes, peace resolution and stale-offer validation are persisted")
check(all(token in campaign_state_text for token in ["_capital_gold_change", "_get_player_diplomacy_sources", "TRUCE_DURATION"]), "trade and tribute payments use capped existing gold and player border sources")
check('if not bool(kingdoms[kingdom_id].get("alive", true))' in campaign_state_text and 'if not bool(kingdoms[second_id].get("alive", true))' in campaign_state_text, "dead AI kingdoms do not receive treaty income or pay diplomacy upkeep")
check(all(token in world_ai_text for token in ["diplomacy_relations: Dictionary = {}", "StrategicAI.select_war_target", "_move_army"]), "AI armies use the strategic planner for movement decisions")
check(all(token in strategy_map_text for token in ["_create_kingdoms_panel", "_open_diplomacy_panel", "_refresh_diplomacy_panel", "_respond_to_diplomacy_offer"]), "mobile kingdom interface exposes relationship details and incoming proposals")
check(all(token in strategy_map_text for token in ["Характер:", "Мировоззрение:", "Аффинити:", "Предпочитает:", "Не любит:", "Совместимость:", "Отношение:", "Усталость от войны", "Повод:", "ПРЕДЛОЖИТЬ ТОРГОВЛЮ", "ПОТРЕБОВАТЬ ВАССАЛИТЕТ"]), "diplomacy UI exposes ruler alignment, affinities, preferences and the relationship breakdown")
check("Условия изменились. Предложение больше недействительно." in campaign_state_text and "stale trade offers are rejected" in diplomacy_test_text, "diplomacy acceptance checks current treaty state")
check(diplomacy_test_path.is_file(), "diplomacy smoke-test source is included")
check(all(token in diplomacy_test_text for token in ["merchant begins with a modest positive player relationship", "AI-AI treaty creation preserves the relation score", "aggressive AI applies deterministic border tension", "stale trade offers are rejected", "legacy profile migration", "share a formal ally", "same bonus twice"]), "diplomacy tests cover legacy migration, leader compatibility, shared allies and opinion stability")

# Strategic kingdom planner: economy, force composition, war targets and expansion scoring.
strategic_ai_path = ROOT / "scripts/strategic_ai_planner.gd"
strategic_ai_text = strategic_ai_path.read_text(encoding="utf-8") if strategic_ai_path.is_file() else ""

# Conquest Stage 1b: deterministic sieges, manual defense and kingdom elimination.
conquest_stage_1b_test_path = ROOT / "tests" / "conquest_stage_1b_smoke_test.gd"
conquest_stage_1b_test_text = conquest_stage_1b_test_path.read_text(encoding="utf-8") if conquest_stage_1b_test_path.is_file() else ""
planner_text = (ROOT / "scripts" / "strategic_ai_planner.gd").read_text(encoding="utf-8")
diplomacy_text = (ROOT / "scripts" / "diplomacy_catalog.gd").read_text(encoding="utf-8")
settings_panel_text = (ROOT / "scripts" / "settings_panel.gd").read_text(encoding="utf-8")
combat_test_text = (ROOT / "scripts" / "combat_test.gd").read_text(encoding="utf-8")
check(all(token in kingdom_ai_text for token in [
    "static func _resolve_ai_siege_battle(", "static func _capture_city_for_kingdom(",
    '"pending_player_siege"', 'player_city_defense_mode == "manual"',
    'player_city_defense_mode: String = "auto"', "ConquestCatalog.GARRISON_CAPACITY",
]), "AI movement resolves field battles and city sieges while supporting automatic and pending manual defense")
check(all(token in planner_text for token in [
    '"target_kind": best_target_kind', '"city_index": best_city_index',
    "var player_city_index := -1", "ConquestCatalog.GARRISON_UPKEEP_MULTIPLIER",
]), "war planner selects concrete city targets and budgets garrison upkeep")
check(all(token in planner_text for token in [
    "FIELD_ARMY_TARGET_MIN_STRENGTH_RATIO := 0.72",
    "FIELD_ARMY_DEFENSIVE_MIN_STRENGTH_RATIO := 0.45",
    "resolve_existing_war_target(",
    "var may_engage_field_army := enemy_has_army and power_ratio >= minimum_army_ratio",
    "var city_score := 80.0 - float(nearest_city_distance) * 1.7",
]), "war planner avoids sacrificial field-army attacks while retaining independent city objectives")
check(all(token in kingdom_ai_text for token in [
    '"war_target_kingdom_id"', '"war_target_kind"',
    '"war_target_lock_until_turn"', '"war_movement_status"',
    '"war_movement_reason"', '"Не найден свободный сухопутный маршрут к цели',
]), "AI army navigation persists the real target, locks valid marches and reports blocked land routes")
pathfinding_smoke_text = (ROOT / "tests" / "kingdom_pathfinding_smoke_test.gd").read_text(encoding="utf-8")
check(all(token in kingdom_ai_text for token in [
    'static func _select_next_land_movement_step(',
    'bool(kingdom.get("army_route_detour_active", false))',
    'kingdom["army_route_detour_active"] = bool(movement_step.get("pathfinding_active", false))',
    'kingdom["army_route_target_key"] = target_key',
    '"pathfinding_active": true',
    'kingdom["army_route_path"] = remaining_route_path',
    '"used_cached_route": true',
    'static func _find_land_path_cell_ids(',
]) and all(token in pathfinding_smoke_text for token in [
    "an army that entered detour mode keeps pathfinding active on later turns",
    "detour mode follows the BFS route instead of reverting to the greedy neighbour choice",
    "a valid saved route step is reused without running BFS again",
    "a moving target invalidates the cached route and triggers a new path search",
    "cached route cells and target survive save normalization",
]), "AI detours reuse cached BFS routes and only replan when the next step or target changes")
check(all(token in kingdom_ai_text for token in [
    'var army_value: Variant = kingdom.get("army", [])',
    'if army_value is Array and not army_value.is_empty():',
]) and all(token in pathfinding_smoke_text for token in [
    "a defeated empty army no longer blocks a movement cell",
    "expansion occupancy lookup excludes an empty army marker",
    "a deployed non-empty army still blocks its actual cell",
]), "movement and expansion occupancy ignore empty army markers while retaining deployed armies")
army_motion_layer_text = (ROOT / "scripts" / "live_world_army_motion_layer.gd").read_text(encoding="utf-8") if (ROOT / "scripts" / "live_world_army_motion_layer.gd").is_file() else ""
legacy_military_overlay_contract = all(token in strategy_map_text for token in [
    'var target_kind := str(kingdom.get("war_target_kind", ""))',
    'target_kingdom.get("army_cell", [])',
    'target_cities[target_city_index].get("cell", [])',
    'var route_color := Color("#e34843") if movement_status != "blocked" else Color("#e39a42")',
])
detached_military_overlay_contract = all(token in strategy_map_text for token in [
    'func _refresh_live_world_military_visual_cache() -> void:',
    'var target_kind := str(kingdom.get("war_target_kind", ""))',
    'target_kingdom.get("army_cell", [])',
    'target_cities[target_city_index].get("cell", [])',
    '"faction_color": _get_live_world_faction_color(kingdom_index)',
    'func _get_live_world_military_route_records() -> Array[Dictionary]:',
]) and all(token in army_motion_layer_text for token in [
    'func _draw_war_routes(zoom: float) -> void:',
    'var movement_status := str(record.get("movement_status", "marching"))',
    'if movement_status == "blocked":',
    'var arrow_tip := arrow_center + direction * arrow_length',
    'func _draw_battle_markers(_zoom: float) -> void:',
])
check(legacy_military_overlay_contract or detached_military_overlay_contract, "military overlay resolves field-army/city targets and draws faction-colored routes with blocked marches")
live_world_navigation_text = (ROOT / "scripts" / "live_world.gd").read_text(encoding="utf-8")
check(all(token in live_world_navigation_text for token in [
    'Марш: %s', 'Причина: %s', 'Цель: не найдена', 'полевая армия', 'target_id >= -1',
]), "army inspection panel displays the actual objective and route status, including player targets")
observer_simulator_text = (ROOT / "scripts" / "live_world_simulator.gd").read_text(encoding="utf-8")
check(all(token in observer_simulator_text for token in [
    '"war_target_kingdom_id": -99', '"war_target_kind": ""',
    '"war_movement_status": "idle"', '"war_stall_count": 0',
]), "Live World observer record initializes the additive navigation diagnostics safely")
strategic_navigation_test_text = (ROOT / "tests" / "strategic_ai_smoke_test.gd").read_text(encoding="utf-8")
check(all(token in strategic_navigation_test_text for token in [
    "one-unit AI avoids an outmatched seven-unit field army",
    "numerically superior AI still selects an enemy field army",
    "a retained field-army target follows that army's current position",
    "route diagnostics survive kingdom normalization",
    "kingdom normalization preserves the explicit no-target sentinel",
    "kingdom normalization preserves the player as a strategic target",
    "kingdom normalization preserves the player as a war target",
    "invalid strategic kingdom references are cleared instead of redirected to another realm",
]), "strategic AI smoke test covers target sentinels, strength-aware targets, target retention and save normalization")
kingdom_ai_normalization_text = (ROOT / "scripts" / "kingdom_ai.gd").read_text(encoding="utf-8")
check(all(token in kingdom_ai_normalization_text for token in [
    'target_kingdom_id != -99',
    'target_kingdom_id != DiplomacyCatalog.PLAYER_ID',
    'target_kingdom_id = -99',
]), "kingdom normalization preserves no-target/player sentinels and clears dangling strategic references")
check(all(token in kingdom_ai_normalization_text for token in [
    "SaveDataValidatorScript.is_integer_number(target_kingdom_value)",
    "SaveDataValidatorScript.is_integer_number(war_target_value)",
    "candidate_war_target_id < World.KINGDOM_COUNT",
]) and all(token in strategic_navigation_test_text for token in [
    "campaign war targets reject the exclusive upper kingdom-count boundary",
    "campaign kingdom target references reject string and fractional IDs without coercion",
]), "campaign AI target normalization rejects malformed and off-by-one IDs")
check("campaign AI normalization clears self-targets", "target_kingdom_id == index" in kingdom_ai_normalization_text and "candidate_war_target_id != index" in kingdom_ai_normalization_text and "campaign AI clears self-referential strategic and war targets" in strategic_navigation_test_text)
diplomacy_self_target_text = (ROOT / "tests" / "diplomacy_smoke_test.gd").read_text(encoding="utf-8")
diplomacy_elimination_text = (ROOT / "scripts" / "diplomacy_catalog.gd").read_text(encoding="utf-8")
check("diplomacy normalizer rejects self-wars and elimination clears references to third-party war participants", "war_initiator_id == war_target_id" in diplomacy_elimination_text and 'war_initiator_id == kingdom_id or war_target_id == kingdom_id' in diplomacy_elimination_text and all(token in diplomacy_self_target_text for token in ("diplomacy normalization clears a war whose attacker and target are the same realm", "eliminating a third-party war initiator clears stale references without cancelling the surviving bilateral war")))
check(all(token in conquest_stage_1b_test_text for token in [
    "blocked-route fixture finds a free land starting hex",
    "records a blocked navigation status",
    "increments diagnostics and stores a readable reason",
]), "conquest regression test verifies blocked-route diagnostics and event reporting")
check(all(token in campaign_state_text for token in [
    "func set_city_defense_mode(", "func begin_player_city_defense_battle(",
    "func get_battle_player_units(", "func has_surviving_player_garrisons(",
    '"city_defense_mode": city_defense_mode', '"player_capital_lost": player_capital_lost',
    "DiplomacyCatalogScript.eliminate_kingdom(", "func _cleanup_pending_offers_for_eliminated_kingdoms(",
]), "campaign state persists defense settings, protects field armies and tracks capital loss and garrison survival")
check(all(token in diplomacy_text for token in [
    "static func eliminate_kingdom(", 'record["war_target_id"] = -99',
    'record["casus_belli"] = filtered_claims', 'record["containment_coalition"] = coalition',
]), "kingdom elimination clears bilateral treaties, claims and containment coalitions")
check(all(token in settings_panel_text for token in [
    "ОБОРОНА ГОРОДОВ", "Автобой", "Ручной бой", "_on_city_defense_mode_selected",
]), "settings panel exposes the saved automatic/manual city defense option")
check("CampaignState.get_battle_player_units()" in combat_test_text,
    "manual city defense spawns the city garrison without replacing the field army")
check(all(token in conquest_stage_1b_test_text for token in [
    "war planner selects a player settlement", "manual mode pauses an AI siege",
    "automatic siege captures", "manual defense opens the existing tactical battle scene",
    "successful manual defense preserves the city", "losing the capital removes the city",
    "AI kingdom is eliminated after losing its final city", "elimination clears formal wars",
    "city defense mode survives a campaign save and load",
]), "Stage 1b smoke tests cover auto/manual sieges, capture, elimination, persistence and capital-loss tracking")
notification_catalog_text_for_capture = (ROOT / "scripts/live_world_notification_catalog.gd").read_text(encoding="utf-8")
explicit_target_for_capture = notification_catalog_text_for_capture.split("var explicit_player_target := (", 1)[1].split("\n\t)", 1)[0] if "var explicit_player_target := (" in notification_catalog_text_for_capture else ""
check('if _is_city_capture_action(movement)' in kingdom_ai_text
    and 'return normalized.contains("захват") and normalized.contains("город")' in kingdom_ai_text
    and 'action_parts.push_front(movement)' in kingdom_ai_text
    and '_is_city_capture_action("захватил незащищённый город' in (ROOT / "tests/live_world_ai_conquest_smoke_test.gd").read_text(encoding="utf-8")
    and 'text_value.contains("незащищённый город")' in explicit_target_for_capture
    and 'text_value.contains("незащищенный город")' in explicit_target_for_capture
    and 'kingdom_event_text.contains("захватил незащищённый город")' in (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
    and 'захватил незащищённый город' in (ROOT / "tests/live_world_notification_smoke_test.gd").read_text(encoding="utf-8")
    and 'захватил незащищенный город' in (ROOT / "tests/live_world_notification_smoke_test.gd").read_text(encoding="utf-8")
    and 'KingdomAI._is_city_capture_action(auto_move)' in (ROOT / "tests/conquest_stage_1b_smoke_test.gd").read_text(encoding="utf-8")
    and 'KingdomAIScript._is_city_capture_action(str(attacker_after.get("last_action", "")))' in (ROOT / "tests/live_world_ai_conquest_smoke_test.gd").read_text(encoding="utf-8")
    and 'KingdomAIScript._is_city_capture_action(str(event))' in (ROOT / "tests/live_world_ai_conquest_smoke_test.gd").read_text(encoding="utf-8")
    and '_is_city_capture_event(event_value)' in (ROOT / "tests/live_world_autonomous_conflict_integration_smoke_test.gd").read_text(encoding="utf-8")
    and 'event_text.contains("захватил") and event_text.contains("город")' in (ROOT / "tests/live_world_autonomous_conflict_integration_smoke_test.gd").read_text(encoding="utf-8")
    and 'return "Захватил город «%s» после %d ходов осады и штурма"' in kingdom_ai_text
    and 'return "Захватил город «%s»: капитуляция после %d ходов осады"' in kingdom_ai_text,
    "AI city-capture messages remain prioritized, retained in events and marked critical for the player in both spellings")
check('captured_city_is_capital = defended_cell == player_capital_cell' in campaign_state_text
    and 'conquered_city["is_capital"] = WorldGeneratorScript.is_inside_world(attacker_capital_cell) and defended_cell == attacker_capital_cell' in campaign_state_text
    and 'captured_city_level = CityDevelopmentCatalogScript.get_city_level' in campaign_state_text
    and "does not inherit the player's capital flag" in (ROOT / "tests/conquest_stage_1b_smoke_test.gd").read_text(encoding="utf-8"),
    "player-city defense reports retain player capital status while AI captors receive only their own coordinate-based capital flag")
check('CitySiegeCatalog.SIEGE_MAX_TICKS' in conquest_stage_1b_test_text
    and 'manual_city_record["gold"] = 0' in conquest_stage_1b_test_text
    and 'auto_city["gold"] = 0' in conquest_stage_1b_test_text
    and 'ожидается ручной штурм' in conquest_stage_1b_test_text,
    "Stage 1b siege fixtures advance multiple turns and exclude tribute when testing manual/automatic assault")
smoke_runner_text = (ROOT / "tools/qa/run_smoke_tests.sh").read_text(encoding="utf-8")
check('status -eq 0' in smoke_runner_text
    and '--editor --path "$PROJECT_ROOT" --quit' in smoke_runner_text
    and 'SCRIPT ERROR:|Parse Error:|TEST FAILED:' in smoke_runner_text
    and 'ERROR: Invalid Task ID' in smoke_runner_text,
    "smoke runner imports clean source archives before parsing and rejects explicit parser, assertion and lifecycle errors")

strategic_ai_test_path = ROOT / "tests/strategic_ai_smoke_test.gd"
strategic_ai_test_text = strategic_ai_test_path.read_text(encoding="utf-8") if strategic_ai_test_path.is_file() else ""
check(strategic_ai_path.is_file(), "strategic AI planner module exists")
check(all(token in strategic_ai_text for token in ["evaluate_kingdom", "select_recruitment_role", "select_war_target", "score_expansion_cell"]), "strategic AI planner exposes economy, recruitment, war and expansion decisions")
check(all(token in strategic_ai_text for token in ['str(player_record.get("treaty", "peace")) == "war"', 'str(relation.get("treaty", "peace")) != "war"']), "strategic war targets require an active player or AI war treaty")
check(all(token in strategic_ai_text for token in ["net_gold_per_turn", "desired_army_size", "economy_focus", "expansion_allowed"]), "strategic planner evaluates treasury, upkeep and expansion reserves")
check(all(token in kingdom_ai_text for token in ["StrategicAI.evaluate_kingdom", "StrategicAI.select_war_target", "StrategicAI.score_expansion_cell", "strategic_plan.get(\"expansion_allowed\""]), "AI turn loop consumes strategic plans for city orders, movement and settlement placement")
check(all(token in strategic_ai_text for token in ["5 + maxi(0, cities.size() - 1) * 2", "expansion_reserve_required", "net_gold_per_turn >= -1"]), "early AI army targets preserve enough income for settlement expansion")
check(all(token in kingdom_ai_text for token in ["Resolve a due settlement foundation before purchasing upgrades or recruits", "cities.size() >= SettlementCatalog.MAX_AI_CITIES", "SettlementCatalog.AI_CITY_FOUND_GOLD_COST"]), "AI resolves city foundations before spending reserved gold and uses a shared city cap")
check((ROOT / "tests" / "strategic_ai_smoke_test.gd").is_file() and all(token in strategic_ai_test_text for token in ["within 180 peaceful turns", "distributed across several kingdoms"]), "AI regression test simulates long-term peaceful expansion across multiple kingdoms")
check(strategic_ai_test_path.is_file() and all(token in strategic_ai_test_text for token in ["low treasury", "active war", "expansion scoring", "save schema version one"]), "strategic AI smoke test covers economy, war, expansion and save compatibility")
check(all(token in strategic_ai_text for token in ["PEACEFUL_THREAT_MAX_DISTANCE := 8", "PEACEFUL_THREAT_SCORE_THRESHOLD := 55.0", "DiplomacyCatalog.has_active_casus_belli", "hostility_pressure", "incoming_claim", "defensive_posture", "if threatened and gold_reserve >= 25"]), "strategic AI evaluates peace-time border threats and enables affordable pre-war defense")
check(all(token in strategic_ai_test_text for token in ["nearby hostile neighbor triggers defensive readiness before war", "incoming casus belli raises a defensive alert", "an allied neighbor is excluded", "strong nearby neutral neighbor does not trigger a false defensive alert", "never creates a war target"]), "strategic AI regression covers hostile neighbors, claims, alliance safety and no surprise wars")
check("const SAVE_VERSION := 1" in campaign_state_text and "const ARMY_CAPACITY := 24" in campaign_state_text, "strategic AI preserves campaign schema and army capacity")

# Territorial control: deterministic city/army influence, disputed borders and frontier watchtowers.
territory_path = ROOT / "scripts/territory_catalog.gd"
territory_text = territory_path.read_text(encoding="utf-8") if territory_path.is_file() else ""
territory_test_path = ROOT / "tests/territory_control_smoke_test.gd"
territory_test_text = territory_test_path.read_text(encoding="utf-8") if territory_test_path.is_file() else ""
check(territory_path.is_file(), "deterministic territorial control catalog exists")
check(all(token in territory_text for token in ["build_owner_lookup", "get_owner_at", "OWNER_DISPUTED", "CONTEST_MARGIN"]), "territory catalog resolves owners and contested borders deterministically")
check(all(token in territory_text for token in ["_append_city_sources", "_append_army_source", "watchtower", "get_defensive_armor_bonus"]), "city, field army and frontier fortifications project territorial influence")
check(all(token in campaign_state_text for token in ["TerritoryCatalogScript.get_owner_at", "get_world_owner_at", "OWNER_DISPUTED", "battle_territory_armor_bonus"]), "campaign city founding and tactical battles consume territorial ownership")
check(all(token in strategy_map_text for token in ["TerritoryCatalogScript.build_owner_lookup", "OWNER_DISPUTED", "watchtower"]), "strategic map renders dynamic ownership, contested borders and watchtowers")
check(all(token in kingdom_ai_text for token in ["prefer_fortification", "has_watchtower", '"watchtower"']), "AI kingdoms build frontier watchtowers when their territory is threatened")
check(all(token in battle_unit_text for token in ["territory_armor_bonus", "armor += territory_armor_bonus"]), "tactical units apply the territorial fortification armour bonus")
check(territory_test_path.is_file() and all(token in territory_test_text for token in ["OWNER_DISPUTED", "watchtower", "field army", "SAVE_VERSION"]), "territory smoke tests cover ownership, disputed land, armies, forts and save compatibility")
check("const SAVE_VERSION := 1" in campaign_state_text, "territorial control keeps legacy campaign saves at version one")


# Stage V: stable player armies, per-army commanders and legacy compatibility.
player_army_test_path = ROOT / "tests/player_army_smoke_test.gd"
player_army_test_text = player_army_test_path.read_text(encoding="utf-8") if player_army_test_path.is_file() else ""
check(all(token in campaign_state_text for token in [
    "var player_armies: Array[Dictionary] = []",
    "var selected_player_army_id: String",
    "func create_player_army(",
    "func select_player_army(",
    "func move_selected_player_army(",
    "func assign_hero_to_army(",
    "func get_player_army_total_power(",
    '"player_armies": player_armies',
    '"selected_player_army_id": selected_player_army_id',
]), "campaign state persists independent player armies and commander assignments")
check(all(token in strategy_map_text for token in [
    "РАЗДЕЛИТЬ АРМИЮ",
    "get_player_army_at(cell)",
    "move_selected_player_army(cell)",
    "CampaignState.player_armies",
]), "strategic map displays, selects and moves independent player armies")
check("player_armies: Array[Dictionary] = []" in territory_text and "_append_army_source(sources, army_cell, units, OWNER_PLAYER)" in territory_text, "all player armies contribute to territorial influence")
check(player_army_test_path.is_file(), "player army smoke test is included in automatic QA discovery")
check(all(token in player_army_test_text for token in [
    "splitting preserves the total number of troops",
    "one hero cannot command two armies",
    "recruit completion adds the unit to its originally assigned army",
    "battle handoff uses the selected army's assigned hero",
    "legacy single-army saves migrate to one army record",
    "save/load restores the independent army roster",
    "non-selected besieging army continues player siege",
    "lost besieging army cancels only its own siege",
    "legacy player siege binds to the adjacent army exactly once",
    "final player assault activates the army that owns the siege",
    "player siege is cancelled immediately when peace is signed",
]), "player army smoke tests cover splitting, assignments, recruitment, battle handoff, save migration and siege ownership")


# Stage VI: persistent hero equipment, deterministic loot and shared combat stat calculation.
item_catalog_path = ROOT / "scripts/item_catalog.gd"
item_catalog_text = item_catalog_path.read_text(encoding="utf-8") if item_catalog_path.is_file() else ""
commander_stats_path = ROOT / "scripts/commander_stats.gd"
commander_stats_text = commander_stats_path.read_text(encoding="utf-8") if commander_stats_path.is_file() else ""
equipment_test_path = ROOT / "tests/equipment_smoke_test.gd"
equipment_test_text = equipment_test_path.read_text(encoding="utf-8") if equipment_test_path.is_file() else ""
check(item_catalog_path.is_file() and all(token in item_catalog_text for token in ["SLOT_IDS", "DEFINITIONS", "weapon", "armor", "relic", "get_deterministic_battle_reward"]), "data-driven equipment catalog defines hero slots and deterministic battle loot")
check(commander_stats_path.is_file() and all(token in commander_stats_text for token in ["static func calculate", "attack_damage", "max_health", "move_speed", "armor"]), "commander campaign and combat stats use a shared calculator")
check(all(token in campaign_state_text for token in [
    '"equipment": {"weapon": "", "armor": "", "relic": ""}',
    '"inventory": []',
    "func get_hero_equipment_modifiers(",
    "func equip_item_to_hero(",
    "func unequip_hero_slot(",
    "func get_hero_stats_with_item(",
    "battle_reward_counter",
    '"battle_reward_counter": battle_reward_counter',
]), "hero equipment and inventory persist while legacy saves receive safe defaults")
check(all(token in battle_unit_text for token in ["CommanderStatsScript.calculate", "commander_equipment_modifiers"]) and "get_hero_equipment_modifiers(hero_record)" in combat_test_text, "tactical commanders consume the same equipment modifiers as campaign stats")
check(all(token in strategy_map_text for token in ["ЭКИПИРОВКА И ИНВЕНТАРЬ", "НАДЕТЬ", "СНЯТЬ", "get_hero_stats_with_item"]), "mobile equipment panel supports slot selection, comparison and equip actions")
check(equipment_test_path.is_file() and all(token in equipment_test_text for token in [
    "legacy hero records receive all missing equipment slots",
    "replaced equipment returns to the inventory",
    "tactical commander damage uses the shared equipment calculation",
    "equipped weapon survives save and load",
    "battle victory adds the reward to the assigned commander inventory",
]), "equipment smoke test covers migration, slots, combat stats, save/load and loot")
check("const SAVE_VERSION := 1" in campaign_state_text, "hero equipment remains additive to the existing campaign save schema")

# Map motion: fog stays live while expensive cartographic overlays wait until the drag settles.
strategy_map_path = ROOT / "scripts/strategy_map.gd"
strategy_map_perf_text = strategy_map_path.read_text(encoding="utf-8") if strategy_map_path.is_file() else ""

settlement_catalog_path = ROOT / "scripts" / "settlement_catalog.gd"
settlement_catalog_text = settlement_catalog_path.read_text(encoding="utf-8") if settlement_catalog_path.exists() else ""
territory_catalog_text = (ROOT / "scripts" / "territory_catalog.gd").read_text(encoding="utf-8")
kingdom_ai_text = (ROOT / "scripts" / "kingdom_ai.gd").read_text(encoding="utf-8")
strategic_ai_text = (ROOT / "scripts" / "strategic_ai_planner.gd").read_text(encoding="utf-8")
strategy_map_text = (ROOT / "scripts" / "strategy_map.gd").read_text(encoding="utf-8")
check("OUTPOST_FOUND_GOLD_COST" in settlement_catalog_text and "OUTPOST_UPKEEP_PER_TURN" in settlement_catalog_text and "OUTPOST_INFLUENCE_POWER" in settlement_catalog_text and "OUTPOST_BASE_GOLD_INCOME := 2" in settlement_catalog_text, "settlement balance catalog centralizes outpost costs, net income, upkeep and influence")
check("_append_outpost_sources(sources, player_outposts, OWNER_PLAYER)" in territory_catalog_text and 'kingdom.get("outposts", [])' in territory_catalog_text, "territory catalog applies outpost influence for player and AI kingdoms")
check('"kind": "outpost"' in territory_catalog_text and "func get_owner_at(" in territory_catalog_text and "var result: Dictionary = {}" in territory_catalog_text, "settlement influence is calculated on demand without a saved owner grid")
check('raw.get("outposts", result.get("outposts", []))' in kingdom_ai_text and 'result["outposts"] = outposts' in kingdom_ai_text, "AI kingdom normalization preserves optional outposts for old saves")
check("_try_found_ai_outpost" in kingdom_ai_text and "_try_annex_ai_outpost" in kingdom_ai_text and "SettlementCatalog" in strategic_ai_text, "AI reserves, expansion and annexation account for outposts")
check("_on_foundation_choice" in strategy_map_text and "ОСНОВАТЬ ПОСЕЛЕНИЕ" in strategy_map_text and "ЗАСТАВА" in strategy_map_text, "settler foundation UI offers city and outpost choices")
check("_collect_outpost_income" in strategy_map_text and "_annex_outpost_merge" in strategy_map_text and "_annex_outpost_upgrade" in strategy_map_text, "outpost UI exposes stock collection and annexation controls")
check("func get_economy_snapshot()" in campaign_state_text and "func collect_outpost_income" in campaign_state_text, "campaign economy aggregates city and outpost reserves and upkeep")
check("const SAVE_VERSION := 1" in campaign_state_text and 'data.get("outposts", [])' in campaign_state_text, "settlement feature keeps existing save schema version one")
check((ROOT / "tests" / "settlement_economy_smoke_test.gd").is_file(), "settlement economy test source exists")
check("player_outpost_cells: Array[Vector2i] = []" in strategic_ai_text and "own_outpost_cells" in strategic_ai_text, "strategic expansion scores spacing against player and AI frontier posts")
check('"settlement_upkeep"' in strategic_ai_text and '"outpost_count"' in strategic_ai_text and '"gold_reserve"' in strategic_ai_text, "AI economic plan includes outpost treasury and upkeep")
check(all(token in (ROOT / "tests" / "settlement_economy_smoke_test.gd").read_text(encoding="utf-8") for token in ["state.found_outpost(found_cell)", "state.collect_outpost_income(0)", "state.annex_outpost(0, \"merge\")", "state._read_outposts([])"]), "settlement economy regression test covers founding, collection, annexation and legacy defaults")
check(all(token in (ROOT / "tests" / "settlement_economy_smoke_test.gd").read_text(encoding="utf-8") for token in ["state.save_campaign()", "restored_state.load_campaign()", "v1 save round-trip"]), "settlement smoke test verifies outpost persistence across a save/load round-trip")
check(all(token in (ROOT / "tests" / "settlement_economy_smoke_test.gd").read_text(encoding="utf-8") for token in ["KingdomAI._try_annex_ai_outpost", "KingdomAI._try_found_ai_outpost", "break its gold reserve"]), "settlement smoke test covers AI annexation and reserve protection")

check("MAP_MOTION_DETAIL_COOLDOWN_MS := 250" in strategy_map_perf_text, "map motion detail cooldown is explicitly bounded")
check(all(token in strategy_map_perf_text for token in [
    "func _mark_map_motion()",
    "func _process(_delta: float)",
    "if not _map_motion_active:",
    "if not _is_map_cell_visible(cell):",
    "_mark_map_motion()",
]), "map drag uses a temporary low-cost render mode while preserving fog-of-war visibility")

director_path = ROOT / "scripts/world_event_director.gd"
director_text = director_path.read_text(encoding="utf-8") if director_path.is_file() else ""
check(director_path.is_file() and all(token in director_text for token in [
    "func get_pressure(", "func get_min_interval(", "func get_trigger_chance(",
    "func evaluate(", "func choose_event_id(", "_deterministic_roll",
]), "adaptive world-event director provides deterministic pacing and weighted event selection")
check(all(token in campaign_state_text for token in [
    "WorldEventDirectorScript.evaluate", "world_event_director_state",
    '"world_event_director_state": world_event_director_state',
]), "campaign scheduler persists adaptive event cooldown and short history")
check((ROOT / "tests/world_event_smoke_test.gd").is_file() and all(token in (ROOT / "tests/world_event_smoke_test.gd").read_text(encoding="utf-8") for token in [
    "adaptive director schedules multiple events", "cooldown survives save and load",
]), "world-event regression tests cover adaptive pacing and persistence")

# Conquest foundation: keep garrison rules isolated and the long peaceful-AI regression active.
conquest_catalog_path = ROOT / "scripts" / "conquest_catalog.gd"
conquest_catalog_text = conquest_catalog_path.read_text(encoding="utf-8") if conquest_catalog_path.is_file() else ""
conquest_test_path = ROOT / "tests" / "conquest_catalog_smoke_test.gd"
conquest_test_text = conquest_test_path.read_text(encoding="utf-8") if conquest_test_path.is_file() else ""
check(conquest_catalog_path.is_file() and all(token in conquest_catalog_text for token in [
    "class_name EmberConquestCatalog", "GARRISON_CAPACITY := 12",
    "GARRISON_UPKEEP_MULTIPLIER := 1.0", "func normalize_garrison(",
    "func get_garrison_upkeep(", "func transfer_to_garrison(",
    "func transfer_from_garrison(", "func transfer_units(",
]), "conquest catalog centralizes garrison capacity, upkeep and safe unit transfers")
check(conquest_test_path.is_file() and all(token in conquest_test_text for token in [
    "normalize_garrison", "get_garrison_upkeep", "transfer_to_garrison",
    "transfer_from_garrison", "capacity_exceeded", "invalid_index",
]), "conquest smoke tests cover garrison normalization, upkeep, transfers and failure paths")

# Conquest Stage 1a: campaign-level garrison management and city capture.
conquest_stage_test_path = ROOT / "tests" / "conquest_stage_1a_smoke_test.gd"
conquest_stage_test_text = conquest_stage_test_path.read_text(encoding="utf-8") if conquest_stage_test_path.is_file() else ""
check(all(token in campaign_state_text for token in [
    "func get_kingdom_city_at(", "func get_kingdom_field_army_units(",
    "func can_manage_active_city_garrison(", "func transfer_unit_to_active_city_garrison(",
    "func transfer_unit_from_active_city_garrison(", "func begin_city_battle(",
    "func capture_kingdom_city(", "_get_garrison_upkeep_fractional()",
]), "campaign state separates city garrisons from field armies and accounts for their upkeep")
check(all(token in strategy_map_text for token in [
    "ГАРНИЗОН ГОРОДА", "В ГАРНИЗОН", "В АРМИЮ", "_refresh_city_garrison_controls()",
    "get_kingdom_city_at(cell)", "begin_city_battle(enemy_kingdom_id, enemy_city_index)",
]), "mobile city panel exposes garrison transfers and city assault entry points")
check("if cities.is_empty():" in kingdom_ai_text and 'kingdom["alive"] = false' in kingdom_ai_text and "DiplomacyCatalog.eliminate_kingdom" in kingdom_ai_text,
    "cityless AI realms are eliminated and diplomatic state is cleaned after losing their final city")
pass52_elimination_test_path = ROOT / "tests" / "pass52_eliminated_kingdom_own_orders_smoke_test.gd"
pass52_elimination_test_text = pass52_elimination_test_path.read_text(encoding="utf-8") if pass52_elimination_test_path.is_file() else ""
check(
    "static func clear_eliminated_kingdom_orders(" in kingdom_ai_text
    and kingdom_ai_text.count("clear_eliminated_kingdom_orders(") >= 4
    and "KingdomAIScript.clear_eliminated_kingdom_orders(kingdom)" in campaign_state_text
    and all(token in pass52_elimination_test_text for token in [
        '_check_orders_cleared(kingdoms[1], "AI capture path")',
        '_check_orders_cleared(state.kingdoms[1], "CampaignState capture path")',
        '_check_orders_cleared(cityless_kingdoms[1], "cityless turn cleanup path")',
        '_check_orders_cleared(saved_dead_kingdoms[1], "legacy dead-save normalization path")',
        'prefix + ": independent strategic target cleared"',
        'prefix + ": neutral target cleared"',
        'prefix + ": cached route cleared"',
        'prefix + ": last army move turn cleared"',
        'prefix + ": pending player siege cleared"',
    ]),
    "eliminated realms drop outgoing war, strategic, neutral and cached-route references across all death/load paths",
)
pass53_diplomacy_test_path = ROOT / "tests" / "pass53_dead_kingdom_diplomacy_load_cleanup_smoke_test.gd"
pass53_diplomacy_test_text = pass53_diplomacy_test_path.read_text(encoding="utf-8") if pass53_diplomacy_test_path.is_file() else ""
pass53_dead_kingdom_branch = kingdom_ai_text.split("static func normalize_loaded_kingdom_references(", 1)[1].split("static func _normalize_loaded_city_siege_state(", 1)[0] if "static func normalize_loaded_kingdom_references(" in kingdom_ai_text else ""
check("DiplomacyCatalog.eliminate_kingdom(" in pass53_dead_kingdom_branch
    and "source_index, kingdoms.size(), maxi(1, turn_number)" in pass53_dead_kingdom_branch
    and "_cleanup_pending_offers_for_eliminated_kingdoms()" in campaign_state_text
    and all(token in pass53_diplomacy_test_text for token in [
        "loaded dead realm no longer retains an active war",
        "loaded dead realm is removed from casus belli",
        "loaded dead realm is removed from surviving coalition ally list",
        "offers from or targeting eliminated realms are removed on load",
        "unrelated pending diplomacy offer remains available",
    ]), "Pass53 removes dead-realm diplomatic ties, coalition references and pending offers during load normalization")
pass54_owned_entities_test_path = ROOT / "tests" / "pass54_eliminated_kingdom_owned_entities_load_cleanup_smoke_test.gd"
pass54_owned_entities_test_text = pass54_owned_entities_test_path.read_text(encoding="utf-8") if pass54_owned_entities_test_path.is_file() else ""
pass54_dead_kingdom_branch = kingdom_ai_text.split("static func normalize_loaded_kingdom_references(", 1)[1].split("static func _normalize_loaded_city_siege_state(", 1)[0] if "static func normalize_loaded_kingdom_references(" in kingdom_ai_text else ""
check(all(token in pass54_dead_kingdom_branch for token in [
    'kingdom["cities"] = []',
    'kingdom["army"] = []',
    'kingdom["outposts"] = []',
    'kingdom["arcane_victory_progress"] = 0',
    'clear_eliminated_kingdom_orders(kingdom)',
    'DiplomacyCatalog.eliminate_kingdom(',
]) and all(token in pass54_owned_entities_test_text for token in [
    "eliminated realm cannot retain stale owned cities",
    "eliminated realm cannot retain stale field armies",
    "eliminated realm cannot retain stale outposts",
    "living realm cities remain unchanged",
    "living realm army remains unchanged",
]), "Pass54 strips stale cities, armies, outposts and victory progress from eliminated realms during load")
pass55_city_transfer_test_path = ROOT / "tests" / "campaign_capture_city_state_transfer_smoke_test.gd"
pass55_city_transfer_test_text = pass55_city_transfer_test_path.read_text(encoding="utf-8") if pass55_city_transfer_test_path.is_file() else ""
pass55_city_transfer_block = campaign_state_text.split("func capture_kingdom_city(", 1)[1].split("\nfunc ", 1)[0] if "func capture_kingdom_city(" in campaign_state_text else ""
check(all(token in pass55_city_transfer_block for token in [
    'conquered["loyalty"] = clampi(',
    'conquered["event_growth_progress"] = clampf(',
    'conquered["event_loyalty_progress"] = clampf(',
    'conquered["active_random_events"] = active_random_events_value.duplicate(true)',
    'conquered["siege_state"] = {}',
]) and all(token in pass55_city_transfer_test_text for token in [
    "captured city preserves its loyalty value",
    "captured city preserves pending random-event growth progress",
    "captured city preserves pending random-event loyalty progress",
    "captured city preserves active random events and their remaining state",
    "captured city does not inherit the former owner's siege state",
    "captured city does not restore a defeated garrison",
]), "Pass55 preserves settlement loyalty and active random-event state while clearing defeated defense state on player capture")
pass56_manual_defense_test_path = ROOT / "tests" / "pass56_manual_defense_capture_smoke_test.gd"
pass56_manual_defense_test_text = pass56_manual_defense_test_path.read_text(encoding="utf-8") if pass56_manual_defense_test_path.is_file() else ""
pass56_manual_defense_block = campaign_state_text.split('elif battle_target_type == "player_city_defense"', 1)[1].split("\n\telif ", 1)[0] if 'elif battle_target_type == "player_city_defense"' in campaign_state_text else ""
check('conquered_city["siege_state"] = {}' in pass56_manual_defense_block and all(token in pass56_manual_defense_test_text for token in [
    "transferred city clears the obsolete siege state",
    "manual-defense capture preserves settlement loyalty",
    "manual-defense capture preserves active settlement events",
    "manual-defense survivors fill only the normal capped occupation garrison",
    "manual-defense survivors beyond the garrison cap remain in the field army",
 ]), "Pass56 clears former-owner siege state when manual city defense transfers ownership while preserving settlement data and army split")
pass57_orphan_siege_test_path = ROOT / "tests" / "pass57_orphan_siege_manual_defense_return_smoke_test.gd"
pass57_orphan_siege_test_text = pass57_orphan_siege_test_path.read_text(encoding="utf-8") if pass57_orphan_siege_test_path.is_file() else ""
pass57_pending_marker = 'var pending_siege_value: Variant = kingdom.get("pending_player_siege", {})'
pass57_pending_index = kingdom_ai_text.find(pass57_pending_marker)
pass57_early_return_index = kingdom_ai_text.find("return events", pass57_pending_index) if pass57_pending_index >= 0 else -1
pass57_cleanup_index = kingdom_ai_text.find("_cleanup_orphaned_sieges(kingdoms, player_cities, player_cell)", pass57_pending_index) if pass57_pending_index >= 0 else -1
check(pass57_cleanup_index >= 0 and pass57_early_return_index > pass57_cleanup_index and all(token in pass57_orphan_siege_test_text for token in [
    "orphan siege owned by an eliminated attacker is cleared before the manual-defense early return",
    "valid siege from a living adjacent army remains intact",
    "early return preserves the pending player-defense request",
]), "Pass57 clears orphaned AI sieges before pausing for manual player defense without cancelling valid active sieges")

pass58_territory_capital_test_path = ROOT / "tests" / "pass58_territory_capital_flag_smoke_test.gd"
pass58_territory_capital_test_text = pass58_territory_capital_test_path.read_text(encoding="utf-8") if pass58_territory_capital_test_path.is_file() else ""
check('var is_capital := bool(city.get("is_capital", city_index == 0))' in territory_text and "var influence_city_index := 0 if is_capital else 1" in territory_text and '"is_capital": cell == player_capital_cell' in campaign_state_text and all(token in pass58_territory_capital_test_text for token in [
    "CampaignState marks a reindexed non-capital by its saved historical capital coordinate",
    "surviving non-capital at array index zero does not inherit",
    "explicitly flagged capital keeps its extra influence radius",
    "AI realm's surviving non-capital at array index zero",
 ]), "Pass58 territorial influence follows the persistent capital flag after city-array reindexing for player and AI settlements")
pass59_hero_assignment_test_path = ROOT / "tests" / "pass59_hero_city_assignment_capture_smoke_test.gd"
pass59_hero_assignment_test_text = pass59_hero_assignment_test_path.read_text(encoding="utf-8") if pass59_hero_assignment_test_path.is_file() else ""
pass59_remap_start = kingdom_ai_text.find("static func remap_hero_city_assignment_after_city_removal(")
pass59_remap_end = kingdom_ai_text.find("\n\nstatic func ", pass59_remap_start + 1) if pass59_remap_start >= 0 else -1
pass59_remap_body = kingdom_ai_text[pass59_remap_start:pass59_remap_end] if pass59_remap_end > pass59_remap_start else ""
check(pass59_remap_start >= 0 and "remap_hero_city_assignment_after_city_removal(defender, removed_city_index)" in kingdom_ai_text and all(token in pass59_hero_assignment_test_text for token in [
    "AI capture decrements the assigned city index when an earlier city is removed",
    "hero assigned to the captured city moves to the surviving field army",
    "an eliminated realm's active hero no longer points to a nonexistent city",
    "player capture remaps the AI hero's surviving city index",
]) and all(token in pass59_remap_body for token in [
    'progression["location_id"] = str(remapped_city_index)',
    'progression["location_type"] = "army"',
    'progression["location_id"] = "-1"',
 ]), "Pass59 remaps Live World AI hero city assignments after city-array compaction for AI and player conquest paths")

hero_progression_test_path = ROOT / "tests" / "live_world_hero_progression_smoke_test.gd"
hero_progression_test_text = hero_progression_test_path.read_text(encoding="utf-8") if hero_progression_test_path.is_file() else ""
check(hero_progression_test_text.count('"hero": prisoner.duplicate(true)') >= 4
    and "ransom scenario uses an isolated captive hero fixture" in hero_progression_test_text
    and 'str(prisoner.get("live_world_progression", {}).get("status", "")) == "captured"' in hero_progression_test_text,
    "Live World hero progression ransom/escape tests use independent prisoner fixtures and preserve the source fixture")

check(all(token in conquest_stage_test_text for token in [
    "moving a squad into a garrison does not reduce total military upkeep",
    "the last field squad cannot be stranded inside a city",
    "a city cannot be assaulted while its kingdom still has a field army",
    "the player can manage the active city garrison while adjacent to its city",
    "a conquered final city is not silently recreated by legacy normalization",
    "a cityless defeated realm is eliminated safely during turn processing",
]), "Stage 1a smoke tests cover garrison management, upkeep and player city capture")
check("func get_kingdom_field_army_units(" in campaign_state_text and "get_kingdom_field_army_units(enemy_kingdom_id)" in strategy_map_text,
    "strategic-map assaults require the defending field army to be defeated first")

strategic_ai_test_path = ROOT / "tests" / "strategic_ai_smoke_test.gd"
strategic_ai_test_text = strategic_ai_test_path.read_text(encoding="utf-8") if strategic_ai_test_path.is_file() else ""
check(all(token in strategic_ai_test_text for token in [
    "for growth_turn in range(1, 181):",
    "AI kingdoms found additional cities within 180 peaceful turns",
    "AI expansion is distributed across several kingdoms",
]), "the 180-turn peaceful AI expansion regression remains enabled")
qa_runner_path = ROOT / "tools" / "qa" / "run_smoke_tests.sh"
qa_runner_text = qa_runner_path.read_text(encoding="utf-8") if qa_runner_path.is_file() else ""
check("find \"$PROJECT_ROOT/tests\" -maxdepth 1 -type f -name '*_smoke_test.gd' | sort" in qa_runner_text,
    "the QA runner automatically discovers the new conquest smoke test")

# Campaign completion guards: defeat requires capital loss or both no cities and no field army.
end_state_path = ROOT / "scripts/campaign_state.gd"
end_state_text = end_state_path.read_text(encoding="utf-8") if end_state_path.is_file() else ""
check("func is_campaign_finished() -> bool:" in end_state_text and "return campaign_lost or campaign_winner_id != -2" in end_state_text, "campaign end state recognizes both defeat and every winner ID")
check("campaign_lost = player_capital_lost or (cities.is_empty() and get_player_army_total_units() <= 0)" in end_state_text, "defeat requires capital loss or simultaneous loss of all cities and field armies")
check('"campaign_statistics": campaign_statistics' in end_state_text and '"campaign_end_reason": campaign_end_reason' in end_state_text, "campaign result statistics and end reason persist as optional save fields")
check((ROOT / "tests/campaign_end_smoke_test.gd").is_file(), "campaign end regression smoke test is included")

# New-campaign setup: world size, difficulty, save migration and first-run tutorial.
setup_catalog_path = ROOT / "scripts" / "campaign_setup_catalog.gd"
setup_catalog_text = setup_catalog_path.read_text(encoding="utf-8") if setup_catalog_path.is_file() else ""
setup_test_path = ROOT / "tests" / "campaign_setup_smoke_test.gd"
setup_test_text = setup_test_path.read_text(encoding="utf-8") if setup_test_path.is_file() else ""
world_generator_text = (ROOT / "scripts" / "world_generator.gd").read_text(encoding="utf-8")
hex_renderer_text = (ROOT / "scripts" / "hex_map_batch_renderer.gd").read_text(encoding="utf-8")
detail_renderer_text = (ROOT / "scripts" / "world_detail_batch_renderer.gd").read_text(encoding="utf-8")
check(setup_catalog_path.is_file() and all(token in setup_catalog_text for token in [
    '"small"', '"standard"', '"large"', '"story"', '"veteran"',
    '"radius": 72', '"radius": 81', '"radius": 89',
    '"ai_income_multiplier"', '"ai_upkeep_multiplier"',
]), "campaign setup catalog defines three world sizes and three playable difficulty presets")
check(all(token in world_generator_text for token in [
    "static var active_world_radius", "set_active_world_radius(", "get_active_world_radius(",
    "get_active_world_hex_count(", "kingdom_capital_cells()",
]) and "active_world_radius" in world_generator_text, "world generator applies per-campaign radius while preserving the maximum coordinate envelope")
check("const WORLD_RADIUS := WorldGeneratorScript.WORLD_RADIUS" in hex_renderer_text and "const WORLD_RADIUS := WorldGeneratorScript.WORLD_RADIUS" in detail_renderer_text,
    "terrain and detail renderers use the world generator as their single radius source")
check("World.get_active_world_radius()" in world_location_text, "neutral location placement uses the selected active world bounds")
check(all(token in campaign_state_text for token in [
    "world_size_id: String", "difficulty_id: String", "tutorial_completed: bool",
    "prepare_new_campaign(", "set_active_world_radius(", '"world_size_id": world_size_id',
    '"difficulty_id": difficulty_id', '"tutorial_completed": tutorial_completed',
    'data.get("world_size_id"', 'data.get("difficulty_id"', 'data.get("tutorial_completed", true)',
]), "campaign state persists setup choices and defaults legacy campaigns to the original world and standard difficulty")
check(all(token in kingdom_ai_text for token in [
    "CampaignSetupCatalog.get_ai_income_multiplier", "CampaignSetupCatalog.get_ai_upkeep_multiplier",
    "difficulty_id: String", "ai_income_multiplier", "ai_upkeep_multiplier",
]), "AI city/outpost income and army upkeep respond to the selected campaign difficulty")
check(all(token in strategy_map_text for token in [
    "_create_start_menu_panel(", "_start_world_size_option", "_start_difficulty_option",
    "_start_menu_new_campaign(", "_continue_campaign_from_menu(", "_begin_new_campaign_from_menu(",
    "НОВАЯ КАМПАНИЯ", "ПРОДОЛЖИТЬ",
]), "mobile start menu exposes world size, difficulty, new campaign and saved campaign continuation")
check(all(token in strategy_map_text for token in [
    "TUTORIAL_STEPS", "_create_tutorial_panel(", "_open_first_campaign_tutorial(",
    "_advance_tutorial(", "_finish_tutorial(", "CampaignState.tutorial_completed",
]), "first-run tutorial presents guided steps and persists completion")
check(setup_test_path.is_file() and all(token in setup_test_text for token in [
    "compact world", "standard world", "large world", "all nine AI capitals",
    "story difficulty", "world size, difficulty and tutorial completion survive save/load",
    "SAVE_VERSION",
]), "campaign setup smoke tests cover world boundaries, difficulty, and backwards-compatible persistence")

# Normal player-versus-AI automatic field battles must reuse the campaign result path.
auto_resolver_path = ROOT / "scripts" / "battle_auto_resolver.gd"
auto_resolver_text = auto_resolver_path.read_text(encoding="utf-8") if auto_resolver_path.is_file() else ""
auto_battle_test_path = ROOT / "tests" / "battle_auto_resolution_smoke_test.gd"
auto_battle_test_text = auto_battle_test_path.read_text(encoding="utf-8") if auto_battle_test_path.is_file() else ""
check(auto_resolver_path.is_file() and all(token in auto_resolver_text for token in [
    "class_name BattleAutoResolver", "player_remaining_ratio", "enemy_remaining_ratio",
    "battle_xp_gained", "mutual_destruction", "MIN_SURVIVOR_HEALTH_RATIO",
]), "automatic battle resolver deterministically applies forecast health ratios, progression and draw handling")
check(all(token in end_state_text for token in [
    "func resolve_battle_automatically(", "BattleAutoResolverScript.resolve(", "complete_battle(",
]), "CampaignState routes automatic field battle results through the shared campaign completion path")
check(all(token in strategy_map_text for token in [
    "АВТОРАЗРЕШИТЬ БОЙ", "_resolve_battle_automatically(", "_battle_estimate_auto_button",
]), "the battle forecast provides a dedicated mobile auto-resolution action alongside manual combat")
check(auto_battle_test_path.is_file() and all(token in auto_battle_test_text for token in [
    "mutual destruction", "source army records", "CampaignState starts and completes an automatic field battle",
    "campaign save schema version",
]), "automatic battle smoke tests cover deterministic outcomes, no source mutation and campaign integration")


# V4 placement is deterministic and save-compatible; long balance matrices are not ordinary smoke tests.
world_generator_path = ROOT / "scripts" / "world_generator.gd"
world_generator_text = world_generator_path.read_text(encoding="utf-8") if world_generator_path.is_file() else ""
world_location_catalog_path = ROOT / "scripts" / "world_location_catalog.gd"
world_location_catalog_text = world_location_catalog_path.read_text(encoding="utf-8") if world_location_catalog_path.is_file() else ""
check("WORLD_GENERATION_VERSION := 4" in world_generator_text,
    "new campaigns use world generation v4 while legacy save versions remain selectable")
check(all(token in world_location_catalog_text for token in [
    "LEYLINE_CAPITAL_CLEARANCE_COEFFICIENT := 0.20",
    "var size_aware_clearance := generation_version >= 4",
    "get_nearest_capital_distance",
    "_ensure_minimum_clearance_nexuses",
]), "v4 leyline placement uses the tested 0.20 clearance, all ten capitals and deterministic fallback")

# Fast placement capacity test remains in ordinary smoke; it permits any POI count up to 72.
leyline_candidate_test_path = ROOT / "tests" / "leyline_clearance_candidates_smoke_test.gd"
leyline_candidate_test_text = leyline_candidate_test_path.read_text(encoding="utf-8") if leyline_candidate_test_path.is_file() else ""
check(leyline_candidate_test_path.is_file() and all(token in leyline_candidate_test_text for token in [
    "0.15, 0.20, 0.25", "get_nearest_capital_distance", "generate_locations(seed_value, 3)",
    "minimum_candidate_counts", "eligible >= 2", "locations.size() <= WorldLocationCatalogScript.MAX_LOCATIONS",
]), "candidate-capacity smoke test covers all three coefficients, sixteen seeds and the <=72 POI cap")

# Campaign simulation fixtures live under tests/experiments and are deliberately skipped by run_smoke_tests.sh.
experiment_dir = ROOT / "tests" / "experiments"
leyline_validation_test_path = experiment_dir / "campaign_balance_validation_seed_smoke_test.gd"
leyline_validation_test_text = leyline_validation_test_path.read_text(encoding="utf-8") if leyline_validation_test_path.is_file() else ""
check(leyline_validation_test_path.is_file() and all(token in leyline_validation_test_text for token in [
    "validation_before_v3", "20261129", "8675309", "123456789", "987654321",
    "42424242", "31415926", "2718281", "654321", "REQUESTED_TURNS := 180",
]), "held-out v0.41 baseline fixture is retained separately from ordinary smoke tests")

balance_experiment_runner_path = experiment_dir / "campaign_balance_experiment_runner.gd"
balance_experiment_runner_text = balance_experiment_runner_path.read_text(encoding="utf-8") if balance_experiment_runner_path.is_file() else ""
check(balance_experiment_runner_path.is_file() and all(token in balance_experiment_runner_text for token in [
    "generate_locations(seed_value, 4, coefficient)", "REQUESTED_TURNS := 180",
    "get_nearest_capital_distance", "all_nexuses_clear", "ARCANE_VICTORY_DETAIL",
    "_find_nearest_nexus_land_path", "AI_MOVE_INTERVAL_BASE", "seeds.size() * WORLD_PROFILES.size()",
]), "separate 180-turn runner records arcane source types and land-path campaign-turn estimates")
balance_experiment_files = [
    "campaign_balance_after_0_15_legacy8_smoke_test.gd",
    "campaign_balance_after_0_15_heldout8_smoke_test.gd",
    "campaign_balance_after_0_20_legacy8_smoke_test.gd",
    "campaign_balance_after_0_20_heldout8_smoke_test.gd",
    "campaign_balance_after_0_25_legacy8_smoke_test.gd",
    "campaign_balance_after_0_25_heldout8_smoke_test.gd",
    "campaign_balance_v042_diagnostic_smoke_test.gd",
]
check(all((experiment_dir / name).is_file() for name in balance_experiment_files),
    "coefficient experiments and combined sixteen-seed v0.42 diagnostic are retained outside normal smoke")
diagnostic_script_path = ROOT / "tools" / "qa" / "run_leyline_diagnostic.sh"
check(diagnostic_script_path.is_file(),
    "a separate command exists to run the selected sixteen-seed leyline diagnostic")


# Hero abilities B1: catalog, transient state, HUD geometry, feature gate and regression coverage.
hero_catalog_path = ROOT / "scripts" / "hero_ability_catalog.gd"
hero_catalog_text = hero_catalog_path.read_text(encoding="utf-8") if hero_catalog_path.is_file() else ""
hero_system_path = ROOT / "scripts" / "hero_ability_system.gd"
hero_system_text = hero_system_path.read_text(encoding="utf-8") if hero_system_path.is_file() else ""
hero_layout_path = ROOT / "scripts" / "hero_ability_layout.gd"
hero_layout_text = hero_layout_path.read_text(encoding="utf-8") if hero_layout_path.is_file() else ""
hero_combat_text = (ROOT / "scripts" / "combat_test.gd").read_text(encoding="utf-8")
hero_battle_unit_text = (ROOT / "scripts" / "battle_unit.gd").read_text(encoding="utf-8")
hero_strategy_text = (ROOT / "scripts" / "strategy_map.gd").read_text(encoding="utf-8")
project_settings_text = (ROOT / "project.godot").read_text(encoding="utf-8")
hero_flag_test_path = ROOT / "tests" / "hero_ability_feature_flag_smoke_test.gd"
hero_flag_test_text = hero_flag_test_path.read_text(encoding="utf-8") if hero_flag_test_path.is_file() else ""

check(hero_catalog_path.is_file() and all(token in hero_catalog_text for token in [
    "class_name HeroAbilityCatalog", "RESOURCE_INITIAL: float = 80.0", "RESOURCE_MAX: float = 100.0",
    "RESOURCE_REGEN_PER_SECOND: float = 3.0", "RALLY_COST: int = 30", "BREAKTHROUGH_COST: int = 35",
    "FEAR_COST: int = 40", "HEAL_COST: int = 50", "func get_data(ability_id: String)",
]), "hero ability catalog exists and owns the stable ability IDs, costs and resource constants")
check(hero_system_path.is_file() and all(token in hero_system_text for token in [
    "class_name HeroAbilitySystem", "func begin_battle(", "func can_activate(", "func activate(",
    "func tick(", "not Catalog.is_feature_enabled()", "commander.health <= 0.0",
    "_uses[ability_id] = get_uses(ability_id) + 1",
]), "hero ability system gates activation, handles commander death, cooldowns and per-battle use limits")
check(hero_layout_path.is_file() and all(token in hero_layout_text for token in [
    "class_name HeroAbilityLayout", "LANDSCAPE_BUTTON_WIDTH_DP", "BUTTON_HEIGHT_DP",
    "QUICK_DOCK_TOP_OFFSET_DP", "button_rects", "quick_dock_rect",
]), "hero ability layout calculates landscape and portrait HUD geometry independently from the battlefield")
check("[ember_features]\nhero_abilities_enabled=false" in project_settings_text,
    "v0.44 project ability feature flag defaults to disabled")
hero_settings_path = ROOT / "scripts" / "game_settings.gd"
hero_settings_text = hero_settings_path.read_text(encoding="utf-8") if hero_settings_path.is_file() else ""
hero_settings_panel_path = ROOT / "scripts" / "settings_panel.gd"
hero_settings_panel_text = hero_settings_panel_path.read_text(encoding="utf-8") if hero_settings_panel_path.is_file() else ""
hero_settings_test_path = ROOT / "tests" / "hero_ability_settings_smoke_test.gd"
hero_settings_test_text = hero_settings_test_path.read_text(encoding="utf-8") if hero_settings_test_path.is_file() else ""
check(hero_settings_path.is_file() and all(token in hero_settings_text for token in [
    "hero_abilities_enabled: bool = false",
    'config.get_value("gameplay", "hero_abilities_enabled_v2", false)',
    'config.set_value("gameplay", "hero_abilities_enabled_v2", hero_abilities_enabled)',
    "func set_hero_abilities_enabled(value: bool) -> void:",
]), "hero ability test preference defaults off and persists separately from campaign saves")
check("Engine.get_main_loop()" in hero_catalog_text
    and 'get_node_or_null("GameSettings")' in hero_catalog_text
    and 'config.load("user://settings.cfg")' in hero_catalog_text,
    "hero ability feature gate supports both the runtime Autoload and isolated script tests")
check(hero_settings_panel_path.is_file() and all(token in hero_settings_panel_text for token in [
    "HeroAbilitiesTestToggle", "Способности героев (тест)",
    "GameSettings.hero_abilities_enabled", "GameSettings.set_hero_abilities_enabled",
]), "gear settings expose the saved hero ability test checkbox")
check("func _on_game_settings_changed() -> void:" in hero_combat_text
    and "GameSettings.settings_changed.connect(_on_game_settings_changed)" in hero_combat_text
    and "_create_ability_dock(_ability_root)" in hero_combat_text,
    "hero ability test setting updates the tactical HUD live without restarting the battle")
check(hero_settings_test_path.is_file() and all(token in hero_settings_test_text for token in [
    "HeroAbilitiesTestToggle", "Способности героев (тест)",
    'saved_disabled.get_value("gameplay", "hero_abilities_enabled_v2", true)',
    'saved_enabled.get_value("gameplay", "hero_abilities_enabled_v2", false)',
]), "hero ability settings smoke test covers the checkbox and both saved states")
check("if HeroAbilityCatalogScript.is_feature_enabled():\n\t\t_create_ability_dock(root)" in hero_combat_text
    and "if not player_ability_hero.is_empty():\n\t\t\t_hero_ability_system = HeroAbilitySystemScript.new()" in hero_combat_text
    and "if not enemy_ability_hero.is_empty():\n\t\t\t_enemy_hero_ability_system = HeroAbilitySystemScript.new()" in hero_combat_text
    and "HeroAbilityBattlePolicyScript.choose_live_activation(" in hero_combat_text,
    "B1 player HUD remains feature-gated and B3 initializes separate commander ability systems from battle participants")
check("if HeroAbilityCatalogScript.is_feature_enabled():\n\t\t_activate_hero_ability(HeroAbilityCatalogScript.ABILITY_RALLY)" in hero_combat_text
    and "unit.activate_rally()" in hero_combat_text and "rally_cooldown_timer" in hero_battle_unit_text,
    "feature-off mode retains the v0.42-rc3 legacy commander Rally path and its existing combat timers")
check("_hero_ability_summary_container.visible = HeroAbilityCatalogScript.is_feature_enabled()" in hero_strategy_text,
    "strategic hero ability overview remains hidden when the project feature flag is false")
check(all((ROOT / "tests" / name).is_file() for name in [
    "hero_ability_catalog_smoke_test.gd", "hero_ability_system_smoke_test.gd",
    "hero_ability_combat_smoke_test.gd", "hero_ability_layout_smoke_test.gd",
    "hero_ability_save_compatibility_smoke_test.gd", "hero_ability_feature_flag_smoke_test.gd",
]), "all five B1 ability tests plus the separate feature-off parity test are present")
check(hero_flag_test_path.is_file() and all(token in hero_flag_test_text for token in [
    "FEATURE_SETTING, false", "_ability_dock", "_activate_commander_rally",
    "rally_cooldown_timer", "resource_before", "hero_ability_effects.is_empty()",
]), "feature-off smoke test checks hidden HUD, no resource use and legacy Rally parity")
# B2 shared expected-use policy and paired forecast / auto-resolver regression.
ability_policy_path = ROOT / "scripts" / "hero_ability_battle_policy.gd"
ability_policy_text = ability_policy_path.read_text(encoding="utf-8") if ability_policy_path.is_file() else ""
check(ability_policy_path.is_file() and all(token in ability_policy_text for token in [
    "class_name HeroAbilityBattlePolicy", "RALLY_TRIGGER_FRACTION", "FEAR_TRIGGER_FRACTION",
    "BREAKTHROUGH_TRIGGER_FRACTION", "HEAL_TRIGGER_FRACTION", "RESOURCE_REGEN_PER_SECOND",
    "cooldown_until", "uses_per_battle", "_integrate_effect_intervals",
]), "B2 keeps thresholds, resource, cooldown, uses and effect timing in one shared policy")
check("AbilityPolicyScript.build_expected_profile(" in battle_estimator_text
    and '"player_ability_profile": player_ability_profile.duplicate(true)' in battle_estimator_text
    and '"enemy_ability_profile": enemy_ability_profile.duplicate(true)' in battle_estimator_text,
    "battle forecast uses the same policy for player and enemy without replacing its base DPS model")
check('"resolution_model": "battle_estimator_v2_expected_hero_abilities"' in (ROOT / "scripts" / "battle_auto_resolver.gd").read_text(encoding="utf-8"),
    "auto resolver consumes B2 forecast results without a separate battle simulation")
check("HeroAbilityCatalogScript.is_feature_enabled()" in campaign_state_text
    and "FEATURE_SETTING" in hero_catalog_text
    and "hero_abilities_enabled_v2" in hero_catalog_text,
    "campaign battle forecast reads the device-level abilities feature switch")
policy_test_path = ROOT / "tests" / "hero_ability_battle_policy_smoke_test.gd"
policy_test_text = policy_test_path.read_text(encoding="utf-8") if policy_test_path.is_file() else ""
check(policy_test_path.is_file() and all(token in policy_test_text for token in [
    "mirrored sides receive identical policy decisions", "resource", "expected_healing",
    "Catalog.ABILITY_BREAKTHROUGH", "Catalog.ABILITY_FEAR", "Catalog.ABILITY_RALLY",
]), "B2 policy regression checks symmetry, effects, healing and resource accounting")
check("static func build_expected_profile(" in ability_policy_text
    and "static func choose_live_activation(" in ability_policy_text
    and "BattleUnit" in ability_policy_text
    and "choose_tactical_ability" not in ability_policy_text
    and "_headless_qa_mode" not in hero_combat_text
    and "headless_benchmark_mode" not in hero_battle_unit_text,
    "B2 forecast and B3 live tactical decisions share one policy without benchmark-only production branches")
campaign_regression_path = experiment_dir / "hero_ability_campaign_regression_smoke_test.gd"
campaign_regression_text = campaign_regression_path.read_text(encoding="utf-8") if campaign_regression_path.is_file() else ""
check(campaign_regression_path.is_file() and all(token in campaign_regression_text for token in [
    "WORLD_PROFILES", "SEEDS", "BattleEstimatorScript.estimate(", "BattleAutoResolverScript.resolve(",
    "abilities_enabled", "HERO_ABILITY_SCENARIO|", "scenario_count == 288", "HERO_ABILITY_PROFILE|", "distinct_profile_deltas", "LOADOUTS", "weak_small_vs_strong_full",
]), "B2 regression runs 288 paired Standard cases across six army compositions and hero unlock profiles")
ability_regression_runner_path = ROOT / "tools" / "qa" / "run_hero_ability_regression.sh"
ability_regression_runner_text = ability_regression_runner_path.read_text(encoding="utf-8") if ability_regression_runner_path.is_file() else ""
check(ability_regression_runner_path.is_file() and all(token in ability_regression_runner_text for token in [
    "hero_ability_campaign_regression_smoke_test.gd", "HERO_ABILITY_REGRESSION_COMPLETE", "scenarios=288", "REPORT_FILE",
]), "B2 CI runner fails unless 288 pairs finish and profile-average deltas are distinct")
smoke_runner_path = ROOT / "tools" / "qa" / "run_smoke_tests.sh"
smoke_runner_text = smoke_runner_path.read_text(encoding="utf-8") if smoke_runner_path.is_file() else ""
check("find \"$PROJECT_ROOT/tests\" -maxdepth 1 -type f -name '*_smoke_test.gd'" in smoke_runner_text,
    "smoke runner automatically includes all new root-level ability regression tests")

hero_flag_scene_path = ROOT / "tests" / "hero_ability_feature_flag_smoke_test.tscn"
hero_flag_scene_text = hero_flag_scene_path.read_text(encoding="utf-8") if hero_flag_scene_path.is_file() else ""
check(hero_flag_scene_path.is_file() and "hero_ability_feature_flag_smoke_test.gd" in hero_flag_scene_text
    and 'extends Node' in hero_flag_test_text,
    "feature-off parity test runs as a project scene with CampaignState autoload available")
check('if [[ -f "$PROJECT_ROOT/tests/$test_name.tscn" ]]' in smoke_runner_text,
    "smoke runner launches scene-based tests with the project autoload context")


# B2 follow-up: frozen v0.43-rc1 parity and real-scene headless evidence.
baseline_estimator_path = ROOT / "tests" / "fixtures" / "v043" / "battle_estimator_baseline.gd"
baseline_resolver_path = ROOT / "tests" / "fixtures" / "v043" / "battle_auto_resolver_baseline.gd"
parity_test_path = ROOT / "tests" / "battle_v043_parity_smoke_test.gd"
parity_runner_path = ROOT / "tools" / "qa" / "run_v043_parity.sh"
baseline_commit = "bdbc6b11343b205ec06fe402516e6e918819cf9a"
baseline_estimator_text = baseline_estimator_path.read_text(encoding="utf-8") if baseline_estimator_path.is_file() else ""
baseline_resolver_text = baseline_resolver_path.read_text(encoding="utf-8") if baseline_resolver_path.is_file() else ""
parity_test_text = parity_test_path.read_text(encoding="utf-8") if parity_test_path.is_file() else ""
parity_runner_text = parity_runner_path.read_text(encoding="utf-8") if parity_runner_path.is_file() else ""
check(baseline_estimator_path.is_file() and baseline_resolver_path.is_file()
    and baseline_commit in baseline_estimator_text and baseline_commit in baseline_resolver_text
    and "class_name BattleEstimator" not in baseline_estimator_text
    and "class_name BattleAutoResolver" not in baseline_resolver_text,
    "v0.43-rc1 estimator and auto-resolver are frozen as test-only oracle fixtures")
check(parity_test_path.is_file() and all(token in parity_test_text for token in [
    "BaselineEstimator", "BaselineResolver", "CurrentEstimator", "CurrentResolver",
    "BATTLE_V043_PARITY_COMPLETE", "abilities_enabled", "_compare_common_dictionary",
]), "B2 feature-off parity compares forecasts and auto-resolution against frozen v0.43-rc1 outputs")
check(parity_runner_path.is_file() and "BATTLE_V043_PARITY_COMPLETE|scenarios=6" in parity_runner_text
    and "B2-V043-FEATURE-OFF-PARITY.txt" in parity_runner_text,
    "CI has a separate command and report for strict v0.43-rc1 parity")

battle_balance_catalog_path = ROOT / "scripts" / "battle_balance_catalog.gd"
battle_balance_catalog_text = battle_balance_catalog_path.read_text(encoding="utf-8") if battle_balance_catalog_path.is_file() else ""
battle_auto_resolver_text = (ROOT / "scripts" / "battle_auto_resolver.gd").read_text(encoding="utf-8")
check(battle_balance_catalog_path.is_file()
    and "const AUTO_BATTLE_LOSS_MULTIPLIER: float = 1.10" in battle_balance_catalog_text
    and battle_balance_catalog_text.count("const ") == 1
    and "apply_loss_calibration: bool = false" in battle_auto_resolver_text
    and "BattleBalanceCatalogScript.AUTO_BATTLE_LOSS_MULTIPLIER" in battle_auto_resolver_text
    and "loss_calibration_applied" in battle_auto_resolver_text,
    "campaign autobattle uses one catalog loss multiplier while the default resolver path stays uncalibrated for v0.43 parity")
check("estimate,\n\t\ttrue\n\t)" in campaign_state_text
    and "player_stats, enemy_stats, estimate, true" in campaign_regression_text,
    "campaign autobattle and B2 paired regression explicitly opt into the catalog casualty calibration")

campaign_180_path = experiment_dir / "hero_ability_campaign_180_smoke_test.gd"
campaign_180_text = campaign_180_path.read_text(encoding="utf-8") if campaign_180_path.is_file() else ""
campaign_180_runner_path = ROOT / "tools" / "qa" / "run_hero_ability_campaign_180.sh"
campaign_180_runner_text = campaign_180_runner_path.read_text(encoding="utf-8") if campaign_180_runner_path.is_file() else ""
campaign_180_scene_path = experiment_dir / "hero_ability_campaign_180_smoke_test.tscn"
campaign_180_scene_text = campaign_180_scene_path.read_text(encoding="utf-8") if campaign_180_scene_path.is_file() else ""
check(campaign_180_path.is_file() and all(token in campaign_180_text for token in [
    'Runner.run(', '"standard"', 'REQUESTED_TURNS := 180',
    'GameSettings.set_hero_abilities_enabled(false)', 'GameSettings.set_hero_abilities_enabled(true)',
    'HERO_ABILITY_CAMPAIGN_180_WORLD|', 'HERO_ABILITY_CAMPAIGN_180_COMPLETE',
]) and campaign_180_scene_path.is_file() and "hero_ability_campaign_180_smoke_test.gd" in campaign_180_scene_text
    and campaign_180_runner_path.is_file() and "hero_ability_campaign_180_smoke_test.tscn" in campaign_180_runner_text
    and "B2-CAMPAIGN-180-OFF-ON.txt" in campaign_180_runner_text,
    "B2 runs matched Standard 180-turn campaigns in project autoload context with abilities OFF and ON")

tactical_benchmark_path = experiment_dir / "tactical_scene_vs_auto_benchmark.gd"
tactical_benchmark_scene_path = experiment_dir / "tactical_scene_vs_auto_benchmark.tscn"
tactical_benchmark_runner_path = ROOT / "tools" / "qa" / "run_tactical_scene_benchmark.sh"
tactical_benchmark_text = tactical_benchmark_path.read_text(encoding="utf-8") if tactical_benchmark_path.is_file() else ""
tactical_benchmark_runner_text = tactical_benchmark_runner_path.read_text(encoding="utf-8") if tactical_benchmark_runner_path.is_file() else ""
check(tactical_benchmark_path.is_file() and tactical_benchmark_scene_path.is_file() and all(token in tactical_benchmark_text for token in [
    'preload("res://scenes/combat_test.tscn")', "CombatScene.instantiate()",
    "_count_team", "_collect_survivors", "_game_over", "CampaignState.battle_in_progress = false",
    "TACTICAL_SCENE_VS_AUTO_SYMMETRIC_COMPLETE", "TACTICAL_SCENE_VS_AUTO_ASYMMETRIC_COMPLETE",
    "TACTICAL_SCENE_FORECAST_CORRIDOR", "TACTICAL_SCENE_CALIBRATION_CANDIDATE",
    "avg_raw_auto_player_survival", "BalanceCatalogScript.AUTO_BATTLE_LOSS_MULTIPLIER",
    "criterion_pass", "EMBER_REQUIRE_ASYMMETRIC_PASS", "seed(CampaignState.battlefield_seed)",
    "_configure_symmetric_test_ai", "_mirror_team_zero_auto_behaviors",
    "_mirror_legacy_auto_rally", "detection_range = 32.0",
    "_retreat_reengage_after_arrival",
]), "headless comparison reports raw and calibrated symmetric/asymmetric production AUTO outcomes and the forecast corridor")
check(tactical_benchmark_runner_path.is_file() and "TACTICAL_SCENE_VS_AUTO_SYMMETRIC_COMPLETE|pairs=16" in tactical_benchmark_runner_text
    and "TACTICAL_SCENE_VS_AUTO_ASYMMETRIC_COMPLETE|pairs=16" in tactical_benchmark_runner_text
    and "B2-AUTO-VS-TACTICAL.txt" in tactical_benchmark_runner_text
    and "EMBER_REQUIRE_ASYMMETRIC_PASS" in tactical_benchmark_runner_text,
    "CI enforces the calibrated asymmetric survival gate and saves raw/calibrated results")
check("_headless_qa_mode" not in tactical_benchmark_text and "order_attack(" not in tactical_benchmark_text
    and "order_move(" not in tactical_benchmark_text,
    "tactical benchmark leaves production combat AI and unit orders untouched")


# Commander Integration Stages 1–4: dedicated art, production unit wiring,
# live enemy abilities, battle-only progression and B2 regression retention.
commander_root = ROOT / "assets/combat/commanders"
commander_library_path = ROOT / "scripts/commander_sprite_library.gd"
commander_library_text = commander_library_path.read_text(encoding="utf-8") if commander_library_path.is_file() else ""
commander_manifest_path = commander_root / "commander_anim_manifest.json"
commander_manifest = {}
try:
    commander_manifest = json.loads(commander_manifest_path.read_text(encoding="utf-8")) if commander_manifest_path.is_file() else {}
    check(bool(commander_manifest), "commander animation manifest parses")
except Exception as exc:
    check(False, f"commander animation manifest parses ({exc})")
commander_expected = {
    "idle": (8, 8.0, True), "run": (6, 8.0, True), "strike": (4, 12.0, False),
    "super_attack": (8, 12.0, False), "guard": (6, 8.0, True), "magic_cast": (8, 10.0, False),
}
commander_files = [f"{team}_commander_{name}.png" for team in ("blue", "red") for name in commander_expected]
commander_present = [name for name in commander_files if (commander_root / name).is_file()]
check(len(commander_present) in (0, 12), "commander strips are either all present in playable art or all omitted from a source-only checkout")
commander_entries = commander_manifest.get("animations", {}) if isinstance(commander_manifest, dict) else {}
check(isinstance(commander_entries, dict) and len(commander_entries) == 12, "commander manifest lists all twelve faction animations")
for team in ("blue", "red"):
    for animation, (frame_count, fps, loop) in commander_expected.items():
        key = f"{team}_commander_{animation}"
        entry = commander_entries.get(key, {}) if isinstance(commander_entries, dict) else {}
        check((entry.get("frames"), float(entry.get("fps", 0)), bool(entry.get("loop"))) == (frame_count, fps, loop), f"{key} manifest timing matches runtime")
        image_path = commander_root / f"{key}.png"
        if image_path.is_file():
            raw = image_path.read_bytes()
            dimensions = struct.unpack(">II", raw[16:24]) if len(raw) >= 26 and raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[12:16] == b"IHDR" else None
            check(dimensions == (frame_count * 96, 96) and raw[25] == 6, f"{key} is a correctly sized RGBA strip")
check(commander_library_path.is_file() and all(token in commander_library_text for token in ["CELL_SIZE := Vector2i(96, 96)", "AtlasTexture.new()", "get_ability_animation", "magic_cast", "super_attack"]), "commander runtime builds six 96x96 SpriteFrames animations")
check("CommanderSpriteLibraryScript.get_frames(team)" in battle_unit_text and "role == UnitRole.COMMANDER" in battle_unit_text, "BattleUnit selects the blue/red commander pack only for commanders")
check("func play_commander_ability_animation(" in battle_unit_text and "commander.play_commander_ability_animation(ability_id)" in hero_combat_text, "hero ability activation is wired to commander animation states")
commander_test_path = ROOT / "tests/commander_sprite_library_smoke_test.gd"
commander_test_text = commander_test_path.read_text(encoding="utf-8") if commander_test_path.is_file() else ""
check(commander_test_path.is_file() and all(token in commander_test_text for token in ["super_attack", "magic_cast", "AnimatedSprite3D", "same-faction warrior fallback"]), "commander integration smoke test covers dedicated art, warrior fallback and source-only mode")
check("assets/combat/commanders/*.png" in sprite_gitignore and (commander_root / "ASSET_CREDITS.txt").is_file(), "derived commander binaries are kept out of the public source repository with attribution")
check(all(token in sprite_packager_text for token in ["commander_anim_manifest.json", "COMMANDER_ROOT", "super_attack", "magic_cast", "same-faction warrior fallback", "incomplete"]), "playable release packager validates optional commander strips and the faction-warrior fallback")
check(all(token in sprite_policy_text for token in ["assets/combat/commanders/", "super_attack", "magic_cast", "same-faction Tiny Swords warrior frames"]), "combat art policy documents dedicated commander art and the same-faction fallback")
check(all(token in sprite_integration_text for token in ["commander_sprite_library.gd", "hero_breakthrough", "hero_fear"]), "commander integration guide documents the ability animation mapping")
check(all((ROOT / name).is_file() for name in [
    "COMMANDER_ANDROID_ACCEPTANCE.md", "COMMANDER_INTEGRATION_REPORT.txt",
    "COMMANDER_INTEGRATION_STAGE_1.md", "COMMANDER_INTEGRATION_STAGE_2.md",
    "COMMANDER_INTEGRATION_STAGE_3.md", "COMMANDER_INTEGRATION_STAGE_4.md",
]), "commander Android acceptance, integration report and all four stage records are included")

campaign_regression_path = experiment_dir / "hero_ability_campaign_regression_smoke_test.gd"
campaign_regression_text = campaign_regression_path.read_text(encoding="utf-8") if campaign_regression_path.is_file() else ""
check(campaign_regression_path.is_file() and all(token in campaign_regression_text for token in [
    "WORLD_PROFILES", "SEEDS", "BattleEstimatorScript.estimate(", "BattleAutoResolverScript.resolve(",
    "abilities_enabled", "HERO_ABILITY_SCENARIO|", "scenario_count == 288", "LOADOUTS",
]), "B2 regression runs 288 paired Standard campaign-derived estimator and auto-resolver scenarios")
ability_regression_runner_path = ROOT / "tools/qa/run_hero_ability_regression.sh"
ability_regression_runner_text = ability_regression_runner_path.read_text(encoding="utf-8") if ability_regression_runner_path.is_file() else ""
check(ability_regression_runner_path.is_file() and all(token in ability_regression_runner_text for token in [
    "hero_ability_campaign_regression_smoke_test.gd", "HERO_ABILITY_REGRESSION_COMPLETE", "REPORT_FILE",
]), "B2 CI runner fails unless all 288 paired scenarios finish and writes a compact report")

commander_gameplay_test_path = ROOT / "tests/commander_gameplay_smoke_test.gd"
commander_gameplay_test_text = commander_gameplay_test_path.read_text(encoding="utf-8") if commander_gameplay_test_path.is_file() else ""
check(commander_gameplay_test_path.is_file() and all(token in commander_gameplay_test_text for token in [
    "_get_commander", "CommanderStatsScript.calculate", "set_selected(true)",
    "OrderMode.MOVE", "OrderMode.HOLD", "OrderMode.ATTACK", "take_damage(",
    "_get_commander_health", "_collect_survivors", "_is_corpse",
]), "Stage 2 commander gameplay smoke test covers production spawn, stats, selection, orders, damage, death and result accounting")
check("func set_selected(value: bool) -> void:" in battle_unit_text
    and "func take_damage(amount: float" in battle_unit_text
    and "func _begin_death() -> void:" in battle_unit_text
    and "unit.role == BattleUnit.UnitRole.COMMANDER" in hero_combat_text,
    "Stage 2 retains commanders as full BattleUnit participants in the production battle scene")

live_ai_test_path = ROOT / "tests/hero_ability_live_ai_smoke_test.gd"
live_ai_test_text = live_ai_test_path.read_text(encoding="utf-8") if live_ai_test_path.is_file() else ""
check(live_ai_test_path.is_file() and all(token in live_ai_test_text for token in [
    "Catalog.ABILITY_RALLY", "Catalog.ABILITY_FEAR", "Catalog.ABILITY_BREAKTHROUGH",
    "Catalog.ABILITY_HEAL", "skill unlock requirements", "meaningfully wounded",
]) and "All %d live commander ability AI checks passed." in live_ai_test_text,
    "Stage 3 tests live Rally, Fear, Breakthrough, Heal and skill-gated commander AI decisions")
check(all(token in ability_policy_text for token in [
    "static func choose_live_activation(", "static func build_enemy_battle_hero_record(",
    "ENEMY_SKILL_PROGRESS_INTERVAL", "MIN_RALLY_ALLIES", "MIN_FEAR_ENEMIES",
    "MIN_BREAKTHROUGH_UNITS", "MIN_HEAL_TARGETS", "ability_system.can_activate(",
]) and "_enemy_hero_ability_system.tick(" in hero_combat_text
    and "_enemy_hero_ability_system.activate(" in hero_combat_text
    and hero_combat_text.count("HeroAbilityBattlePolicyScript.build_enemy_battle_hero_record(") == 2
    and "CampaignState.turn_number" in hero_combat_text,
    "Stage 3 enemy commander uses the shared live policy, progressive battle-only unlocks, resource system and cooldowns")
check(campaign_state_text.count("HeroAbilityBattlePolicyScript.build_enemy_battle_hero_record(enemy_hero_copy, turn_number)") == 2
    and campaign_state_text.count("var enemy_stats := get_hero_combat_stats(enemy_hero_copy)") == 2
    and campaign_state_text.count("enemy_ability_hero_copy,") == 2,
    "campaign forecast and auto-resolution use the same enemy ability profile without changing base commander stats")
check("if team == 1 and not HeroAbilityCatalogScript.is_feature_enabled():" in hero_battle_unit_text
    and "_try_auto_rally()" in hero_battle_unit_text,
    "legacy enemy Rally remains active only when the hero-ability test feature is disabled")

live_integration_test_path = ROOT / "tests/commander_live_ability_integration_smoke_test.gd"
live_integration_test_text = live_integration_test_path.read_text(encoding="utf-8") if live_integration_test_path.is_file() else ""
check(live_integration_test_path.is_file() and (ROOT / "tests/commander_live_ability_integration_smoke_test.tscn").is_file() and all(token in live_integration_test_text for token in [
    "_enemy_hero_ability_system", "_try_enemy_commander_ability", "Catalog.ABILITY_RALLY",
    "get_uses(Catalog.ABILITY_RALLY)", "RALLY_COST", "magic_cast",
    "feature-off battle starts without either live ability system",
    "enabling abilities during battle initializes an independent enemy resource/cooldown system",
]) and "GameSettings.set_hero_abilities_enabled(true)" in live_integration_test_text,
    "Stage 3 integration test covers live setting enablement and enemy ability activation in the production tactical scene")

balance_catalog_path = ROOT / "scripts/battle_balance_catalog.gd"
balance_catalog_text = balance_catalog_path.read_text(encoding="utf-8") if balance_catalog_path.is_file() else ""
resolver_source = (ROOT / "scripts/battle_auto_resolver.gd").read_text(encoding="utf-8")
check("AUTO_BATTLE_LOSS_MULTIPLIER: float = 1.10" in balance_catalog_text
    and "_get_calibrated_survivor_limit" in resolver_source
    and "apply_loss_calibration" in resolver_source,
    "Stage 4 preserves the B2 autobattle loss calibration at 1.10")
check(all((ROOT / "tests" / "experiments" / name).is_file() for name in [
    "tactical_scene_vs_auto_benchmark.gd", "tactical_scene_vs_auto_benchmark.tscn",
    "hero_ability_campaign_180_smoke_test.gd", "hero_ability_campaign_180_smoke_test.tscn",
]) and (ROOT / "tools/qa/run_tactical_scene_benchmark.sh").is_file(),
    "Stage 4 retains the original B2 asymmetric battle and 180-turn campaign regression sources")
check((ROOT / "B2-REPORTS/B2-AUTO-VS-TACTICAL.txt").is_file()
    and (ROOT / "B2-REPORTS/B2-CAMPAIGN-180-OFF-ON.txt").is_file(),
    "Stage 4 package includes the original B2 tactical and campaign reports")
package_script_path = ROOT / "tools/qa/package_commander_integration.py"
package_script_text = package_script_path.read_text(encoding="utf-8") if package_script_path.is_file() else ""
check(package_script_path.is_file() and all(token in package_script_text for token in [
    "REQUIRED_REPORTS", "commander_anim_manifest.json", "AUTO_BATTLE_LOSS_MULTIPLIER: float = 1.10",
    "archive.testzip()", "COMMANDER_INTEGRATION_ZIP_COMPLETE",
]), "Stage 4 package builder verifies B2 retention, all commander strips and ZIP integrity")


leyline_conquest_text = (ROOT / "scripts/conquest_catalog.gd").read_text(encoding="utf-8")
leyline_location_text = (ROOT / "scripts/world_location_catalog.gd").read_text(encoding="utf-8")
leyline_state_text = (ROOT / "scripts/campaign_state.gd").read_text(encoding="utf-8")
leyline_ai_text = (ROOT / "scripts/kingdom_ai.gd").read_text(encoding="utf-8")
leyline_map_text = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
leyline_test_path = ROOT / "tests/leyline_nexus_garrison_smoke_test.gd"
leyline_test_text = leyline_test_path.read_text(encoding="utf-8") if leyline_test_path.is_file() else ""
check("LEYLINE_GARRISON_CAPACITY := 4" in leyline_conquest_text
    and "LEYLINE_GARRISON_UPKEEP_MULTIPLIER := 1.0" in leyline_conquest_text
    and "normalize_leyline_garrison" in leyline_conquest_text
    and "get_leyline_garrison_defense_strength" in leyline_conquest_text,
    "v0.46 A defines four-unit leyline garrisons with full upkeep and health/veterancy-based defense")
check("location_record[\"garrison\"] = []" in leyline_location_text
    and "normalize_leyline_garrison" in leyline_location_text
    and 'location.erase("garrison")' in leyline_location_text,
    "only leyline nexus records persist a normalized garrison while legacy saves default to empty")
check("func can_manage_leyline_garrison(" in leyline_state_text
    and "func transfer_unit_to_leyline_garrison(" in leyline_state_text
    and "func transfer_unit_from_leyline_garrison(" in leyline_state_text
    and "func get_leyline_garrison_upkeep_for_location(" in leyline_state_text
    and "const SAVE_VERSION := 1" in leyline_state_text,
    "v0.46 A player transfers enforce ownership, adjacency, capacity, upkeep and retain SAVE_VERSION 1")
check("capture_leyline_nexus_garrison(" in leyline_ai_text
    and "assign_leyline_garrison_from_survivors" in leyline_conquest_text
    and "ConquestCatalog.LEYLINE_GARRISON_UPKEEP_MULTIPLIER" in leyline_ai_text,
    "AI nexus capture transfers surviving units without duplication and charges normal garrison upkeep")
check("get_leyline_garrison_defense_strength" in leyline_map_text
    and "LeylineGarrisonPanel" in leyline_map_text
    and "В УЗЕЛ" in leyline_map_text
    and "В АРМИЮ" in leyline_map_text,
    "strategic map exposes nexus ownership, defensive strength and mobile transfer controls")
check(leyline_test_path.is_file()
    and (ROOT / "tests/leyline_nexus_garrison_smoke_test.tscn").is_file()
    and all(token in leyline_test_text for token in [
        "LEYLINE_GARRISON_CAPACITY", "transfer_to_leyline_garrison",
        "transfer_unit_to_leyline_garrison", "capture_leyline_nexus_garrison",
        "SAVE_VERSION == 1", "count_controlled_nexuses",
        "normalize_locations", "old-format save",
    ]),
    "v0.46 A smoke suite covers capacity, atomic transfers, AI garrison, save migration and ownership-aware arcane victory")


# v0.46 B: capture and contest AI-controlled leyline nexuses.
leyline_retake_state_text = (ROOT / "scripts/campaign_state.gd").read_text(encoding="utf-8")
leyline_retake_catalog_text = (ROOT / "scripts/conquest_catalog.gd").read_text(encoding="utf-8")
leyline_retake_map_text = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
leyline_retake_combat_text = (ROOT / "scripts/combat_test.gd").read_text(encoding="utf-8")
leyline_retake_test_path = ROOT / "tests/leyline_nexus_retake_smoke_test.gd"
leyline_retake_test_text = leyline_retake_test_path.read_text(encoding="utf-8") if leyline_retake_test_path.is_file() else ""
check("LEYLINE_CAPTURE_PROTECTION_TURNS := 3" in leyline_retake_catalog_text
    and "get_leyline_nexus_assault_block_reason" in leyline_retake_state_text
    and "_sync_selected_player_army_from_legacy()" in leyline_retake_state_text
    and "elapsed_turns <= ConquestCatalogScript.LEYLINE_CAPTURE_PROTECTION_TURNS" in leyline_retake_state_text
    and "elapsed_turns - 1" in leyline_retake_state_text
    and "get_active_casus_belli" in leyline_retake_state_text
    and "victory_race" in leyline_retake_state_text
    and "hex_distance(player_cell, location_cell)" in leyline_retake_state_text,
    "v0.46 B enforces adjacency, capture protection and war/victory-race claim gates")
check("func begin_leyline_nexus_battle(" in leyline_retake_state_text
    and 'battle_target_type = "leyline_nexus"' in leyline_retake_state_text
    and "normalize_leyline_garrison(location.get(" in leyline_retake_state_text
    and 'battle_target_type == "leyline_nexus"' in leyline_retake_state_text
    and 'location["cleared_by"] = -1' in leyline_retake_state_text
    and 'location["cleared_by"] = former_owner_id' in leyline_retake_state_text,
    "v0.46 B routes stored garrisons through tactical combat and preserves the correct owner on loss/win")
check('battle_target_type == "leyline_nexus"' in leyline_retake_combat_text
    and "begin_leyline_nexus_battle" in leyline_retake_map_text
    and "get_leyline_nexus_assault_block_reason" in leyline_retake_map_text,
    "strategic map opens the production tactical scene for eligible AI-owned nexus assaults")
check('target_type == "leyline_nexus"' in leyline_retake_map_text
    and "Лейлайн-узел захвачен" in leyline_retake_map_text
    and "Лейлайн-узел удержан" in leyline_retake_map_text
    and "Повторная награда за узел не выдаётся" in leyline_retake_map_text,
    "post-battle map report distinguishes successful nexus recapture from a surviving owner garrison")
check('battle_target_type != "leyline_nexus"' in leyline_retake_state_text
    and 'last_battle_result["location_captured"]' in leyline_retake_state_text
    and "SAVE_VERSION := 1" in leyline_retake_state_text,
    "nexus recapture suppresses repeatable site/equipment rewards and preserves save schema version 1")
check(leyline_retake_test_path.is_file()
    and (ROOT / "tests/leyline_nexus_retake_smoke_test.tscn").is_file()
    and all(token in leyline_retake_test_text for token in [
        "adjacent field army", "protection window", "peace-time assault",
        "existing war", "victory-race claim", "surviving enemy garrison",
        "transfers nexus ownership", "repeatable battle equipment",
        "battle_reward_counter", "SAVE_VERSION == 1",
        "save/load round trip preserves player ownership", "round trip does not recreate the defeated AI garrison",
    ]),
    "v0.46 B smoke test covers assault gates, claim consumption, battle loss/win, reward suppression and save compatibility")


# Standard CI stays source-only. A separate owner-authorized workflow restores
# manifest-matched art into an ephemeral runner solely to build an integrated test ZIP.
workflow_root = ROOT / ".github" / "workflows"
if not workflow_root.is_dir():
    workflow_root = ROOT.parent / ".github" / "workflows"
package_workflow_path = workflow_root / "package.yml"
godot_qa_workflow_path = workflow_root / "ember-qa.yml"
playable_workflow_path = workflow_root / "playable-artifact.yml"
package_workflow_text = package_workflow_path.read_text(encoding="utf-8") if package_workflow_path.is_file() else ""
godot_qa_workflow_text = godot_qa_workflow_path.read_text(encoding="utf-8") if godot_qa_workflow_path.is_file() else ""
playable_workflow_text = playable_workflow_path.read_text(encoding="utf-8") if playable_workflow_path.is_file() else ""
if package_workflow_path.is_file():
    check("branches: [main, 'release/**']" in package_workflow_text
        and "gh release download v0.38.2" not in package_workflow_text
        and "Restore licensed Tiny Swords atlas" not in package_workflow_text
        and "Recover the original Tiny Swords atlas" not in package_workflow_text,
        "standard package workflow remains source-only and does not restore excluded runtime art")
else:
    check(godot_qa_workflow_path.is_file() and not playable_workflow_path.exists(),
        "packaged source contains the standard QA workflow only and no private playable-artifact workflow")
check(godot_qa_workflow_path.is_file()
    and "gh release download v0.38.2" not in godot_qa_workflow_text
    and "Restore licensed Tiny Swords atlas" not in godot_qa_workflow_text,
    "standard Godot QA validates the checked-out source without downloading the v0.38.2 atlas")
if playable_workflow_path.is_file():
    check("gh release download v0.38.2" in playable_workflow_text
        and "ee07ed04f8856859af89590f3412b5865959d9ac19bd2f669268778eed45cf00" in playable_workflow_text
        and "ff3b8b74ccf36c4c1cbc3d800acae42a9bbf047c774689fbec39073e81e95c2b" in playable_workflow_text
        and "$RUNNER_TEMP/ember-tiny-swords" in playable_workflow_text
        and "package_playable_release.sh" in playable_workflow_text
        and "Project-Ember-v0.46-PR36-playable" in playable_workflow_text,
        "separate playable-artifact workflow restores verified art only in ephemeral CI and uploads the integrated Godot ZIP")
else:
    check(not playable_workflow_path.exists(),
        "packaged source does not bundle a separate playable-artifact publishing workflow")

# v0.47 Stage 1: autonomous Live World observer mode.
live_world_script_path = ROOT / "scripts" / "live_world.gd"
live_world_simulator_path = ROOT / "scripts" / "live_world_simulator.gd"
live_world_scene_path = ROOT / "scenes" / "live_world.tscn"
live_world_test_path = ROOT / "tests" / "live_world_simulation_smoke_test.gd"
live_world_test_scene_path = ROOT / "tests" / "live_world_simulation_smoke_test.tscn"
live_world_text = live_world_script_path.read_text(encoding="utf-8") if live_world_script_path.is_file() else ""
live_world_simulator_text = live_world_simulator_path.read_text(encoding="utf-8") if live_world_simulator_path.is_file() else ""
live_world_test_text = live_world_test_path.read_text(encoding="utf-8") if live_world_test_path.is_file() else ""
check(live_world_scene_path.is_file()
    and "StrategyMapScene.instantiate()" in live_world_text
    and "live_world_observer_mode" in live_world_simulator_text
    and 'SAVE_PATH := "user://live_world_save.json"' in live_world_text,
    "Live World provides a separate observer scene, map renderer and isolated save path")
check("OBSERVER_KINGDOM_ID := WorldGeneratorScript.KINGDOM_COUNT" in live_world_simulator_text
    and "KingdomAIScript.process_turns(" in live_world_simulator_text
    and "DiplomacyCatalogScript.process_turn(" in live_world_simulator_text
    and "create_initial_relations(" in live_world_simulator_text,
    "Live World runs ten autonomous realms through the existing AI and diplomacy pipeline")
battle_panel_test_path = ROOT / "tests" / "live_world_battle_panel_smoke_test.gd"
battle_panel_test_text = battle_panel_test_path.read_text(encoding="utf-8") if battle_panel_test_path.is_file() else ""
check("battle_reports: Array[Dictionary]" in live_world_simulator_text
    and '"battles": battle_reports' in live_world_simulator_text
    and "_append_ai_battle_report(" in (ROOT / "scripts" / "kingdom_ai.gd").read_text(encoding="utf-8")
    and "LiveWorldBattleOverlay" in live_world_text
    and "_show_next_battle()" in live_world_text
    and "pending_battles" in live_world_text
    and "set_live_world_overview" in live_world_text
    and "_is_map_cell_visible" in (ROOT / "scripts" / "strategy_map.gd").read_text(encoding="utf-8")
    and "set_live_world_overview" in (ROOT / "scripts" / "strategy_map.gd").read_text(encoding="utf-8")
    and "LIVE_WORLD_ZOOM_MAX := 0.56" in (ROOT / "scripts" / "strategy_map.gd").read_text(encoding="utf-8")
    and "func _should_show_city_labels(city_index: int, is_capital: bool = false)" in (ROOT / "scripts" / "strategy_map.gd").read_text(encoding="utf-8")
    and "observer capitals gain readable labels at detail zoom" in battle_panel_test_text
    and battle_panel_test_path.is_file()
    and "a detected battle opens a battle summary notification" in battle_panel_test_text
    and "a battle notification does not pause autonomous world simulation" in battle_panel_test_text,
    "Live World captures autonomous AI battles, displays non-blocking reports and regression-tests its queue")
check('func _get_simulation_turn_interval() -> float:' in live_world_text
    and '_last_turn_duration_ms * 0.0034' not in live_world_text
    and ('if _simulation_running and _simulation_task_id < 0:' in live_world_text[live_world_text.find('func _process(delta: float) -> void:'):live_world_text.find('func _get_simulation_turn_interval()', live_world_text.find('func _process(delta: float) -> void:'))] or 'if _simulation_running and _simulation_task_id < 0 and _save_snapshot_task_id < 0:' in live_world_text[live_world_text.find('func _process(delta: float) -> void:'):live_world_text.find('func _get_simulation_turn_interval()', live_world_text.find('func _process(delta: float) -> void:'))])
    and '_turn_accumulator = 0.0' in live_world_text[live_world_text.find('func _process(delta: float) -> void:'):live_world_text.find('func _get_simulation_turn_interval()', live_world_text.find('func _process(delta: float) -> void:'))]
    and 'WorkerThreadPool.is_task_completed(_simulation_task_id)' in live_world_text
    and 'the default simulation interval is fixed by the selected game speed, not worker processing time' in live_world_test_text,
    "Live World applies a fresh x1/x2/x4 cooldown after worker turns instead of accumulating an AI backlog")
check(all(token in live_world_test_text for token in [
    'for _startup_frame in range(7200):',
    'CampaignStartupLoadingOverlay',
    'CampaignState finishes its asynchronous startup before the Live World fixture replaces campaign state',
    'for _frame_index in range(7200):',
    'live_scene.get_node_or_null("StrategyMap") is Node2D',
    'live_scene.get_node_or_null("LiveWorldOverlay") is CanvasLayer',
    'live_scene.set("_adaptive_turn_interval_seconds", 0.0)',
    'live_scene.set("_turn_interval", 1.15)',
]), "Live World scene regression waits for asynchronous map bootstrap and isolates x1/x2/x4 arithmetic from adaptive turn floors")
legacy_settlement_growth_contract = all(token in live_world_simulator_text for token in [
        "CityDevelopmentCatalogScript",
        "_capture_city_development_levels(combined)",
        "_collect_city_development_events(combined, previous_city_levels)",
        "Поселение «%s» державы «%s» выросло до уровня «%s»."
    ]) and "settlement development emits a city milestone" in live_world_test_text
live_world_settlement_growth_contract = all(token in live_world_text for token in [
        'func _capture_live_world_settlement_levels() -> Dictionary:',
        'CityDevelopmentCatalogScriptForLiveWorld.get_city_level(population)',
        'func _append_city_level_events(previous_levels: Dictionary) -> void:',
        '_append_city_level_events(previous_city_levels)',
        'func _record_kingdom_history_point() -> void:',
        'level_name := "Город" if new_level == 2 else "Метрополия"'
    ])
settlement_visual_tier_contract = all(token in strategy_map_text for token in [
        '"development_level": development_level',
        'development_level: int = 1',
        'if city_level >= 2:',
        'if city_level >= 3:'
    ])
check((legacy_settlement_growth_contract or live_world_settlement_growth_contract) and settlement_visual_tier_contract,
    "Live World reports settlement growth and visualizes city and metropolis development tiers")
check(all(token in live_world_simulator_text for token in [
        '"phase_usec"',
        '"diplomacy": diplomacy_usec',
        '"kingdom_ai": kingdom_ai_usec',
        '"finalization": finalization_usec'
    ]) and all(token in live_world_text for token in [
        'Симуляция · дипломатия',
        'Симуляция · ИИ держав',
        'Симуляция · магия и синхронизация'
    ]), "Live World reports simulation subphase costs to isolate rare AI processing spikes")
event_kingdom_save_worker_text = (ROOT / "scripts" / "live_world_save_worker.gd").read_text(encoding="utf-8") if (ROOT / "scripts" / "live_world_save_worker.gd").is_file() else ""
history_chart_text = (ROOT / "scripts" / "live_world_history_chart.gd").read_text(encoding="utf-8") if (ROOT / "scripts" / "live_world_history_chart.gd").is_file() else ""
check(all(token in live_world_text for token in [
    'func _set_event_filter(category: String) -> void:',
    'func _refresh_event_feed_ui() -> void:',
    'func _open_kingdoms_overview() -> void:',
    'func _show_kingdom_detail(kingdom_id: int) -> void:',
    'AUTOSAVE_TURN_INTERVAL := 10',
    'MAX_KINGDOM_HISTORY_POINTS := 100',
    'NOTIFICATION_APPLICATION_PAUSED',
    'NOTIFICATION_WM_CLOSE_REQUEST',
]) and all(token in event_kingdom_save_worker_text for token in [
    'func capture_save_snapshot(source_payload: Dictionary) -> void:',
    'func write_save_snapshot(',
    'func read_save_snapshot(',
    'DirAccess.rename_absolute(temp_path, destination_path)',
]) and all(token in history_chart_text for token in [
    'func set_history(records: Array, kingdom_id: int) -> void:',
    'while _population_values.size() > 100:',
]), "v0.52.7 event filters, kingdom overview, 100-turn chart and background save/recovery helpers are integrated")
battle_apply_start = live_world_text.find("if not _battle_queue.is_empty() and is_instance_valid(_battle_overlay)")
battle_apply_end = live_world_text.find("if is_instance_valid(_map):", battle_apply_start) if battle_apply_start >= 0 else -1
battle_apply_block = live_world_text[battle_apply_start:battle_apply_end] if battle_apply_start >= 0 and battle_apply_end > battle_apply_start else ""
check('_simulation_running = true' in live_world_text[live_world_text.find('func _load_live_world()'):live_world_text.find('func _advance_one_turn()', live_world_text.find('func _load_live_world()'))]
    and 'battle notification does not pause autonomous world simulation' in battle_panel_test_text
    and '_simulation_running = false' not in battle_apply_block,
    "loading a saved observer world and reporting AI battles never silently pause the simulation")
check('Control.MOUSE_FILTER_IGNORE' in live_world_text[live_world_text.find('func _create_battle_overlay('):live_world_text.find('func _show_next_battle(', live_world_text.find('func _create_battle_overlay('))]
    and '_map.call("set_touch_ui_root", _live_world_ui_root)' in live_world_text
    and 'Live World registers its separate CanvasLayer HUD as a touch UI root' in battle_panel_test_text
    and 'battle-card touches are classified as UI, not map gestures' in battle_panel_test_text
    and 'map touch input remains available outside the battle card' in battle_panel_test_text,
    "Live World registers its separate HUD for touch routing while leaving map input active outside battle cards")
kingdom_ai_battle_text = (ROOT / "scripts" / "kingdom_ai.gd").read_text(encoding="utf-8")
combat_test_battle_text = (ROOT / "scripts" / "combat_test.gd").read_text(encoding="utf-8")
app_session_battle_text = (ROOT / "scripts" / "app_session.gd").read_text(encoding="utf-8")
check("attacker_force.duplicate(true)" in kingdom_ai_battle_text
    and "defender_force.duplicate(true)" in kingdom_ai_battle_text
    and "attacker_leader.duplicate(true)" in kingdom_ai_battle_text
    and "defender_upgrades.duplicate(true)" in kingdom_ai_battle_text,
    "Live World battle reports preserve exact pre-battle rosters, leaders and upgrade snapshots")
check("CombatTestScene.instantiate()" in live_world_text
    and "_watch_active_battle()" in live_world_text
    and "ПОСМОТРЕТЬ БОЙ" in live_world_text
    and "_battle_visual_scene" in live_world_text
    and "live_world_battle_preview" in app_session_battle_text,
    "Live World launches a real production tactical scene using temporary observer-only battle data")
check("_live_world_preview_mode" in combat_test_battle_text
    and "_spawn_army_from_records(PLAYER_TEAM" in combat_test_battle_text
    and "_spawn_army_from_records(ENEMY_TEAM" in combat_test_battle_text
    and '"В МИР"' in combat_test_battle_text
    and '"aborted": true' in combat_test_battle_text
    and "не изменены" in live_world_text,
    "Tactical viewer runs autonomous combat, supports safe early return and does not commit campaign battle results")
check("production 3D tactical battle scene" in battle_panel_test_text
    and "live tactical AI" in battle_panel_test_text
    and "autonomous world simulation continues while the separate tactical replay is open" in battle_panel_test_text
    and "persists exact attacker and defender rosters" in battle_panel_test_text,
    "Live World tactical-viewer regression covers launch, autonomous movement, persistence and save isolation")
check("func _capture_campaign_state()" in live_world_text
    and live_world_text.count("func _capture_campaign_state()") == 1
    and "func _restore_campaign_state()" in live_world_text
    and live_world_text.count("func _restore_campaign_state()") == 1
    and "_save_live_world()" in live_world_text
    and "_restore_campaign_state()" in live_world_text,
    "Live World snapshots and restores campaign state and maintains its separate autosave")
check(live_world_test_path.is_file()
    and live_world_test_scene_path.is_file()
    and "advances a complete turn" in live_world_test_text
    and "normal campaign save protected" in live_world_test_text,
    "Live World regression test covers ten-kingdom setup, turn progression and save protection")


# v0.50 Stage B: Live World touch navigation and map camera bounds.
touch_router_path = ROOT / "scripts" / "touch_gesture_router.gd"
touch_router_text = touch_router_path.read_text(encoding="utf-8") if touch_router_path.is_file() else ""
strategy_map_text = (ROOT / "scripts" / "strategy_map.gd").read_text(encoding="utf-8")
map_gesture_test_path = ROOT / "tests" / "live_world_map_gestures_smoke_test.gd"
map_gesture_test_scene_path = ROOT / "tests" / "live_world_map_gestures_smoke_test.tscn"
map_gesture_test_text = map_gesture_test_path.read_text(encoding="utf-8") if map_gesture_test_path.is_file() else ""
check("_create_touch_gesture_router(self, null)" in strategy_map_text
    and 'if OS.has_feature("mobile") or AppSession.live_world_mode:' in strategy_map_text
    and 'var drag_callback := Callable(self, "_on_mobile_map_drag")' in strategy_map_text
    and "if not _gesture_router.drag.is_connected(drag_callback):" in strategy_map_text
    and "_gesture_router.drag.connect(drag_callback)" in strategy_map_text
    and 'var pinch_callback := Callable(self, "_on_mobile_map_pinch")' in strategy_map_text
    and "if not _gesture_router.pinch.is_connected(pinch_callback):" in strategy_map_text
    and "_gesture_router.pinch.connect(pinch_callback)" in strategy_map_text,
    "Live World creates and connects the touch router through guarded Callable signals without the regular campaign HUD")
check("func add_ui_root(control: Control) -> void:" in touch_router_text
    and "additional_ui_roots" in touch_router_text
    and "_control_tree_hits(control, position)" in touch_router_text
    and "set_touch_ui_root" in live_world_text
    and "_gesture_router.add_ui_root(overlay_control)" in strategy_map_text,
    "Live World status, event, transport and profiler overlays are excluded from map gestures")
check("func _clamp_live_world_camera() -> void:" in strategy_map_text
    and "get_active_world_radius()" in strategy_map_text
    and "_clamp_live_world_camera()" in strategy_map_text,
    "Live World camera movement is clamped to the active generated world bounds")
check("_camera_center_world = _screen_to_world(_live_world_pending_double_tap_position)" in strategy_map_text
    and "_map_zoom = clampf(_map_zoom * 1.22" in strategy_map_text
    and "_live_world_pending_double_tap = true" in strategy_map_text,
    "Live World double tap zooms toward and centers the touched map position")
check(map_gesture_test_path.is_file()
    and map_gesture_test_scene_path.is_file()
    and "one-finger drag moves the Live World camera" in map_gesture_test_text
    and "two-finger pinch zooms toward the pinch center" in map_gesture_test_text
    and "dragging a transport control never pans the map" in map_gesture_test_text
    and "camera is clamped to the active world bounds" in map_gesture_test_text,
    "Stage B includes scene-based regressions for touch pan, pinch zoom, HUD exclusion and camera bounds")

# v0.51 Stage C: Live World information directory, entity inspection and strategic map layers.
info_test_path = ROOT / "tests" / "live_world_information_panels_smoke_test.gd"
info_test_scene_path = ROOT / "tests" / "live_world_information_panels_smoke_test.tscn"
info_test_text = info_test_path.read_text(encoding="utf-8") if info_test_path.is_file() else ""
check(info_test_path.is_file() and info_test_scene_path.is_file()
    and 'LiveWorldKingdomsButton' in live_world_text
    and 'LiveWorldLayersButton' in live_world_text
    and 'LiveWorldInfoOverlay' in live_world_text
    and 'func _open_kingdoms_overview()' in live_world_text
    and 'func _show_kingdom_detail(kingdom_id: int)' in live_world_text,
    "Live World exposes a ten-realm directory and detailed kingdom information panel")
check(all(token in live_world_text for token in [
    'func _show_settlement_detail(',
    'func _show_army_detail(',
    'func _show_territory_detail(',
    'func _on_live_world_map_tap(',
    'func _center_selected_info_entity()',
    'selected_city["is_capital"] = LiveWorldMapVisualCatalogScript.is_capital_city(',
    'city["is_capital"] = LiveWorldMapVisualCatalogScript.is_capital_city(',
]), "map taps open owner-aware settlement, army and territory cards and can center the camera")
capital_visual_catalog_path = ROOT / "scripts" / "live_world_map_visual_catalog.gd"
capital_visual_catalog_text = capital_visual_catalog_path.read_text(encoding="utf-8") if capital_visual_catalog_path.is_file() else ""
check('func is_capital_city(' in capital_visual_catalog_text
    and 'return bool(city_record.get("is_capital", city_index == 0))' in capital_visual_catalog_text
    and 'player_capital_cell' in capital_visual_catalog_text
    and 'LiveWorldMapVisualCatalogScript.is_capital_city(city_data, city_index, true, CampaignState.player_capital_cell)' in strategy_map_text
    and 'LiveWorldMapVisualCatalogScript.is_capital_city(city_data, city_index)' in strategy_map_text
    and 'func _get_live_world_kingdom_owned_capital_cell(' in live_world_text
    and 'func _get_live_world_kingdom_map_anchor_cell(' in live_world_text
    and '_get_live_world_kingdom_map_anchor_cell(kingdom_id, kingdom)' in live_world_text
    and 'столица утрачена:' in live_world_text,
    "capital markers, settlement cards and camera centering use currently owned capital identity and survive capital loss")
kingdom_capital_transfer_text = (ROOT / "scripts" / "kingdom_ai.gd").read_text(encoding="utf-8")
kingdom_capital_test_text = (ROOT / "tests" / "live_world_ai_conquest_smoke_test.gd").read_text(encoding="utf-8")
check('static func _normalize_world_cell(value: Variant, fallback_cell: Vector2i) -> Vector2i:' in kingdom_capital_transfer_text
    and '_normalize_world_cell(raw.get("capital_cell", result.get("capital_cell", [])), fallback_capital)' in kingdom_capital_transfer_text
    and '_normalize_world_cell(raw.get("army_cell", result.get("army_cell", [])), fallback_army_cell)' in kingdom_capital_transfer_text
    and 'valid_q := raw_q is int' in kingdom_capital_transfer_text
    and 'valid_r := raw_r is int' in kingdom_capital_transfer_text
    and 'city["is_capital"] = (cell == capital) if has_explicit_city_cell' in kingdom_capital_transfer_text
    and 'captured_city_cell == attacker_capital_cell' in kingdom_capital_transfer_text
    and 'captured_city["is_capital"] = World.is_inside_world(attacker_capital_cell) and captured_city_cell == attacker_capital_cell' in kingdom_capital_transfer_text
    and 'legacy AI saves recover the capital by its persistent world coordinate after city-array reindexing' in kingdom_capital_test_text
    and 'malformed city coordinates are rejected' in kingdom_capital_test_text
    and 'malformed AI capital coordinates fall back to the validated template capital' in kingdom_capital_test_text
    and 'malformed AI army coordinates fall back to the validated template army position' in kingdom_capital_test_text
    and "recapturing the owning realm's original capital restores its capital flag" in kingdom_capital_test_text
    and 'does not transfer its capital flag' in kingdom_capital_test_text,
    "AI legacy normalization validates city/capital/army coordinates and conquest never transfers a foreign capital flag")
check('_get_city_capital_anchor_cell(cities, bool(settlement_data.get("player_owned", false)))' in strategy_map_text
    and '_get_city_capital_anchor_cell(CampaignState.cities, true)' in strategy_map_text
    and '_get_city_capital_anchor_cell(cities)' in strategy_map_text
    and '_append_city_road_segments(CampaignState.cities, -2, road_segments, true)' in strategy_map_text
    and 'var observer_capital := _get_city_capital_anchor_cell(CampaignState.cities, true)' in strategy_map_text
    and 'var target_cell := _get_city_capital_anchor_cell(cities)' in strategy_map_text,
    "map roads and diplomacy links resolve each realm's actual capital before falling back to a surviving settlement")
check(all(token in strategy_map_text for token in [
    'var _live_world_map_layer: String = "political"',
    'func set_live_world_map_layer(layer_id: String) -> bool:',
    'func get_live_world_entity_at_screen_position(screen_position: Vector2) -> Dictionary:',
    'func get_live_world_entity_at_cell(cell: Vector2i) -> Dictionary:',
    'func _refresh_live_world_military_visual_cache() -> void:',
    '"diplomatic":',
    '"economic":',
]), "strategic map supports political, military, diplomatic and relative economic overlays")
check('относительный индекс запасов' in live_world_text
    and 'Линия — стратегическое направление, не точная дорога.' in live_world_text
    and 'Оранжевая — маршрут заблокирован.' in live_world_text
    and 'Относительная обеспеченность' in live_world_text,
    "map-layer legends correctly explain military direction lines and relative economic colouring")
check(info_test_path.is_file()
    and info_test_scene_path.is_file()
    and 'kingdom directory contains nine AI realms and the observer realm' in info_test_text
    and 'map hit-testing resolves AI-owned settlements to their actual realm' in info_test_text
    and 'map hit-testing resolves a live AI field army' in info_test_text
    and 'information modal is registered as a touch-gesture exclusion' in info_test_text
    and 'historical capital coordinate is not reported as owned' in info_test_text
    and 'centers on a surviving owned settlement after capital loss' in info_test_text
    and 'information panel remains inside the viewport' in info_test_text,
    "Stage C adds regression tests for kingdom data, entity selection, map layers, modal touch filtering and mobile layout")
# Live World layer visual overhaul: saturated realm regions, strong borders and on-map legends.
layer_visual_test_path = ROOT / "tests" / "live_world_layer_visuals_smoke_test.gd"
layer_visual_test_scene_path = ROOT / "tests" / "live_world_layer_visuals_smoke_test.tscn"
layer_visual_test_text = layer_visual_test_path.read_text(encoding="utf-8") if layer_visual_test_path.is_file() else ""
check(all(token in strategy_map_text for token in [
    'LIVE_WORLD_POLITICAL_ALPHA := 0.30',
    'LIVE_WORLD_DIPLOMATIC_ALPHA := 0.64',
    'LIVE_WORLD_ECONOMIC_ALPHA := 0.76',
    'Оранжевый — напряжение',
    'Другие цвета — ближайшие столицы',
    'func _build_live_world_visual_territories(cells: Array[Vector2i]) -> Dictionary',
    'func _draw_live_world_territory_borders() -> void:',
    'func _draw_live_world_layer_legend() -> void:',
    'func _should_show_live_world_diplomatic_link(relation: Dictionary) -> bool:',
    'ranked_realms.sort_custom',
]), "Live World strategic layers use saturated fills, nearest-capital regions, bright borders and a visible legend")
check(
    'func set_live_world_camera(' in terrain_renderer_text
    and 'func _rebuild_live_world_observer_sliced() -> void:' in terrain_renderer_text
    and 'LIVE_WORLD_OCEAN_PADDING := 4' in terrain_renderer_text
    and 'LIVE_WORLD_POLITICAL_ALPHA := 0.30' in strategy_map_text
    and 'func _build_live_world_realm_label_records(' in strategy_map_text
    and 'func _draw_live_world_realm_labels() -> void:' in strategy_map_text
    and '_event_panel.anchor_right = 0.40' in live_world_text,
    "Live World reference style uses sliced pixel terrain, coast sand, nation nameplates, translucent borders and a compact event panel")
lod_smoke_test_path = ROOT / "tests" / "live_world_camera_performance_smoke_test.gd"
lod_smoke_test_text = lod_smoke_test_path.read_text(encoding="utf-8") if lod_smoke_test_path.is_file() else ""
tileset_source_text = (ROOT / "assets" / "hex_terrain" / "tileset_64.tres").read_text(encoding="utf-8")
combined_atlas_a_path = ROOT / "assets" / "hex_terrain" / "hex_terrain_combined_a_64.png"
combined_atlas_b_path = ROOT / "assets" / "hex_terrain" / "hex_terrain_combined_b_64.png"
check(combined_atlas_a_path.is_file() and combined_atlas_b_path.is_file()
    and tileset_source_text.count('texture = ExtResource("7_sheet_a")') == 3 and tileset_source_text.count('texture = ExtResource("8_sheet_b")') == 3
    and tileset_source_text.count("use_texture_padding = false") == 6
    and tileset_source_text.count("margins = Vector2i(0,") == 6
    and 'hex_terrain_combined_a_64.png' in tileset_source_text
    and 'hex_terrain_combined_b_64.png' in tileset_source_text
    and 'two mobile-safe runtime atlas pages' in lod_smoke_test_text,
    "six TileSet pages are losslessly packed into two mobile-safe shared runtime atlases without changing tile coordinates")
check(all(token in terrain_renderer_text for token in [
    "LIVE_WORLD_LOD_2X_MIN_ZOOM := 0.32",
    "LIVE_WORLD_LOD_1X_MIN_ZOOM := 0.38",
    "LIVE_WORLD_FEATURE_MIN_ZOOM := 0.42",
    "LIVE_WORLD_TERRAIN_CACHE_EDGE_MARGIN_HEXES := 6",
    "LIVE_WORLD_GROUND_QUADRANT_SIZE := 256",
    "LIVE_WORLD_TERRAIN_CACHE_VIEWPORT_FACTOR := 1.10",
    "LIVE_WORLD_TILE_BATCH_CELLS := 8",
    "func _terrain_source_bounds(center_world: Vector2, cache_half_extent: Vector2, radius: int) -> Rect2i:",
    "func _activate_cached_lod_window(",
    "var _terrain_lod_window_cache: Dictionary = {}",
    "func _prune_inactive_lod_windows(keep_lod_step: int) -> void:",
    "_prune_inactive_lod_windows(target_lod_step)",
    "func _sync_active_lod_visibility() -> void:",
    "var use_world_overview := overview_valid and not local_view_covered",
    "func _world_overview_is_valid() -> bool:",
    "func _world_overview_source_bounds(radius: int) -> Rect2i:",
    "_world_overview_ground_layer.visible = true",
    "_sync_active_lod_visibility()",
    "func _count_visible_terrain_layers() -> Dictionary:",
    "func get_live_world_terrain_cache_stats() -> Dictionary:",
    "func _record_performance_sample(scope_name: String, started_usec: int) -> void:",
    "func _get_live_world_lod_step(zoom: float) -> int:",
    "func _coarse_lod_center_offset_world(lod_step: int) -> Vector2:",
    "func get_lod_chunk_size() -> int:",
    "func is_live_world_rebuild_running() -> bool:",
    "target_layer.set_cells_terrain_connect",
    "previous_ground_layer.visible = false",
]) and "var ground_scale := tile_scale * float(maxi(1, lod_step))" in terrain_renderer_text,
    "Live World renderer has 1x/2x/4x camera-window LOD, six-cell prefetch margin, sliced bakes and measured TileMap apply/update")
check(all(token in lod_smoke_test_text for token in [
    "func _wait_for_tile_lod(renderer: Node, expected_step: int",
    "4x LOD reduces far-view ground cells by more than ten times",
    "2x LOD reduces medium-view ground cells by at least three times",
    "close zoom restores deterministic decorative features",
    "1x terrain bake remains bounded to the close-zoom camera window",
    "far LOD hides every stale cached terrain layer",
    "medium LOD hides stale cached terrain backdrops",
    "close LOD renders one ground and one feature layer, never stale LODs",
]), "Live World LOD smoke test covers far, medium and close appearance and visibility")
check(all(token in lod_smoke_test_text for token in [
    "2x local cache remains allocated alongside the persistent world overview",
    "close zoom rebuilds its LOD after the previous tier was released",
    "1x local cache remains allocated alongside the persistent world overview",
]) and "cached_lod_windows" in terrain_renderer_text,
    "Live World LOD smoke test verifies inactive TileMap windows are released and re-created only after a tier switch")
tileset_text = (ROOT / "assets" / "hex_terrain" / "tileset_64.tres").read_text(encoding="utf-8")
check((ROOT / "assets" / "hex_terrain" / "hex_terrain_combined_a_64.png").is_file()
    and (ROOT / "assets" / "hex_terrain" / "hex_terrain_combined_b_64.png").is_file()
    and tileset_text.count('path="res://assets/hex_terrain/hex_terrain_combined_a_64.png"') == 1
    and tileset_text.count('path="res://assets/hex_terrain/hex_terrain_combined_b_64.png"') == 1
    and tileset_text.count('texture = ExtResource("7_sheet_a")') == 3
    and tileset_text.count('texture = ExtResource("8_sheet_b")') == 3
    and tileset_text.count("use_texture_padding = false") == 6
    and all(f"margins = Vector2i(0, {offset})" in tileset_text for offset in [0, 384, 960, 0, 512, 1216]),
    "six terrain atlas sources use two lossless shared runtime texture pages with original 64px grid offsets")
check(all(token in terrain_renderer_text for token in [
    '"tilemap_window_prepare_slice"', '"tilemap_window_apply_batch"',
    '"tilemap_update_internals_ms"', '"tilemap_set_cells_terrain_connect_total_ms"',
    '"tilemap_ground_set_cell_total_ms"', '"window_static_memory_delta_kb"',
    '"window_object_delta"',
]) and ".update_internals(" not in terrain_renderer_text and all(token in cached_map_layer_text for token in [
    '"ownership_image_texture_update"', '"ownership_pattern_texture_update"',
]), "camera cache, TileMap internals, batch writes, ImageTexture updates and allocation proxies have dedicated performance samples")
check(all(token in perf_overlay_text for token in [
    '"PerfOverlay._process"', 'if _benchmark_active:', '_process_benchmark_frame(delta)',
    'if is_instance_valid(_benchmark_status_label) and _benchmark_status_label.text != markup',
    'call_deferred("_advance_benchmark_stage")', 'call_deferred("_finalize_benchmark_deferred")',
]) and all(token in benchmark_text for token in ['"turn_samples_skipped_battle"', 'func advance_pending_stage()', 'func finalize_pending()']),
    "60-second benchmark hides the expensive panel, avoids unchanged RichText updates, measures overlay process cost and does not abort on battle samples")
check(all(token in strategy_map_text for token in [
    'elif _map_zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS:',
    '_draw_live_world_overview_city_markers()', 'func _draw_live_world_overview_city_markers() -> void:',
    'draw_circle(center, marker_radius, marker_color)',
]) and all(token in lod_smoke_test_text for token in [
    'far overview keeps settlement dots and suppresses detailed outpost markers',
]), "far Live World overview replaces per-settlement atlas sprites with a single batched primitive pass while close zoom retains detailed markers")
check(all(token in kingdom_ai_text for token in [
    'StrategicAI.build_expansion_scoring_context(', 'StrategicAI.score_expansion_cell_with_context(',
]) and all(token in strategic_ai_text for token in [
    'static func build_expansion_scoring_context(', 'static func score_expansion_cell_with_context(',
]) and all(token in diplomacy_text for token in [
    'var pair_profiles: Array[Dictionary] = []', 'var pair_personalities: Array[Dictionary] = []',
    'var pair_city_cells: Array[Array] = []', '_nearest_city_distance_from_cells(',
]), "AI city/outpost scoring and diplomacy reuse per-turn spatial and personality snapshots without changing decision formulas")
check('var _live_world_visual_owner_lookup: Dictionary = {}' in strategy_map_text
    and 'var _live_world_visual_owner_distance: PackedInt32Array' in strategy_map_text
    and 'func _refresh_live_world_visual_cache_if_needed() -> void:' in strategy_map_text
    and 'func _run_live_world_static_cache_builder(generation: int, options: Dictionary) -> void:' in strategy_map_text
    and 'func get_live_world_entity_at_cell(cell: Vector2i) -> Dictionary:' in strategy_map_text
    and 'func notify_live_world_ownership_changed() -> void:' in strategy_map_text,
    "visual influence regions remain separate from gameplay ownership and use an incremental full-world cache")
check(layer_visual_test_path.is_file() and layer_visual_test_scene_path.is_file()
    and 'visual territory map displays several distinct realms' in layer_visual_test_text
    and 'visual territory partition never mutates the real gameplay ownership lookup' in layer_visual_test_text
    and 'all ten realms receive distinct saturated political colors' in layer_visual_test_text
    and 'complete on-map legend' in layer_visual_test_text,
    "new layer-visual regression covers region coverage, gameplay isolation, color contrast and legends")
check('SAVE_VERSION = 1' in (ROOT / 'VERSION.txt').read_text(encoding="utf-8")
    and 'const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION' in live_world_text
    and 'const SAVE_VERSION := 1' in (ROOT / 'scripts/live_world_simulator.gd').read_text(encoding='utf-8'),
    "Stage C keeps the independent Live World observer save schema at version 1")

camera_perf_test_path = ROOT / "tests" / "live_world_camera_performance_smoke_test.gd"
camera_perf_test_scene_path = ROOT / "tests" / "live_world_camera_performance_smoke_test.tscn"
camera_perf_test_text = camera_perf_test_path.read_text(encoding="utf-8") if camera_perf_test_path.is_file() else ""
check(camera_perf_test_path.is_file() and camera_perf_test_scene_path.is_file()
    and 'camera motion does not rebuild static map caches' in camera_perf_test_text
    and 'political fill texture has an initial cache revision' in camera_perf_test_text
    and 'pan callback does not mutate camera state synchronously' in camera_perf_test_text
    and 'ownership cache covers every active-world cell' in camera_perf_test_text
    and 'func _apply_pending_live_world_camera_input() -> bool:' in strategy_map_text
    and 'func _update_live_world_camera_layers() -> void:' in strategy_map_text
    and 'LIVE_WORLD_CACHE_SLICE_USEC := 2200' in strategy_map_text
    and 'await get_tree().process_frame' in strategy_map_text
    and '_live_world_cached_city_outpost_markers()' in strategy_map_text
    and 'LiveWorldCachedMapLayerScript.new()' in strategy_map_text
    and 'get_circle_marker_count' in (ROOT / 'scripts' / 'live_world_cached_map_layer.gd').read_text(encoding='utf-8'),
    "Live World camera performance regression covers frame-coalesced input, sliced cache builds and retained layers")

cached_layer_source = (ROOT / 'scripts' / 'live_world_cached_map_layer.gd').read_text(encoding='utf-8')
perf_overlay_source = (ROOT / 'scripts' / 'perf_overlay.gd').read_text(encoding='utf-8')
live_world_controller_source = live_world_text
check('func get_touch_ui_controls() -> Array[Control]:' in perf_overlay_source
    and 'Control.MOUSE_FILTER_STOP' in perf_overlay_source
    and 'get_touch_ui_controls' in strategy_map_text
    and '_gesture_router.add_ui_root(overlay_control)' in strategy_map_text
    and 'copy report touch is classified as UI, not map input' in camera_perf_test_text,
    "Live World profiler touch controls are registered as UI and excluded from map gestures")
check('shader_type canvas_item;' in cached_layer_source
    and 'uniform float world_radius' in cached_layer_source
    and 'texture(TEXTURE, texture_uv)' in cached_layer_source
    and 'func set_fill_texture(' in cached_layer_source
    and 'func get_fill_draw_call_count() -> int:' in cached_layer_source
    and 'func _build_live_world_fill_image() -> Dictionary:' in strategy_map_text
    and 'Image.FORMAT_RGBA8' in strategy_map_text
    and 'set_fill_texture' in strategy_map_text
    and 'political fill is stored in one GPU-ready ImageTexture' in camera_perf_test_text,
    "political ownership renders from one axial ownership ImageTexture instead of per-cell polygon commands")
check('func _run_live_world_static_cache_builder(generation: int, options: Dictionary) -> void:' in strategy_map_text
    and 'var world_signature :=' in strategy_map_text
    and 'var request_signature :=' in strategy_map_text
    and 'visible_region_signature' not in strategy_map_text
    and '_get_live_world_cache_cells' not in strategy_map_text
    and 'full-world overlay cache cells' in (ROOT / 'scripts' / 'performance_report.gd').read_text(encoding='utf-8'),
    "territory borders, roads and coastline use world-coordinate caches independent of camera coverage")
live_world_process_start = live_world_text.find("func _process(delta: float) -> void:")
live_world_process_end = live_world_text.find("\nfunc ", live_world_process_start + 1) if live_world_process_start >= 0 else -1
live_world_process_body = live_world_text[live_world_process_start:live_world_process_end] if live_world_process_start >= 0 and live_world_process_end > live_world_process_start else ""
advance_turn_start = live_world_text.find("func _advance_one_turn() -> void:")
advance_turn_end = live_world_text.find("\nfunc ", advance_turn_start + 1) if advance_turn_start >= 0 else -1
advance_turn_body = live_world_text[advance_turn_start:advance_turn_end] if advance_turn_start >= 0 and advance_turn_end > advance_turn_start else ""
check('func get_live_world_performance_snapshot() -> Dictionary:' in live_world_controller_source
    and 'turn_max_5s_ms' in live_world_controller_source
    and '_advance_one_turn_impl()' in live_world_controller_source
    and 'TIME_PROCESS:' in perf_overlay_source
    and '_is_live_world_map_in_motion()' in live_world_controller_source
    and 'capture_turn_result_state' in (ROOT / 'scripts' / 'live_world_simulator.gd').read_text(encoding='utf-8')
    and '_request_deferred_world_save' in live_world_controller_source
    and 'WorkerThreadPool.is_task_completed(_simulation_task_id)' in live_world_text
    and 'and not map_in_motion' not in live_world_process_body
    and 'if map_in_motion:' not in live_world_process_body
    and ('_is_live_world_map_in_motion()' in live_world_text[live_world_text.find('func _process_deferred_world_save'):live_world_text.find('\nfunc ', live_world_text.find('func _process_deferred_world_save') + 1)] or ('WorkerThreadPool.add_task(' in live_world_text[live_world_text.find('func _save_live_world()'):live_world_text.find('func _process_live_world_save_task()', live_world_text.find('func _save_live_world()'))] and 'WorkerThreadPool.add_task(' in live_world_text[live_world_text.find('func _start_live_world_save_io('):live_world_text.find('func _complete_live_world_save_task()', live_world_text.find('func _start_live_world_save_io('))]))
    and '_is_live_world_map_in_motion()' not in advance_turn_body
    and 'Engine TIME_PROCESS frame monitor ms current / avg / max' in (ROOT / 'scripts' / 'performance_report.gd').read_text(encoding='utf-8')
    and 'turn processing ms last / max (5s)' in (ROOT / 'scripts' / 'performance_report.gd').read_text(encoding='utf-8'),
    "Live World advances and commits worker turns independently of camera gestures while saves remain deferred")

draw_start = strategy_map_text.find("func _draw() -> void:")
draw_end = strategy_map_text.find("\nfunc ", draw_start + 1) if draw_start >= 0 else -1
draw_body = strategy_map_text[draw_start:draw_end] if draw_start >= 0 and draw_end > draw_start else ""
notify_start = strategy_map_text.find("func notify_live_world_state_changed() -> void:")
notify_end = strategy_map_text.find("\nfunc ", notify_start + 1) if notify_start >= 0 else -1
notify_body = strategy_map_text[notify_start:notify_end] if notify_start >= 0 and notify_end > notify_start else ""
legacy_notify_start = strategy_map_text.find("func notify_live_world_ownership_changed() -> void:")
legacy_notify_end = strategy_map_text.find("\nfunc ", legacy_notify_start + 1) if legacy_notify_start >= 0 else -1
legacy_notify_body = strategy_map_text[legacy_notify_start:legacy_notify_end] if legacy_notify_start >= 0 and legacy_notify_end > legacy_notify_start else ""
check(('func _yield_live_world_detail_cache_slice(generation: int, slice_started_usec: int) -> bool:' in strategy_map_text and 'var next_improvements: Array[Dictionary] = []' in strategy_map_text and 'var next_neutral: Array[Dictionary] = []' in strategy_map_text) or ('func _begin_live_world_detail_draw_cache_build() -> void:' in strategy_map_text and 'func _process_live_world_detail_draw_cache_slice(deadline_usec: int) -> void:' in strategy_map_text and '_live_world_detail_cache_next_improvements' in strategy_map_text and '_live_world_detail_cache_next_neutral' in strategy_map_text and 'Time.get_ticks_usec() >= deadline_usec' in strategy_map_text),
    "Live World detail records are rebuilt in deadline-bounded temporary caches while previous records remain visible")
check('func _refresh_live_world_detail_visibility_cache(force: bool = false) -> void:' in strategy_map_text
    and 'HEX_SIZE * 4.0' in strategy_map_text
    and 'log(maxf(_map_zoom, 0.001)) / log(2.0) * 4.0' in strategy_map_text
    and '_live_world_visible_improvement_indices' in strategy_map_text
    and '_live_world_visible_neutral_indices' in strategy_map_text
    and '_live_world_visible_city_indices' in strategy_map_text
    and '_live_world_visible_outpost_indices' in strategy_map_text,
    "Live World marker rendering uses coarse camera buckets and visible-only record indices")
check('dynamic_revision_before_turn' in camera_perf_test_text
    and 'a turn must' in camera_perf_test_text
    and 'WorkerThreadPool accepts a simulation turn while the camera is moving' in camera_perf_test_text
    and 'dynamic_revision_after_turn > dynamic_revision_before_turn' in camera_perf_test_text
    and 'dynamic_revision_before + 1' in layer_visual_test_text,
    "Live World regressions prove autonomous turn commits and map redraws without touch input")
check(draw_body and '_refresh_live_world_static_layers_if_needed' not in draw_body
    and '_ensure_live_world_detail_draw_cache' not in draw_body
    and 'if _map_motion_active' in draw_body,
    "Live World _draw performs no cache rebuild and continues drawing retained details during gestures")
check(notify_body and 'queue_redraw()' in notify_body
    and '_live_world_dynamic_state_revision += 1' in notify_body
    and '_live_world_detail_visibility_dirty = true' in notify_body
    and ('if detail_signature != _live_world_detail_cache_signature:' in notify_body or ('_live_world_detail_draw_cache_generation += 1' in notify_body and '_refresh_live_world_military_visual_cache()' in notify_body))
    and 'notify_live_world_state_changed()' in legacy_notify_body
    and 'dynamic_state_revision' in strategy_map_text
    and 'notify_live_world_state_changed' in live_world_controller_source
    and 'live_world_dynamic_state_revision' in perf_overlay_source
    and 'Live World dynamic state redraw revision' in (ROOT / 'scripts' / 'performance_report.gd').read_text(encoding='utf-8'),
    "every committed turn redraws dynamic armies and orders, keeps the legacy alias and exposes a copyable revision counter")
world_generator_source = (ROOT / 'scripts' / 'world_generator.gd').read_text(encoding='utf-8')
check('static var _terrain_cache: PackedByteArray' in world_generator_source
    and 'static var _terrain_cache_mutex: Mutex' in world_generator_source
    and 'static func _terrain_at_uncached(' in world_generator_source
    and 'kingdom_capital_cells()' in world_generator_source,
    "procedural terrain samples use a seed/radius-keyed byte cache and reuse the capital-cell list")
check('var border_signature := owner_signature' in strategy_map_text
    and 'var diplomacy_cache_signature := diplomacy_signature + "|O:" + owner_signature if _live_world_map_layer == "diplomatic" else ""' in strategy_map_text,
    "static border cache ignores map layer changes and diplomacy geometry rebuilds only when that overlay is active")
check('func _append_live_world_joined_segment(' in strategy_map_text
    and 'func _append_live_world_joined_line(' in strategy_map_text
    and 'func _live_world_boundary_color(owner_a: int, owner_b: int) -> Color:' in strategy_map_text
    and 'Color("#a8d8ff", 0.98)' in strategy_map_text
    and 'Color("#efad54", 0.98)' in strategy_map_text,
    "national borders use joined segment overlaps and distinct player/disputed palettes")
cached_map_layer_text = (ROOT / 'scripts' / 'live_world_cached_map_layer.gd').read_text(encoding='utf-8')
check('"antialiased": bool(group.get("antialiased", false))' in cached_map_layer_text
    and 'draw_multiline_colors(points, colors, width, antialiased)' in cached_map_layer_text
    and 'get_antialiased_line_group_count()' in cached_map_layer_text
    and 'live_world_border_antialiased_groups' in (ROOT / 'scripts' / 'performance_report.gd').read_text(encoding='utf-8')
    and 'Live World borders: vertices 720 | batches 2 | antialiased 2 | circle markers 0' in (ROOT / 'tests' / 'performance_report_smoke_test.gd').read_text(encoding='utf-8'),
    "retained political borders use antialiased batched lines and expose their renderer metrics")
check('var building := bool(map.get("_live_world_detail_draw_cache_building"))' in camera_perf_test_text
    and 'not dirty and not building' in camera_perf_test_text
    and 'live_world_visible_detail_records' in (ROOT / 'scripts' / 'perf_overlay.gd').read_text(encoding='utf-8'),
    "detail cache build state is exposed in the profiler and awaited by camera regression tests")

terrain_renderer_hotfix_text = (ROOT / "scripts" / "hex_terrain_tilemap_renderer.gd").read_text(encoding="utf-8")
camera_perf_hotfix_text = (ROOT / "tests" / "live_world_camera_performance_smoke_test.gd").read_text(encoding="utf-8")
campaign_map_request_queue = all(token in terrain_renderer_hotfix_text for token in [
    "var _pending_map_tiles_request: bool = false",
    "_pending_map_tiles_cells.append_array(visible_cells)",
    "elif _pending_map_tiles_request:",
    "set_map_tiles(pending_cells, pending_zoom, pending_center, pending_viewport)",
])
check(campaign_map_request_queue, "ordinary campaign terrain requests survive asynchronous TileSet loading and replay after TileMapLayer creation")
ordinary_map_visibility_guard = (
    "if not _live_world_map_active:" in terrain_renderer_hotfix_text
    and "_ground_layer.visible = true" in terrain_renderer_hotfix_text.split("func _sync_active_lod_visibility()", 1)[1].split("func _count_visible_terrain_layers()", 1)[0]
    and "ordinary campaign ground remains visible after async TileSet loading" in (ROOT / "tests" / "hex_tileset_renderer_smoke_test.gd").read_text(encoding="utf-8")
)
check(ordinary_map_visibility_guard, "ordinary campaign terrain remains visible and is covered by the TileSet regression test")
loading_gate_text = (ROOT / "scripts/live_world.gd").read_text(encoding="utf-8")
check(all(token in loading_gate_text for token in [
    "func _wait_for_initial_terrain_preview() -> bool:",
    'bool(cache_stats.get("world_overview_ready", false))',
    'int(cache_stats.get("visible_ground_layers", 0)) == 1',
    'ПОВТОРИТЬ СБОРКУ КАРТЫ',
]), "Live World never dismisses its loading gate before one visible world-wide terrain layer exists")

check("var needs_world_overview := not _world_overview_is_valid()" in terrain_renderer_hotfix_text
    and "var initial_coarse_preview := needs_world_overview" in terrain_renderer_hotfix_text
    and "var target_lod_step := 4 if needs_world_overview else requested_lod_step" in terrain_renderer_hotfix_text
    and "sample_points: Array[Vector2i]" in terrain_renderer_hotfix_text
    and "_world_overview_source_bounds(radius)" in terrain_renderer_hotfix_text
    and "_terrain_source_bounds(build_camera_center, build_coverage_half_extent" in terrain_renderer_hotfix_text
    and "_terrain_view_is_covered" in terrain_renderer_hotfix_text
    and "_terrain_lod_window_cache[target_lod_step]" in terrain_renderer_hotfix_text
    and "(not initial_coarse_preview and _get_live_world_lod_step(_last_zoom) != target_lod_step)" in terrain_renderer_hotfix_text
    and "get_initial_terrain_preview_ms()" in terrain_renderer_hotfix_text
    and "get_initial_requested_lod_ready_ms()" in terrain_renderer_hotfix_text
    and "initial terrain preview uses the lowest-cost existing 4x TileMap LOD" in camera_perf_hotfix_text
    and "requested zoom LOD replaces the coarse startup preview without a blank map" in camera_perf_hotfix_text
    and "hard camera pan immediately switches to the persistent world overview" in camera_perf_hotfix_text
    and "request_initial_terrain_preview_retry" in terrain_renderer_hotfix_text
    and "_world_overview_is_valid()" in terrain_renderer_hotfix_text.split("func _wait_for_initial_terrain_preview()", 1)[0],
    "Live World builds a persistent full-world 4x startup fallback, waits for it, and can never silently mark an empty preview ready")
check(terrain_renderer_hotfix_text.count("_sync_active_lod_visibility()") >= 5
    and "if use_world_overview:" in terrain_renderer_hotfix_text
    and "func set_live_world_camera(" in terrain_renderer_hotfix_text
    and "# Switch to the retained global overview in the same frame" in terrain_renderer_hotfix_text
    and "_sync_active_lod_visibility()" in terrain_renderer_hotfix_text.split("func _activate_cached_lod_window(", 1)[1].split("func invalidate_world", 1)[0]
    and '"visible_tilemap_layers": int(visible_layer_stats.get("visible_tilemap_layers", 0))' in terrain_renderer_hotfix_text
    and "_prune_inactive_lod_windows(keep_lod_step: int)" in terrain_renderer_hotfix_text
    and "2x local cache remains allocated alongside the persistent world overview" in camera_perf_hotfix_text
    and "1x local cache remains allocated alongside the persistent world overview" in camera_perf_hotfix_text
    and "direct camera refresh also switches to the persistent overview before a local rebuild" in camera_perf_hotfix_text,
    "Terrain LOD keeps a persistent global fallback alongside one local tier and tests immediate fallback on both camera update paths")
check("func set_live_world_army_motion_transitions(previous_positions: Dictionary, next_positions: Dictionary, duration_seconds: float) -> void:" in strategy_map_text
    and "func _get_live_world_army_world_position(key: String, fallback_cell: Vector2i) -> Vector2:" in strategy_map_text
    and "progress * progress * (3.0 - 2.0 * progress)" in strategy_map_text
    and (('_get_live_world_army_display_center("kingdom:%d" % kingdom_index, army_cell)' in strategy_map_text and '_get_live_world_army_display_center("player:%s" % army_id, army_cell)' in strategy_map_text) or ('func _get_live_world_army_display_center(key: String, logical_cell: Vector2i) -> Vector2:' in strategy_map_text and 'func _draw_moving_armies(zoom: float) -> void:' in army_motion_layer_text and '_map.call("_get_live_world_army_display_center", key, cell)' in army_motion_layer_text))
    and "_update_live_world_army_motion()" in strategy_map_text
    and '"army_motion_active": _live_world_army_motion.size()' in strategy_map_text,
    "Live World interpolates AI and player army markers between authoritative hex positions")
check("_capture_live_world_army_positions()" in live_world_text
    and '_map.call("set_live_world_army_motion_transitions", previous_army_positions, next_army_positions' in live_world_text
    and "Live World moving army visuals: active transitions %d" in (ROOT / "scripts" / "performance_report.gd").read_text(encoding="utf-8")
    and "army marker moves smoothly between hexes during the turn interval" in camera_perf_hotfix_text,
    "Live World starts visual army transitions on worker-result commits and reports active transitions")
check("terrain_visible_ground_layers" in (ROOT / "tests" / "performance_report_smoke_test.gd").read_text(encoding="utf-8")
    and "Live World terrain layers: visible ground 1 | visible features 1 | total visible 2 | active/requested LOD 1x/1x" in (ROOT / "tests" / "performance_report_smoke_test.gd").read_text(encoding="utf-8"),
    "performance-report smoke fixture covers visible terrain-layer counts and active/requested LOD")
check('"terrain_initial_preview_ms"' in (ROOT / "scripts" / "perf_overlay.gd").read_text(encoding="utf-8")
    and '"terrain_initial_requested_lod_ms"' in (ROOT / "scripts" / "perf_overlay.gd").read_text(encoding="utf-8")
    and '"terrain_cache_covers_view": terrain_cache_covers_view' in (ROOT / "scripts" / "perf_overlay.gd").read_text(encoding="utf-8")
    and '"terrain_cached_lod_windows": terrain_cached_lod_windows' in (ROOT / "scripts" / "perf_overlay.gd").read_text(encoding="utf-8")
    and '"terrain_visible_tilemap_layers": terrain_visible_tilemap_layers' in (ROOT / "scripts" / "perf_overlay.gd").read_text(encoding="utf-8")
    and "Live World terrain layers: visible ground" in (ROOT / "scripts" / "performance_report.gd").read_text(encoding="utf-8")
    and "Live World terrain startup: first preview" in (ROOT / "scripts" / "performance_report.gd").read_text(encoding="utf-8")
    and "Live World terrain cache:" in (ROOT / "scripts" / "performance_report.gd").read_text(encoding="utf-8"),
    "Live World performance report separates startup timing and verifies cached terrain coverage")
check('"world_state_bootstrap_ms": _world_state_bootstrap_ms' in live_world_text
    and '"live_world_world_state_bootstrap_ms"' in (ROOT / "scripts" / "perf_overlay.gd").read_text(encoding="utf-8")
    and "Live World state bootstrap: %.0f ms" in (ROOT / "scripts" / "performance_report.gd").read_text(encoding="utf-8")
    and "Live World records campaign-state bootstrap time before terrain rendering begins" in live_world_test_text,
    "Live World diagnostics separate campaign-state bootstrap from terrain preview and LOD baking")


# Live World deterministic random-event system (v0.52.8).
random_catalog_path = ROOT / "scripts/world_random_event_catalog.gd"
random_director_path = ROOT / "scripts/world_random_event_director.gd"
random_test_path = ROOT / "tests/world_random_event_smoke_test.gd"
random_catalog_text = random_catalog_path.read_text(encoding="utf-8") if random_catalog_path.is_file() else ""
random_director_text = random_director_path.read_text(encoding="utf-8") if random_director_path.is_file() else ""
random_test_text = random_test_path.read_text(encoding="utf-8") if random_test_path.is_file() else ""
random_event_ids = [
    "drought", "poor_harvest", "plague", "festival", "uprising", "fire",
    "good_trade", "discovery", "beast_raid", "garrison_mutiny", "merchant_visit", "border_epidemic",
]
random_event_order = random_catalog_text.split("const EVENT_ORDER", 1)[1].split("= [", 1)[1].split("]", 1)[0] if "const EVENT_ORDER" in random_catalog_text and "= [" in random_catalog_text.split("const EVENT_ORDER", 1)[1] else ""
check(random_catalog_path.is_file() and all(f'"{event_id}"' in random_event_order for event_id in random_event_ids), "random-event catalog contains all twelve requested event IDs")
check(all(token in random_catalog_text for token in [
    "BASE_WORLD_EVENT_CHANCE", "CHANCE_PER_EVENTLESS_TURN", "MAX_WORLD_EVENT_CHANCE",
    "MAX_NEW_EVENTS_PER_TURN", "MAX_ACTIVE_EVENTS_PER_CITY", "TRADE_LINK_MAX_DISTANCE",
    "BORDER_LINK_MAX_DISTANCE", "SPREAD_DISTANCE_DECAY", "EXTRA_GROWTH_FOOD_COST",
    "MAX_ABS_FOOD_DELTA_PER_TURN", "MAX_ABS_GOLD_DELTA_PER_TURN",
    "MAX_ABS_LOYALTY_DELTA_PER_TURN", "MAX_ABS_ARMY_SPEED_MODIFIER",
    "EVENT_LOYALTY_PROGRESS_LIMIT", "PLAGUE_TRADE_LINK_STRENGTH_MULTIPLIER",
    "BORDER_EPIDEMIC_LINK_STRENGTH_MULTIPLIER", "MAX_EVENT_SPREAD_CHANCE", "MIN_SPREAD_DURATION_SCALE",
]), "random-event probability, link, duration and effect limits are centralized in one catalog")
check(all(token in random_catalog_text for token in [
    '"min_city_level"', '"max_city_level"', '"biomes"', '"min_population"',
    '"relation_min"', '"relation_max"', '"weight"', '"duration_min"',
    '"duration_max"', '"food_per_turn"', '"gold_per_turn"', '"growth_modifier"',
    '"loyalty_per_turn"', '"army_speed_modifier"', '"feed_text"',
]), "event definitions include city, biome, population, relation, weight, duration, effect and feed data")
check("static func _deterministic_unit" in random_director_text
    and "to_utf8_buffer()" in random_director_text
    and "randi(" not in random_director_text
    and "randf(" not in random_director_text
    and "RandomNumberGenerator" not in random_director_text,
    "event selection uses a local deterministic seed/turn hash and never global RNG")
check("extends RefCounted" in random_director_text
    and not re.search(r"\b(get_tree|get_node|find_child)\s*\(", random_director_text)
    and "CampaignState" not in random_director_text,
    "random-event director is a pure worker-side service without scene or autoload access")
check(all(token in random_director_text for token in [
    "_spread_active_diseases", '"plague"', '"border_epidemic"',
    "_get_link_strength", "SPREAD_DISTANCE_DECAY", "MAX_NEW_EVENTS_PER_TURN",
    "_has_active_negative_event", 'if event_id == "plague"', 'elif event_id == "border_epidemic"',
]), "plague follows trade links while border epidemic follows political borders with distance attenuation")
check(all(token in random_director_text for token in [
    "_apply_growth_modifier", "food_per_turn", "gold_per_turn", "loyalty_per_turn",
    "get_kingdom_army_speed_modifier", "_update_army_schedule_modifiers",
    'city["event_loyalty_progress"]', "EVENT_LOYALTY_PROGRESS_LIMIT",
]), "event effects are additive city modifiers with fractional loyalty accumulation and independent growth and army timers")

simulator_random_text = (ROOT / "scripts/live_world_simulator.gd").read_text(encoding="utf-8")
check(all(token in simulator_random_text for token in [
    '"live_world_random_event_state"', "RandomEventDirectorScript.prepare_turn(",
    "RandomEventDirectorScript.apply_turn_effects(combined)", '"random_events": random_event_records',
]), "worker snapshot carries event state, runs event simulation and returns event records")
check(simulator_random_text.index("RandomEventDirectorScript.prepare_turn(") < simulator_random_text.index("KingdomAIScript.process_turns(")
    and simulator_random_text.index("RandomEventDirectorScript.apply_turn_effects(combined)") > simulator_random_text.index("KingdomAIScript.process_turns("),
    "event scheduling runs in the isolated turn worker and applies modifiers after baseline AI economy/growth")

check("const SAVE_VERSION := 1" in campaign_state_text and "const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION" in (ROOT / "scripts/live_world.gd").read_text(encoding="utf-8") and "const SAVE_VERSION := 1" in (ROOT / "scripts/live_world_simulator.gd").read_text(encoding="utf-8"), "campaign and Live World save versions remain 1")
live_world_coordinate_test_path = ROOT / "tests" / "live_world_save_coordinate_validation_smoke_test.gd"
live_world_coordinate_test_text = live_world_coordinate_test_path.read_text(encoding="utf-8") if live_world_coordinate_test_path.is_file() else ""
check(all(token in live_world_simulator_text for token in [
    'data.get("world_size_id", CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID)',
    'CampaignSetupCatalogScript.get_world_radius(saved_world_size_id)',
    '_has_valid_kingdom_record_shape(kingdom_record, saved_world_radius)',
    '_has_valid_kingdom_record_shape(observer_record, saved_world_radius)',
    '_decode_saved_world_cell(int(route_cell_value), world_radius)',
    '_is_inside_saved_world(route_target_cell, world_radius)',
]) and all(token in live_world_simulator_text for token in [
    '"capital_cell", "army_cell"',
    '_is_valid_optional_saved_world_cell(kingdom, "war_target_cell", world_radius, true)',
    'if allow_empty_sentinel and cell_value is Array and cell_value.is_empty():',
]), "Live World save validation checks all saved coordinates against the payload world size and allows empty values only for absent war targets")
check(live_world_coordinate_test_path.is_file() and all(token in live_world_coordinate_test_text for token in [
    'empty required army coordinate',
    'empty required city coordinate',
    'empty coordinate on an existing neutral location',
    'small-world save rejects coordinates beyond its own radius',
    'large-world cached route remains valid when the global radius is stale and small',
    'rejected Live World snapshot leaves no partial primary, temporary or backup file',
]), "Live World coordinate regression covers malformed/empty/off-map cells, world-size radius isolation and save-worker atomic rejection")
check(all(token in campaign_state_text for token in [
    "live_world_random_event_state: Dictionary", "RandomEventCatalogScript.DEFAULT_CITY_LOYALTY",
    'record["event_growth_progress"]', 'record["event_loyalty_progress"]', 'record["active_random_events"]',
    'previous_city.has(event_state_key)', 'raw.get("active_random_events", [])',
]), "old city records migrate with safe defaults and active event/fractional loyalty data survives city rewrite/load")
live_world_random_text = (ROOT / "scripts/live_world.gd").read_text(encoding="utf-8")
check(all(token in live_world_random_text for token in [
    'data.get("live_world_random_event_state", {})',
    '"live_world_random_event_state": CampaignState.live_world_random_event_state',
    "func _append_random_event_records(value: Variant)", "added >= 4",
    '{"id": "events", "title": "СОБЫТИЯ"}', "АКТИВНЫЕ СОБЫТИЯ",
]), "Live World save/load, feed cap/category and city active-event card are connected")
strategy_random_text = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
city_marker_draw_block = strategy_random_text.split("func _draw_live_world_cached_city_outpost_markers() -> void:", 1)[1].split("\nfunc ", 1)[0] if "func _draw_live_world_cached_city_outpost_markers() -> void:" in strategy_random_text else ""
check(all(token in strategy_random_text for token in [
    "MAX_VISIBLE_EVENT_BADGES := 48", '"event_badge_code"',
    '"event_badge_turns"', '"event_badge_color"',
    "func _get_live_world_city_event_badge(raw_events: Variant) -> Dictionary",
]), "city event markers are precomputed in the dirty-driven detail cache with a 48-marker cap")
check("get_event(" not in city_marker_draw_block and "draw_rect(badge_rect, badge_color, true)" in city_marker_draw_block
    and "draw_string(" in city_marker_draw_block and "queue_redraw" not in city_marker_draw_block,
    "map event badges draw from cached values in the existing CanvasItem without per-frame catalog lookups")
check(all(token in kingdom_ai_text for token in [
    "random_event_army_speed_modifier", "RandomEventDirectorScript.get_kingdom_army_speed_modifier(kingdom)",
    "RandomEventDirectorScript.apply_army_speed_modifier(base_move_delay, event_speed_modifier)",
]), "AI army move interval receives event speed effects while preserving the original base delay formula")
defender_reentry_test_path = ROOT / "tests/ai_army_defender_single_battle_per_turn_smoke_test.gd"
defender_reentry_test_text = defender_reentry_test_path.read_text(encoding="utf-8") if defender_reentry_test_path.is_file() else ""
check(all(token in kingdom_ai_text for token in [
    "static func _has_resolved_field_battle_this_turn(",
    "static func _mark_field_battle_for_turn(",
    "_mark_field_battle_for_turn(kingdom, defender, turn_number)",
    "if _has_resolved_field_battle_this_turn(kingdom, turn_number):",
    "if _has_resolved_field_battle_this_turn(defender, turn_number):",
]) and (ROOT / "tests/kingdom_field_battle_turn_lock_smoke_test.gd").is_file() and all(token in defender_reentry_test_text for token in [
    "a second attacker cannot initiate another field battle against the same defender this turn",
    "blocked second engagement does not apply additional defender casualties",
    "the waiting attacker can engage that defender on the next turn",
]), "AI field-battle losses are applied only once per army per turn, including defender-side re-engagement prevention")
check(random_test_path.is_file() and all(token in random_test_text for token in [
    "same simulation seed and input produce identical event records",
    "no more than three event records", "distance",
    "event army modifier", "legacy saves receive safe random-event defaults",
    "plague follows sufficiently friendly cross-realm trade links",
    "border epidemic does not spread inside the same realm",
    "fractional loyalty modifier accumulates instead of rounding away",
]), "random-event smoke tests cover deterministic selection, channel-specific spread, caps, effects and legacy defaults")

# Live World hero progression: independent data, deterministic effects and UI wiring.
hero_catalog_path = ROOT / "scripts/live_world_hero_progression_catalog.gd"
hero_catalog_text = hero_catalog_path.read_text(encoding="utf-8") if hero_catalog_path.is_file() else ""
hero_simulator_text = (ROOT / "scripts/live_world_simulator.gd").read_text(encoding="utf-8")
hero_kingdom_ai_text = (ROOT / "scripts/kingdom_ai.gd").read_text(encoding="utf-8")
hero_live_world_text = (ROOT / "scripts/live_world.gd").read_text(encoding="utf-8")
hero_smoke_path = ROOT / "tests/live_world_hero_progression_smoke_test.gd"
check(hero_catalog_path.is_file() and all(token in hero_catalog_text for token in [
    'const MAX_HERO_LEVEL := 10', 'const MAX_HERO_FEED_EVENTS_PER_TURN := 4',
    'const SKILL_IDS: Array[String] = ["military", "economic", "diplomatic", "intelligence"]',
    'static func create_skill_choices(', 'static func grant_experience(',
    'static func resolve_battle_fate(', 'static func process_ransoms(',
]), "Live World hero progression catalog centralizes levels, choices, experience, fate and ransom")
check("randi(" not in hero_catalog_text and "randf(" not in hero_catalog_text
    and "CampaignState." not in hero_catalog_text and "get_tree(" not in hero_catalog_text,
    "hero progression rules are deterministic and the worker-side catalog does not access global RNG, SceneTree or autoloads")
check(all(token in hero_catalog_text for token in [
    'const MILITARY_DAMAGE_BONUS_PER_RANK', 'const ECONOMIC_GOLD_BONUS_PER_RANK',
    'const ECONOMIC_PRODUCTION_BONUS_PER_RANK', 'const DIPLOMACY_RELATION_BONUS_PER_RANK',
    'const INTELLIGENCE_MOVE_DELAY_REDUCTION_PER_RANK', 'economic_remainders',
    'const AI_MILITARY_BASE_SCORE', 'const AI_GOLD_PRESSURE_TARGET',
    'const AI_NEGATIVE_RELATION_THRESHOLD', 'const AI_WAR_MILITARY_PRIORITY',
    'static func get_military_damage_bonus(', 'static func apply_economic_income_bonus(',
    'static func get_diplomacy_relation_bonus(', 'static func get_intelligence_move_delay_reduction(',
]), "each hero skill branch has a separate gameplay modifier and fractional economic carry")
check(all(token in hero_simulator_text for token in [
    'LiveWorldHeroProgressionCatalogScript.normalize_hero_record(',
    'LiveWorldHeroProgressionCatalogScript.update_ai_assignment(',
    '_award_battle_experience(combined', '_award_siege_experience(combined',
    '_award_construction_experience(combined', '_award_diplomacy_experience(combined',
    'LiveWorldHeroProgressionCatalogScript.process_ransoms(',
    '"hero_events": hero_feed_events',
]), "Live World worker awards event XP, assigns heroes, resolves fate and processes prisoner returns")
check(all(token in hero_kingdom_ai_text for token in [
    'LiveWorldHeroProgressionCatalogScript.get_military_damage_bonus(',
    'LiveWorldHeroProgressionCatalogScript.apply_economic_income_bonus(',
    'LiveWorldHeroProgressionCatalogScript.get_intelligence_move_delay_reduction(',
    'attacker_hero_damage_bonus', 'defender_hero_damage_bonus',
]), "military, economic and intelligence modifiers are applied in the AI simulation")
check(all(token in hero_live_world_text for token in [
    'func _build_live_world_hero_card(', 'ПОСЛЕДНИЕ ПОДВИГИ',
    'выкуп %d золота', 'ГЕРОЙ ДЕРЖАВЫ', 'result.get("hero_events", [])',
]), "existing kingdom details show the hero card and prioritize hero feed notices")
hero_smoke_text = hero_smoke_path.read_text(encoding="utf-8") if hero_smoke_path.is_file() else ""
check(hero_smoke_path.is_file() and all(token in hero_smoke_text for token in [
    'tactical hero level', 'deterministic', 'economic gold bonuses accumulate',
    'can automatically pay ransom', 'never exceeds four hero notices',
    'AI prioritizes military skill while the realm is fighting multiple wars',
    'a hero cannot be ransomed during the same turn as capture',
    'ransom does not credit the first city when it is not the capital',
    'a captive hero can escape when their home kingdom has been eliminated',
    'ransom falls back to the first surviving city after the historical capital is lost',
    'a malformed self-captor reference releases the hero instead of trapping them',
    "a malformed self-captor ID cannot put a hero into their own realm's prison",
    'battle report stores stable kingdom IDs even when both heroes share a name',
    'battle experience is credited to the actual realms, not the first matching hero name',
]), "Live World hero progression regression smoke test covers compatibility, stable battle identity, effects, fate, capital-aware ransom and eliminated-home escape")
def extract_call_blocks(source: str, function_name: str) -> list[str]:
    blocks: list[str] = []
    marker = function_name + "("
    offset = 0
    while True:
        start = source.find(marker, offset)
        if start < 0:
            break
        line_start = source.rfind("\n", 0, start) + 1
        if "func " in source[line_start:start]:
            offset = start + len(marker)
            continue
        depth = 0
        quote = ""
        escaped = False
        end = -1
        for index in range(start + len(function_name), len(source)):
            char = source[index]
            if quote:
                if escaped:
                    escaped = False
                elif char == "\\":
                    escaped = True
                elif char == quote:
                    quote = ""
                continue
            if char in ("\"", "'"):
                quote = char
            elif char == "(":
                depth += 1
            elif char == ")":
                depth -= 1
                if depth == 0:
                    end = index + 1
                    break
        if end < 0:
            break
        blocks.append(source[start:end])
        offset = end
    return blocks

battle_report_calls = extract_call_blocks(hero_kingdom_ai_text, "_append_ai_battle_report")
expected_battle_identity_tails = [
    "index, DiplomacyCatalog.PLAYER_ID",
    "index, war_target_id",
    "index, DiplomacyCatalog.PLAYER_ID",
    "index, war_target_id",
    "attacker_id, DiplomacyCatalog.PLAYER_ID if defender_is_player else defender_id",
]
check(all(token in hero_kingdom_ai_text for token in [
    'attacker_kingdom_id: int = -1', 'defender_kingdom_id: int = -1',
    '"attacker_kingdom_id": attacker_kingdom_id', '"defender_kingdom_id": defender_kingdom_id',
]) and all(token in hero_simulator_text for token in [
    'battle.has("attacker_kingdom_id")', 'battle.has("defender_kingdom_id")',
    'candidate_attacker_id < kingdoms.size()', 'candidate_defender_id < kingdoms.size()',
]) and len(battle_report_calls) == 5
    and all(identity_tail in call for identity_tail, call in zip(expected_battle_identity_tails, battle_report_calls)),
    "all five battle-report paths carry validated stable kingdom IDs rather than relying on potentially duplicated hero display names")
check('static func _find_captor_treasury_city_index(' in hero_catalog_text
    and '_cell_key(captor.get("capital_cell", []))' in hero_catalog_text
    and 'captor_cities[captor_treasury_city_index]' in hero_catalog_text
    and 'not bool(home.get("alive", true)) or home_cities.is_empty()' in hero_catalog_text
    and 'captor_id == home_id' in hero_catalog_text,
    "ransom routing follows the captor capital coordinate and eliminated or self-capturing realms cannot strand a hero")
check('const SAVE_VERSION := 1' in (ROOT / "scripts/campaign_state.gd").read_text(encoding="utf-8")
    and 'const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION' in hero_live_world_text,
    "campaign and Live World SAVE_VERSION remain 1")
base_map_layer = (ROOT / "scripts/live_world_cached_map_layer.gd").read_bytes()
check("static func _get_strategic_unit_damage(unit: Dictionary) -> float:" in hero_kingdom_ai_text
    and 'return float(data.get("damage", 19.0)) * float(veterancy.get("damage_multiplier", 1.0))' in hero_kingdom_ai_text
    and "draw_" not in hero_catalog_text,
    "existing strategic base damage remains intact and hero progression creates no map draw calls")

# Live World map navigation and saved bookmarks.
nav_catalog_path = ROOT / "scripts/live_world_navigation_catalog.gd"
nav_catalog_text = nav_catalog_path.read_text(encoding="utf-8") if nav_catalog_path.is_file() else ""
nav_live_world_text = (ROOT / "scripts/live_world.gd").read_text(encoding="utf-8")
nav_strategy_map_text = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
nav_tilemap_text = (ROOT / "scripts/hex_terrain_tilemap_renderer.gd").read_text(encoding="utf-8")
nav_router_text = (ROOT / "scripts/touch_gesture_router.gd").read_text(encoding="utf-8")
nav_smoke_path = ROOT / "tests/live_world_navigation_smoke_test.gd"
check(nav_catalog_path.is_file() and all(token in nav_catalog_text for token in [
    "const MAX_BOOKMARKS := 8", "const CAMERA_FLIGHT_SECONDS := 0.45",
    "const BOOKMARK_NAME_MAX_CHARS := 28", "const BOOKMARK_COLORS: Array[String]",
    "static func normalize_bookmarks(", "static func get_bookmark_color(",
]), "Live World navigation balance and bookmark normalization are centralized in one catalog")
check("randi(" not in nav_catalog_text and "randf(" not in nav_catalog_text
    and "CampaignState." not in nav_catalog_text and "get_tree(" not in nav_catalog_text,
    "navigation catalog is deterministic and independent of scene nodes and autoloads")
check(all(token in nav_live_world_text for token in [
    'data.get("navigation_bookmarks", [])',
    '"navigation_bookmarks": _navigation_bookmarks.duplicate(true)',
    'LiveWorldNavigationCatalogScript.normalize_bookmarks(',
    'func _open_new_bookmark_editor(', 'func _save_bookmark_editor(',
    'func _delete_bookmark_from_editor(', 'func _navigate_to_bookmark(',
    'MAX_BOOKMARKS', 'func _on_live_world_map_long_press(',
]), "optional Live World save data persists up to eight bookmarks and supports add, rename, color and delete")
check('const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION' in nav_live_world_text
    and 'func _get_latest_event_cell() -> Dictionary:' in nav_live_world_text
    and '_does_live_world_city_id_exist(int(record.get("city_id", -1)), event_kingdom_ids)' in nav_live_world_text,
    "navigation preserves Live World SAVE_VERSION and safely rejects destroyed city targets")
check(all(token in nav_live_world_text for token in [
    'func _create_navigation_panel(', '"capital", "title": "СТОЛИЦА"',
    '"front", "title": "ФРОНТ"', '"heroes", "title": "ГЕРОИ"',
    '"events", "title": "СОБЫТИЯ"', 'func _collapse_navigation_panel(',
    'func _restore_navigation_panel(', 'func _show_navigation_message(',
    'LiveWorldNavigationCatalogScript.CAMERA_FLIGHT_SECONDS',
]), "Live World provides four quick navigation actions, a collapsible touch panel and safe missing-target feedback")
check(all(token in nav_live_world_text for token in [
    'as TouchGestureRouter',
    'Callable(self, "_on_live_world_map_long_press")',
    'gesture_router.long_press.is_connected(long_press_callback)',
    'gesture_router.long_press.connect(long_press_callback)',
]) and 'func set_touch_ui_root(control: Control)' in nav_strategy_map_text
    and 'func _is_ui_position(position: Vector2)' in nav_router_text,
    "long-press bookmarking uses guarded Signal.connect through TouchGestureRouter and UI controls are excluded from map gestures")
nav_flight_body = nav_strategy_map_text.split("func _process_live_world_camera_flight(delta: float) -> bool:", 1)[1].split("\nfunc ", 1)[0] if "func _process_live_world_camera_flight(delta: float) -> bool:" in nav_strategy_map_text else ""
nav_transform_body = nav_tilemap_text.split("func set_live_world_camera_transform_only(", 1)[1].split("\nfunc ", 1)[0] if "func set_live_world_camera_transform_only(" in nav_tilemap_text else ""
check(all(token in nav_strategy_map_text for token in [
    'func animate_live_world_camera_to_cell(', 'clampf(duration_seconds, 0.30, 0.60)',
    'func _update_live_world_camera_layers_for_flight()',
    '_update_live_world_camera_layers_internal(false)',
]) and 'Time.get_ticks_msec()' in nav_flight_body
    and 'append(' not in nav_flight_body and 'Array(' not in nav_flight_body and 'Dictionary(' not in nav_flight_body
    and '_apply_map_transform(' in nav_transform_body
    and 'queue_redraw()' in nav_flight_body and 'refresh_motion' not in nav_flight_body
    and '_rebuild' not in nav_transform_body and 'call_deferred' not in nav_transform_body,
    "camera flight is delta-time based, bounded to 0.30–0.60s and moves retained layers without rebuilding caches mid-flight")
check('"set_live_world_camera_transform_only"' in nav_strategy_map_text
    and 'set_live_world_camera_transform_only(' in nav_tilemap_text
    and 'maxf(_map_zoom, zoom_target)' in nav_strategy_map_text
    and 'LIVE_WORLD_ZOOM_MIN' in nav_strategy_map_text and 'LIVE_WORLD_ZOOM_MAX' in nav_strategy_map_text,
    "camera flight uses transform-only TileMap updates and clamps zoom to the existing Live World limits")
check(nav_smoke_path.is_file() and all(token in nav_smoke_path.read_text(encoding="utf-8") for token in [
    'legacy Live World saves without navigation_bookmarks',
    'bookmark catalog enforces the hard limit of eight entries',
    'long-press map gesture is connected to bookmark creation',
    'bookmark can be renamed', 'bookmark can be deleted',
    'camera flight completes by accumulated delta time',
    'UI refuses a ninth bookmark',
]), "Live World navigation smoke test covers migration, eight-bookmark cap, touch routing, editing and frame-rate-independent travel")
nav_cached_layer_text = (ROOT / "scripts/live_world_cached_map_layer.gd").read_text(encoding="utf-8")
check(any(line.startswith("    ") for line in nav_cached_layer_text.splitlines())
    and not any(line.startswith("\t") for line in nav_cached_layer_text.splitlines()),
    "live_world_cached_map_layer.gd retains its required four-space indentation and was not converted to tabs")


# Pass50: multi-front siege contention and independent strategic city targets.
pass50_planner_path = ROOT / "scripts/strategic_ai_planner.gd"
pass50_planner_text = pass50_planner_path.read_text(encoding="utf-8") if pass50_planner_path.is_file() else ""
pass50_kingdom_ai_text = (ROOT / "scripts/kingdom_ai.gd").read_text(encoding="utf-8")
pass50_contention_test_path = ROOT / "tests/ai_army_multi_front_siege_contention_smoke_test.gd"
pass50_contention_test_text = pass50_contention_test_path.read_text(encoding="utf-8") if pass50_contention_test_path.is_file() else ""
pass50_target_selection = pass50_planner_text.split("static func select_war_target(", 1)[1].split("static func _is_city_sieged_by_other(", 1)[0] if "static func select_war_target(" in pass50_planner_text and "static func _is_city_sieged_by_other(" in pass50_planner_text else ""
pass50_existing_target = pass50_planner_text.split("static func resolve_existing_war_target(", 1)[1].split("static func build_expansion_scoring_context(", 1)[0] if "static func resolve_existing_war_target(" in pass50_planner_text and "static func build_expansion_scoring_context(" in pass50_planner_text else ""
pass50_siege_helper = pass50_planner_text.split("static func _is_city_sieged_by_other(", 1)[1].split("static func resolve_existing_war_target(", 1)[0] if "static func _is_city_sieged_by_other(" in pass50_planner_text and "static func resolve_existing_war_target(" in pass50_planner_text else ""
pass50_siege_advance = pass50_kingdom_ai_text.split("static func _advance_city_siege(", 1)[1].split("static func ", 1)[0] if "static func _advance_city_siege(" in pass50_kingdom_ai_text else ""
check('const CitySiegeCatalog = preload("res://scripts/city_siege_catalog.gd")' in pass50_planner_text
    and 'player_cities: Array[Dictionary] = []' in pass50_planner_text,
    "strategic war target planner references normalized siege state while retaining backward-compatible optional player-city input")
check(all(token in pass50_siege_helper for token in [
    'CitySiegeCatalog.normalize_siege_state', 'siege_attacker_id == current_kingdom_id',
    'siege_owner.get("alive", true)', 'siege_army_value.is_empty()', 'estimate_force_strength(siege_army_value) <= 0.0',
    'World.is_inside_world(siege_owner_cell)', 'World.hex_distance(siege_owner_cell, city_cell) > 1',
    'get_record(diplomacy_relations, defender_id, siege_attacker_id)',
]), "foreign AI siege reserves a city only while its owner is alive, has an army at the siege perimeter and remains at war with the defender")
check('player_cities[city_index], DiplomacyCatalog.PLAYER_ID, kingdom_id' in pass50_target_selection
    and 'continue' in pass50_target_selection,
    "AI target selection skips player settlements already held by another active siege")
check('_is_city_sieged_by_other(city_value, other_id, kingdom_id, kingdoms, diplomacy_relations)' in pass50_target_selection
    and 'continue' in pass50_target_selection,
    "AI target selection skips enemy settlements that belong to another active siege front")
check('player_cities[city_index], DiplomacyCatalog.PLAYER_ID, kingdom_id' in pass50_existing_target
    and '_is_city_sieged_by_other(city_value, target_id, kingdom_id, kingdoms, diplomacy_relations)' in pass50_existing_target,
    "locked player and AI city targets are revalidated against live siege ownership before retention")
check('StrategicAI.select_war_target(kingdom, kingdoms, diplomacy_relations, player_cell, player_city_cells, player_cities)' in pass50_kingdom_ai_text
    and 'StrategicAI.resolve_existing_war_target(kingdom, kingdoms, diplomacy_relations, player_cell, player_city_cells, player_cities)' in pass50_kingdom_ai_text,
    "live army movement passes current player settlements into both fresh and retained war-target planning")
check(all(token in pass50_siege_advance for token in [
    'StrategicAI._is_city_sieged_by_other(', 'if not existing_owner_is_active:',
    'city["siege_state"] = {}', 'defender_cities[city_index] = city',
]), "orphaned siege markers are cleared before a replacement front advances while active foreign siege state is preserved")
check(pass50_contention_test_path.is_file() and all(token in pass50_contention_test_text for token in [
    'a locked target is released', "the second attacker selects the defender's unbesieged city",
    'the army that owns the siege retains its original city target',
    'an abandoned siege marker does not reserve the city',
    'an empty siege army does not keep a city reserved',
    'a non-empty but combat-exhausted siege army does not reserve the city',
    "AI attacking the player selects the player's unbesieged city as a separate front",
    'an active foreign besieger still blocks takeover',
    'a new attacker can immediately establish a siege',
]), "Pass50 regression test covers retargeting on AI and player fronts, active ownership, abandoned/defeated siege cleanup and immediate replacement siege")

# Pass51: player-led siege load normalization must follow the exact saved army ID.
pass51_kingdom_ai_text = (ROOT / "scripts/kingdom_ai.gd").read_text(encoding="utf-8")
pass51_campaign_state_text = (ROOT / "scripts/campaign_state.gd").read_text(encoding="utf-8")
pass51_reference_test_path = ROOT / "tests/campaign_ai_kingdom_reference_normalization_smoke_test.gd"
pass51_reference_test_text = pass51_reference_test_path.read_text(encoding="utf-8") if pass51_reference_test_path.is_file() else ""
pass51_siege_normalizer = pass51_kingdom_ai_text.split("static func _normalize_loaded_city_siege_state(", 1)[1].split("static func normalize_loaded_kingdom_references(", 1)[0] if "static func _normalize_loaded_city_siege_state(" in pass51_kingdom_ai_text and "static func normalize_loaded_kingdom_references(" in pass51_kingdom_ai_text else ""
pass51_campaign_load_block = pass51_campaign_state_text.split("player_armies = _read_player_armies(data.get(\"player_armies\", []), legacy_primary_army)", 1)[1].split("# Generated neutral points", 1)[0] if "player_armies = _read_player_armies(data.get(\"player_armies\", []), legacy_primary_army)" in pass51_campaign_state_text else ""
check("player_armies: Array[Dictionary] = []" in pass51_kingdom_ai_text
    and "requested_player_army_id" in pass51_siege_normalizer
    and "str(player_army_value.get(\"id\", \"\")).strip_edges() != requested_player_army_id" in pass51_siege_normalizer
    and "CitySiegeCatalog.get_force_strength(units_value) <= 0.0" in pass51_siege_normalizer,
    "player siege normalization resolves the exact saved besieger ID and requires a surviving force")
check("resolved_player_army_cell" in pass51_siege_normalizer
    and "World.is_inside_world(resolved_player_army_cell)" in pass51_siege_normalizer
    and "World.hex_distance(resolved_player_army_cell, player_siege_city_cell) > 1" in pass51_siege_normalizer,
    "player siege load validation uses the recorded besieger position rather than the selected army position")
check("player_armies" in pass51_campaign_load_block
    and "normalize_loaded_kingdom_references(" in pass51_campaign_load_block
    and "\n\t\tplayer_armies,\n\t\tturn_number\n\t)" in pass51_campaign_load_block,
    "CampaignState passes the loaded multi-army roster and current turn into kingdom-reference normalization")
check(pass51_reference_test_path.is_file() and all(token in pass51_reference_test_text for token in [
    "a saved player siege remains bound to its adjacent army when another army is selected",
    "a player siege is cleared when its explicitly identified army is absent from the saved roster",
    "a player siege is cleared when its saved besieger has no surviving units",
    "real campaign load preserves the siege army and progress when the different primary army is selected",
    "real campaign load keeps the selected army separate from the army maintaining the siege",
]), "Pass51 regression covers selected-army mismatch, missing/depleted besieger and real multi-army campaign loading")

print(f"\nStatic QA: {checks - len(failures)}/{checks} checks passed")
if failures:
    print("Failures:")
    for failure in failures:
        print(" - " + failure)
    sys.exit(1)
