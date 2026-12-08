#!/usr/bin/env python3
"""Static source-contract checks for Project Ember v0.52.18 persistence audit."""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "scripts"
TESTS = ROOT / "tests"
checks: list[tuple[str, bool]] = []


def check(name: str, condition: bool) -> None:
    checks.append((name, bool(condition)))


campaign = (SCRIPTS / "campaign_state.gd").read_text(encoding="utf-8")
live_world = (ROOT / "scripts/live_world.gd").read_text(encoding="utf-8")
simulator = (SCRIPTS / "live_world_simulator.gd").read_text(encoding="utf-8")
worker = (SCRIPTS / "live_world_save_worker.gd").read_text(encoding="utf-8")
validator_path = SCRIPTS / "save_data_validator.gd"
validator = validator_path.read_text(encoding="utf-8")
unit_catalog = (SCRIPTS / "unit_catalog.gd").read_text(encoding="utf-8")
map_catalog_path = SCRIPTS / "map_geometry_catalog.gd"
map_catalog = map_catalog_path.read_text(encoding="utf-8")

check("shared save validator exists and has no scene/autoload dependency", validator_path.is_file() and all(token not in validator for token in ("SceneTree", "get_tree()", "RenderingServer", "WorkerThreadPool")))
check("JSON recursion has depth and total-value caps", "MAX_TREE_DEPTH := 64" in validator and "MAX_TREE_VALUES := 500000" in validator)
check("JSON recursion rejects non-finite floats", "TYPE_FLOAT" in validator and "is_finite(float(value))" in validator)
check("JSON recursion rejects non-string dictionary keys and unsupported variants", "typeof(key) != TYPE_STRING" in validator and "_:\n\t\t\treturn false" in validator)
check("numeric validation distinguishes integer-valued finite numbers", "static func is_finite_number" in validator and "static func is_integer_number" in validator)
turn_validation_test = (TESTS / "save_load_validation_smoke_test.gd").read_text(encoding="utf-8")
check("Campaign and Live World bound saved turns, accept the inclusive limit and guard advancement", "MAX_SUPPORTED_TURN_NUMBER := 100000000" in validator and "SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER" in campaign and "SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER" in simulator and all(token in turn_validation_test for token in ("campaign rejects turn numbers above the supported range", "campaign accepts the inclusive maximum supported turn number", "Live World rejects turn numbers above the supported range", "Live World accepts the inclusive maximum supported turn number", "campaign turn advancement stops before exceeding", "Live World worker refuses to simulate beyond")))
check("cell validation rejects invalid/non-integral/out-of-range coordinates", "static func is_valid_cell_array" in validator and "MAX_COORDINATE_ABS" in validator)
check("optional missing fields remain permitted while present wrong types are rejected", "if data.has(field_name) and not data[field_name] is Array" in validator and "if data.has(field_name) and not data[field_name] is Dictionary" in validator)

save_block = campaign.split("var save_data := {", 1)[1].split("\n\t}", 1)[0]
save_keys = set(re.findall(r'^\s*"([^"]+)"\s*:', save_block, re.MULTILINE))
schema_fields: set[str] = set()
for field_name in ("SAVE_ARRAY_FIELDS", "SAVE_DICTIONARY_FIELDS", "SAVE_BOOLEAN_FIELDS", "SAVE_STRING_FIELDS", "SAVE_INTEGER_FIELDS"):
    match = re.search(r"const " + field_name + r".*?=\s*\[(.*?)\n\]", campaign, re.DOTALL)
    if match:
        schema_fields.update(re.findall(r'"([^"]+)"', match.group(1)))
schema_fields.update({"player_cell", "enemy_cell", "city_cell", "player_capital_cell", "settler_cell"})
check("every serialized campaign field has an explicit type family or coordinate validator", bool(save_keys) and save_keys == schema_fields)
check("Campaign validates record, string and integer array element types", all(token in campaign for token in ("SAVE_DICTIONARY_ARRAY_FIELDS", "SAVE_STRING_ARRAY_FIELDS", "SAVE_INTEGER_ARRAY_FIELDS", "is_dictionary_array", "is_string_array", "is_integer_number_array")))
check("campaign save validation rejects unknown campaign winner IDs without clamping them onto an AI realm", all(token in campaign for token in ('if data.has("campaign_winner_id"):', 'winner_id not in [-2, DiplomacyCatalogScript.PLAYER_ID]', 'campaign_winner_id = int(data.get("campaign_winner_id", -2))')))
check("campaign winner smoke tests cover invalid bounds, string coercion and both valid winner sentinels", all(token in turn_validation_test for token in ("campaign rejects winner IDs below the no-winner/player sentinels", "campaign rejects winner IDs at the exclusive kingdom-count boundary", "campaign rejects string winner IDs instead of coercing them", "campaign accepts the explicit player winner sentinel", "campaign accepts the final valid AI kingdom winner ID")))
check("campaign and Live World save versions remain 1", "const SAVE_VERSION := 1" in campaign and "const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION" in live_world and "const SAVE_VERSION := 1" in simulator)
check("Campaign validates raw save dictionaries before writing and after reading", "_is_valid_campaign_save_dictionary(save_data)" in campaign and "return data if _is_valid_campaign_save_dictionary(data) else {}" in campaign and "is_safe_json_tree(data)" in campaign)
check("campaign writer verifies the temporary file through the same reader", "_read_save_dictionary(SAVE_TEMP_PATH)" in campaign and "DirAccess.rename_absolute(temporary_absolute, main_absolute)" in campaign)
check("campaign writer keeps previous save as backup and has rollback path", "DirAccess.rename_absolute(main_absolute, backup_absolute)" in campaign and "DirAccess.rename_absolute(backup_absolute, main_absolute)" in campaign)
check("Campaign does not delete the only backup when primary is absent", campaign.index("if FileAccess.file_exists(SAVE_PATH):", campaign.index("var backup_absolute")) < campaign.index("if FileAccess.file_exists(SAVE_BACKUP_PATH):", campaign.index("var backup_absolute")))
check("campaign reader falls back to backup and preserves damaged primary", "_read_save_dictionary(SAVE_BACKUP_PATH)" in campaign and "_preserve_unreadable_save()" in campaign)
check("Live World schema validates nested containers, target ID ranges and integer history arrays", "_has_valid_relation_record_shape" in simulator and "_has_valid_kingdom_record_shape" in simulator and "DiplomacyCatalogScript.PLAYER_ID" in simulator and "is_integer_number_array(history_point.get(\"population\"" in simulator and "is_integer_number_array(history_point.get(\"cities\"" in simulator)
check("Live World validates optional cached army route types, bounds, map IDs and contiguous cells", '"army_route_path"' in simulator and "is_integer_number_array(route_path_value)" in simulator and "maximum_route_cells" in simulator and "_decode_saved_world_cell(int(route_cell_value), world_radius)" in simulator and "hex_distance(previous_route_cell, route_cell) != 1" in simulator and "hex_distance(saved_army_cell, first_cached_cell) != 1" in simulator)
check("Live World validates cached route target coordinates and linked state", '"army_route_path_target_cell"' in simulator and "is_valid_cell_array(route_target_cell_array)" in simulator and "route_target_cell_array.is_empty()" in simulator and "army_route_detour_active" in simulator)
check("Live World route-cache regression covers valid paths, invalid IDs, discontinuous paths and malformed targets", all(token in (ROOT / "tests/save_load_validation_smoke_test.gd").read_text(encoding="utf-8") for token in ["bounded, typed and contiguous cached army route", "encoded route cells outside the generated map", "first step that is not adjacent to the army", "non-adjacent cells in a cached army route", "malformed cached-route target coordinates", "wrong container type"]))
check("Live World writer enforces fixed SAVE_VERSION before serializing", "int(payload_version) != LiveWorldSimulatorScript.SAVE_VERSION" in worker and "LiveWorldSimulatorScript.SAVE_VERSION" in worker)
check("Live World writer validates original and parsed temporary snapshot", worker.count("LiveWorldSimulatorScript.is_valid_save_data(") >= 2)
normal_rotation = worker.split("if preserve_backup:", 1)[1].split("\n\telse:", 1)[1]
check("Live World preserves the only backup when primary is absent", "if FileAccess.file_exists(destination_path):" in normal_rotation and normal_rotation.index("if FileAccess.file_exists(destination_path):") < normal_rotation.index("if FileAccess.file_exists(backup_path):"))
check("Live World reader continues to try primary then backup", "var candidates := [primary_path, backup_path]" in worker and "loaded_from_backup" in worker)
check("campaign trade routes discard missing-city references", "from_id >= cities.size()" in campaign and "to_id >= cities.size()" in campaign)
check("campaign armies reassign missing hero references", "_get_hero_record(hero_id).is_empty()" in campaign and "assigned_heroes" in campaign)
check("pending diplomacy offers discard missing kingdom references", "offer_kingdom_id >= kingdoms.size()" in campaign)
check("AI normalizer clears out-of-range and non-integer campaign war targets and invalid siege city indices", "candidate_war_target_id < World.KINGDOM_COUNT" in (SCRIPTS / "kingdom_ai.gd").read_text(encoding="utf-8") and "SaveDataValidatorScript.is_integer_number(war_target_value)" in (SCRIPTS / "kingdom_ai.gd").read_text(encoding="utf-8") and "pending_player_siege" in (SCRIPTS / "kingdom_ai.gd").read_text(encoding="utf-8"))
check("campaign and Live World histories/queues remain bounded", "MAX_PENDING_OFFERS := 4" in (SCRIPTS / "diplomacy_catalog.gd").read_text(encoding="utf-8") and "MAX_EVENT_LINES := 42" in live_world and "MAX_KINGDOM_HISTORY_POINTS := 100" in live_world and "MAX_PENDING_BATTLE_REPORTS := 24" in live_world)
check("known campaign compatibility duplicates are retained in schema", all(key in save_keys for key in ("player_units", "player_armies", "player_hero", "hero_roster", "city_name", "cities")))
check("role IDs are aliases to the single UnitCatalog source", all(f"const {key} := UNIT_CATALOG_SCRIPT.{key}" in campaign and f'const {key} := "{value}"' in unit_catalog for key, value in (("ROLE_MELEE", "melee"), ("ROLE_RANGED", "ranged"), ("ROLE_SPEAR", "spear"), ("ROLE_CAVALRY", "cavalry"))))
check("map geometry hex-size constant is shared while local API aliases remain", "const HEX_SIZE := 30.0" in map_catalog and "MapGeometryCatalogScript.HEX_SIZE" in (SCRIPTS / "strategy_map.gd").read_text(encoding="utf-8") and "MapGeometryCatalogScript.HEX_SIZE" in (SCRIPTS / "hex_map_batch_renderer.gd").read_text(encoding="utf-8") and "MapGeometryCatalogScript.HEX_SIZE" in (SCRIPTS / "hex_terrain_tilemap_renderer.gd").read_text(encoding="utf-8"))
check("save validation smoke test covers Campaign and Live World worker round-trips, defaults, corruption, references and NaN/Inf", all(token in (TESTS / "save_load_validation_smoke_test.gd").read_text(encoding="utf-8") for token in ("is_safe_json_tree", "_is_valid_campaign_save_dictionary", "non_finite_campaign", "broken_references", "is_valid_save_data", "write_save_snapshot", "read_save_snapshot", "invalid_live_kingdom_reference", "NAN", "INF", "tutorial_completed", "only backup", "lone backup", "invalid_nested_array", "invalid_building_id_array", "invalid_explored_cells", "corrupt Live World primary", "loaded_from_backup", "explicit player kingdom sentinel")))
check("determinism smoke test runs the same seed for exactly one hundred turns twice", all(token in (TESTS / "campaign_determinism_100_turns_smoke_test.gd").read_text(encoding="utf-8") for token in ("TEST_SEED := 8675309", "TEST_TURNS := 100", "first_run == second_run")))
check("empty-world smoke test checks Live World, AI and empty city paths", all(token in (TESTS / "empty_world_simulation_smoke_test.gd").read_text(encoding="utf-8") for token in ("advance_turn", "process_turns", "_load_active_city")))
check("CLI runner uses an isolated temporary project/user-data directory before all four smoke tests", all(token in (ROOT / "tools/qa/run_persistence_smoke_tests.sh").read_text(encoding="utf-8") for token in ("mktemp -d", "TEMP_PROJECT", "XDG_DATA_HOME", "--editor --quit", "save_load_validation_smoke_test.gd", "campaign_determinism_100_turns_smoke_test.gd", "empty_world_simulation_smoke_test.gd", "atomic_save_smoke_test.gd")))
check("module split plan exists and keeps extraction outside this patch", (ROOT / "CODEBASE_SPLIT_PLAN_RU.md").is_file() and "НЕ ВЫПОЛНЕНО" in (ROOT / "CODEBASE_SPLIT_PLAN_RU.md").read_text(encoding="utf-8"))

failed = [name for name, ok in checks if not ok]
for name, ok in checks:
    print(f"{'PASS' if ok else 'FAIL'}: {name}")
print(f"\nPersistence/structure audit: {len(checks) - len(failed)}/{len(checks)} checks passed")
if failed:
    print("Failures:")
    for name in failed:
        print(f" - {name}")
    sys.exit(1)
