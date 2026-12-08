extends Node

const LiveWorldScene = preload("res://scenes/live_world.tscn")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const TerritoryCatalogScript = preload("res://scripts/territory_catalog.gd")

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


func _settle_camera() -> void:
	# StrategyMap ends gesture LOD after a 250 ms quiet window.
	await get_tree().create_timer(0.32).timeout
	await get_tree().process_frame
	await get_tree().process_frame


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


func _wait_for_live_world_map(live_world: Node, max_frames: int = 1800) -> Node:
	for _frame in range(max_frames):
		var map := live_world.get_node_or_null("StrategyMap")
		if is_instance_valid(map) and bool(live_world.get("_live_world_initialized")):
			return map
		await get_tree().process_frame
	return null


func _wait_for_cache(map: Node, target_rebuilds: int = 1, max_frames: int = 1800) -> bool:
	for _frame in range(max_frames):
		var stats: Dictionary = map.call("get_live_world_cached_layer_stats")
		if not bool(stats.get("static_cache_building", false)) and int(stats.get("static_cache_rebuild_count", 0)) >= target_rebuilds and int(stats.get("fill_revision", 0)) > 0:
			return true
		await get_tree().process_frame
	return false




func _wait_for_tile_lod(renderer: Node, expected_step: int, max_frames: int = 1800) -> bool:
	if not is_instance_valid(renderer):
		return false
	for _frame in range(max_frames):
		var active_step := int(renderer.call("get_lod_chunk_size"))
		var busy := bool(renderer.call("is_live_world_rebuild_running")) if renderer.has_method("is_live_world_rebuild_running") else true
		if active_step == expected_step and not busy:
			return true
		await get_tree().process_frame
	return false

func _wait_for_detail_cache(map: Node, max_frames: int = 1800) -> bool:
	for _frame in range(max_frames):
		var dirty := bool(map.get("_live_world_detail_draw_cache_dirty"))
		var building := bool(map.get("_live_world_detail_draw_cache_building"))
		var snapshot: Dictionary = map.call("get_live_world_performance_snapshot")
		if not dirty and not building and int(snapshot.get("detail_cache_records", 0)) > 0:
			return true
		await get_tree().process_frame
	return false


func _run() -> void:
	var campaign_ready := await _wait_for_campaign_startup()
	_check(campaign_ready, "CampaignState startup workers finish before the Live World performance fixture")
	if not campaign_ready:
		get_tree().quit(1)
		return
	AppSession.live_world_resume_requested = false
	var live_world := LiveWorldScene.instantiate()
	get_tree().root.add_child(live_world)
	var map := await _wait_for_live_world_map(live_world)
	_check(is_instance_valid(map), "performance test uses the production Live World map")
	if not is_instance_valid(map):
		live_world.queue_free()
		await get_tree().process_frame
		get_tree().quit(1)
		return
	live_world.set("_simulation_running", false)
	var terrain_renderer := map.get_node_or_null("HexTerrainTileMapRenderer")
	_check(is_instance_valid(terrain_renderer), "production map owns the native terrain TileMap renderer")
	var tile_set: TileSet = null
	if is_instance_valid(terrain_renderer) and terrain_renderer.has_method("get_tile_set"):
		for _frame in range(1800):
			tile_set = terrain_renderer.call("get_tile_set") as TileSet
			if is_instance_valid(tile_set):
				break
			await get_tree().process_frame
	_check(is_instance_valid(tile_set), "terrain renderer finishes its asynchronous TileSet resource load")
	var shared_runtime_texture_a: Texture2D = null
	var shared_runtime_texture_b: Texture2D = null
	var shared_atlas_sources := is_instance_valid(tile_set) and tile_set.get_source_count() == 6
	if is_instance_valid(tile_set):
		for source_index in range(tile_set.get_source_count()):
			var source_id := tile_set.get_source_id(source_index)
			var atlas_source := tile_set.get_source(source_id) as TileSetAtlasSource
			if not is_instance_valid(atlas_source) or atlas_source.use_texture_padding:
				shared_atlas_sources = false
				continue
			var runtime_texture := atlas_source.get_runtime_texture()
			if source_index in [0, 2, 4]:
				if shared_runtime_texture_a == null:
					shared_runtime_texture_a = runtime_texture
				elif runtime_texture != shared_runtime_texture_a:
					shared_atlas_sources = false
			else:
				if shared_runtime_texture_b == null:
					shared_runtime_texture_b = runtime_texture
				elif runtime_texture != shared_runtime_texture_b:
					shared_atlas_sources = false
	if not shared_atlas_sources or not is_instance_valid(shared_runtime_texture_a) or not is_instance_valid(shared_runtime_texture_b):
		var atlas_debug: Array[String] = []
		if is_instance_valid(tile_set):
			for source_index in range(tile_set.get_source_count()):
				var source_id := tile_set.get_source_id(source_index)
				var atlas_source := tile_set.get_source(source_id) as TileSetAtlasSource
				var runtime_texture: Texture2D = atlas_source.get_runtime_texture() if is_instance_valid(atlas_source) else null
				atlas_debug.append("idx=%d id=%d texture=%s rid=%s size=%s padding=%s" % [source_index, source_id, str(runtime_texture), str(runtime_texture.get_rid()) if is_instance_valid(runtime_texture) else "none", str(runtime_texture.get_size()) if is_instance_valid(runtime_texture) else "none", str(atlas_source.use_texture_padding) if is_instance_valid(atlas_source) else "n/a"])
		print("ATLAS_DIAGNOSTIC=", atlas_debug)
	_check(
		shared_atlas_sources
		and is_instance_valid(shared_runtime_texture_a)
		and is_instance_valid(shared_runtime_texture_b)
		and shared_runtime_texture_a != shared_runtime_texture_b
		and shared_runtime_texture_a.get_width() == 512
		and shared_runtime_texture_a.get_height() == 2048
		and shared_runtime_texture_b.get_width() == 512
		and shared_runtime_texture_b.get_height() == 1728,
		"six terrain sources share two mobile-safe runtime atlas pages without generating six padded copies"
	)
	var initial_requested_lod := int(terrain_renderer.call("get_requested_lod_step")) if is_instance_valid(terrain_renderer) else 1
	var startup_preview_ready := false
	if is_instance_valid(terrain_renderer):
		for _frame in range(1800):
			if float(terrain_renderer.call("get_initial_terrain_preview_ms")) > 0.0:
				startup_preview_ready = true
				break
			await get_tree().process_frame
	_check(startup_preview_ready, "Live World presents an initial coarse terrain preview before baking requested detail")
	if startup_preview_ready:
		_check(int(terrain_renderer.call("get_initial_terrain_preview_lod_step")) == 4, "initial terrain preview uses the lowest-cost existing 4x TileMap LOD")
		_check(float(terrain_renderer.call("get_initial_terrain_preview_ms")) > 0.0, "time to first terrain preview is measured from renderer startup")
		var startup_terrain_stats: Dictionary = terrain_renderer.call("get_live_world_terrain_cache_stats")
		_check(bool(startup_terrain_stats.get("world_overview_ready", false)), "startup preview is a persistent full-world 4x terrain safety layer")
	var initial_lod_ready := await _wait_for_tile_lod(terrain_renderer, initial_requested_lod)
	_check(initial_lod_ready, "requested zoom LOD replaces the coarse startup preview without a blank map")
	_check(float(terrain_renderer.call("get_initial_requested_lod_ready_ms")) > 0.0 if is_instance_valid(terrain_renderer) else false, "time to requested terrain LOD is tracked separately from first preview")

	# Live World must create a visible, switchable profiler even though its HUD path returns early.
	var cache_ready := await _wait_for_cache(map)
	_check(cache_ready, "world-space static cache completes in bounded per-frame slices")
	var detail_cache_ready := await _wait_for_detail_cache(map)
	_check(detail_cache_ready, "city, outpost and location detail cache completes in bounded per-frame slices")
	var overlay := map.get_node_or_null("LiveWorldPerformanceOverlay")
	_check(is_instance_valid(overlay), "Live World installs its performance overlay")
	if is_instance_valid(overlay):
		var panel := overlay.find_child("PerformancePanel", true, false) as Control
		var restore_button := overlay.find_child("RestorePerformancePanel", true, false) as Control
		var copy_button := overlay.find_child("CopyPerformanceReport", true, false) as Control
		var collapse_button := overlay.find_child("CollapsePerformancePanel", true, false) as Control
		var benchmark_button := overlay.find_child("RunPerformanceBenchmark", true, false) as Button
		var benchmark_status := overlay.find_child("PerformanceBenchmarkStatus", true, false) as RichTextLabel
		_check(is_instance_valid(benchmark_button) and benchmark_button.visible, "Live World profiler exposes the 60-second benchmark button")
		_check(is_instance_valid(benchmark_status), "Live World profiler exposes the benchmark result panel")
		_check(is_instance_valid(panel) and not panel.visible and is_instance_valid(restore_button) and restore_button.visible, "Live World profiler starts collapsed so it does not cover the event feed")
		if is_instance_valid(benchmark_button):
			overlay.call("_toggle_benchmark")
			var benchmark_runner: Variant = overlay.get("_benchmark_runner")
			_check(benchmark_runner != null and bool(benchmark_runner.call("is_running")), "overlay benchmark button starts the 60-second harness")
			overlay.call("_toggle_benchmark")
			_check(benchmark_runner != null and not bool(benchmark_runner.call("is_running")), "overlay benchmark button cancels and restores the current session")
			# Completing/cancelling the benchmark deliberately opens its report.
			# Collapse it again before validating the FPS restore-button workflow.
			if is_instance_valid(panel) and panel.visible:
				overlay.call("_toggle_panel")
		_check(is_instance_valid(panel) and not panel.visible and is_instance_valid(restore_button) and restore_button.visible, "profiler returns to its compact state after benchmark cancellation")
		var metrics_scroll := overlay.find_child("PerformanceReportScroll", true, false)
		_check(is_instance_valid(metrics_scroll), "expanded profiler uses a scroll container for long diagnostics")
		_check(is_instance_valid(restore_button), "Live World profiler has a restore control")
		var registered_controls: Array[Control] = overlay.call("get_touch_ui_controls")
		var router := map.get_node_or_null("TouchGestureRouter")
		_check(registered_controls.size() == 2, "profiler exposes panel and restore control to touch routing")
		_check(is_instance_valid(router) and router.get("additional_ui_roots").has(panel) and router.get("additional_ui_roots").has(restore_button), "touch router registers both profiler UI roots")
		_check(is_instance_valid(panel) and panel.mouse_filter == Control.MOUSE_FILTER_STOP, "profiler panel blocks map gesture routing")
		_check(is_instance_valid(restore_button) and restore_button.mouse_filter == Control.MOUSE_FILTER_STOP, "FPS restore button is configured to receive touch input")
		_check(is_instance_valid(copy_button) and copy_button.mouse_filter == Control.MOUSE_FILTER_STOP, "copy report button receives touch input")
		_check(is_instance_valid(collapse_button) and collapse_button.mouse_filter == Control.MOUSE_FILTER_STOP, "hide button receives touch input")
		if is_instance_valid(panel):
			overlay.call("_toggle_panel")
			_check(panel.visible and is_instance_valid(restore_button) and not restore_button.visible, "profiler expands from the compact FPS control")
			if is_instance_valid(router) and is_instance_valid(copy_button):
				_check(bool(router.call("is_pointer_over_ui", copy_button.get_global_rect().get_center())), "copy report touch is classified as UI, not map input")
			if is_instance_valid(router) and is_instance_valid(collapse_button):
				_check(bool(router.call("is_pointer_over_ui", collapse_button.get_global_rect().get_center())), "collapse action is classified as UI, not map input")
			overlay.call("_toggle_panel")
			_check(not panel.visible and is_instance_valid(restore_button) and restore_button.visible, "profiler can be collapsed without disabling sampling")
			if is_instance_valid(router) and is_instance_valid(restore_button):
				_check(bool(router.call("is_pointer_over_ui", restore_button.get_global_rect().get_center())), "FPS restore button remains excluded from map gestures")
			overlay.call("_toggle_panel")
			_check(panel.visible, "profiler can be restored")
			if is_instance_valid(restore_button):
				_check(not restore_button.is_visible_in_tree(), "FPS restore button is hidden while the full panel occupies its former slot")

	var expected_layers := [
		"LiveWorldPoliticalFillCache",
		"LiveWorldCoastlineCache",
		"LiveWorldRoadCache",
		"LiveWorldDiplomacyCache",
		"LiveWorldTerritoryBorderCache",
	]
	for layer_name in expected_layers:
		_check(is_instance_valid(map.get_node_or_null(layer_name)), "%s retained layer exists" % layer_name)

	# Ownership lookup now covers the active world once; it is not restricted to the viewport.
	var all_cells: Array = map.call("_all_live_world_cells")
	var visual_cache: Dictionary = map.get("_live_world_visual_owner_lookup")
	_check(not visual_cache.is_empty(), "full-world visual ownership cache is populated")
	_check(visual_cache.size() == all_cells.size(), "ownership cache covers every active-world cell (%d / %d)" % [visual_cache.size(), all_cells.size()])
	var cache_stats: Dictionary = map.call("get_live_world_cached_layer_stats")
	_check(int(cache_stats.get("cached_polygon_count", -1)) == 0, "political ownership no longer emits per-cell polygons")
	_check(int(cache_stats.get("cached_fill_cell_count", 0)) > 0, "political texture records painted land cells")
	_check(int(cache_stats.get("fill_draw_calls", 0)) == 1, "political fill is rendered by one Sprite2D draw call")
	_check(int(cache_stats.get("fill_revision", 0)) > 0, "political fill texture has an initial cache revision")
	_check(int(cache_stats.get("world_cache_cells", 0)) == all_cells.size(), "retained lines are cached in world coordinates, not only inside the viewport")
	var fill_layer := map.get_node_or_null("LiveWorldPoliticalFillCache")
	var fill_sprite: Sprite2D = null
	if is_instance_valid(fill_layer):
		fill_sprite = fill_layer.get_node_or_null("PoliticalOwnershipTexture") as Sprite2D
	_check(is_instance_valid(fill_sprite) and fill_sprite.texture is ImageTexture, "political fill is stored in one GPU-ready ImageTexture")
	if is_instance_valid(fill_sprite) and fill_sprite.texture is ImageTexture:
		var fill_image := (fill_sprite.texture as ImageTexture).get_image()
		var radius := WorldGeneratorScript.get_active_world_radius()
		_check(fill_image.get_width() == radius * 2 + 1 and fill_image.get_height() == radius * 2 + 1, "ownership texture uses one axial texel per possible hex")
		var water_cell := Vector2i(0, 0)
		for candidate in all_cells:
			if CampaignState.get_world_terrain(candidate) == "water":
				water_cell = candidate
				break
		_check(fill_image.get_pixel(water_cell.x + radius, water_cell.y + radius).a == 0.0, "water cells remain transparent in the ownership texture")

	# Capital assignments remain exact even when the map is not centered on them.
	var all_capitals: Array[Vector2i] = []
	var observer_capital := WorldGeneratorScript.array_to_cell(CampaignState.cities[0].get("cell", []), Vector2i(9999, 9999))
	all_capitals.append(observer_capital)
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		var cities: Array = kingdom.get("cities", [])
		if not cities.is_empty() and cities[0] is Dictionary:
			all_capitals.append(WorldGeneratorScript.array_to_cell(cities[0].get("cell", []), Vector2i(9999, 9999)))
	var capital_owners: Dictionary = map.call("_build_live_world_visual_territories", all_capitals)
	_check(int(capital_owners.get(observer_capital, 999)) == TerritoryCatalogScript.OWNER_PLAYER, "observer capital keeps its owner after cache optimization")
	var preserved_ai_capitals := 0
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		var cities: Array = kingdom.get("cities", [])
		if cities.is_empty() or not cities[0] is Dictionary:
			continue
		var capital := WorldGeneratorScript.array_to_cell(cities[0].get("cell", []), Vector2i(9999, 9999))
		if int(capital_owners.get(capital, 999)) == kingdom_index:
			preserved_ai_capitals += 1
	_check(preserved_ai_capitals >= 6, "nearest-capital ownership remains correct for at least six AI capitals")

	await _settle_camera()
	map.call("set_live_world_zoom", 0.05)
	await _settle_camera()
	var far_lod_ready := await _wait_for_tile_lod(terrain_renderer, 4)
	_check(far_lod_ready, "far overview switches to 4x coarse terrain without clearing the previous layer first")
	if far_lod_ready:
		var far_cells := int(terrain_renderer.call("get_tile_instance_count"))
		var far_sources := int(terrain_renderer.call("get_source_cell_count"))
		_check(far_cells > 0 and far_cells < far_sources / 10, "4x LOD reduces far-view ground cells by more than ten times")
		_check(bool(terrain_renderer.call("is_terrain_view_covered", 0.05, map.get("_camera_center_world"), get_viewport().get_visible_rect().size)), "4x terrain window fully covers the overview viewport")
		_check(int(terrain_renderer.call("get_feature_instance_count")) == 0, "far overview has no decorative feature tiles")
		var far_layer_stats: Dictionary = terrain_renderer.call("get_live_world_terrain_cache_stats")
		_check(int(far_layer_stats.get("visible_ground_layers", 0)) == 1, "far LOD keeps exactly one ground TileMap visible")
		_check(int(far_layer_stats.get("visible_tilemap_layers", 0)) == 1, "far LOD hides every stale cached terrain layer")
		await get_tree().process_frame
		var far_marker_stats: Dictionary = map.call("get_live_world_performance_snapshot")
		if int(far_marker_stats.get("city_markers", 0)) <= 0 or int(far_marker_stats.get("outpost_markers", 0)) != 0:
			print("FAR_MARKER_DIAGNOSTIC=", far_marker_stats.get("city_markers", -1), ",", far_marker_stats.get("outpost_markers", -1), " zoom=", map.get("_map_zoom"), " motion=", map.get("_map_motion_active"))
		_check(int(far_marker_stats.get("city_markers", 0)) > 0 and int(far_marker_stats.get("outpost_markers", 0)) == 0, "far overview keeps settlement dots and suppresses detailed outpost markers")
	var overview_samples: Array = map.call("_get_visible_map_cells")
	_check(overview_samples.size() > 0 and overview_samples.size() < 2000, "overview visible-cell sampling remains bounded (%d cells)" % overview_samples.size())

	# The distant overview now covers zoom 0.30; 0.36 is the dedicated 2x band.
	map.call("set_live_world_zoom", 0.36)
	await _settle_camera()
	var mid_lod_ready := await _wait_for_tile_lod(terrain_renderer, 2)
	_check(mid_lod_ready, "medium zoom switches to 2x coarse terrain")
	if mid_lod_ready:
		var mid_cells := int(terrain_renderer.call("get_tile_instance_count"))
		var mid_sources := int(terrain_renderer.call("get_source_cell_count"))
		_check(mid_cells > 0 and mid_cells < mid_sources / 3, "2x LOD reduces medium-view ground cells by at least three times")
		_check(mid_sources < WorldGeneratorScript.get_active_world_hex_count(), "2x terrain bake samples a camera window, not the full generated world")
		_check(bool(terrain_renderer.call("is_terrain_view_covered", 0.36, map.get("_camera_center_world"), get_viewport().get_visible_rect().size)), "2x terrain window covers the current medium-zoom viewport")
		_check(int(terrain_renderer.call("get_feature_instance_count")) == 0, "medium zoom suppresses decorative feature tiles")
		var mid_layer_stats: Dictionary = terrain_renderer.call("get_live_world_terrain_cache_stats")
		_check(int(mid_layer_stats.get("visible_ground_layers", 0)) == 1, "medium LOD keeps exactly one ground TileMap visible")
		_check(int(mid_layer_stats.get("visible_tilemap_layers", 0)) == 1, "medium LOD hides stale cached terrain backdrops")
		_check(int(mid_layer_stats.get("cached_lod_windows", 0)) == 2, "medium LOD retains its local window plus the persistent world overview")
	var before_camera: Vector2 = map.get("_camera_center_world")
	var before_stats: Dictionary = map.call("get_live_world_performance_snapshot")
	var before_cache_stats: Dictionary = map.call("get_live_world_cached_layer_stats")
	var tile_rebuilds_before_motion := int(terrain_renderer.call("get_lod_rebuild_count"))
	map.call("_pan_map", Vector2(70.0, 24.0))
	_check(map.get("_camera_center_world").is_equal_approx(before_camera), "pan callback does not mutate camera state synchronously")
	await get_tree().process_frame
	var after_apply_camera: Vector2 = map.get("_camera_center_world")
	_check(not after_apply_camera.is_equal_approx(before_camera), "pending pan is applied during _process")
	await get_tree().process_frame
	var after_motion: Dictionary = map.call("get_live_world_performance_snapshot")
	var after_cache_stats: Dictionary = map.call("get_live_world_cached_layer_stats")
	_check(int(after_motion.get("fast_motion_draw_count", 0)) > int(before_stats.get("fast_motion_draw_count", 0)), "camera movement is recorded without rebuilding static map geometry")
	_check(int(after_motion.get("detail_cache_records", 0)) == int(before_stats.get("detail_cache_records", 0)), "city, outpost and location detail records remain present during camera motion")
	_check(int(after_motion.get("fast_cell_draw_count", -1)) == 0, "fast _draw performs zero political cell polygon draws")
	_check(not bool(terrain_renderer.call("is_live_world_rebuild_running")), "TileMap cache bake does not start while the pan gesture is active")
	_check(int(terrain_renderer.call("get_lod_rebuild_count")) == tile_rebuilds_before_motion, "pan keeps the previous TileMap LOD and only changes its transform")
	_check(bool(terrain_renderer.get("_camera_cache_refresh_pending")), "pan coalesces one deferred terrain-cache request until camera settle")
	_check(int(after_cache_stats.get("static_cache_rebuild_count", 0)) == int(before_cache_stats.get("static_cache_rebuild_count", -1)), "camera motion does not rebuild static map caches")
	_check(int(after_cache_stats.get("fill_revision", 0)) == int(before_cache_stats.get("fill_revision", -1)), "camera motion reuses the same ownership texture without re-upload")
	_check(int(after_motion.get("motion_frame_apply_count", 0)) > int(before_stats.get("motion_frame_apply_count", 0)), "camera input is coalesced into per-frame transform updates")
	await _settle_camera()
	var after_cooldown_stats: Dictionary = map.call("get_live_world_cached_layer_stats")
	_check(int(after_cooldown_stats.get("fill_revision", 0)) == int(before_cache_stats.get("fill_revision", -1)), "settling the camera never rebuilds the full-world ownership texture")
	_check(int(after_cooldown_stats.get("world_cache_cells", 0)) == all_cells.size(), "settled line caches continue to cover the full world independent of camera coverage")
	var rebuilds_after_settle := int(after_cooldown_stats.get("static_cache_rebuild_count", 0))
	map.call("_refresh_live_world_static_layers_if_needed")
	await get_tree().process_frame
	var no_op_refresh_stats: Dictionary = map.call("get_live_world_cached_layer_stats")
	_check(int(no_op_refresh_stats.get("static_cache_rebuild_count", 0)) == rebuilds_after_settle, "repeating the settled line-cache refresh performs no redundant rebuild")

	# Maximum zoom follows the same transform-only motion route; close-detail assets stay intact.
	map.call("set_live_world_zoom", 0.56)
	await _settle_camera()
	var full_lod_ready := await _wait_for_tile_lod(terrain_renderer, 1)
	_check(full_lod_ready, "close zoom restores full-resolution terrain")
	if full_lod_ready:
		var close_source_cells := int(terrain_renderer.call("get_source_cell_count"))
		_check(int(terrain_renderer.call("get_tile_instance_count")) >= close_source_cells, "1x LOD draws full-resolution terrain for every source cell in its camera window")
		_check(close_source_cells > 0 and close_source_cells < WorldGeneratorScript.get_active_world_hex_count(), "1x terrain bake remains bounded to the close-zoom camera window")
		_check(bool(terrain_renderer.call("is_terrain_view_covered", 0.56, map.get("_camera_center_world"), get_viewport().get_visible_rect().size)), "1x terrain window fully covers the maximum-zoom viewport")
		_check(int(terrain_renderer.call("get_feature_instance_count")) > 0, "close zoom restores deterministic decorative features")
		_check(int(terrain_renderer.call("get_rendering_quadrant_size")) == 256, "camera-window terrain layers use 256-cell render batches")
		var close_layer_stats: Dictionary = terrain_renderer.call("get_live_world_terrain_cache_stats")
		_check(int(close_layer_stats.get("visible_ground_layers", 0)) == 1, "close LOD keeps exactly one ground TileMap visible")
		_check(int(close_layer_stats.get("visible_feature_layers", 0)) == 1, "close LOD exposes only its matching feature layer")
		_check(int(close_layer_stats.get("visible_tilemap_layers", 0)) == 2, "close LOD renders one ground and one feature layer, never stale LODs")
	# A sudden camera relocation outside the close-detail cache must never expose
	# the renderer's blue background. The persistent full-world overview is swapped
	# in synchronously, then the original local cache is restored synchronously.
	var sharp_pan_origin: Vector2 = map.get("_camera_center_world")
	var sharp_pan_target := sharp_pan_origin + Vector2(3500.0, 0.0)
	if absf(sharp_pan_target.x) > 5000.0:
		sharp_pan_target = sharp_pan_origin - Vector2(3500.0, 0.0)
	var sharp_pan_zoom := float(map.get("_map_zoom"))
	var sharp_pan_viewport := get_viewport().get_visible_rect().size
	terrain_renderer.call("set_live_world_camera_transform_only", sharp_pan_zoom, sharp_pan_target, sharp_pan_viewport)
	var sharp_pan_stats: Dictionary = terrain_renderer.call("get_live_world_terrain_cache_stats")
	_check(not bool(sharp_pan_stats.get("active_layer_covers_view", true)), "test relocation moves beyond the local 1x cache")
	_check(bool(sharp_pan_stats.get("world_overview_visible", false)), "hard camera pan immediately switches to the persistent world overview")
	_check(int(sharp_pan_stats.get("visible_ground_layers", 0)) == 1, "hard camera pan keeps exactly one terrain ground layer visible")
	terrain_renderer.call("set_live_world_camera", sharp_pan_zoom, sharp_pan_target, sharp_pan_viewport)
	var settled_hard_pan_stats: Dictionary = terrain_renderer.call("get_live_world_terrain_cache_stats")
	_check(bool(settled_hard_pan_stats.get("world_overview_visible", false)), "direct camera refresh also switches to the persistent overview before a local rebuild")
	terrain_renderer.call("set_live_world_camera", sharp_pan_zoom, sharp_pan_origin, sharp_pan_viewport)
	var restored_pan_stats: Dictionary = terrain_renderer.call("get_live_world_terrain_cache_stats")
	_check(not bool(restored_pan_stats.get("world_overview_visible", true)), "returning to cached territory immediately restores the sharp local LOD")
	_check(int(restored_pan_stats.get("visible_ground_layers", 0)) == 1, "returning from hard pan never shows overlapping terrain layers")

	var max_zoom_before: Dictionary = map.call("get_live_world_performance_snapshot")
	var max_zoom_cache_before: Dictionary = map.call("get_live_world_cached_layer_stats")
	map.call("_pan_map", Vector2(-50.0, 16.0))
	await get_tree().process_frame
	await get_tree().process_frame
	var max_zoom_after: Dictionary = map.call("get_live_world_performance_snapshot")
	var max_zoom_cache_after: Dictionary = map.call("get_live_world_cached_layer_stats")
	_check(not bool(terrain_renderer.call("is_live_world_rebuild_running")), "small pan inside the pre-baked 1x window does not start another terrain bake")
	var max_zoom_rebuilds := int(terrain_renderer.call("get_lod_rebuild_count"))
	var medium_rebuild_count_before := int(terrain_renderer.call("get_lod_rebuild_count"))
	map.call("set_live_world_zoom", 0.36)
	await _settle_camera()
	var medium_lod_restored := await _wait_for_tile_lod(terrain_renderer, 2)
	_check(medium_lod_restored, "medium zoom rebuilds its LOD after the previous tier was released")
	var medium_restored_stats: Dictionary = terrain_renderer.call("get_live_world_terrain_cache_stats")
	_check(int(terrain_renderer.call("get_lod_rebuild_count")) > medium_rebuild_count_before, "released LOD tier is rebuilt only after camera settle")
	_check(int(medium_restored_stats.get("cached_lod_windows", 0)) == 2, "2x local cache remains allocated alongside the persistent world overview")
	_check(int(medium_restored_stats.get("visible_ground_layers", 0)) == 1 and int(medium_restored_stats.get("visible_feature_layers", 0)) == 0, "2x LOD uses exactly one visible ground layer")
	var close_rebuild_count_before := int(terrain_renderer.call("get_lod_rebuild_count"))
	map.call("set_live_world_zoom", 0.56)
	await _settle_camera()
	var close_lod_restored := await _wait_for_tile_lod(terrain_renderer, 1)
	_check(close_lod_restored, "close zoom rebuilds its LOD after the previous tier was released")
	var close_restored_stats: Dictionary = terrain_renderer.call("get_live_world_terrain_cache_stats")
	_check(int(terrain_renderer.call("get_lod_rebuild_count")) > close_rebuild_count_before, "released 1x LOD is rebuilt only after camera settle")
	_check(int(close_restored_stats.get("cached_lod_windows", 0)) == 2, "1x local cache remains allocated alongside the persistent world overview")
	_check(int(close_restored_stats.get("visible_ground_layers", 0)) == 1 and int(close_restored_stats.get("visible_feature_layers", 0)) == 1, "1x LOD uses one ground and one feature layer")
	_check(int(max_zoom_after.get("fast_cell_draw_count", -1)) == 0, "maximum-zoom fast draw also visits zero political cells")
	_check(int(max_zoom_cache_after.get("fill_revision", 0)) == int(max_zoom_cache_before.get("fill_revision", -1)), "maximum-zoom pan does not rebuild or re-upload the ownership texture")
	_check(int(max_zoom_after.get("last_visible_cell_count", 0)) > 0, "profiler reports visible cells at maximum zoom")
	_check(int(max_zoom_after.get("fast_motion_draw_count", 0)) > int(max_zoom_before.get("fast_motion_draw_count", 0)), "maximum-zoom camera motion uses the same fast path")

	# After movement, screen-to-cell and entity selection must use the transformed camera.
	var viewport_center := get_viewport().get_visible_rect().size * 0.5
	var selected_cell: Vector2i = map.call("_screen_to_cell", viewport_center)
	_check(WorldGeneratorScript.is_inside_world(selected_cell), "screen-to-cell remains valid after camera movement")
	if WorldGeneratorScript.is_inside_world(selected_cell):
		map.call("set_live_world_selected_cell", selected_cell)
		_check(map.get("_live_world_selected_cell") == selected_cell, "cell selection updates after camera movement")
		var selected_entity: Dictionary = map.call("get_live_world_entity_at_screen_position", viewport_center)
		_check(selected_entity.get("cell", Vector2i(9999, 9999)) == selected_cell, "entity hit-testing matches the moved camera transform")

	# Visual army movement is interpolated between authoritative hex positions;
	# the simulation state itself remains cell-based and deterministic.
	var motion_from_cell := Vector2i(0, 0)
	var motion_to_cell := Vector2i(1, 0)
	map.call("set_live_world_army_motion_transitions", {"test:army": motion_from_cell}, {"test:army": motion_to_cell}, 0.50)
	var motion_start: Vector2 = map.call("_get_live_world_army_world_position", "test:army", motion_to_cell)
	_check(motion_start.is_equal_approx(map.call("_hex_world_position", motion_from_cell)), "army animation begins at its previous authoritative hex")
	await get_tree().create_timer(0.16).timeout
	var motion_middle: Vector2 = map.call("_get_live_world_army_world_position", "test:army", motion_to_cell)
	var motion_end: Vector2 = map.call("_hex_world_position", motion_to_cell)
	_check(motion_middle.distance_to(motion_start) > 0.5 and motion_middle.distance_to(motion_end) > 0.5, "army marker moves smoothly between hexes during the turn interval")
	await get_tree().create_timer(0.42).timeout
	var motion_arrived: Vector2 = map.call("_get_live_world_army_world_position", "test:army", motion_to_cell)
	_check(motion_arrived.is_equal_approx(motion_end), "army marker settles exactly on the committed destination hex")
	_check(int(map.call("get_live_world_performance_snapshot").get("army_motion_active", -1)) == 0, "completed army animations release their per-frame redraw work")

	# The controller must keep simulating independently of camera gestures.
	# set_live_world_selected_cell() above marks the camera as moving; a turn must
	# still be submitted and committed without waiting for another touch/pan.
	map.call("set_live_world_selected_cell", motion_to_cell)
	var camera_moving_before_turn := bool(map.call("is_live_world_map_in_motion"))
	var dynamic_revision_before_turn := int(map.call("get_live_world_cached_layer_stats").get("dynamic_state_revision", 0))
	live_world.call("_advance_one_turn")
	var turn_snapshot: Dictionary = live_world.call("get_live_world_performance_snapshot")
	_check(camera_moving_before_turn, "test enters a pending camera gesture before submitting a turn")
	_check(bool(turn_snapshot.get("simulation_task_pending", false)), "WorkerThreadPool accepts a simulation turn while the camera is moving")
	var worker_wait_frames := 0
	turn_snapshot = live_world.call("get_live_world_performance_snapshot")
	while bool(turn_snapshot.get("simulation_task_pending", false)) and worker_wait_frames < 600:
		await get_tree().process_frame
		worker_wait_frames += 1
		turn_snapshot = live_world.call("get_live_world_performance_snapshot")
	_check(not bool(turn_snapshot.get("simulation_task_pending", false)), "WorkerThreadPool completes and commits a Live World turn without waiting for camera input")
	_check(int(turn_snapshot.get("turn_sample_count", 0)) >= 1, "Live World records completed simulation-turn samples")
	_check(float(turn_snapshot.get("last_turn_ms", 0.0)) > 0.0, "Live World reports measured turn-processing milliseconds")
	_check(float(turn_snapshot.get("last_turn_worker_ms", 0.0)) > 0.0, "Live World reports the WorkerThreadPool execution time")
	_check(float(turn_snapshot.get("last_turn_snapshot_ms", -1.0)) >= 0.0, "Live World reports main-thread capture_turn_state plus detached campaign-container setup time")
	_check(float(turn_snapshot.get("last_turn_commit_ms", -1.0)) >= 0.0, "Live World reports cumulative result-application CPU time on the main thread")
	_check(float(turn_snapshot.get("last_turn_commit_frame_max_ms", -1.0)) >= 0.0, "Live World reports the maximum result-application slice in one frame")
	_check(float(turn_snapshot.get("last_turn_block_ms", -1.0)) >= float(turn_snapshot.get("last_turn_commit_frame_max_ms", 0.0)), "Live World reports main-thread blocking at least as large as its maximum commit slice")
	_check(float(turn_snapshot.get("turn_max_5s_ms", 0.0)) >= float(turn_snapshot.get("last_turn_ms", 0.0)), "five-second turn maximum includes the most recent turn")
	var dynamic_revision_after_turn := int(map.call("get_live_world_cached_layer_stats").get("dynamic_state_revision", 0))
	_check(dynamic_revision_after_turn > dynamic_revision_before_turn, "a committed turn invalidates the dynamic map immediately without requiring a camera gesture")

	var final_map_snapshot: Dictionary = map.call("get_live_world_performance_snapshot")
	print("LIVE_WORLD_TOP5_FINAL=", final_map_snapshot.get("performance_top5", []))
	print("LIVE_WORLD_TOP20_FINAL=", map.call("get_performance_cost_tracker").call("get_top_slowest", 20))
	print("LIVE_WORLD_DRAW_COUNTERS_FINAL=", {
		"fast_motion_draw_count": final_map_snapshot.get("fast_motion_draw_count", 0),
		"full_draw_count": final_map_snapshot.get("full_draw_count", 0),
		"last_draw_usec": final_map_snapshot.get("last_draw_usec", 0),
		"last_full_draw_usec": final_map_snapshot.get("last_full_draw_usec", 0),
		"last_cache_rebuild_usec": final_map_snapshot.get("last_cache_rebuild_usec", 0),
		"fill_draw_calls": final_map_snapshot.get("fill_draw_calls", 0),
	})
	live_world.queue_free()
	await get_tree().process_frame
	if _failures > 0:
		printerr("Live World camera performance tests failed: %d / %d" % [_failures, _checks])
		get_tree().quit(1)
	else:
		print("All Live World camera performance tests passed. Checks: %d." % _checks)
		get_tree().quit(0)
