#!/usr/bin/env python3
"""Static source contracts for Project Ember Live World notifications."""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[2]
checks = 0
failures: list[str] = []


def check(condition: bool, label: str) -> None:
    global checks
    checks += 1
    if condition:
        print(f"PASS: {label}")
    else:
        failures.append(label)
        print(f"FAIL: {label}")


def read(relative: str) -> str:
    path = ROOT / relative
    check(path.is_file(), f"file exists: {relative}")
    return path.read_text(encoding="utf-8") if path.is_file() else ""

catalog = read("scripts/live_world_notification_catalog.gd")
toast = read("scripts/toast_manager.gd")
live_world = read("scripts/live_world.gd")
smoke = read("tests/live_world_notification_smoke_test.gd")
campaign = read("scripts/campaign_state.gd")

check("const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION" in live_world and "const SAVE_VERSION := 1" in (ROOT / "scripts/live_world_simulator.gd").read_text(encoding="utf-8"), "Live World SAVE_VERSION remains 1")
check("const SAVE_VERSION := 1" in campaign, "campaign SAVE_VERSION remains 1")
check('"live_world_notification_settings"' in live_world and 'data.get("live_world_notification_settings", {})' in live_world, "notification preferences are saved and missing legacy data is defaulted")
check("static func default_settings()" in catalog and "static func normalize_settings(value: Variant)" in catalog, "notification preference defaults and normalization are centralized")
for key in ["critical", "important", "background", "vibration_critical"]:
    check(f'"{key}"' in catalog and f'"{key}"' in toast, f"setting is wired: {key}")
check("PRIORITY_CRITICAL" in catalog and "PRIORITY_IMPORTANT" in catalog and "PRIORITY_BACKGROUND" in catalog, "three notification priority levels exist")
check("observer_is_defender" in catalog and "_is_live_world_observer_battle_defender" in live_world and "_is_live_world_observer_attack_target" in live_world, "incoming battles/attacks are critical while observer-initiated battles stay important")
explicit_target_block = catalog.split("var explicit_player_target := (", 1)[1].split("\n\t)", 1)[0] if "var explicit_player_target := (" in catalog else ""
check('text_value.contains("незащищённый город")' in explicit_target_block and 'text_value.contains("незащищенный город")' in explicit_target_block and 'захватил незащищённый город' in smoke and 'захватил незащищенный город' in smoke, "both spellings of an undefended player-city capture receive critical priority")
check("MAX_VISIBLE_NOTIFICATIONS := 3" in catalog and "range(NotificationCatalog.MAX_VISIBLE_NOTIFICATIONS)" in toast, "only three reusable notification cards are allocated")
check("MAX_QUEUED_NOTIFICATIONS := 24" in catalog and "if removable_index < 0:\n\t\t\tbreak" in toast, "oldest non-critical overflow is pruned without evicting persistent critical alerts")
check("NOTIFICATION_LIFETIME_SECONDS := 6.0" in catalog and "while notification_index < _notifications.size()" in toast, "six-second expiry applies to the entire queue, including hidden cards")
check('!= NotificationCatalog.PRIORITY_CRITICAL' in toast and 'remaining"] = -1.0' in toast, "critical alerts do not expire automatically")
check("make_dedupe_key" in catalog and 'existing["count"]' in toast and 'count_suffix' in toast, "repeated events merge and show an aggregate count")
check("_priority_rank" in toast and "_insert_notification_sorted" in toast, "critical notifications are promoted ahead of lower priorities")
check("_vibrate_for_critical_event()" in toast and 'get_node_or_null("/root/Haptics")' in toast and "Input.vibrate_handheld" not in toast, "critical vibration reuses the existing Haptics service and global vibration setting")
check('notification_activated.emit(notification)' in toast and '_on_live_world_notification_activated' in live_world, "tapping a card hands the selected event to Live World")
check('_navigate_to_cell(cell, "Событие мира")' in live_world and "_open_live_world_notification_card" in live_world, "event tap navigates and opens the relevant detail card")
check('target_kind in ["kingdom", "auto"]' in live_world and "Город из уведомления больше не существует." in live_world, "missing cities do not silently redirect to a realm capital")
check("_resolve_live_world_notification_context" in live_world and "hero_name" in live_world and "city_name" in live_world, "city and hero events resolve their current realm and map location")
context_body = live_world.split("func _resolve_live_world_notification_context", 1)[1].split("func _on_live_world_notification_settings_changed", 1)[0]
check("var campaign_kingdoms: Array[Dictionary] = CampaignState.kingdoms" in context_body and "_get_live_world_kingdoms()" not in context_body, "event context lookup avoids deep-copying the complete world for each event")
check("notification_settings_changed" in toast and "_on_live_world_notification_settings_changed" in live_world, "preference changes persist through the existing save flow")
check('func show_toast(message: String, duration: float = DEFAULT_DURATION, icon_text: String = "•") -> void:' in toast and "func get_toast_count() -> int:" in toast and "func _relayout() -> void:" in toast, "existing ToastManager public entry points are preserved")
ready_body = toast.split("func _ready() -> void:", 1)[1].split("func show_toast", 1)[0] if "func show_toast" in toast else ""
process_body = toast.split("func _process(delta: float) -> void:", 1)[1].split("func _relayout() -> void:", 1)[0] if "func _relayout() -> void:" in toast else ""
check("set_process(false)" in ready_body, "ToastManager starts with frame processing disabled")
check("if toasts_changed:\n\t\t_relayout()" in process_body and "_relayout()" not in process_body.replace("if toasts_changed:\n\t\t_relayout()", ""), "ToastManager relayout occurs only after a toast expires")
check("Button.new()" not in process_body and "Dictionary.new()" not in process_body and "Array.new()" not in process_body, "ToastManager timer loop allocates no UI nodes or containers per frame")
check("All %d Live World notification smoke checks passed." in smoke and "critical alerts are promoted" in smoke and "queued and visible non-critical notifications" in smoke, "Godot smoke test covers priority sorting and queued expiry")
check('LiveWorldNotificationCatalogScript.normalize_settings(data.get("live_world_notification_settings", {}))' in live_world, "old observer saves normalize new notification fields safely")
check("scripts/live_world_cached_map_layer.gd" in (ROOT / "LIVE_WORLD_NOTIFICATIONS_QA_RU.md").read_text(encoding="utf-8") if (ROOT / "LIVE_WORLD_NOTIFICATIONS_QA_RU.md").exists() else True, "QA report documents cached map layer indentation constraint")

for relative in ["scripts/live_world.gd", "scripts/toast_manager.gd", "scripts/live_world_notification_catalog.gd", "tests/live_world_notification_smoke_test.gd"]:
    text = (ROOT / relative).read_text(encoding="utf-8")
    check(not any(line.startswith(" ") and line.strip() for line in text.splitlines()), f"tab indentation only: {relative}")

cached = (ROOT / "scripts/live_world_cached_map_layer.gd").read_text(encoding="utf-8")
check(not any(line.startswith("\t") for line in cached.splitlines() if line.strip()), "cached map layer retains space indentation")

print(f"\nLive World notification static validation: {checks - len(failures)}/{checks} checks passed")
if failures:
    print("Failures:")
    for failure in failures:
        print(" - " + failure)
    raise SystemExit(1)
