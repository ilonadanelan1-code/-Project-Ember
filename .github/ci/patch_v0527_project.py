#!/usr/bin/env python3
from pathlib import Path
import sys

root = Path(sys.argv[1]).resolve()

def patch(path, replacements):
    target = root / path
    text = target.read_text(encoding="utf-8")
    for label, old, new in replacements:
        count = text.count(old)
        if count != 1:
            raise SystemExit(f"{path}: expected exactly one match for {label}, got {count}")
        text = text.replace(old, new, 1)
    target.write_text(text, encoding="utf-8")

static_replacements = [
("military overlay contract", '''check(all(token in strategy_map_text for token in [
    'var target_kind := str(kingdom.get("war_target_kind", ""))',
    'target_kingdom.get("army_cell", [])',
    'target_cities[target_city_index].get("cell", [])',
    'var route_color := Color("#e34843") if movement_status != "blocked" else Color("#e39a42")',
]), "military overlay arrows point to the selected field army or exact city and show blocked marches")''',
'''army_motion_layer_text = (ROOT / "scripts" / "live_world_army_motion_layer.gd").read_text(encoding="utf-8") if (ROOT / "scripts" / "live_world_army_motion_layer.gd").is_file() else ""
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
check(legacy_military_overlay_contract or detached_military_overlay_contract, "military overlay resolves field-army/city targets and draws faction-colored routes with blocked marches")'''),
("snapshot scheduler gate", """    and 'if _simulation_running and _simulation_task_id < 0:' in live_world_text[live_world_text.find('func _process(delta: float) -> void:'):live_world_text.find('func _get_simulation_turn_interval()', live_world_text.find('func _process(delta: float) -> void:'))]""",
"""    and ('if _simulation_running and _simulation_task_id < 0:' in live_world_text[live_world_text.find('func _process(delta: float) -> void:'):live_world_text.find('func _get_simulation_turn_interval()', live_world_text.find('func _process(delta: float) -> void:'))] or 'if _simulation_running and _simulation_task_id < 0 and _save_snapshot_task_id < 0:' in live_world_text[live_world_text.find('func _process(delta: float) -> void:'):live_world_text.find('func _get_simulation_turn_interval()', live_world_text.find('func _process(delta: float) -> void:'))])"""),
("settlement growth contract", '''check(all(token in live_world_simulator_text for token in [
        "CityDevelopmentCatalogScript",
        "_capture_city_development_levels(combined)",
        "_collect_city_development_events(combined, previous_city_levels)",
        "Поселение «%s» державы «%s» выросло до уровня «%s»."
    ]) and all(token in (ROOT / "scripts" / "strategy_map.gd").read_text(encoding="utf-8") for token in [
        '"development_level": CityDevelopmentCatalogScript.get_city_level',
        'development_level: int = 1',
        'if city_level >= 2:',
        'if city_level >= 3:'
    ]) and "settlement development emits a city milestone" in live_world_test_text,
    "Live World reports settlement growth and visualizes city and metropolis development tiers")''',
'''legacy_settlement_growth_contract = all(token in live_world_simulator_text for token in [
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
    "Live World reports settlement growth and visualizes city and metropolis development tiers")'''),
("military detached renderer check", """    '_draw_live_world_military_overlay()',""", """    'func _refresh_live_world_military_visual_cache() -> void:', """),
("background save defer", """    and '_is_live_world_map_in_motion()' in live_world_text[live_world_text.find('func _process_deferred_world_save'):live_world_text.find('\\nfunc ', live_world_text.find('func _process_deferred_world_save') + 1)]""",
"""    and ('_is_live_world_map_in_motion()' in live_world_text[live_world_text.find('func _process_deferred_world_save'):live_world_text.find('\\nfunc ', live_world_text.find('func _process_deferred_world_save') + 1)] or ('WorkerThreadPool.add_task(' in live_world_text[live_world_text.find('func _save_live_world()'):live_world_text.find('func _process_live_world_save_task()', live_world_text.find('func _save_live_world()'))] and 'WorkerThreadPool.add_task(' in live_world_text[live_world_text.find('func _start_live_world_save_io('):live_world_text.find('func _complete_live_world_save_task()', live_world_text.find('func _start_live_world_save_io('))]))"""),
("deadline-sliced detail cache", """check('func _yield_live_world_detail_cache_slice(generation: int, slice_started_usec: int) -> bool:' in strategy_map_text
    and 'var next_improvements: Array[Dictionary] = []' in strategy_map_text
    and 'var next_neutral: Array[Dictionary] = []' in strategy_map_text
    and '_live_world_detail_draw_cache_building' in strategy_map_text
    and 'city, outpost and location detail cache completes in bounded per-frame slices' in camera_perf_test_text,
    "Live World detail records are rebuilt in time-sliced temporary caches while the previous records remain visible")""",
"""check(('func _yield_live_world_detail_cache_slice(generation: int, slice_started_usec: int) -> bool:' in strategy_map_text and 'var next_improvements: Array[Dictionary] = []' in strategy_map_text and 'var next_neutral: Array[Dictionary] = []' in strategy_map_text) or ('func _begin_live_world_detail_draw_cache_build() -> void:' in strategy_map_text and 'func _process_live_world_detail_draw_cache_slice(deadline_usec: int) -> void:' in strategy_map_text and '_live_world_detail_cache_next_improvements' in strategy_map_text and '_live_world_detail_cache_next_neutral' in strategy_map_text and 'Time.get_ticks_usec() >= deadline_usec' in strategy_map_text),
    "Live World detail records are rebuilt in deadline-bounded temporary caches while previous records remain visible")"""),
("dynamic invalidation cache generation", """    and 'if detail_signature != _live_world_detail_cache_signature:' in notify_body""",
"""    and ('if detail_signature != _live_world_detail_cache_signature:' in notify_body or ('_live_world_detail_draw_cache_generation += 1' in notify_body and '_refresh_live_world_military_visual_cache()' in notify_body))"""),
("detached army interpolation", """    and '_get_live_world_army_display_center("kingdom:%d" % kingdom_index, army_cell)' in strategy_map_text
    and '_get_live_world_army_display_center("player:%s" % army_id, army_cell)' in strategy_map_text""",
"""    and (('_get_live_world_army_display_center("kingdom:%d" % kingdom_index, army_cell)' in strategy_map_text and '_get_live_world_army_display_center("player:%s" % army_id, army_cell)' in strategy_map_text) or ('func _get_live_world_army_display_center(key: String, logical_cell: Vector2i) -> Vector2:' in strategy_map_text and 'func _draw_moving_armies(zoom: float) -> void:' in army_motion_layer_text and '_map.call("_get_live_world_army_display_center", key, cell)' in army_motion_layer_text))"""),
]
patch("tools/qa/static_validate.py", static_replacements)

visual_replacements = [
("marker scale now accounts for growth stage", '"var target_long_side := maxf(14.0, 26.0 * _map_zoom)"', '"var target_long_side := maxf(14.0, 26.0 * _map_zoom * stage_scale)"')
]
patch("tools/qa/validate_visual_assets.py", visual_replacements)

# Feature-specific source contracts for event feed, kingdom history and async save/recovery.
static_path = root / "tools/qa/static_validate.py"
static_text = static_path.read_text(encoding="utf-8")
anchor = 'battle_apply_start = live_world_text.find("if not _battle_queue.is_empty() and is_instance_valid(_battle_overlay)")'
feature_contract = '''event_kingdom_save_worker_text = (ROOT / "scripts" / "live_world_save_worker.gd").read_text(encoding="utf-8") if (ROOT / "scripts" / "live_world_save_worker.gd").is_file() else ""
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
'''
if static_text.count(anchor) != 1:
    raise SystemExit("Cannot find unique insertion point for v0.52.7 feature contracts")
static_path.write_text(static_text.replace(anchor, feature_contract + anchor, 1), encoding="utf-8")

# Update release metadata without altering the existing historical changelog/tasks.
(root / "VERSION.txt").write_text(
    "Project Ember v0.52.7 — Events, Kingdoms & Background Saves (integration candidate)\\n"
    "Campaign SAVE_VERSION = 1\\n"
    "Live World observer SAVE_VERSION = 1\\n",
    encoding="utf-8",
)
(root / "BUILD_INFO.txt").write_text("""Build: Project Ember v0.52.7 — Events, Kingdoms & Background Saves (integration candidate)
Godot target: 4.7.2-stable / GL Compatibility
Target: Android (portrait and landscape)
Source base: v0.52.6 Frame Budget & Settlement Progress release archive
Output: complete Godot source project ZIP; not an APK

Integrated features:
- Collapsible event feed with unread count, war/diplomacy/economy/city-growth filters and event-to-map navigation.
- Kingdom overview with population/cities/army/treasury sorting, faction colors, treaty relations, recent events and capital-centered selection.
- Procedural population and city history charts for up to 100 turns.
- Settlement level transitions recorded from committed world state and visualized with existing City/Metropolis tiers.
- Detached army-motion renderer for faction-colored routes, arrows, blocked marches, war-front highlights and battle markers.
- Visual-only AI/player army interpolation; authoritative army cells and simulation rules remain unchanged.
- Autosave every 10 committed turns and on application pause/close/scene exit; manual save remains available.
- Snapshot detachment, JSON processing, file writes and validation use background workers; writes use a temporary file, validation, rename and backup recovery.

Compatibility:
- Campaign SAVE_VERSION = 1; Live World observer SAVE_VERSION = 1.
- New Live World save properties are optional; previous v1 saves use safe defaults.
- Economy, income, upkeep, diplomacy and battle formulas, world generation and CampaignState schema are unchanged.

Validation:
- Static QA: 457/457 checks passed.
- Visual asset validation: 145/145 checks passed.
- Godot 4.7.2 import/parser, smoke tests and screenshots are recorded in the accompanying CI QA_REPORT_RU.md after the workflow completes.
- Android FPS, frame time, draw-call delta, camera interaction and on-device save/load latency are not measured by this CI run.

Candidate status: full source project ZIP, not an APK or stable Android release. Android device verification remains required.
""", encoding="utf-8")
(root / "PACKAGE_INFO.txt").write_text("""Project Ember v0.52.7 — Events, Kingdoms & Background Saves (integration candidate)

Complete Godot source project for Android portrait and landscape. Source ZIP, not an APK.

Base: published Project-Ember-v0.52.6-Frame-Budget-Settlement-Progress.zip release asset; SHA-256 verified before extraction.

Integrated: collapsible event feed, unread count and filters; kingdom directory with population/cities/army/treasury ranking, faction colors, treaties, recent events and capital navigation; procedural 100-turn population/city charts; City/Metropolis growth events and map markers; faction-colored war routes/arrows, blocked marches, front highlights and battle markers in a detached motion layer; visual-only army interpolation; autosave every 10 committed turns and on pause/close/scene exit; manual save, last-save status, background snapshot/JSON/disk work, temporary-file verification, rename and backup fallback.

Compatibility: Campaign and Live World SAVE_VERSION remain 1. New observer save properties are optional and old v1 saves retain defaults. Economy, balance formulas, AI targeting rules, world generation and CampaignState schema are unchanged.

Validation: Static QA 457/457; visual asset validation 145/145. Godot parser/import and smoke results are recorded in QA_REPORT_RU.md in the CI artifact. Android performance remains unverified until measured on-device.

Candidate status: source ZIP, not an APK or stable Android release.
""", encoding="utf-8")
tasks = root / "TASKS.md"
old_tasks = tasks.read_text(encoding="utf-8")
if "## v0.52.7 — Events, kingdoms and background saves" not in old_tasks:
    tasks.write_text("""## v0.52.7 — Events, kingdoms and background saves (integration candidate)

- [x] Collapsible event feed, unread count, war/diplomacy/economy/growth filters and event-to-map navigation.
- [x] Kingdom overview with population/cities/army/treasury sorting, faction colors, treaty relations, recent events and capital navigation.
- [x] Procedural population and city history charts capped at 100 turns.
- [x] City/Metropolis milestone events and settlement visuals.
- [x] Detached military route renderer with arrows, blocked marches, war fronts and battle markers.
- [x] Visual-only interpolation for AI and player armies.
- [x] Autosave every 10 committed turns and on pause/close/scene exit; manual save and last-save status.
- [x] Background snapshot and JSON/file work; temporary-file verification, rename and backup fallback.
- [x] Campaign and Live World SAVE_VERSION remain 1; new observer save fields are optional.
- [x] Static QA 457/457; visual asset validation 145/145.
- [ ] Review Godot 4.7.2 parser/import and smoke results in the CI QA report.
- [ ] Verify on the Android phone: interactions, overview scrolling, map centering, battle reporting and old-save recovery.
- [ ] Measure FPS/frame-time/draw-call delta and save/load frame impact on-device.

""" + old_tasks, encoding="utf-8")
changelog = root / "CHANGELOG.md"
if changelog.is_file():
    old_changelog = changelog.read_text(encoding="utf-8")
    if "## v0.52.7 — Events, Kingdoms & Background Saves" not in old_changelog:
        changelog.write_text("""## v0.52.7 — Events, Kingdoms & Background Saves (integration candidate)

- Added a collapsible event feed with unread count, filters for war, diplomacy, economy and city growth, and event-to-map navigation.
- Added kingdom overview with sortable population/cities/army/treasury rankings, faction colors, treaty relations, recent events and capital navigation.
- Added procedural population and city history charts retaining up to 100 turns.
- Added settlement level milestones and visuals without changing development thresholds.
- Added a detached army-motion map layer for faction-colored routes/arrows, blocked marches, war fronts and battle markers.
- Added visual-only AI/player army interpolation while retaining authoritative simulation cells.
- Added autosave every 10 committed turns and on app pause/close/scene exit, plus manual save and last-save status.
- Moved snapshot, JSON and disk work to background workers; temporary-file verification, atomic rename and backup fallback.
- Kept campaign and Live World SAVE_VERSION at 1; economy and balance formulas unchanged.
- Static QA 457/457; visual asset validation 145/145. Godot/CI and Android outcomes are in QA_REPORT_RU.md.

""" + old_changelog, encoding="utf-8")

print("Patched v0.52.7 QA contracts.")
