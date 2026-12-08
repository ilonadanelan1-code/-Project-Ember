extends Node

const LiveWorldScene = preload("res://scenes/live_world.tscn")
const NavigationCatalog = preload("res://scripts/live_world_navigation_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _wait_for_campaign_startup(max_frames: int = 1800) -> bool:
	var campaign := get_node_or_null("/root/CampaignState")
	if not is_instance_valid(campaign):
		return false
	for _frame in range(max_frames):
		var read_task_id := int(campaign.get("_startup_campaign_read_task_id"))
		var prewarm_task_id := int(campaign.get("_startup_world_prewarm_task_id"))
		var loading_canvas: Variant = campaign.get("_startup_loading_canvas")
		if read_task_id < 0 and prewarm_task_id < 0 and not is_instance_valid(loading_canvas):
			return true
		await get_tree().process_frame
	return false


func _run() -> void:
	var campaign_ready := await _wait_for_campaign_startup()
	_check(campaign_ready, "CampaignState startup workers finish before the Live World fixture")
	if not campaign_ready:
		get_tree().quit(1)
		return
	var old_save_bookmarks := NavigationCatalog.normalize_bookmarks(null)
	_check(old_save_bookmarks.is_empty(), "legacy Live World saves without navigation_bookmarks receive an empty list")
	var normalized := NavigationCatalog.normalize_bookmarks([
		{"id": "a", "name": "Столица", "cell": [0, 0], "color": "#e6b85c"},
		{"id": "b", "name": "   ", "cell": [1, 1], "color": "#d96f5f"},
		{"id": "invalid", "name": "Вне мира", "cell": [99999, 99999], "color": "#ffffff"},
	])
	_check(normalized.size() == 2, "bookmark normalization keeps valid map coordinates and drops out-of-world entries")
	_check(str(normalized[1].get("name", "")) == "Закладка 2", "empty bookmark labels receive a safe localized fallback")
	_check(str(normalized[0].get("color", "")) == NavigationCatalog.DEFAULT_BOOKMARK_COLOR, "bookmark colors are restricted to the configured palette")

	var oversized_input: Array[Dictionary] = []
	for index in range(NavigationCatalog.MAX_BOOKMARKS + 3):
		oversized_input.append({"id": "b%d" % index, "name": "Точка %d" % index, "cell": [0, 0], "color": NavigationCatalog.get_bookmark_color(index)})
	var capped := NavigationCatalog.normalize_bookmarks(oversized_input)
	_check(capped.size() == NavigationCatalog.MAX_BOOKMARKS, "bookmark catalog enforces the hard limit of eight entries")

	AppSession.live_world_resume_requested = false
	var live_world := LiveWorldScene.instantiate()
	get_tree().root.add_child(live_world)
	var bootstrap_frames := 0
	while live_world.get_node_or_null("StrategyMap") == null and bootstrap_frames < 240:
		await get_tree().process_frame
		bootstrap_frames += 1
	while live_world.find_child("LiveWorldQuickNavigationPanel", true, false) == null and bootstrap_frames < 300:
		await get_tree().process_frame
		bootstrap_frames += 1
	live_world.set("_simulation_running", false)
	var map := live_world.get_node_or_null("StrategyMap")
	_check(is_instance_valid(map), "navigation smoke test uses the production Live World map")
	if not is_instance_valid(map):
		get_tree().quit(1)
		return

	var navigation_panel := live_world.find_child("LiveWorldQuickNavigationPanel", true, false) as Control
	var restore_button := live_world.find_child("RestoreLiveWorldQuickNavigation", true, false) as Button
	var bookmark_scroll := live_world.find_child("LiveWorldBookmarkScroll", true, false) as ScrollContainer
	_check(is_instance_valid(navigation_panel), "compact Live World navigation panel is created")
	var navigation_toolbar := live_world.find_child("LiveWorldNavigationToggle", true, false) as Button
	_check(is_instance_valid(navigation_toolbar) and navigation_toolbar.visible and not navigation_panel.visible, "navigation panel starts collapsed behind its compact toolbar icon")
	_check(is_instance_valid(restore_button) and not restore_button.visible, "legacy navigation restore control remains hidden; toolbar is the active entry point")
	_check(is_instance_valid(bookmark_scroll) and not bookmark_scroll.visible, "bookmark list starts collapsed to keep the map visible")

	var router := map.get_node_or_null("TouchGestureRouter")
	var touch_root := live_world.find_child("LiveWorldControls", true, false)
	_check(is_instance_valid(router) and is_instance_valid(touch_root), "navigation overlay and TouchGestureRouter exist")
	if is_instance_valid(router) and is_instance_valid(touch_root):
		var additional_ui_roots: Array = router.get("additional_ui_roots")
		_check(additional_ui_roots.has(touch_root), "all navigation controls are registered as UI and cannot trigger map gestures")
		_check(is_instance_valid(navigation_toolbar) and bool(router.call("is_pointer_over_ui", navigation_toolbar.get_global_rect().get_center())), "collapsed navigation toolbar touch is classified as UI")
		var long_press_callback := Callable(live_world, "_on_live_world_map_long_press")
		_check(router.is_connected("long_press", long_press_callback), "long-press map gesture is connected to bookmark creation")

	live_world.call("_restore_navigation_panel")
	_check(navigation_panel.visible and not restore_button.visible, "navigation panel expands from its compact toolbar entry point")
	live_world.call("_collapse_navigation_panel")
	_check(not navigation_panel.visible and is_instance_valid(navigation_toolbar) and navigation_toolbar.visible, "navigation panel collapses back to its toolbar icon")
	live_world.call("_toggle_live_world_panel", "events")
	_check(bool(live_world.get("_event_panel").visible) and not navigation_panel.visible, "opening event feed automatically closes navigation")
	live_world.call("_toggle_live_world_panel", "legend")
	_check(not bool(live_world.get("_event_panel").visible) and bool(map.call("is_live_world_legend_visible")), "opening legend automatically closes the event feed")
	live_world.call("_toggle_live_world_panel", "legend")
	_check(not bool(map.call("is_live_world_legend_visible")), "tapping the active legend icon closes its panel")

	var add_cell := Vector2i(1, 1)
	if not WorldGeneratorScript.is_inside_world(add_cell):
		add_cell = Vector2i.ZERO
	live_world.call("_open_new_bookmark_editor", add_cell, "Тестовая точка")
	var editor_overlay := live_world.find_child("LiveWorldBookmarkEditorOverlay", true, false) as Control
	var name_edit := live_world.get("_bookmark_name_edit") as LineEdit
	_check(is_instance_valid(editor_overlay) and editor_overlay.visible, "long-press destination opens the bookmark editor")
	_check(is_instance_valid(name_edit), "bookmark editor exposes a touch-friendly name field")
	if is_instance_valid(name_edit):
		name_edit.text = "Сторожевая башня"
	live_world.call("_select_bookmark_editor_color", 2)
	live_world.call("_save_bookmark_editor")
	var bookmarks: Array = live_world.get("_navigation_bookmarks")
	_check(bookmarks.size() == 1, "adding a bookmark appends one persistent record")
	if not bookmarks.is_empty():
		var saved_bookmark: Dictionary = bookmarks[0]
		_check(str(saved_bookmark.get("name", "")) == "Сторожевая башня", "bookmark name is saved")
		_check(str(saved_bookmark.get("color", "")) == NavigationCatalog.get_bookmark_color(2), "bookmark color is saved")
		_check(saved_bookmark.get("cell", []) == [add_cell.x, add_cell.y], "bookmark stores the selected map cell")
		var bookmark_id := str(saved_bookmark.get("id", ""))
		live_world.call("_open_bookmark_editor", bookmark_id)
		if is_instance_valid(name_edit):
			name_edit.text = "Северные ворота"
		live_world.call("_select_bookmark_editor_color", 4)
		live_world.call("_save_bookmark_editor")
		bookmarks = live_world.get("_navigation_bookmarks")
		_check(str(bookmarks[0].get("name", "")) == "Северные ворота", "bookmark can be renamed")
		_check(str(bookmarks[0].get("color", "")) == NavigationCatalog.get_bookmark_color(4), "bookmark can be recolored")
		live_world.call("_open_bookmark_editor", bookmark_id)
		live_world.call("_delete_bookmark_from_editor")
		bookmarks = live_world.get("_navigation_bookmarks")
		_check(bookmarks.is_empty(), "bookmark can be deleted")

	var live_world_script := live_world.get_script() as Script
	var constant_map: Dictionary = live_world_script.get_script_constant_map() if is_instance_valid(live_world_script) else {}
	_check(int(constant_map.get("SAVE_VERSION", -1)) == 1, "Live World SAVE_VERSION remains one")
	_check(map.has_method("animate_live_world_camera_to_cell"), "map exposes an additive smooth camera navigation method")
	_check(map.has_method("_update_live_world_camera_layers_for_flight"), "camera flight has a transform-only retained-layer path")
	_check(map.has_method("_update_live_world_camera_layers"), "legacy camera layer update entry point remains available")
	_check(map.has_method("_process_live_world_camera_flight"), "camera flight is advanced by the map process loop")

	var flight_started := bool(map.call("animate_live_world_camera_to_cell", add_cell, 0.01, 99.0))
	_check(flight_started, "camera flight accepts a valid map destination")
	var clamped_duration := float(map.get("_live_world_camera_flight_duration"))
	var clamped_zoom := float(map.get("_live_world_camera_flight_target_zoom"))
	_check(is_equal_approx(clamped_duration, 0.30), "camera flight duration clamps to the 0.30 second minimum")
	_check(clamped_zoom <= 0.56, "camera flight target zoom remains within the Live World maximum")
	var terrain_renderer: Node = map.get("_hex_tileset_renderer")
	var cache_running_before := bool(terrain_renderer.call("is_live_world_rebuild_running")) if is_instance_valid(terrain_renderer) else false
	map.call("_process_live_world_camera_flight", 0.12)
	_check(bool(map.get("_live_world_camera_flight_active")), "camera flight remains active before its minimum duration at variable frame time")
	map.call("_process", 0.0)
	var cache_running_during := bool(terrain_renderer.call("is_live_world_rebuild_running")) if is_instance_valid(terrain_renderer) else false
	_check(cache_running_during == cache_running_before, "map cache rebuild state does not change during the camera flight cooldown")
	map.call("_process_live_world_camera_flight", 0.18)
	_check(not bool(map.get("_live_world_camera_flight_active")), "camera flight completes by accumulated delta time rather than frame count")
	map.call("animate_live_world_camera_to_cell", add_cell, 5.0, 0.30)
	_check(is_equal_approx(float(map.get("_live_world_camera_flight_duration")), 0.60), "camera flight duration clamps to the 0.60 second maximum")
	map.call("_process_live_world_camera_flight", 0.60)
	_check(not bool(map.get("_live_world_camera_flight_active")), "maximum camera flight duration also completes from elapsed time")

	live_world.set("_navigation_bookmarks", capped)
	live_world.call("_open_new_bookmark_editor", add_cell, "Лишняя закладка")
	_check((live_world.get("_navigation_bookmarks") as Array).size() == NavigationCatalog.MAX_BOOKMARKS and not editor_overlay.visible, "UI refuses a ninth bookmark without modifying the saved list")
	var mutable_bookmarks: Array = live_world.get("_navigation_bookmarks")
	mutable_bookmarks.clear()

	live_world.queue_free()
	for _frame in range(3):
		await get_tree().process_frame
	if _failures == 0:
		print("All %d Live World navigation smoke checks passed." % _checks)
		get_tree().quit(0)
	else:
		push_error("%d of %d Live World navigation smoke checks failed." % [_failures, _checks])
		get_tree().quit(1)
