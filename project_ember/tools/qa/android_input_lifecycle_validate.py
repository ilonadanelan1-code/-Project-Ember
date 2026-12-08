#!/usr/bin/env python3
"""Static source contracts for Android input, UI, and lifecycle audit."""
from pathlib import Path
import sys

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[2]
checks: list[tuple[str, bool]] = []

def read(rel: str) -> str:
    path = ROOT / rel
    ok = path.is_file()
    checks.append((f"source exists: {rel}", ok))
    return path.read_text(encoding="utf-8") if ok else ""

def check(label: str, ok: bool) -> None:
    checks.append((label, bool(ok)))

router = read("scripts/touch_gesture_router.gd")
map_src = read("scripts/strategy_map.gd")
live = read("scripts/live_world.gd")
campaign = read("scripts/campaign_state.gd")
battle = read("scripts/combat_test.gd")
safe = read("scripts/safe_area_container.gd")
theme = read("scripts/ui_theme.gd")
sheet = read("scripts/bottom_sheet.gd")
confirm = read("scripts/confirm_dialog.gd")
toast = read("scripts/toast_manager.gd")
settings = read("scripts/settings_panel.gd")
perf = read("scripts/perf_overlay.gd")
project = read("project.godot")
smoke = read("tests/touch_gesture_router_smoke_test.gd")

check("router explicitly handles cancelled input before state updates", "if event.is_canceled():\n\t\treset_gesture_state()" in router)
check("router resets gesture state on app pause and focus loss", "NOTIFICATION_APPLICATION_PAUSED" in router and "NOTIFICATION_APPLICATION_FOCUS_OUT" in router and "reset_gesture_state()" in router)
check("router reuses its world-position buffer instead of allocating per drag", "var _world_positions_buffer: Array[Vector2] = []" in router and "_world_positions_buffer.clear()" in router and "return _world_positions_buffer" in router)
check("router marks UI-origin touch IDs", "func _is_touch_over_ui(index: int) -> bool:" in router and '"ui": over_ui' in router)
check("router exposes active UI touch guard for mixed multitouch", "func _has_active_ui_touch() -> bool:" in router)
check("router consumes only nearby emulated mouse echoes of world touches", "_last_raw_touch_over_ui" in router and "same_position" in router and "not _last_raw_touch_over_ui" in router)
check("smoke test covers canceled touch and UI/world multitouch", "OS-cancelled touch clears active fingers" in smoke and "a UI finger suppresses world pinch" in smoke)
check("bottom sheet tracks a single touch ID and honors canceled release", "_active_touch_index" in sheet and "touch.is_canceled()" in sheet and "touch.index != _active_touch_index" in sheet)
check("bottom sheet clears drag state on app interruption", "NOTIFICATION_APPLICATION_PAUSED" in sheet and "_active_touch_index = -1" in sheet)
check("battle camera ignores UI fingers and any active UI touch", "not _gesture_router._is_touch_over_ui(event.index) and not _gesture_router._has_active_ui_touch()" in battle)
check("battle clears selection/camera state when Android cancels a screen touch", "func _input(event: InputEvent) -> void:" in battle and "event is InputEventScreenTouch and event.is_canceled()" in battle)
check("battle background pause resets camera, selection, marquee and router", "_pause_for_background()" in battle and "_cancel_active_touch_interaction()" in battle and "_selection_marquee.visible = false" in battle)
check("closing settings cannot unpause a battle after Android background pause", "_release_pause_ownership()" in battle and "func _release_pause_ownership() -> void:" in settings)
check("battle Android Back has deterministic panel/pause/result handling", "NOTIFICATION_WM_GO_BACK_REQUEST" in battle and "_return_to_strategy_map()" in battle and "_toggle_pause()" in battle)
check("live world installs SafeAreaContainer for overlay controls", "SafeAreaContainerScript.new()" in live and "get_content_root()" in live)
check("safe area reacts to window, viewport, UI scale and physical orientation", "_window.size_changed" in safe and "viewport.size_changed" in safe and "metrics.metrics_changed" in safe and "DisplayServer.orientation_changed" in safe)
check("safe area is recalculated after Android returns from background", "NOTIFICATION_APPLICATION_RESUMED" in safe and "call_deferred(\"refresh_safe_area\")" in safe)
check("safe area is click-through outside its children", "mouse_filter = Control.MOUSE_FILTER_IGNORE" in safe)
check("Live World handles Android Back and closes stacked overlays", "NOTIFICATION_WM_GO_BACK_REQUEST" in live and "_handle_live_world_back()" in live and "handle_back_request()" in live)
check("Live World pauses simulation and resets map gestures on background", "_pause_for_application_background()" in live and "_simulation_running = false" in live and "router.reset_gesture_state()" in live)
check("Live World saves and flushes on lifecycle close/pause", "NOTIFICATION_WM_CLOSE_REQUEST" in live and "_save_live_world_at_lifecycle_boundary()" in live and "_flush_live_world_save_tasks()" in live)
check("Live World does not resume a background-paused simulation after visual battle", "not _background_pause_latched" in live and "_resume_after_battle" in live)
check("StrategyMap does not overwrite CampaignState with Live World observer state", "if not AppSession.live_world_mode and not CampaignState.battle_in_progress:" in map_src)
check("campaign saves on OS close without saving during Live World or battle", "NOTIFICATION_WM_CLOSE_REQUEST" in map_src and "not AppSession.live_world_mode and not CampaignState.battle_in_progress" in map_src)
check("campaign lifecycle save is deduplicated across focus-out and app-paused notifications", "var _application_backgrounded: bool = false" in map_src and "if not _application_backgrounded:" in map_src and "NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN" in map_src)
check("StrategyMap Back closes diplomacy, garrison, outpost, city and kingdoms panels", all(x in map_src for x in ("_close_diplomacy_panel()", "_close_leyline_garrison()", "_close_outpost()", "_close_city()", "_close_kingdoms_panel()")))
check("Back behavior remains configured for in-game handling", "config/quit_on_go_back=false" in project)
check("app remains sensor-landscape as an explicit existing design constraint", "window/handheld/orientation=4" in project)
check("shared UI touch target helper enforces a 48 dp minimum", "return _dp(maxf(48.0, requested_size))" in theme)
check("campaign, battle and Live World all use safe-area roots", "SafeAreaContainerScript.new()" in map_src and "SafeAreaContainerScript.new()" in battle and "SafeAreaContainerScript.new()" in live)
check("live-world generated buttons have 48 dp minimum touch height", "UiThemeScript.touch_target(48.0)" in live and "custom_minimum_size = Vector2(UiMetrics.dp(50.0), UiThemeScript.touch_target(48.0))" in live)
check("notification badge and settings controls are at least 48 dp", "NOTIFICATION_BADGE_HEIGHT := 48.0" in (ROOT / "scripts/live_world_notification_catalog.gd").read_text(encoding="utf-8") and "custom_minimum_size.y = _dp(48.0)" in toast)
check("notification-settings badge no longer overlaps the first toast card", "anchor_left = 0.96" in toast and "offset_right = 0.0" in toast)
check("battle action buttons and hero ability targets are at least 48 dp", "touch_target(56.0)" in battle and "Vector2(48.0, 48.0)" in battle)
check("performance overlay touch controls are at least 48 dp", "UiMetrics.dp(48.0)" in perf and "UiMetrics.dp(52.0)" in perf)
check("Campaign and battle routers exclude the separate PerfOverlay CanvasLayer from map input", "overlay_controls: Array[Control] = perf_overlay.call(\"get_touch_ui_controls\")" in map_src and "overlay_controls: Array[Control] = perf_overlay.call(\"get_touch_ui_controls\")" in battle and "_gesture_router.add_ui_root(overlay_control)" in map_src and "_gesture_router.add_ui_root(overlay_control)" in battle)
check("PerfOverlay touch-control getter has valid nested indentation", "\n\tif is_instance_valid(_restore_button):\n\t\t_restore_button.mouse_filter" in perf and "\n\t\t_restore_button.focus_mode" in perf and "\n\t\tcontrols.append(_restore_button)" in perf)
check("settings and confirmation controls define touch focus and text overrun", "FOCUS_NONE" in settings and "OVERRUN_TRIM_ELLIPSIS" in settings and "FOCUS_NONE" in confirm and "OVERRUN_TRIM_ELLIPSIS" in confirm)
check("destructive hold is cancelled when focus or app is interrupted", "func _notification(what: int) -> void:" in confirm and "_cancel_hold()" in confirm and "NOTIFICATION_APPLICATION_PAUSED" in confirm)
check("confirmation dialog shields the full screen without changing its appearance", "_create_modal_input_shield()" in confirm and "Color(0.0, 0.0, 0.0, 0.0)" in confirm and "_modal_input_shield.visible = true" in confirm and "_modal_input_shield.visible = false" in confirm)
check("settings panel blocks interaction with the game below while open", "_create_modal_input_shield()" in settings and "_modal_input_shield.visible = true" in settings and "_modal_input_shield.visible = false" in settings)
check("long Russian button labels use explicit ellipsis", "text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS" in map_src and "text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS" in toast)
check("signal connects in SafeAreaContainer are guarded against duplicates", "not _window.size_changed.is_connected(refresh_safe_area)" in safe and "not DisplayServer.orientation_changed.is_connected(_on_display_orientation_changed)" in safe)
check("SAVE_VERSION remains one", "SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION" in live and "const SAVE_VERSION := 1" in (ROOT / "scripts/live_world_simulator.gd").read_text(encoding="utf-8") and "SAVE_VERSION := 1" in campaign)
check("CampaignState tracks both startup WorkerThreadPool tasks", all(token in campaign for token in ("_startup_campaign_read_task_id: int = -1", "_startup_world_prewarm_task_id: int = -1", "_startup_campaign_read_worker: RefCounted", "_startup_world_prewarm_worker: RefCounted")))
check("CampaignState joins startup workers on node exit", "func _exit_tree() -> void:" in campaign and "_join_startup_worker_tasks()" in campaign and "wait_for_task_completion(campaign_read_task_id)" in campaign and "wait_for_task_completion(world_prewarm_task_id)" in campaign)
check("CampaignState claims and clears task IDs before joining and releases worker references", all(token in campaign for token in ("_startup_campaign_read_task_id = -1", "_startup_world_prewarm_task_id = -1", "_startup_campaign_read_worker = null", "_startup_world_prewarm_worker = null", "var campaign_read_task_id := _startup_campaign_read_task_id", "var world_prewarm_task_id := _startup_world_prewarm_task_id")))
check("Live World retains IDs for all three bootstrap workers", all(token in live for token in ("_campaign_snapshot_task_id: int = -1", "_world_location_task_id: int = -1", "_load_task_id: int = -1")))
check("Live World joins bootstrap workers before campaign restoration", "_join_initialization_tasks()" in live[live.index("func _exit_tree() -> void:"):live.index("func _join_initialization_tasks()") ] and live.index("_join_initialization_tasks()", live.index("func _exit_tree() -> void:")) < live.index("_restore_campaign_state()", live.index("func _exit_tree() -> void:")))
check("Live World initialization join waits for every tracked task", all(token in live for token in ("wait_for_task_completion(_campaign_snapshot_task_id)", "wait_for_task_completion(_world_location_task_id)", "wait_for_task_completion(_load_task_id)")))
check("Live World does not save partially initialized state on close", "var _live_world_initialized: bool = false" in live and "_live_world_initialized = true" in live and "if _live_world_initialized:\n\t\t_save_live_world()" in live and "if not _live_world_initialized or not AppSession.live_world_mode" in live)

passed = sum(ok for _, ok in checks)
for label, ok in checks:
    print(f"{'PASS' if ok else 'FAIL'}: {label}")
print(f"\nAndroid input/lifecycle static validation: {passed}/{len(checks)} checks passed")
sys.exit(0 if passed == len(checks) else 1)
