extends Node

const LiveWorldScene = preload("res://scenes/live_world.tscn")
const MapVisualCatalogScript = preload("res://scripts/live_world_map_visual_catalog.gd")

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


func _wait_for_live_world(live_world: Node) -> bool:
	var frame_count := 0
	while live_world.get_node_or_null("StrategyMap") == null and frame_count < 360:
		await get_tree().process_frame
		frame_count += 1
	return live_world.get_node_or_null("StrategyMap") != null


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
	var bootstrapped: bool = await _wait_for_live_world(live_world)
	_check(bootstrapped, "Live World initializes its production map and HUD")
	if not bootstrapped:
		get_tree().quit(1)
		return
	live_world.set("_simulation_running", false)
	var map := live_world.get_node_or_null("StrategyMap")
	var status_panel := live_world.find_child("LiveWorldStatusPanel", true, false) as Control
	var transport_panel := live_world.find_child("LiveWorldTransportPanel", true, false) as Control
	var event_panel := live_world.find_child("LiveWorldEventPanel", true, false) as Control
	var navigation_panel := live_world.find_child("LiveWorldQuickNavigationPanel", true, false) as Control
	var performance_overlay := map.find_child("LiveWorldPerformanceOverlay", true, false)
	var legend_button := live_world.find_child("LiveWorldLegendToggle", true, false) as Button
	var event_button := live_world.find_child("LiveWorldEventFeedToggle", true, false) as Button
	var navigation_button := live_world.find_child("LiveWorldNavigationToggle", true, false) as Button
	_check(is_instance_valid(status_panel) and is_instance_valid(transport_panel), "compact top row and bottom control bar are present")
	_check(is_instance_valid(event_panel) and not event_panel.visible, "event feed is collapsed by default")
	_check(is_instance_valid(navigation_panel) and not navigation_panel.visible, "navigation is collapsed by default")
	_check(is_instance_valid(map) and not bool(map.call("is_live_world_legend_visible")), "map legend is hidden by default")
	_check(is_instance_valid(performance_overlay), "FPS overlay is present in Live World")
	var fps_restore := performance_overlay.find_child("RestorePerformancePanel", true, false) as Button
	var fps_panel := performance_overlay.find_child("PerformancePanel", true, false) as Control
	_check(is_instance_valid(fps_restore) and fps_restore.visible and fps_restore.text == "FPS", "FPS overlay starts as a compact FPS button")
	_check(is_instance_valid(fps_panel) and not fps_panel.visible, "detailed profiler is closed by default")

	var viewport := get_viewport()
	var ratios: Array[Vector2i] = [Vector2i(1612, 720), Vector2i(1600, 900), Vector2i(1950, 900), Vector2i(2000, 900)]
	var ratio_names: Array[String] = ["1612×720", "16:9", "19.5:9", "20:9"]
	for ratio_index in range(ratios.size()):
		viewport.size = ratios[ratio_index]
		await get_tree().process_frame
		if is_instance_valid(performance_overlay) and performance_overlay.has_method("_update_panel_layout"):
			performance_overlay.call("_update_panel_layout")
		await get_tree().process_frame
		var status_rect := status_panel.get_global_rect()
		var transport_rect := transport_panel.get_global_rect()
		_check(not status_rect.intersects(transport_rect), "%s: top row does not overlap bottom controls" % ratio_names[ratio_index])
		var fps_rect := fps_restore.get_global_rect()
		_check(not fps_rect.intersects(transport_rect), "%s: collapsed FPS button is above and clear of bottom controls" % ratio_names[ratio_index])
		_check(status_rect.position.x >= 0.0 and status_rect.end.x <= viewport.size.x, "%s: top row remains within viewport width" % ratio_names[ratio_index])
		_check(transport_rect.position.x >= 0.0 and transport_rect.end.x <= viewport.size.x, "%s: bottom controls remain within viewport width" % ratio_names[ratio_index])
		var simulated_safe_rect := Rect2(Vector2(28.0, 18.0), Vector2(viewport.size) - Vector2(56.0, 36.0))
		var legend_rect: Rect2 = MapVisualCatalogScript.get_live_world_layer_legend_rect(simulated_safe_rect, 7)
		_check(legend_rect.size.x > 0.0 and legend_rect.size.y > 0.0, "%s: seven-row legend fits inside the safe area" % ratio_names[ratio_index])
		_check(simulated_safe_rect.encloses(legend_rect), "%s: legend remains inside simulated cutout/rounded-corner insets" % ratio_names[ratio_index])

	# The toolbar always allows exactly one of the three utility panels.
	live_world.call("_toggle_live_world_panel", "events")
	_check(event_panel.visible and not navigation_panel.visible and not bool(map.call("is_live_world_legend_visible")), "event feed is the only expanded utility panel")
	live_world.call("_toggle_live_world_panel", "navigation")
	_check(not event_panel.visible and navigation_panel.visible and not bool(map.call("is_live_world_legend_visible")), "opening navigation automatically closes the event feed")
	live_world.call("_toggle_live_world_panel", "legend")
	_check(not event_panel.visible and not navigation_panel.visible and bool(map.call("is_live_world_legend_visible")), "opening legend automatically closes navigation")
	live_world.call("_toggle_live_world_panel", "legend")
	_check(not bool(map.call("is_live_world_legend_visible")), "active legend button collapses the legend")

	# Opening the full FPS report closes every utility panel and does not occupy
	# the right-side navigation slot.
	live_world.call("_toggle_live_world_panel", "navigation")
	performance_overlay.call("_toggle_panel")
	_check(bool(fps_panel.visible) and not navigation_panel.visible, "expanded FPS panel closes navigation")
	var scroll := fps_panel.find_child("PerformanceReportScroll", true, false) as ScrollContainer
	_check(is_instance_valid(scroll) and scroll.get_child_count() == 1, "FPS report scroll has exactly one content child")
	if is_instance_valid(scroll) and scroll.get_child_count() == 1:
		var content := scroll.get_child(0) as Control
		var metrics := content.find_child("PerformanceMetrics", true, false) as Label
		var benchmark_status := content.find_child("PerformanceBenchmarkStatus", true, false) as RichTextLabel
		_check(is_instance_valid(metrics) and is_instance_valid(benchmark_status), "FPS metrics and benchmark status are inside the same scroll content")
		if is_instance_valid(metrics) and is_instance_valid(benchmark_status):
			await get_tree().process_frame
			_check(not metrics.get_global_rect().intersects(benchmark_status.get_global_rect()), "FPS metrics and benchmark status do not overlap")
		performance_overlay.call("_toggle_panel")
		_check(not fps_panel.visible and fps_restore.visible and fps_restore.text == "FPS", "FPS panel collapses back to its compact button")

	_check(int((live_world.get_script() as Script).get_script_constant_map().get("SAVE_VERSION", -1)) == 1, "Live World SAVE_VERSION remains one")
	live_world.queue_free()
	await get_tree().process_frame
	if _failures == 0:
		print("All %d Live World panel layout checks passed." % _checks)
	else:
		push_error("%d of %d Live World panel layout checks failed." % [_failures, _checks])
	get_tree().quit(0 if _failures == 0 else 1)
