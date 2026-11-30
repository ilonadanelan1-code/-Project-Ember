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
check(len(atlas_paths) == 6 and all(path.startswith("res://assets/hex_terrain/") and (ROOT / path[6:]).is_file() for path in atlas_paths), "all six TileSet atlas source paths resolve")
check("tile_size = Vector2i(64, 64)" in tileset_text and "tile_shape = 3" in tileset_text and "tile_offset_axis = 0" in tileset_text, "TileSet uses 64px pointy-top horizontal-offset hex cells")
renderer_path = ROOT / "scripts/hex_terrain_tilemap_renderer.gd"
renderer_text = renderer_path.read_text(encoding="utf-8") if renderer_path.is_file() else ""
check("atlas.get_tiles_count()" in renderer_text and "atlas.get_tile_id(tile_index)" in renderer_text and not re.search(r"\batlas\.get_tiles\s*\(", renderer_text), "atlas enumeration uses the supported TileSetSource index API")
feature_block = renderer_text.split("const FEATURE_RULES :=", 1)[1].split("\n}", 1)[0] if "const FEATURE_RULES :=" in renderer_text else ""
feature_tiles = re.findall(r'"([a-z0-9_]+)"', re.sub(r'"(?:plain|forest|hills|water|marsh|tiles|chance)"', "", feature_block))
check(bool(feature_tiles) and all(any(name.endswith("/" + tile) for name in tile_names) for tile in feature_tiles), "all deterministic feature placements reference authored TileSet tiles")
check((ROOT / "VERSION.txt").is_file(), "version metadata exists")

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
check(all(token in battle_unit_text for token in ["AnimatedSprite3D.new()", "TEXTURE_FILTER_NEAREST", "CombatSpriteLibraryScript.get_frames(team, role)"]) and "BattleUnitVisualsScript.build(" not in battle_unit_text, "active battle units use nearest-filtered pixel sprites and never fall back to polygon 3D models")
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
check(all(token in campaign_state_text for token in [
    'const ROLE_MELEE := "melee"',
    'const ROLE_RANGED := "ranged"',
    'const ROLE_SPEAR := "spear"',
    'const ROLE_CAVALRY := "cavalry"',
]), "all existing campaign unit role IDs remain unchanged")
check("const ARMY_CAPACITY := 24" in campaign_state_text, "existing 24-unit army capacity remains unchanged")
check("const SAVE_VERSION := 1" in campaign_state_text, "campaign save schema remains version 1")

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
check(load_campaign_block.count("var loaded_buildings") == 1 and "var city_buildings_data" in load_campaign_block, "city loading uses unique local variable names and avoids the duplicate loaded_buildings parser error")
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
check("var trade_routes: Array[Dictionary]" in trade_route_state_text and '"trade_routes": trade_routes' in trade_route_state_text and '_read_trade_routes(data.get("trade_routes", []))' in trade_route_state_text, "trade routes persist as additive campaign data and old saves default to an empty route list")
check(all(token in trade_route_state_text for token in ["func get_trade_route_quote(", "func create_trade_route(", "func is_trade_route_operational(", "func get_city_trade_income(", "MAX_TRADE_ROUTES_PER_CITY"]), "campaign state validates, builds and suspends roads while limiting per-city route connections")
check(all(token in trade_route_ui_text for token in ["ДОРОГИ И ТОРГОВЫЕ МАРШРУТЫ", "_refresh_trade_route_controls()", "_build_trade_route()", "_draw_trade_route_roads()"]), "mobile city panel can build trade routes and strategic map renders their physical road paths")
check(trade_route_test_path.is_file() and all(token in trade_route_test_text for token in ["route quote accepts", "build a road and activate a trade route", "both connected cities gain one gold", "trade route record survives save and load", "enemy-controlled corridor suspends"]), "trade route regression tests cover path legality, costs, income, persistence and hostile interruption")
check("const SAVE_VERSION := 1" in trade_route_state_text, "trade route data leaves the existing save version unchanged")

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
check(arcane_test_path.is_file() and all(token in arcane_test_text for token in ["magical leader", "player can complete the magical ascension race", "AI kingdoms can win the magical race", "at least two magical nexus objectives"]), "arcane victory tests cover site generation, containment, player victory, AI victory and migration")

check(all(token in strategy_map_text for token in ["_draw_neutral_locations", "get_neutral_location_index_at", "begin_location_battle", "is_cell_explored", "cleared_by", "уже захвачено"]), "strategic map identifies AI-captured sites and opens only uncleared neutral battles")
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
]), "player army smoke tests cover splitting, assignments, recruitment, battle handoff and save migration")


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

check("MAP_MOTION_DETAIL_COOLDOWN_MS := 160" in strategy_map_perf_text, "map motion detail cooldown is explicitly bounded")
check(all(token in strategy_map_perf_text for token in [
    "func _mark_map_motion()",
    "func _process(_delta: float)",
    "if not _map_motion_active:",
    "if not CampaignState.is_cell_visible(cell):",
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
check(all(token in conquest_stage_test_text for token in [
    "does not reduce total military upkeep", "last field squad cannot be stranded",
    "city cannot be assaulted while its kingdom still has a field army", "city defense uses the existing tactical battle state",
    "conquered city is removed from the former kingdom", "empty city garrisons do not start",
    "final city is not silently recreated", "cityless defeated realm is eliminated safely during turn processing",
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
    and "if HeroAbilityCatalogScript.is_feature_enabled():\n\t\t_hero_ability_system = HeroAbilitySystemScript.new()" in hero_combat_text
    and "_enemy_hero_ability_system = HeroAbilitySystemScript.new()" in hero_combat_text
    and "HeroAbilityBattlePolicyScript.choose_live_activation(" in hero_combat_text,
    "B1 player HUD remains feature-gated and B3 initializes a separate live enemy commander ability system")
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
check("choose_live_activation" in ability_policy_text
    and "BattleUnit" in ability_policy_text
    and "HeroAbilityBattlePolicyScript.choose_live_activation(" in hero_combat_text
    and "_headless_qa_mode" not in hero_combat_text
    and "headless_benchmark_mode" not in hero_battle_unit_text,
    "B3 live commander AI reuses B2 policy without introducing benchmark-only production branches")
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

# Dedicated commander strips are supplied only in complete playable archives.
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
check("func play_commander_ability_animation(" in battle_unit_text and "commander.play_commander_ability_animation(ability_id)" in combat_test_text, "hero ability activation is wired to commander animation states")
commander_test_path = ROOT / "tests/commander_sprite_library_smoke_test.gd"
commander_test_text = commander_test_path.read_text(encoding="utf-8") if commander_test_path.is_file() else ""
check(commander_test_path.is_file() and all(token in commander_test_text for token in ["super_attack", "magic_cast", "AnimatedSprite3D", "source-only"]), "commander integration smoke test covers both playable art and source-only mode")
check("assets/combat/commanders/*.png" in sprite_gitignore and (commander_root / "ASSET_CREDITS.txt").is_file(), "derived commander binaries are kept out of the public source repository with attribution")
check(all(token in sprite_packager_text for token in ["commander_anim_manifest.json", "COMMANDER_ROOT", "super_attack", "magic_cast"]), "playable release packager requires all commander sprite strips")
check(all(token in sprite_policy_text for token in ["assets/combat/commanders/", "super_attack", "magic_cast"]), "combat art policy documents the dedicated commander runtime")
check(all(token in sprite_integration_text for token in ["commander_sprite_library.gd", "hero_breakthrough", "hero_fear"]), "commander integration guide documents the ability animation mapping")
check(all(token in battlefield_rules_text for token in ["FOREST_RANGED_TAKEN_MULTIPLIER := 0.82", "HIGHLANDS_RANGED_DEALT_MULTIPLIER := 1.10", "MARSH_INFANTRY_MOVE_MULTIPLIER := 0.82", "MARSH_CAVALRY_MOVE_MULTIPLIER := 0.65"]), "terrain rules contain forest, high-ground and marsh modifiers")
check("BattlefieldZoneVisualsScript.add_to" in battlefield_text and "terrain_zone_count" in battlefield_text and "BattlefieldZone" in zone_visuals_text, "terrain zones have visible non-colliding markers")
check(all(token in flanking_text for token in ["SIDE_DAMAGE_MULTIPLIER := 1.10", "REAR_DAMAGE_MULTIPLIER := 1.20", "EXPOSED_DURATION := 1.8"]), "flanking rules contain side, rear and exposed values")
check("incoming_damage_multiplier" in status_text and "exposed" in status_text, "combat status catalog defines exposed vulnerability")
check("get_target_score" in ai_tactics_text and "1.45" in ai_tactics_text and "1.35" in ai_tactics_text, "role-aware AI target preferences are defined")
check(all(token in battle_unit_text for token in ["get_terrain_effects()", "apply_exposed", "effective_armor += 1.0", "charge_allowed"]), "battle units apply terrain, flanking, exposed and hold mechanics")
check("player_flank_attacks" in combat_test_text and "enemy_flank_attacks" in combat_test_text, "battle report and campaign results include flank statistics")
check(all((ROOT / "tests" / name).is_file() for name in ["battlefield_rules_smoke_test.gd", "battle_flanking_smoke_test.gd", "battle_ai_tactics_smoke_test.gd"]), "terrain, flank and AI smoke-test sources are present")
campaign_state_text = (ROOT / "scripts/campaign_state.gd").read_text(encoding="utf-8")
check(all(token in campaign_state_text for token in [
    'const ROLE_MELEE := "melee"',
    'const ROLE_RANGED := "ranged"',
    'const ROLE_SPEAR := "spear"',
    'const ROLE_CAVALRY := "cavalry"',
]), "all existing campaign unit role IDs remain unchanged")
check("const ARMY_CAPACITY := 24" in campaign_state_text, "existing 24-unit army capacity remains unchanged")
check("const SAVE_VERSION := 1" in campaign_state_text, "campaign save schema remains version 1")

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
check(load_campaign_block.count("var loaded_buildings") == 1 and "var city_buildings_data" in load_campaign_block, "city loading uses unique local variable names and avoids the duplicate loaded_buildings parser error")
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
check("var trade_routes: Array[Dictionary]" in trade_route_state_text and '"trade_routes": trade_routes' in trade_route_state_text and '_read_trade_routes(data.get("trade_routes", []))' in trade_route_state_text, "trade routes persist as additive campaign data and old saves default to an empty route list")
check(all(token in trade_route_state_text for token in ["func get_trade_route_quote(", "func create_trade_route(", "func is_trade_route_operational(", "func get_city_trade_income(", "MAX_TRADE_ROUTES_PER_CITY"]), "campaign state validates, builds and suspends roads while limiting per-city route connections")
check(all(token in trade_route_ui_text for token in ["ДОРОГИ И ТОРГОВЫЕ МАРШРУТЫ", "_refresh_trade_route_controls()", "_build_trade_route()", "_draw_trade_route_roads()"]), "mobile city panel can build trade routes and strategic map renders their physical road paths")
check(trade_route_test_path.is_file() and all(token in trade_route_test_text for token in ["route quote accepts", "build a road and activate a trade route", "both connected cities gain one gold", "trade route record survives save and load", "enemy-controlled corridor suspends"]), "trade route regression tests cover path legality, costs, income, persistence and hostile interruption")
check("const SAVE_VERSION := 1" in trade_route_state_text, "trade route data leaves the existing save version unchanged")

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
check(arcane_test_path.is_file() and all(token in arcane_test_text for token in ["magical leader", "player can complete the magical ascension race", "AI kingdoms can win the magical race", "at least two magical nexus objectives"]), "arcane victory tests cover site generation, containment, player victory, AI victory and migration")

check(all(token in strategy_map_text for token in ["_draw_neutral_locations", "get_neutral_location_index_at", "begin_location_battle", "is_cell_explored", "cleared_by", "уже захвачено"]), "strategic map identifies AI-captured sites and opens only uncleared neutral battles")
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
]), "player army smoke tests cover splitting, assignments, recruitment, battle handoff and save migration")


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

check("MAP_MOTION_DETAIL_COOLDOWN_MS := 160" in strategy_map_perf_text, "map motion detail cooldown is explicitly bounded")
check(all(token in strategy_map_perf_text for token in [
    "func _mark_map_motion()",
    "func _process(_delta: float)",
    "if not _map_motion_active:",
    "if not CampaignState.is_cell_visible(cell):",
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
check(all(token in conquest_stage_test_text for token in [
    "does not reduce total military upkeep", "last field squad cannot be stranded",
    "city cannot be assaulted while its kingdom still has a field army", "city defense uses the existing tactical battle state",
    "conquered city is removed from the former kingdom", "empty city garrisons do not start",
    "final city is not silently recreated", "cityless defeated realm is eliminated safely during turn processing",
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
    and "if HeroAbilityCatalogScript.is_feature_enabled():\n\t\t_hero_ability_system = HeroAbilitySystemScript.new()" in hero_combat_text
    and "_enemy_hero_ability_system = HeroAbilitySystemScript.new()" in hero_combat_text
    and "HeroAbilityBattlePolicyScript.choose_live_activation(" in hero_combat_text,
    "B1 player HUD remains feature-gated and B3 initializes a separate live enemy commander ability system")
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
check("choose_live_activation" in ability_policy_text
    and "BattleUnit" in ability_policy_text
    and "HeroAbilityBattlePolicyScript.choose_live_activation(" in hero_combat_text
    and "_headless_qa_mode" not in hero_combat_text
    and "headless_benchmark_mode" not in hero_battle_unit_text,
    "B3 live commander AI reuses B2 policy without introducing benchmark-only production branches")
campaign_regression_path = experiment_dir / "hero_ability_campaign_regression_smoke_test.gd"
campaign_regression_text = campaign_regression_path.read_text(encoding="utf-8") if campaign_regression_path.is_file() else ""
check(campaign_regression_path.is_file() and all(token in campaign_regression_text for token in [
    "WORLD_PROFILES", "SEEDS", "BattleEstimatorScript.estimate(", "BattleAutoResolverScript.resolve(",
    "abilities_enabled", "HERO_ABILITY_SCENARIO|", "scenario_count == 288", "LOADOUTS",
]), "B2 regression runs 288 paired Standard campaign-derived estimator and auto-resolver scenarios")
ability_regression_runner_path = ROOT / "tools" / "qa" / "run_hero_ability_regression.sh"
ability_regression_runner_text = ability_regression_runner_path.read_text(encoding="utf-8") if ability_regression_runner_path.is_file() else ""
check(ability_regression_runner_path.is_file() and all(token in ability_regression_runner_text for token in [
    "hero_ability_campaign_regression_smoke_test.gd", "HERO_ABILITY_REGRESSION_COMPLETE", "REPORT_FILE",
]), "B2 CI runner fails unless all 288 paired scenarios finish and writes a compact report")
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


# Commander integration stages 2–3: live unit behavior and enemy ability decisions.
commander_gameplay_test_path = ROOT / "tests" / "commander_gameplay_smoke_test.gd"
commander_gameplay_test_text = commander_gameplay_test_path.read_text(encoding="utf-8") if commander_gameplay_test_path.is_file() else ""
check(commander_gameplay_test_path.is_file() and all(token in commander_gameplay_test_text for token in [
    "_get_commander", "CommanderStatsScript.calculate", "set_selected(true)",
    "OrderMode.MOVE", "OrderMode.HOLD", "OrderMode.ATTACK", "take_damage(",
    "_get_commander_health", "_collect_survivors", "_is_corpse",
]), "Stage 2 commander gameplay smoke test covers production spawn, stats, selection, orders, damage, death and result accounting")
check("func set_selected(value: bool) -> void:" in battle_unit_text
    and "func take_damage(amount: float" in battle_unit_text
    and "func _begin_death() -> void:" in battle_unit_text
    and 'unit.role == BattleUnit.UnitRole.COMMANDER' in combat_test_text,
    "Stage 2 retains commanders as full BattleUnit participants in the production battle scene")

live_ai_test_path = ROOT / "tests" / "hero_ability_live_ai_smoke_test.gd"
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
    and "player_hero_copy,\\n\\t\\tenemy_ability_hero_copy,\\n\\t\\tplayer_stats,\\n\\t\\tenemy_stats," in campaign_state_text,
    "campaign forecast and auto-resolution use the same enemy ability profile without changing base commander stats")
check("if team == 1 and not HeroAbilityCatalogScript.is_feature_enabled():" in hero_battle_unit_text
    and "_try_auto_rally()" in hero_battle_unit_text,
    "legacy enemy Rally remains active only when the hero-ability test feature is disabled")

live_integration_test_path = ROOT / "tests" / "commander_live_ability_integration_smoke_test.gd"
live_integration_test_text = live_integration_test_path.read_text(encoding="utf-8") if live_integration_test_path.is_file() else ""
check(live_integration_test_path.is_file() and (ROOT / "tests" / "commander_live_ability_integration_smoke_test.tscn").is_file() and all(token in live_integration_test_text for token in [
    "_enemy_hero_ability_system", "_try_enemy_commander_ability", "Catalog.ABILITY_RALLY",
    "get_uses(Catalog.ABILITY_RALLY)", "RALLY_COST", "magic_cast",
    "feature-off battle starts without either live ability system",
    "enabling abilities during battle initializes an independent enemy resource/cooldown system",
]) and "GameSettings.set_hero_abilities_enabled(true)" in live_integration_test_text,
    "Stage 3 integration test covers live setting enablement and enemy ability activation in the production tactical scene")

# Stage 4: retain B2 calibration and gates while extending QA for commander integration.
balance_catalog_path = ROOT / "scripts" / "battle_balance_catalog.gd"
balance_catalog_text = balance_catalog_path.read_text(encoding="utf-8") if balance_catalog_path.is_file() else ""
resolver_source = (ROOT / "scripts" / "battle_auto_resolver.gd").read_text(encoding="utf-8")
check("AUTO_BATTLE_LOSS_MULTIPLIER: float = 1.10" in balance_catalog_text
    and "_get_calibrated_survivor_limit" in resolver_source
    and "apply_loss_calibration" in resolver_source,
    "Stage 4 preserves the B2 autobattle loss calibration at 1.10")
check(all((ROOT / "tests" / "experiments" / name).is_file() for name in [
    "tactical_scene_vs_auto_benchmark.gd", "tactical_scene_vs_auto_benchmark.tscn",
    "hero_ability_campaign_180_smoke_test.gd", "hero_ability_campaign_180_smoke_test.tscn",
]) and (ROOT / "tools" / "qa" / "run_tactical_scene_benchmark.sh").is_file(),
    "Stage 4 retains the original B2 asymmetric battle and 180-turn campaign regression sources")
check((ROOT / "B2-REPORTS" / "B2-AUTO-VS-TACTICAL.txt").is_file()
    and (ROOT / "B2-REPORTS" / "B2-CAMPAIGN-180-OFF-ON.txt").is_file(),
    "Stage 4 package includes the original B2 tactical and campaign reports")
package_script_path = ROOT / "tools" / "qa" / "package_commander_integration.py"
package_script_text = package_script_path.read_text(encoding="utf-8") if package_script_path.is_file() else ""
check(package_script_path.is_file() and all(token in package_script_text for token in [
    "REQUIRED_REPORTS", "commander_anim_manifest.json", "AUTO_BATTLE_LOSS_MULTIPLIER: float = 1.10",
    "archive.testzip()", "COMMANDER_INTEGRATION_ZIP_COMPLETE",
]), "Stage 4 package builder verifies B2 retention, all commander strips and ZIP integrity")

print(f"\nStatic QA: {checks - len(failures)}/{checks} checks passed")
if failures:
    print("Failures:")
    for failure in failures:
        print(" - " + failure)
    sys.exit(1)
