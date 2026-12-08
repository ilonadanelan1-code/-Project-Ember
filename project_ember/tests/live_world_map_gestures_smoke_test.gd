extends Node

const LiveWorldScene = preload("res://scenes/live_world.tscn")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _failures := 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _touch(router: Node, index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	router.call("handle_touch_event", event)


func _drag(router: Node, index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	router.call("handle_touch_event", event)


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
	AppSession.live_world_resume_requested = false
	var live_world := LiveWorldScene.instantiate()
	get_tree().root.add_child(live_world)
	var bootstrap_frames := 0
	while live_world.get_node_or_null("StrategyMap") == null and bootstrap_frames < 300:
		await get_tree().process_frame
		bootstrap_frames += 1
	live_world.set("_simulation_running", false)

	var map := live_world.get_node_or_null("StrategyMap")
	_check(is_instance_valid(map), "Live World creates the strategic map")
	if not is_instance_valid(map):
		get_tree().quit(1)
		return

	var router := map.get("_gesture_router") as Node
	_check(is_instance_valid(router), "Live World creates its touch gesture router even though the campaign HUD is skipped")
	if not is_instance_valid(router):
		live_world.queue_free()
		await get_tree().process_frame
		get_tree().quit(1)
		return

	var ui_root := live_world.get("_live_world_ui_root") as Control
	_check(is_instance_valid(ui_root), "Live World exposes its own HUD root")
	var viewport_size := get_viewport().get_visible_rect().size
	var status_panel := live_world.find_child("LiveWorldStatusPanel", true, false) as Control
	var event_panel := live_world.find_child("LiveWorldEventPanel", true, false) as Control
	var transport_panel := live_world.find_child("LiveWorldTransportPanel", true, false) as Control
	_check(router.is_pointer_over_ui(status_panel.get_global_rect().get_center()), "status bar is excluded from map gestures")
	_check(router.is_pointer_over_ui(transport_panel.get_global_rect().get_center()), "transport controls are excluded from map gestures")
	var event_toolbar := live_world.find_child("LiveWorldEventFeedToggle", true, false) as Button
	_check(is_instance_valid(event_toolbar) and router.is_pointer_over_ui(event_toolbar.get_global_rect().get_center()), "collapsed event-feed toolbar is excluded from map gestures")
	_check(not event_panel.visible and not router.is_pointer_over_ui(event_panel.get_global_rect().get_center()), "hidden event panel does not reserve map touch space")
	var map_test_point := Vector2(viewport_size.x * 0.76, viewport_size.y * 0.42)
	_check(not router.is_pointer_over_ui(map_test_point), "open map area remains available for gestures")

	# Zoom in enough that the active map bounds leave room for camera movement.
	map.call("set_live_world_zoom", 0.56)
	var camera_before: Vector2 = map.get("_camera_center_world")
	var drag_start := Vector2(viewport_size.x * 0.76, viewport_size.y * 0.30)
	var drag_end := drag_start + Vector2(0.0, 150.0)
	_touch(router, 0, drag_start, true)
	_drag(router, 0, drag_end)
	_touch(router, 0, drag_end, false)
	await get_tree().process_frame
	await get_tree().process_frame
	var camera_after_drag: Vector2 = map.get("_camera_center_world")
	_check(not camera_after_drag.is_equal_approx(camera_before), "one-finger drag moves the Live World camera")
	var post_drag_center := get_viewport().get_visible_rect().size * 0.5
	var post_drag_cell: Vector2i = map.call("_screen_to_cell", post_drag_center)
	_check(WorldGeneratorScript.is_inside_world(post_drag_cell), "post-drag screen position maps to an active-world cell")
	if WorldGeneratorScript.is_inside_world(post_drag_cell):
		map.call("set_live_world_selected_cell", post_drag_cell)
		_check(map.get("_live_world_selected_cell") == post_drag_cell, "cell selection remains available after camera movement")

	# The external Live World HUD must suppress a drag, not just a tap.
	var camera_before_ui: Vector2 = map.get("_camera_center_world")
	var transport_point := transport_panel.get_global_rect().get_center()
	var transport_drag_end := transport_point + Vector2(80.0, 0.0)
	_touch(router, 0, transport_point, true)
	_drag(router, 0, transport_drag_end)
	_touch(router, 0, transport_drag_end, false)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(map.get("_camera_center_world").is_equal_approx(camera_before_ui), "dragging a transport control never pans the map")

	# Pinch from two map points. Move one point away from the other.
	map.call("set_live_world_zoom", 0.30)
	await get_tree().process_frame
	await get_tree().process_frame
	var zoom_before: float = map.call("get_live_world_zoom")
	var pinch_left := Vector2(viewport_size.x * 0.62, viewport_size.y * 0.43)
	var pinch_right := Vector2(viewport_size.x * 0.82, viewport_size.y * 0.43)
	_touch(router, 0, pinch_left, true)
	_touch(router, 1, pinch_right, true)
	var pinch_right_next := pinch_right + Vector2(60.0, 0.0)
	_drag(router, 1, pinch_right_next)
	_touch(router, 0, pinch_left, false)
	_touch(router, 1, pinch_right_next, false)
	await get_tree().process_frame
	await get_tree().process_frame
	var zoom_after: float = map.call("get_live_world_zoom")
	_check(zoom_after > zoom_before, "two-finger pinch zooms toward the pinch center")
	_check(zoom_after <= 0.56 and zoom_after >= 0.035, "pinch zoom respects Live World zoom limits")

	# Moving both fingers in parallel pans the map without requiring a zoom change.
	var camera_before_two_finger_pan: Vector2 = map.get("_camera_center_world")
	var two_pan_left := Vector2(viewport_size.x * 0.55, viewport_size.y * 0.35)
	var two_pan_right := Vector2(viewport_size.x * 0.75, viewport_size.y * 0.35)
	_touch(router, 0, two_pan_left, true)
	_touch(router, 1, two_pan_right, true)
	var pan_offset := Vector2(35.0, 25.0)
	_drag(router, 0, two_pan_left + pan_offset)
	_drag(router, 1, two_pan_right + pan_offset)
	_touch(router, 0, two_pan_left + pan_offset, false)
	_touch(router, 1, two_pan_right + pan_offset, false)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not map.get("_camera_center_world").is_equal_approx(camera_before_two_finger_pan), "parallel two-finger movement pans without requiring pinch")

	# Double tap should focus the location instead of zooming around the old center.
	var zoom_before_double: float = map.call("get_live_world_zoom")
	var camera_before_double: Vector2 = map.get("_camera_center_world")
	var double_tap_point := Vector2(viewport_size.x * 0.70, viewport_size.y * 0.43)
	_touch(router, 0, double_tap_point, true)
	_touch(router, 0, double_tap_point, false)
	_touch(router, 0, double_tap_point + Vector2(4.0, 2.0), true)
	_touch(router, 0, double_tap_point + Vector2(4.0, 2.0), false)
	await get_tree().process_frame
	await get_tree().process_frame
	var zoom_after_double: float = map.call("get_live_world_zoom")
	var camera_after_double: Vector2 = map.get("_camera_center_world")
	_check(zoom_after_double > zoom_before_double, "double tap zooms in on the selected map location")
	_check(not camera_after_double.is_equal_approx(camera_before_double), "double tap recenters the camera on the touched map position")

	# Desktop QA input remains usable when the Live World runs in the editor.
	await get_tree().create_timer(0.34).timeout
	var camera_before_mouse: Vector2 = map.get("_camera_center_world")
	var mouse_start := Vector2(viewport_size.x * 0.75, viewport_size.y * 0.30)
	var mouse_down := InputEventMouseButton.new()
	mouse_down.button_index = MOUSE_BUTTON_LEFT
	mouse_down.pressed = true
	mouse_down.position = mouse_start
	router.call("_unhandled_input", mouse_down)
	var mouse_motion := InputEventMouseMotion.new()
	mouse_motion.position = mouse_start + Vector2(0.0, 60.0)
	mouse_motion.relative = Vector2(0.0, 60.0)
	router.call("_unhandled_input", mouse_motion)
	var mouse_up := InputEventMouseButton.new()
	mouse_up.button_index = MOUSE_BUTTON_LEFT
	mouse_up.pressed = false
	mouse_up.position = mouse_motion.position
	router.call("_unhandled_input", mouse_up)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not map.get("_camera_center_world").is_equal_approx(camera_before_mouse), "desktop left-button drag pans Live World for QA")
	var zoom_before_wheel: float = map.call("get_live_world_zoom")
	var wheel_event := InputEventMouseButton.new()
	wheel_event.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_event.pressed = true
	wheel_event.position = mouse_start
	map.call("_unhandled_input", wheel_event)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(float(map.call("get_live_world_zoom")) > zoom_before_wheel, "desktop mouse wheel zooms Live World during QA")

	# Camera stays inside the generated world after an extreme pan request.
	map.set("_camera_center_world", Vector2(999999.0, -999999.0))
	map.call("_clamp_live_world_camera")
	var clamped: Vector2 = map.get("_camera_center_world")
	var radius := float(WorldGeneratorScript.get_active_world_radius())
	var zoom := float(map.call("get_live_world_zoom"))
	var half_x := sqrt(3.0) * 30.0 * radius + 30.0 - viewport_size.x * 0.5 / zoom
	var half_y := 1.5 * 30.0 * radius + 30.0 - viewport_size.y * 0.5 / zoom
	_check(absf(clamped.x) <= maxf(0.0, half_x) + 0.01 and absf(clamped.y) <= maxf(0.0, half_y) + 0.01, "camera is clamped to the active world bounds")

	live_world.queue_free()
	await get_tree().process_frame
	_check(not AppSession.live_world_mode, "leaving the scene clears the Live World runtime flag")
	if _failures > 0:
		printerr("Live World map gesture tests failed: %d" % _failures)
		get_tree().quit(1)
	else:
		print("All Live World map gesture smoke tests passed.")
		get_tree().quit(0)
