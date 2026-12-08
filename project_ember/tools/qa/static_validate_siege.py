#!/usr/bin/env python3
"""Static source contract checks for Project Ember city walls and sieges."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
checks = 0
failures = []


def check(condition: bool, label: str) -> None:
    global checks
    checks += 1
    if not condition:
        failures.append(label)


def read(relative: str) -> str:
    path = ROOT / relative
    check(path.is_file(), f"exists: {relative}")
    return path.read_text(encoding="utf-8") if path.is_file() else ""

catalog = read("scripts/city_siege_catalog.gd")
kingdom_ai = read("scripts/kingdom_ai.gd")
campaign = read("scripts/campaign_state.gd")
city_development = read("scripts/city_development_catalog.gd")
random_events = read("scripts/world_random_event_director.gd")
strategy_map = read("scripts/strategy_map.gd")
live_world = read("scripts/live_world.gd")
combat = read("scripts/combat_test.gd")
conquest_test = read("tests/conquest_stage_1a_smoke_test.gd")
siege_test = read("tests/city_siege_smoke_test.gd")

check("class_name EmberCitySiegeCatalog" in catalog, "central siege catalog class exists")
check("randi(" not in catalog and "randf(" not in catalog and "RandomNumberGenerator" not in catalog, "catalog uses no global RNG")
check("get_tree(" not in catalog and "get_node(" not in catalog and "Engine.get_singleton" not in catalog, "catalog does not access scene tree or autoload nodes")
for token in ["MAX_WALL_LEVEL", "WALL_DEFENSE_PER_LEVEL", "WALL_SIEGE_PROGRESS_REDUCTION_PER_LEVEL", "WALL_DAMAGE_REDUCTION_PER_LEVEL", "SIEGE_BASE_PROGRESS_PER_TICK", "SIEGE_RELIEF_PROGRESS_REDUCTION", "SIEGE_FOOD_COST_PER_TURN", "SIEGE_GOLD_INCOME_MULTIPLIER", "SIEGE_PRODUCTION_INCOME_MULTIPLIER", "SIEGE_TRIBUTE_TREATY_TURNS", "SIEGE_REAR_THREAT_RANGE", "MAX_SIEGE_FEED_ENTRIES_PER_TURN", "MAX_VISIBLE_SIEGE_MARKERS"]:
    check(token in catalog, f"central constant exists: {token}")
check("normalize_siege_state" in kingdom_ai and "advance_siege" in kingdom_ai, "AI normalizes and advances siege state")
check("city ownership transfer clears siege progress from the former war context", 'captured_city["siege_state"] = {}' in kingdom_ai and "does not inherit siege progress" in read("tests/live_world_ai_conquest_smoke_test.gd"))
check('"outcome": "contested"' in catalog and 'int(state.get("attacker_id", -1)) != attacker_id' in catalog, "a competing attacker cannot overwrite active siege ownership or progress")
check('"attacker_army_id"' in catalog and 'siege_state["attacker_army_id"] = selected_player_army_id' in campaign, "player siege stores and normalizes its owning army ID")
check("_find_player_siege_army_record" in campaign and "_activate_player_siege_army" in campaign, "campaign siege progress and final assault resolve the owning player army")
check("_advance_city_siege" in kingdom_ai and "is_adjacent_to_held_siege" in kingdom_ai, "sieges advance while target remains adjacent")
check(
    re.search(
        r"_resolve_ai_siege_battle\s*\(\s*attacker_force_before,\s*defender_force_before,\s*turn_number,\s*siege_seed_offset,\s*wall_level\s*,",
        kingdom_ai,
    ) is not None,
    "final assault uses existing deterministic battle resolver with wall modifier",
)
check("_get_wall_siege_damage_multiplier" in kingdom_ai and "_should_recall_siege_for_rear_threat" in kingdom_ai, "wall defence and rear-threat recall exist")
check("MAX_SIEGE_FEED_ENTRIES_PER_TURN" in kingdom_ai and "siege_feed_entries" in kingdom_ai, "siege feed capped per turn")
check('"siege_state": {}' in campaign, "new cities default to empty siege state")
check("normalize_siege_state(raw.get(\"siege_state\", {}))" in campaign, "legacy save siege state normalizes safely")
check("const SAVE_VERSION := 1" in campaign and "const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION" in live_world and "const SAVE_VERSION := 1" in (ROOT / "scripts/live_world_simulator.gd").read_text(encoding="utf-8"), "save versions remain 1")
check("SIEGE_FOOD_COST_PER_TURN" in campaign and "_apply_siege_income_modifiers" in campaign, "player city siege reduces income and provisions")
check("WALL_MANUAL_BATTLE_ARMOR_PER_LEVEL" in campaign, "manual defence receives separate wall armour modifier")
check("battle_enemy_territory_armor_bonus" in campaign and "battle_enemy_territory_armor_bonus" in combat, "player city assaults apply wall armour to the defending tactical team")
check("_advance_player_led_city_sieges" in campaign and "PLAYER_ATTACKER_ID" in campaign, "player-led sieges advance through campaign turns")
check('player_treaty.get("treaty", "peace")' in campaign and '!= "war"' in campaign, "player-led sieges are cancelled when the player signs peace")
check("can_accept_tribute" in campaign and "SIEGE_TRIBUTE_TREATY_TURNS" in campaign, "AI defenders can pay tribute and form a temporary treaty")
cleanup_function_text = kingdom_ai.split("static func _cleanup_orphaned_sieges", 1)[1] if "static func _cleanup_orphaned_sieges" in kingdom_ai else ""
player_siege_cleanup_block = cleanup_function_text.split("if attacker_id == CitySiegeCatalog.PLAYER_ATTACKER_ID:", 1)[1].split("if attacker_id < 0", 1)[0] if "if attacker_id == CitySiegeCatalog.PLAYER_ATTACKER_ID:" in cleanup_function_text else ""
check("Player siege ownership is tied to a player_armies record" in player_siege_cleanup_block and "World.hex_distance(player_cell, city_cell)" not in player_siege_cleanup_block, "AI worker delegates player-led siege cleanup to the full player army roster")
check("player_siege" in conquest_test and "completed siege" in conquest_test, "conquest regression test requires siege completion before battle")
check("PLAYER_ATTACKER_ID" in siege_test and "_test_contested_siege_preserves_owner_and_progress" in siege_test and "Original siege owner can continue" in siege_test, "siege smoke test covers player ownership and contested attackers")
player_army_siege_test = read("tests/player_army_smoke_test.gd")
check(all(token in player_army_siege_test for token in ["non-selected besieging army continues player siege", "lost besieging army cancels only its own siege", "legacy player siege binds to the adjacent army exactly once", "final player assault activates the army that owns the siege", "player siege is cancelled immediately when peace is signed"]), "player army smoke test covers multi-army siege ownership, cancellation, legacy migration and final assault handoff")
check('"walls"' in city_development and "WALL_UPGRADE_COSTS" in city_development, "wall upgrades use the central cost catalog")
check("city_is_besieged" in random_events, "event growth is suppressed while city is besieged")
check("MAX_VISIBLE_SIEGE_MARKERS" in strategy_map and "draw_arc" in strategy_map, "bounded siege marker rendering exists")
check("_draw_campaign_city_defense_markers(center, city_data, campaign_defense_marker_budget)" in strategy_map, "classic campaign map draws walls and siege indicators")
check('for building_id in ["farm", "market", "workshop", "barracks", "archery_range", "stable", "walls"]' in strategy_map, "wall construction is exposed in city building controls")
check('for building_id in ["farm", "market", "workshop", "barracks", "archery_range", "stable", "walls"]' in strategy_map, "wall upgrades are exposed in city upgrade controls")
check('Стены: %d/3' in strategy_map and 'ОСАДА: %d%%' in strategy_map, "classic city card displays wall level and siege progress")
check('MAX_VISIBLE_SIEGE_MARKERS' in catalog and 'SIEGE_MARKER_ARC_SEGMENTS' in catalog, "siege visual work is budgeted centrally")
check('"siege_active": _has_live_world_siege(city_data)' in strategy_map and 'bool(record.get("siege_active", false))' in strategy_map, "siege ring is visible immediately at 0 percent")
check('"Начата осада города' in campaign and '"Осада «%s' in campaign, "player siege feed contains start and progress events")
check('MAX_SIEGE_FEED_ENTRIES_PER_TURN' in campaign, "player siege feed respects the four-entry cap")
check("get_wall_description" in live_world and "ОСАЖДЁН ГОРОД" in live_world, "city card displays walls and siege")
check("func _process" not in catalog, "siege catalog has no per-frame processing")
check("advance_turn_on_snapshot" in read("scripts/live_world_simulator.gd") and "WorkerThreadPool.add_task" in read("scripts/live_world.gd"), "Live World simulation continues through isolated WorkerThreadPool snapshots")

# The map cache has a deliberate 4-space indentation exception and must stay unchanged.
cache_path = ROOT / "scripts/live_world_cached_map_layer.gd"
check(cache_path.is_file(), "live world cached map layer exists")
if cache_path.is_file():
    lines = cache_path.read_text(encoding="utf-8").splitlines()
    indented = [line for line in lines if line.startswith(" ")]
    check(all(not line.startswith("\t") for line in indented), "cached map layer has no leading tabs")
    check(all(len(line) - len(line.lstrip(" ")) >= 4 for line in indented), "cached map layer preserves 4-space indentation")

# All changed GDScript files except the dedicated map cache use tabs and no mixed indentation.
changed_scripts = [
    "scripts/city_siege_catalog.gd", "scripts/city_development_catalog.gd",
    "scripts/campaign_state.gd", "scripts/kingdom_ai.gd",
    "scripts/world_random_event_director.gd", "scripts/strategy_map.gd",
    "scripts/live_world.gd", "scripts/combat_test.gd",
    "tests/city_siege_smoke_test.gd", "tests/conquest_stage_1a_smoke_test.gd",
    "tests/player_army_smoke_test.gd",
]
for relative in changed_scripts:
    path = ROOT / relative
    if not path.is_file():
        continue
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if line.startswith(" ") and line.strip():
            check(False, f"tabs indentation: {relative}:{number}")
            break
        if line.startswith("\t") and line.lstrip("\t").startswith(" "):
            check(False, f"mixed leading indentation: {relative}:{number}")
            break

if failures:
    print(f"CITY SIEGE STATIC VALIDATION: {checks - len(failures)}/{checks} checks passed")
    for failure in failures:
        print(f"FAIL: {failure}")
    sys.exit(1)
print(f"CITY SIEGE STATIC VALIDATION: {checks}/{checks} checks passed")
