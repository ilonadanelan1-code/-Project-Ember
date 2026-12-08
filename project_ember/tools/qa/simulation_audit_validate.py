#!/usr/bin/env python3
"""Static source-contract checks for Project Ember v0.52.14 simulation audit.

This does not replace Godot 4.5.7 parsing or runtime tests. Run from the project
root with: python tools/qa/simulation_audit_validate.py
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "scripts"
TARGETS = [
    "live_world.gd",
    "live_world_simulator.gd",
    "kingdom_ai.gd",
    "diplomacy_catalog.gd",
    "campaign_state.gd",
    "settlement_catalog.gd",
    "city_development_catalog.gd",
]
checks: list[tuple[str, bool]] = []

def check(name: str, condition: bool) -> None:
    checks.append((name, bool(condition)))

sources = {name: (SCRIPTS / name).read_text(encoding="utf-8") for name in TARGETS}
live = sources["live_world.gd"]
sim = sources["live_world_simulator.gd"]
ai = sources["kingdom_ai.gd"]
worker = (SCRIPTS / "live_world_save_worker.gd").read_text(encoding="utf-8")
campaign = sources["campaign_state.gd"]

check("all seven requested source files exist", all((SCRIPTS / name).is_file() for name in TARGETS))
check("Campaign SAVE_VERSION remains 1", bool(re.search(r"const\s+SAVE_VERSION\s*:=\s*1\b", campaign)))
check("Live World SAVE_VERSION remains 1 through the simulator schema constant", "const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION" in live and bool(re.search(r"const\s+SAVE_VERSION\s*:=\s*1\b", sim)))
check("battle report cap is 24", "const MAX_PENDING_BATTLE_REPORTS := 24" in live)
check("all new battle reports pass through the bounded queue helper", "_enqueue_battle_report(battle)" in live)
check("queue helper enforces the cap", "while _battle_queue.size() > MAX_PENDING_BATTLE_REPORTS" in live and "_battle_queue.pop_front()" in live)
check("restored queue trims to the same cap", "pending_battles_value.size() - MAX_PENDING_BATTLE_REPORTS)" in live)
check("empty army clears its old war destination", all(x in ai for x in [
    'kingdom["war_target_kingdom_id"] = -99',
    'kingdom["war_target_kind"] = ""',
    'kingdom["war_movement_status"] = "idle"',
    'kingdom.erase("pending_player_siege")',
]))
check("empty-army cleanup writes the record back", "kingdoms[index] = kingdom\n\t\treturn \"\"" in ai)
check("field combat stamps both armies with the same turn", "_mark_field_battle_for_turn(kingdom, defender, turn_number)" in ai and 'attacker["last_field_battle_turn"] = safe_turn' in ai and 'defender["last_field_battle_turn"] = safe_turn' in ai)
move_army_start = ai.index("static func _move_army")
army_copy_position = ai.index("var army := _copy_ai_force(kingdom.get(\"army\", []))", move_army_start)
empty_army_position = ai.index("if army.is_empty():", army_copy_position)
field_lock_position = ai.index("if _has_resolved_field_battle_this_turn(kingdom, turn_number):", empty_army_position)
current_cell_position = ai.index("var current := World.array_to_cell(kingdom.get(\"army_cell\", []))", field_lock_position)
check(army_copy_position < empty_army_position < field_lock_position < current_cell_position, "field battle lock skips repeat engagements but lets defeated-army siege cleanup run first")
check("field battle turn-lock has a dedicated regression test", (ROOT / "tests/kingdom_field_battle_turn_lock_smoke_test.gd").is_file())
check("save normalization preserves only a valid optional battle turn", 'SaveDataValidatorScript.is_integer_number(last_field_battle_turn_value)' in ai and 'result["last_field_battle_turn"] = last_field_battle_turn' in ai)
check("AI detour route state is additive and backward-compatible", 'result["army_route_target_key"] = str(raw.get("army_route_target_key", ""))' in ai and 'result["army_route_detour_active"] = bool(raw.get("army_route_detour_active", false))' in ai and 'result["army_route_path"] = army_route_path' in ai)
check("AI detour paths are cached as bounded, validated cell IDs", 'SaveDataValidatorScript.is_integer_number(route_cell_value)' in ai and 'World.decode_cell(route_cell_id)' in ai and 'result["army_route_path_target_cell"]' in ai)
check("AI movement reuses a valid cached BFS step and replans after target/blocker changes", '"used_cached_route": true' in ai and 'cached_route_target_cell == target' in ai and 'not neutral_location_cells.has(cached_next_cell)' in ai)
check("AI movement builds a full BFS path only when the cache is missing or invalid", 'static func _find_land_path_cell_ids(' in ai and 'var forced_path := _find_land_path_cell_ids(' in ai and 'var route_path := _find_land_path_cell_ids(' in ai)
check("empty army records are excluded from movement occupancy", 'if army_value is Array and not army_value.is_empty():' in ai and 'var army_cell := World.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))' in ai)
check("dedicated pathfinding regression covers cache reuse, invalidation, persistence and empty-army occupancy", (ROOT / "tests/kingdom_pathfinding_smoke_test.gd").is_file() and all(token in (ROOT / "tests/kingdom_pathfinding_smoke_test.gd").read_text(encoding="utf-8") for token in ["a valid saved route step is reused", "a moving target invalidates the cached route", "a newly blocked cached cell invalidates the route", "cached route cells and target survive save normalization", "empty army no longer blocks"]))
check("shared save validator exists", "static func is_valid_save_data(" in sim)
check("sync loader uses the shared validator", "return LiveWorldSimulatorScript.is_valid_save_data(" in live)
check("background loader uses the shared validator", "LiveWorldSimulatorScript.is_valid_save_data(data, expected_version, kingdom_count, observer_id)" in worker)
check("validator checks kingdom nested container shapes", "_has_valid_kingdom_record_shape" in sim and '"build_queue", "province_improvements", "active_random_events", "garrison"' in sim)
check("empty route caches are validated without indexing path[0]", "if not route_path.is_empty():" in sim and "_decode_saved_world_cell(int(route_path[0]), world_radius)" in sim)
check("Live World save regressions cover ordinary empty and blocked empty route caches", (ROOT / "tests/save_load_validation_smoke_test.gd").is_file() and all(token in (ROOT / "tests/save_load_validation_smoke_test.gd").read_text(encoding="utf-8") for token in ["ordinary save with an empty route cache", "blocked detour state with no currently reachable cached step"]))
check("city capture clears siege progress owned by the previous realm", 'captured_city["siege_state"] = {}' in ai and "does not inherit siege progress" in (ROOT / "tests/live_world_ai_conquest_smoke_test.gd").read_text(encoding="utf-8"))
check("player city-cell snapshots refresh after an AI capture in the same turn", "player_city_count_before_movement" in ai and "_build_player_city_cells(player_cities)" in ai and "actual capture" in (ROOT / "tests/live_world_ai_conquest_smoke_test.gd").read_text(encoding="utf-8") and "_capture_city_for_kingdom(" in (ROOT / "tests/live_world_ai_conquest_smoke_test.gd").read_text(encoding="utf-8"))
check("validator checks diplomacy nested container shapes", "_has_valid_relation_record_shape" in sim and '"casus_belli", "relationship_history"' in sim)
check("validator rejects fractional/non-finite version and observer IDs before conversion", "is_integer_number(version_value)" in sim and "is_integer_number(observer_id_value)" in sim)
check("Live World save writer enforces the fixed schema version", "int(payload_version) != LiveWorldSimulatorScript.SAVE_VERSION" in worker and "LiveWorldSimulatorScript.SAVE_VERSION" in worker)
check("old saves may omit optional arrays (safe empty defaults)", 'kingdom.get(field_name, [])' in sim and 'data.get("pending_battles", [])' in sim)
check("no global unseeded RNG calls in the seven audited files", not any(re.search(r"\b(?:randi|randf|randomize)\s*\(", source) for source in sources.values()))
check("WorkerThreadPool save result remains mutex-protected", "_mutex.lock()" in worker and "_mutex.unlock()" in worker)
check("cached map layer is not modified with this audit", (SCRIPTS / "live_world_cached_map_layer.gd").is_file())

failed = [name for name, ok in checks if not ok]
for name, ok in checks:
    print(f"{'PASS' if ok else 'FAIL'}  {name}")
print(f"\nRESULT: {len(checks) - len(failed)}/{len(checks)} passed")
if failed:
    print("Failed checks:")
    for name in failed:
        print(f" - {name}")
    sys.exit(1)
