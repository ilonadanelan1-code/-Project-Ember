extends Node2D
class_name HexTerrainTileMapRenderer

## Native TileMap renderer for the 448-tile Hex Terrain Bundle.
## The TileSet uses pointy-top, horizontal-offset hexes. StrategyMap continues
## to own fog of war, city/army markers, roads, borders and touch interaction.

const TILE_SET_PATH := "res://assets/hex_terrain/tileset_64.tres"
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const MapGeometryCatalogScript = preload("res://scripts/map_geometry_catalog.gd")

const LIVE_WORLD_TILE_SLICE_USEC := 1500
const LIVE_WORLD_TILE_FRAME_BUDGET_USEC := 1500
const LIVE_WORLD_TILE_CONNECT_MAX_CELLS := 8
const LIVE_WORLD_CAMERA_CACHE_SETTLE_MSEC := 200
const LIVE_WORLD_TILE_BATCH_CELLS := 8
const LIVE_WORLD_TERRAIN_CACHE_VIEWPORT_FACTOR := 1.10
const LIVE_WORLD_TERRAIN_CACHE_EDGE_MARGIN_HEXES := 6
const LIVE_WORLD_HEX_SIZE := MapGeometryCatalogScript.HEX_SIZE
const LIVE_WORLD_OCEAN_PADDING := 4
const LIVE_WORLD_FEATURE_DENSITY := 0.58
const LIVE_WORLD_FEATURE_MIN_ZOOM := 0.42
const LIVE_WORLD_LOD_2X_MIN_ZOOM := 0.32
const LIVE_WORLD_LOD_1X_MIN_ZOOM := 0.38
const LIVE_WORLD_GROUND_QUADRANT_SIZE := 256
const LIVE_WORLD_FEATURE_QUADRANT_SIZE := 256

const NEIGHBORS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]
const TERRAIN_IDS: Array[int] = [0, 7, 8, 9, 10, 11, 12]
const TERRAIN_PATTERN_KEY_BASE := 13
const TERRAIN_NEIGHBOR_BITS: Array[int] = [
	TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
	TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_SIDE,
	TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_SIDE,
	TileSet.CELL_NEIGHBOR_LEFT_SIDE,
	TileSet.CELL_NEIGHBOR_TOP_LEFT_SIDE,
	TileSet.CELL_NEIGHBOR_TOP_RIGHT_SIDE,
]
const FEATURE_RULES := {
	"plain": {
		"chance": 72,
		"tiles": ["grass_flowers_01", "grass_flowers_02", "bushes_01", "bushes_berries_01", "rocks_01"],
	},
	"forest": {
		"chance": 390,
		"tiles": ["forest_oak_01", "forest_oak_02", "forest_oak_sparse_01", "forest_pine_01", "forest_pine_02", "forest_mixed_01", "forest_autumn_01"],
	},
	"hills": {
		"chance": 170,
		"tiles": ["mountain_small_01", "boulder_field_01", "alpine_pines_01", "mountain_medium_01"],
	},
	"water": {
		"chance": 32,
		"tiles": ["kelp_01", "reef_01", "sea_stacks_01"],
	},
	"marsh": {
		"chance": 190,
		"tiles": ["reeds_01", "reeds_water_01", "cattails_01", "lily_pads_01", "mangrove_01", "willow_01"],
	},
}

var _tile_set: TileSet
var _ground_layer: TileMapLayer
var _feature_layer: TileMapLayer
var _feature_lookup: Dictionary = {}
var _terrain_base_lookup: Dictionary = {}
var _terrain_pattern_lookup: Dictionary = {}
var _terrain_pattern_neighbor_indices: Array[int] = []
var _last_world_seed: int = -1
var _last_generation_version: int = -1
var _last_explored_count: int = -1
var _last_observer_mode: bool = false
var _last_rendered_count: int = 0
var _last_feature_count: int = 0
var _last_source_cell_count: int = 0
var _last_zoom: float = 1.0
var _last_rebuild_ms: float = 0.0
var _last_window_prepare_ms: float = 0.0
var _last_tilemap_batch_apply_ms: float = 0.0
var _last_tilemap_batch_apply_max_ms: float = 0.0
var _last_tilemap_update_ms: float = 0.0
var _last_tilemap_tileset_load_ms: float = 0.0
var _last_tilemap_connect_ms: float = 0.0
var _last_tilemap_connect_calls: int = 0
var _last_tilemap_connect_max_call_ms: float = 0.0
var _last_tilemap_connect_max_cells: int = 0
var _last_tilemap_ground_set_cell_ms: float = 0.0
var _last_tilemap_ground_set_cell_calls: int = 0
var _last_tilemap_ground_set_cell_max_call_ms: float = 0.0
var _last_tilemap_precomputed_cells: int = 0
var _last_tilemap_precomputed_transition_cells: int = 0
var _last_tilemap_transition_cells: int = 0
var _last_tilemap_apply_frame_fragment_max_ms: float = 0.0
var _last_window_apply_batch_count: int = 0
var _last_tilemap_feature_set_cell_ms: float = 0.0
var _last_tilemap_feature_set_cell_calls: int = 0
var _last_tilemap_feature_set_cell_max_call_ms: float = 0.0
var _terrain_connect_adaptive_cells_per_call: int = 1
var _terrain_connect_fast_streak: int = 0
var _explored_rebuild_generation: int = 0
var _explored_rebuild_running: bool = false
var _explored_rebuild_pending: bool = false
var _last_window_render_cell_count: int = 0
var _last_window_static_memory_delta_bytes: int = 0
var _last_window_object_delta: int = 0
var _rebuild_queued: bool = false
var _live_world_map_active: bool = false
var _live_world_rebuild_running: bool = false
var _live_world_rebuild_generation: int = 0
var _last_world_radius: int = -1
var _last_lod_step: int = 1
var _last_camera_center_world: Vector2 = Vector2.ZERO
var _last_viewport_size: Vector2 = Vector2.ZERO
var _pending_map_tiles_request: bool = false
var _pending_map_tiles_cells: Array[Vector2i] = []
var _pending_map_tiles_zoom: float = 1.0
var _pending_map_tiles_center: Vector2 = Vector2.ZERO
var _pending_map_tiles_viewport: Vector2 = Vector2.ZERO
var _lod_rebuild_count: int = 0
var _last_coarse_source_count: int = 0
var _scene_started_usec: int = 0
var _initial_terrain_preview_ms: float = 0.0
var _initial_terrain_preview_lod_step: int = 0
var _initial_requested_lod_ready_ms: float = 0.0
var _terrain_cache_center_world: Vector2 = Vector2.ZERO
var _terrain_cache_half_extent_world: Vector2 = Vector2.ZERO
var _terrain_cache_viewport_size: Vector2 = Vector2.ZERO
var _terrain_lod_window_cache: Dictionary = {}
# A world-wide 4x terrain safety layer remains resident while camera-local LOD
# windows are rebuilt. It prevents the blue background from showing after a
# large pan/flight exposes the edge of the current local cache.
var _world_overview_ground_layer: TileMapLayer
var _world_overview_feature_layer: TileMapLayer
var _world_overview_world_seed: int = -1
var _world_overview_generation_version: int = -1
var _world_overview_radius: int = -1
var _live_world_rebuild_lod_step: int = 0
var _live_world_rebuild_center_world: Vector2 = Vector2.ZERO
var _live_world_rebuild_half_extent_world: Vector2 = Vector2.ZERO
var _live_world_rebuild_is_preview: bool = false
var _camera_cache_refresh_pending: bool = false
var _camera_cache_refresh_deadline_msec: int = 0
var _benchmark_tilemap_connect_ms: float = 0.0
var _benchmark_tilemap_connect_calls: int = 0
var _benchmark_tilemap_connect_max_call_ms: float = 0.0
var _benchmark_tilemap_connect_max_cells: int = 0
var _benchmark_tilemap_ground_set_cell_ms: float = 0.0
var _benchmark_tilemap_ground_set_cell_calls: int = 0
var _benchmark_tilemap_ground_set_cell_max_call_ms: float = 0.0
var _benchmark_tilemap_precomputed_cells: int = 0
var _benchmark_tilemap_precomputed_transition_cells: int = 0
var _benchmark_tilemap_transition_cells: int = 0
var _benchmark_tilemap_apply_frame_fragment_max_ms: float = 0.0
var _benchmark_tilemap_window_apply_ms: float = 0.0
var _benchmark_tilemap_window_apply_max_ms: float = 0.0
var _benchmark_tilemap_window_apply_batches: int = 0
var _benchmark_tilemap_feature_set_cell_ms: float = 0.0
var _benchmark_tilemap_feature_set_cell_calls: int = 0
var _benchmark_tilemap_feature_set_cell_max_call_ms: float = 0.0
var _terrain_build_progress_percent: float = 0.0
var _terrain_build_progress_phase: String = "Ожидание"


func _ready() -> void:
	_scene_started_usec = Time.get_ticks_usec()
	z_index = -2
	set_process(false)
	add_to_group("map_batch_renderer")
	_terrain_build_progress_percent = 1.0
	_terrain_build_progress_phase = "Загрузка атласа тайлов"
	var tileset_load_started_usec := Time.get_ticks_usec()
	var request_error := ResourceLoader.load_threaded_request(TILE_SET_PATH, "TileSet", true)
	if request_error == OK or request_error == ERR_BUSY:
		var load_status := ResourceLoader.load_threaded_get_status(TILE_SET_PATH)
		while load_status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if not is_instance_valid(self) or not is_inside_tree():
				return
			load_status = ResourceLoader.load_threaded_get_status(TILE_SET_PATH)
		if load_status == ResourceLoader.THREAD_LOAD_LOADED:
			_tile_set = ResourceLoader.load_threaded_get(TILE_SET_PATH) as TileSet
	if _tile_set == null:
		# Preserve a safe fallback for platforms or import states which reject a
		# threaded request; the normal Android path should use the async branch.
		_tile_set = load(TILE_SET_PATH) as TileSet
	_last_tilemap_tileset_load_ms = float(Time.get_ticks_usec() - tileset_load_started_usec) / 1000.0
	if _tile_set == null:
		EmberDiagnostics.record_warning_once("terrain-tileset-missing", "Не удалось загрузить набор тайлов карты. Основная сцена останется доступной, но часть рельефа может отсутствовать.", "HexTerrainTileMapRenderer._ready", true)
		push_error("Hex Terrain Bundle TileSet could not be loaded.")
		return

	_ground_layer = TileMapLayer.new()
	_ground_layer.name = "HexTerrainGround"
	_ground_layer.tile_set = _tile_set
	_ground_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground_layer.rendering_quadrant_size = LIVE_WORLD_GROUND_QUADRANT_SIZE
	_ground_layer.z_index = 0
	add_child(_ground_layer)

	_feature_layer = TileMapLayer.new()
	_feature_layer.name = "HexTerrainFeatures"
	_feature_layer.tile_set = _tile_set
	_feature_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_feature_layer.rendering_quadrant_size = LIVE_WORLD_FEATURE_QUADRANT_SIZE
	_feature_layer.z_index = 1
	add_child(_feature_layer)

	_build_feature_lookup()
	_build_terrain_base_lookup()
	# StrategyMap may have submitted the initial camera while this _ready() was
	# suspended waiting for the threaded TileSet load. That early request cannot
	# create layers yet, so replay it now that both TileMapLayers are ready.
	if _live_world_map_active and _last_viewport_size.x > 0.0 and _last_viewport_size.y > 0.0:
		_sync_active_lod_visibility()
		_queue_camera_cache_refresh(true)
	elif _pending_map_tiles_request:
		# The ordinary campaign map can also submit its first visible-cell list
		# while the threaded TileSet load is suspended. Replay only the newest
		# request after the TileMapLayers exist instead of silently losing it.
		var pending_cells: Array[Vector2i] = []
		pending_cells.append_array(_pending_map_tiles_cells)
		var pending_zoom := _pending_map_tiles_zoom
		var pending_center := _pending_map_tiles_center
		var pending_viewport := _pending_map_tiles_viewport
		_pending_map_tiles_request = false
		_pending_map_tiles_cells.clear()
		set_map_tiles(pending_cells, pending_zoom, pending_center, pending_viewport)


func _draw() -> void:
	var background_color := Color("#1c5785") if _live_world_map_active else Color("#111710")
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), background_color, true)


func set_map_tiles(
		visible_cells: Array[Vector2i],
		zoom: float,
		camera_center_world: Vector2,
		viewport_size: Vector2
) -> void:
	_live_world_map_active = false
	_last_zoom = zoom
	_last_lod_step = 1
	_last_source_cell_count = visible_cells.size()
	_pending_map_tiles_cells.clear()
	_pending_map_tiles_cells.append_array(visible_cells)
	_pending_map_tiles_zoom = zoom
	_pending_map_tiles_center = camera_center_world
	_pending_map_tiles_viewport = viewport_size
	_pending_map_tiles_request = true
	_apply_map_transform(zoom, camera_center_world, viewport_size)
	_sync_active_lod_visibility()
	if not is_instance_valid(_ground_layer) or not is_instance_valid(_feature_layer):
		return
	_pending_map_tiles_request = false
	_pending_map_tiles_cells.clear()
	_clear_inactive_lod_windows()
	_feature_layer.visible = zoom >= 0.32

	var explored_count := CampaignState.explored_cells.size()
	var observer_mode := CampaignState.live_world_observer_mode
	if (
		_last_world_seed != CampaignState.world_seed
		or _last_generation_version != CampaignState.world_generation_version
		or _last_explored_count != explored_count
		or observer_mode != _last_observer_mode
	):
		if _explored_rebuild_running:
			_explored_rebuild_pending = true
		elif not _rebuild_queued:
			_rebuild_queued = true
			call_deferred("_rebuild_explored_world")


func set_live_world_camera_transform_only(
		zoom: float,
		camera_center_world: Vector2,
		viewport_size: Vector2
) -> void:
	# Camera-flight/pan path: scale and translate the last complete cache only.
	# The latest target replaces earlier requests; no LOD or tile work starts here.
	_last_zoom = zoom
	_last_camera_center_world = camera_center_world
	_last_viewport_size = viewport_size
	_apply_map_transform(zoom, camera_center_world, viewport_size)
	_sync_active_lod_visibility()
	_queue_camera_cache_refresh(true)


func set_live_world_camera(
		zoom: float,
		camera_center_world: Vector2,
		viewport_size: Vector2
) -> void:
	if not _live_world_map_active:
		_live_world_map_active = true
		queue_redraw()
	_pending_map_tiles_request = false
	_pending_map_tiles_cells.clear()
	_last_zoom = zoom
	_last_camera_center_world = camera_center_world
	_last_viewport_size = viewport_size
	_apply_map_transform(zoom, camera_center_world, viewport_size)
	# Switch to the retained global overview in the same frame when a direct
	# camera update moves outside the active local LOD window.
	_sync_active_lod_visibility()
	if not is_instance_valid(_ground_layer) or not is_instance_valid(_feature_layer):
		return
	# Keep the already-running settle timer. The caller reaches this method once
	# after the camera settles; resetting the timer here would add a second delay.
	_queue_camera_cache_refresh(false)


func _queue_camera_cache_refresh(reset_deadline: bool) -> void:
	var was_pending := _camera_cache_refresh_pending
	_camera_cache_refresh_pending = true
	if reset_deadline or not was_pending:
		_camera_cache_refresh_deadline_msec = Time.get_ticks_msec() + LIVE_WORLD_CAMERA_CACHE_SETTLE_MSEC
	set_process(true)


func _parent_camera_is_moving() -> bool:
	var parent := get_parent()
	return is_instance_valid(parent) and parent.has_method("is_live_world_map_in_motion") and bool(parent.call("is_live_world_map_in_motion"))


func _process(_delta: float) -> void:
	if not _camera_cache_refresh_pending:
		set_process(false)
		return
	var now_msec := Time.get_ticks_msec()
	if _parent_camera_is_moving():
		_camera_cache_refresh_deadline_msec = now_msec + LIVE_WORLD_CAMERA_CACHE_SETTLE_MSEC
		return
	if now_msec < _camera_cache_refresh_deadline_msec:
		return
	if _live_world_rebuild_running:
		# Let the current sliced build finish. Its final coverage check will queue
		# at most one replacement for the newest camera position.
		_camera_cache_refresh_deadline_msec = now_msec + 50
		return
	_refresh_live_world_camera_cache()


func _refresh_live_world_camera_cache() -> void:
	if not is_instance_valid(_ground_layer) or not is_instance_valid(_feature_layer):
		_camera_cache_refresh_pending = false
		set_process(false)
		return
	_sync_active_lod_visibility()
	var radius := WorldGeneratorScript.get_active_world_radius()
	var requested_lod_step := _get_live_world_lod_step(_last_zoom)
	if (
		_terrain_view_is_covered(_last_zoom, _last_camera_center_world, _last_viewport_size, requested_lod_step)
		and _terrain_view_has_prefetch_margin(_last_zoom, _last_camera_center_world, _last_viewport_size)
	):
		_camera_cache_refresh_pending = false
		set_process(false)
		return
	if _activate_cached_lod_window(requested_lod_step, _last_zoom, _last_camera_center_world, _last_viewport_size, radius):
		_camera_cache_refresh_pending = false
		set_process(false)
		return
	if not _rebuild_queued:
		_rebuild_queued = true
		call_deferred("_rebuild_live_world_observer_sliced")
	# The renderer remains alive while the queued/current build is in flight.
	set_process(true)

func _get_live_world_lod_step(zoom: float) -> int:
	if zoom < LIVE_WORLD_LOD_2X_MIN_ZOOM:
		return 4
	if zoom < LIVE_WORLD_LOD_1X_MIN_ZOOM:
		return 2
	return 1


func _create_ground_staging_layer(generation: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = "HexTerrainGround_Staging_%d" % generation
	layer.tile_set = _tile_set
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.rendering_quadrant_size = LIVE_WORLD_GROUND_QUADRANT_SIZE
	layer.z_index = 0
	layer.visible = false
	add_child(layer)
	return layer


func _create_feature_staging_layer(generation: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = "HexTerrainFeatures_Staging_%d" % generation
	layer.tile_set = _tile_set
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.rendering_quadrant_size = LIVE_WORLD_FEATURE_QUADRANT_SIZE
	layer.z_index = 1
	layer.visible = false
	add_child(layer)
	return layer


func _coarse_lod_center_offset_world(lod_step: int) -> Vector2:
	if lod_step <= 1:
		return Vector2.ZERO
	var sample_offset := float(lod_step - 1) * 0.5
	# Axial coordinates use a half-row horizontal stagger. The coarse tile is
	# centered on the mean source-cell position in that axial basis.
	return Vector2(
		51.961524 * (sample_offset + sample_offset * 0.5),
		45.0 * sample_offset
	)


func _world_overview_is_valid() -> bool:
	return (
		is_instance_valid(_world_overview_ground_layer)
		and is_instance_valid(_world_overview_feature_layer)
		and _world_overview_world_seed == CampaignState.world_seed
		and _world_overview_generation_version == CampaignState.world_generation_version
		and _world_overview_radius == WorldGeneratorScript.get_active_world_radius()
	)


func _sync_active_lod_visibility() -> void:
	if not is_inside_tree():
		return
	# The ordinary campaign map uses one ground/features pair rather than the
	# observer LOD cache. Do not apply Live World coverage rules to this path:
	# they intentionally require observer revisions and would hide valid terrain.
	if not _live_world_map_active:
		for child in get_children():
			if child is TileMapLayer:
				child.visible = false
		if is_instance_valid(_ground_layer):
			_ground_layer.visible = true
		if is_instance_valid(_feature_layer):
			_feature_layer.visible = _last_zoom >= LIVE_WORLD_FEATURE_MIN_ZOOM
		return
	var overview_valid := _world_overview_is_valid()
	var requested_lod_step := _get_live_world_lod_step(_last_zoom)
	var local_view_covered := _terrain_view_is_covered(
		_last_zoom, _last_camera_center_world, _last_viewport_size, requested_lod_step
	)
	var use_world_overview := overview_valid and not local_view_covered
	var show_local_features := (
		not use_world_overview
		and local_view_covered
		and _last_lod_step == 1
		and _last_zoom >= LIVE_WORLD_FEATURE_MIN_ZOOM
	)
	# Every camera transform updates both the local window and the world-wide
	# 4x safety layer. If the requested local window does not cover the viewport,
	# switch to the already resident overview in the same frame.
	for child in get_children():
		if child is TileMapLayer:
			child.visible = false
	if use_world_overview:
		_world_overview_ground_layer.visible = true
		_world_overview_feature_layer.visible = false
		return
	if local_view_covered and is_instance_valid(_ground_layer):
		_ground_layer.visible = true
		if is_instance_valid(_feature_layer):
			_feature_layer.visible = show_local_features


func _count_visible_terrain_layers() -> Dictionary:
	var visible_ground := 0
	var visible_features := 0
	for child in get_children():
		if not child is TileMapLayer or not child.visible:
			continue
		if str(child.name).begins_with("HexTerrainGround"):
			visible_ground += 1
		elif str(child.name).begins_with("HexTerrainFeatures"):
			visible_features += 1
	return {
		"visible_ground_layers": visible_ground,
		"visible_feature_layers": visible_features,
		"visible_tilemap_layers": visible_ground + visible_features,
	}


func _apply_ground_layer_transform(
		target_layer: TileMapLayer,
		lod_step: int,
		zoom: float,
		camera_center_world: Vector2,
		viewport_size: Vector2
) -> void:
	if not is_instance_valid(target_layer):
		return
	var tile_scale := Vector2(51.961524 / 64.0, 45.0 / 48.0) * maxf(zoom, 0.001)
	var screen_origin := viewport_size * 0.5 - camera_center_world * zoom
	var ground_scale := tile_scale * float(maxi(1, lod_step))
	var ground_zero := target_layer.map_to_local(Vector2i.ZERO)
	var coarse_offset := _coarse_lod_center_offset_world(lod_step) * zoom
	target_layer.scale = ground_scale
	target_layer.position = screen_origin + coarse_offset - ground_zero * ground_scale


func _apply_map_transform(zoom: float, camera_center_world: Vector2, viewport_size: Vector2) -> void:
	var tile_scale := Vector2(51.961524 / 64.0, 45.0 / 48.0) * maxf(zoom, 0.001)
	var screen_origin := viewport_size * 0.5 - camera_center_world * zoom
	_apply_ground_layer_transform(_ground_layer, _last_lod_step, zoom, camera_center_world, viewport_size)
	if is_instance_valid(_feature_layer):
		var feature_zero := _feature_layer.map_to_local(Vector2i.ZERO)
		_feature_layer.scale = tile_scale
		_feature_layer.position = screen_origin - feature_zero * tile_scale
	if _world_overview_is_valid() and _world_overview_ground_layer != _ground_layer:
		_apply_ground_layer_transform(_world_overview_ground_layer, 4, zoom, camera_center_world, viewport_size)


func _record_performance_sample(scope_name: String, started_usec: int) -> void:
	var parent := get_parent()
	if is_instance_valid(parent) and parent.has_method("get_performance_cost_tracker"):
		var tracker_value: Variant = parent.call("get_performance_cost_tracker")
		if is_instance_valid(tracker_value) and tracker_value.has_method("record_usec"):
			tracker_value.call("record_usec", scope_name, Time.get_ticks_usec() - started_usec)


func _prune_inactive_lod_windows(keep_lod_step: int) -> void:
	for key_value in _terrain_lod_window_cache.keys():
		var key := int(key_value)
		var entry: Dictionary = _terrain_lod_window_cache.get(key, {})
		var is_persistent_overview: bool = (
			key == 4
			and entry.get("ground_layer") == _world_overview_ground_layer
			and _world_overview_is_valid()
		)
		if key == keep_lod_step or is_persistent_overview:
			continue
		_terrain_lod_window_cache.erase(key)
		var cached_ground := entry.get("ground_layer") as TileMapLayer
		var cached_features := entry.get("feature_layer") as TileMapLayer
		if is_instance_valid(cached_ground) and cached_ground != _ground_layer:
			cached_ground.visible = false
			cached_ground.queue_free()
		if is_instance_valid(cached_features) and cached_features != _feature_layer:
			cached_features.visible = false
			cached_features.queue_free()


func _is_terrain_layer_cached(layer: TileMapLayer) -> bool:
	if not is_instance_valid(layer):
		return false
	for entry_value in _terrain_lod_window_cache.values():
		var entry: Dictionary = entry_value
		if entry.get("ground_layer") == layer or entry.get("feature_layer") == layer:
			return true
	return false


func _clear_inactive_lod_windows() -> void:
	if _live_world_rebuild_running:
		_live_world_rebuild_generation += 1
	_rebuild_queued = false
	for entry_value in _terrain_lod_window_cache.values():
		var entry: Dictionary = entry_value
		var cached_ground: TileMapLayer = entry.get("ground_layer") as TileMapLayer
		var cached_features: TileMapLayer = entry.get("feature_layer") as TileMapLayer
		if is_instance_valid(cached_ground) and cached_ground != _ground_layer:
			cached_ground.queue_free()
		if is_instance_valid(cached_features) and cached_features != _feature_layer:
			cached_features.queue_free()
	_terrain_lod_window_cache.clear()
	_world_overview_ground_layer = null
	_world_overview_feature_layer = null
	_world_overview_world_seed = -1
	_world_overview_generation_version = -1
	_world_overview_radius = -1


func _activate_cached_lod_window(
		requested_lod_step: int,
		zoom: float,
		camera_center_world: Vector2,
		viewport_size: Vector2,
		radius: int
) -> bool:
	if not _terrain_lod_window_cache.has(requested_lod_step):
		return false
	var entry: Dictionary = _terrain_lod_window_cache[requested_lod_step]
	if (
		int(entry.get("world_seed", -1)) != CampaignState.world_seed
		or int(entry.get("generation_version", -1)) != CampaignState.world_generation_version
		or int(entry.get("radius", -1)) != radius
	):
		return false
	var cached_ground := entry.get("ground_layer") as TileMapLayer
	var cached_features := entry.get("feature_layer") as TileMapLayer
	if not is_instance_valid(cached_ground) or not is_instance_valid(cached_features):
		_terrain_lod_window_cache.erase(requested_lod_step)
		return false
	var coverage_center: Vector2 = entry.get("cache_center", Vector2.ZERO)
	var coverage_half_extent: Vector2 = entry.get("cache_half_extent", Vector2.ZERO)
	var cached_is_world_overview := (
		requested_lod_step == 4
		and cached_ground == _world_overview_ground_layer
		and _world_overview_is_valid()
	)
	if cached_is_world_overview:
		if not _world_overview_contains_camera(camera_center_world):
			return false
	elif not _terrain_view_fits_coverage(zoom, camera_center_world, viewport_size, coverage_center, coverage_half_extent):
		return false

	# A tier switch can happen while another tier's sliced bake is suspended.
	# Invalidate that job; its coroutine will free its staging layers on resume.
	if _live_world_rebuild_running:
		_live_world_rebuild_generation += 1
	_rebuild_queued = false
	if is_instance_valid(_ground_layer) and _ground_layer != cached_ground:
		_ground_layer.visible = false
	if is_instance_valid(_feature_layer) and _feature_layer != cached_features:
		_feature_layer.visible = false
	_ground_layer = cached_ground
	_feature_layer = cached_features
	_last_lod_step = requested_lod_step
	_last_rendered_count = int(entry.get("rendered_tiles", 0))
	_last_feature_count = int(entry.get("feature_tiles", 0))
	_last_source_cell_count = int(entry.get("source_cells", 0))
	_last_world_seed = CampaignState.world_seed
	_last_generation_version = CampaignState.world_generation_version
	_last_world_radius = radius
	_last_observer_mode = true
	_terrain_cache_center_world = coverage_center
	_terrain_cache_half_extent_world = coverage_half_extent
	_terrain_cache_viewport_size = entry.get("viewport_size", viewport_size)
	_apply_map_transform(zoom, camera_center_world, viewport_size)
	_sync_active_lod_visibility()
	_prune_inactive_lod_windows(requested_lod_step)
	return true


func _world_overview_half_extent_world(radius: int) -> Vector2:
	var padded_radius := float(maxi(1, radius + LIVE_WORLD_OCEAN_PADDING + 2))
	# The axial hex radius has a 1.5R horizontal projection and an R vertical
	# projection. A 1.6 safety factor also covers the ocean rim and coarse LOD.
	return Vector2(
		sqrt(3.0) * LIVE_WORLD_HEX_SIZE * padded_radius * 1.6,
		LIVE_WORLD_HEX_SIZE * padded_radius * 1.6
	)


func _world_overview_source_bounds(radius: int) -> Rect2i:
	var extent := maxi(1, radius + LIVE_WORLD_OCEAN_PADDING + 2)
	return Rect2i(Vector2i(-extent, -extent), Vector2i(extent * 2 + 1, extent * 2 + 1))


func _world_overview_contains_camera(camera_center_world: Vector2) -> bool:
	if not _world_overview_is_valid():
		return false
	var overview_half_extent := _world_overview_half_extent_world(_world_overview_radius)
	return absf(camera_center_world.x) <= overview_half_extent.x and absf(camera_center_world.y) <= overview_half_extent.y


func invalidate_world() -> void:
	# A fresh campaign can have the same seed and explored-cell count as the
	# previous run. Explicit invalidation prevents stale TileMap cells surviving.
	_clear_inactive_lod_windows()
	_last_world_seed = -1
	_last_generation_version = -1
	_last_explored_count = -1
	_last_world_radius = -1
	_last_rendered_count = 0
	_last_feature_count = 0
	_last_source_cell_count = 0
	_terrain_cache_center_world = Vector2.ZERO
	_terrain_cache_half_extent_world = Vector2.ZERO
	_sync_active_lod_visibility()
	_queue_camera_cache_refresh(false)


func _terrain_cache_half_extent_for_view(zoom: float, viewport_size: Vector2) -> Vector2:
	var safe_zoom := maxf(zoom, 0.001)
	return viewport_size * (0.5 * LIVE_WORLD_TERRAIN_CACHE_VIEWPORT_FACTOR / safe_zoom) + Vector2.ONE * (LIVE_WORLD_HEX_SIZE * LIVE_WORLD_TERRAIN_CACHE_EDGE_MARGIN_HEXES)


func _terrain_source_bounds(center_world: Vector2, cache_half_extent: Vector2, radius: int) -> Rect2i:
	var axial_r := (2.0 / 3.0) * center_world.y / LIVE_WORLD_HEX_SIZE
	var axial_q := center_world.x / (sqrt(3.0) * LIVE_WORLD_HEX_SIZE) - axial_r * 0.5
	var q_extent := (cache_half_extent.x / sqrt(3.0) + cache_half_extent.y / 3.0) / LIVE_WORLD_HEX_SIZE
	var r_extent := (2.0 / 3.0) * cache_half_extent.y / LIVE_WORLD_HEX_SIZE
	var world_padding := LIVE_WORLD_OCEAN_PADDING + LIVE_WORLD_TERRAIN_CACHE_EDGE_MARGIN_HEXES + 2
	var q_min := maxi(-radius - world_padding, floori(axial_q - q_extent) - 2)
	var q_max := mini(radius + world_padding, ceili(axial_q + q_extent) + 2)
	var r_min := maxi(-radius - world_padding, floori(axial_r - r_extent) - 2)
	var r_max := mini(radius + world_padding, ceili(axial_r + r_extent) + 2)
	return Rect2i(Vector2i(q_min, r_min), Vector2i(maxi(0, q_max - q_min + 1), maxi(0, r_max - r_min + 1)))


func _terrain_view_fits_coverage(
		zoom: float,
		camera_center_world: Vector2,
		viewport_size: Vector2,
		coverage_center: Vector2,
		coverage_half_extent: Vector2
) -> bool:
	var needed_half_extent := viewport_size * (0.5 / maxf(zoom, 0.001)) + Vector2.ONE * (LIVE_WORLD_HEX_SIZE * 2.5)
	var center_delta := Vector2(absf(camera_center_world.x - coverage_center.x), absf(camera_center_world.y - coverage_center.y))
	return (
		center_delta.x + needed_half_extent.x <= coverage_half_extent.x
		and center_delta.y + needed_half_extent.y <= coverage_half_extent.y
	)


func _terrain_view_is_covered(
		zoom: float,
		camera_center_world: Vector2,
		viewport_size: Vector2,
		required_lod_step: int
) -> bool:
	if (
		_last_rendered_count <= 0
		or _last_lod_step != required_lod_step
		or _last_world_seed != CampaignState.world_seed
		or _last_generation_version != CampaignState.world_generation_version
		or _last_world_radius != WorldGeneratorScript.get_active_world_radius()
		or not _last_observer_mode
	):
		return false
	if required_lod_step == 4 and _world_overview_is_valid() and _ground_layer == _world_overview_ground_layer:
		# Outside-world viewport pixels intentionally show the ocean background.
		# The overview need only contain the clamped camera center, not the entire viewport.
		return _world_overview_contains_camera(camera_center_world)
	return _terrain_view_fits_coverage(
		zoom, camera_center_world, viewport_size,
		_terrain_cache_center_world, _terrain_cache_half_extent_world
	)


func _terrain_view_has_prefetch_margin(zoom: float, camera_center_world: Vector2, viewport_size: Vector2) -> bool:
	if _last_lod_step == 4 and _world_overview_is_valid() and _ground_layer == _world_overview_ground_layer:
		return _world_overview_contains_camera(camera_center_world)
	if _terrain_cache_half_extent_world == Vector2.ZERO:
		return false
	var needed_half_extent := viewport_size * (0.5 / maxf(zoom, 0.001)) + Vector2.ONE * (LIVE_WORLD_HEX_SIZE * 2.5)
	var center_delta := Vector2(absf(camera_center_world.x - _terrain_cache_center_world.x), absf(camera_center_world.y - _terrain_cache_center_world.y))
	var remaining_x := _terrain_cache_half_extent_world.x - center_delta.x - needed_half_extent.x
	var remaining_y := _terrain_cache_half_extent_world.y - center_delta.y - needed_half_extent.y
	# Start preparing the neighbouring window while at least three hexes of
	# safety remain; the current window stays visible until the replacement swaps.
	var prefetch_margin := LIVE_WORLD_HEX_SIZE * 3.0
	return remaining_x >= prefetch_margin and remaining_y >= prefetch_margin


func is_terrain_view_covered(zoom: float, camera_center_world: Vector2, viewport_size: Vector2) -> bool:
	return _terrain_view_is_covered(zoom, camera_center_world, viewport_size, _get_live_world_lod_step(zoom))


func _rebuild_live_world_observer_sliced() -> void:
	_rebuild_queued = false
	if _live_world_rebuild_running or not is_instance_valid(_ground_layer) or not is_instance_valid(_feature_layer):
		return
	if _parent_camera_is_moving():
		_queue_camera_cache_refresh(true)
		return
	var requested_lod_step := _get_live_world_lod_step(_last_zoom)
	if (
		_world_overview_is_valid()
		and _terrain_view_is_covered(_last_zoom, _last_camera_center_world, _last_viewport_size, requested_lod_step)
		and _terrain_view_has_prefetch_margin(_last_zoom, _last_camera_center_world, _last_viewport_size)
	):
		return
	if _activate_cached_lod_window(requested_lod_step, _last_zoom, _last_camera_center_world, _last_viewport_size, WorldGeneratorScript.get_active_world_radius()):
		return
	_live_world_rebuild_running = true
	_terrain_build_progress_percent = 0.0
	_terrain_build_progress_phase = "Сбор исходных данных"
	_live_world_rebuild_generation += 1
	var generation := _live_world_rebuild_generation
	var radius := WorldGeneratorScript.get_active_world_radius()
	var needs_world_overview := not _world_overview_is_valid()
	var initial_coarse_preview := needs_world_overview
	var target_lod_step := 4 if needs_world_overview else requested_lod_step
	var build_camera_center := Vector2.ZERO if needs_world_overview else _last_camera_center_world
	var build_zoom := _last_zoom
	var build_viewport_size := _last_viewport_size
	var build_coverage_half_extent := (
		_world_overview_half_extent_world(radius)
		if needs_world_overview
		else _terrain_cache_half_extent_for_view(build_zoom, build_viewport_size)
	)
	_live_world_rebuild_lod_step = target_lod_step
	_live_world_rebuild_center_world = build_camera_center
	_live_world_rebuild_half_extent_world = build_coverage_half_extent
	_live_world_rebuild_is_preview = initial_coarse_preview
	var prepare_window_started_usec := Time.get_ticks_usec()
	var window_static_memory_before := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var window_object_count_before := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var source_bounds := (
		_world_overview_source_bounds(radius)
		if needs_world_overview
		else _terrain_source_bounds(build_camera_center, build_coverage_half_extent, radius)
	)
	var next_ground_layer := _create_ground_staging_layer(generation)
	var next_feature_layer := _create_feature_staging_layer(generation)
	var started_usec := Time.get_ticks_usec()
	_last_window_prepare_ms = 0.0
	_last_tilemap_batch_apply_ms = 0.0
	_last_tilemap_batch_apply_max_ms = 0.0
	_last_tilemap_update_ms = 0.0
	_last_tilemap_connect_ms = 0.0
	_last_tilemap_connect_calls = 0
	_last_tilemap_connect_max_call_ms = 0.0
	_last_tilemap_connect_max_cells = 0
	_last_tilemap_ground_set_cell_ms = 0.0
	_last_tilemap_ground_set_cell_calls = 0
	_last_tilemap_ground_set_cell_max_call_ms = 0.0
	_last_tilemap_precomputed_cells = 0
	_last_tilemap_precomputed_transition_cells = 0
	_last_tilemap_transition_cells = 0
	_last_tilemap_apply_frame_fragment_max_ms = 0.0
	_last_window_apply_batch_count = 0
	_last_tilemap_feature_set_cell_ms = 0.0
	_last_tilemap_feature_set_cell_calls = 0
	_last_tilemap_feature_set_cell_max_call_ms = 0.0
	var slice_started_usec := started_usec
	_record_performance_sample("tilemap_window_prepare", prepare_window_started_usec)
	var world_seed := CampaignState.world_seed
	var generation_version := CampaignState.world_generation_version
	var cells: Array[Vector2i] = []
	var outer_ocean_cells: Array[Vector2i] = []
	var terrain_by_cell: Dictionary = {}
	var processed_count := 0
	var source_cell_count := 0
	var q_end := source_bounds.position.x + source_bounds.size.x - 1
	var r_end := source_bounds.position.y + source_bounds.size.y - 1
	var source_total := maxi(1, source_bounds.size.x * source_bounds.size.y)

	# The first 4x pass samples the complete world into a persistent safety layer.
	# Later detail passes sample only a camera window; political/simulation data
	# remain full-world and independent of the disposable local TileMap cache.
	for q in range(source_bounds.position.x, q_end + 1):
		for r in range(source_bounds.position.y, r_end + 1):
			var cell := Vector2i(q, r)
			var distance := WorldGeneratorScript.hex_distance(Vector2i.ZERO, cell)
			if distance <= radius:
				source_cell_count += 1
				if not initial_coarse_preview:
					cells.append(cell)
					terrain_by_cell[cell] = CampaignState.get_world_terrain(cell)
			elif not initial_coarse_preview and distance <= radius + LIVE_WORLD_OCEAN_PADDING:
				outer_ocean_cells.append(cell)
				terrain_by_cell[cell] = "water"
			processed_count += 1
			if processed_count % 32 == 0:
				_terrain_build_progress_percent = 5.0 + 15.0 * float(processed_count) / float(source_total)
			if processed_count % 32 == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_TILE_SLICE_USEC:
				var slice_elapsed := Time.get_ticks_usec() - slice_started_usec
				_last_window_prepare_ms += float(slice_elapsed) / 1000.0
				_record_performance_sample("tilemap_window_prepare_slice", slice_started_usec)
				await get_tree().process_frame
				if not is_instance_valid(self):
					return
				if generation != _live_world_rebuild_generation or not is_inside_tree():
					next_ground_layer.queue_free()
					next_feature_layer.queue_free()
					_live_world_rebuild_running = false
					return
				slice_started_usec = Time.get_ticks_usec()

	_terrain_build_progress_percent = 20.0
	_terrain_build_progress_phase = "Подготовка сетки рельефа"
	var render_terrain_by_cell: Dictionary = terrain_by_cell
	var render_cells: Array[Vector2i] = []
	if initial_coarse_preview or target_lod_step > 1:
		render_terrain_by_cell = {}
		var coarse_q_start := floori(float(source_bounds.position.x) / float(target_lod_step)) - 1
		var coarse_q_end := ceili(float(q_end) / float(target_lod_step)) + 1
		var coarse_r_start := floori(float(source_bounds.position.y) / float(target_lod_step)) - 1
		var coarse_r_end := ceili(float(r_end) / float(target_lod_step)) + 1
		var coarse_processed := 0
		var coarse_total := maxi(1, (coarse_q_end - coarse_q_start + 1) * (coarse_r_end - coarse_r_start + 1))
		for coarse_q in range(coarse_q_start, coarse_q_end + 1):
			for coarse_r in range(coarse_r_start, coarse_r_end + 1):
				var coarse_cell := Vector2i(coarse_q, coarse_r)
				var sample_origin := coarse_cell * target_lod_step
				var sample_center := sample_origin + Vector2i(target_lod_step >> 1, target_lod_step >> 1)
				if WorldGeneratorScript.hex_distance(Vector2i.ZERO, sample_center) > radius + LIVE_WORLD_OCEAN_PADDING + target_lod_step:
					continue
				var terrain_counts: Dictionary = {}
				if initial_coarse_preview:
					var sample_points: Array[Vector2i] = [
						sample_origin + Vector2i(1, 1),
						sample_origin + Vector2i(3, 1),
						sample_origin + Vector2i(1, 3),
						sample_origin + Vector2i(3, 3),
						sample_center,
					]
					for source_cell in sample_points:
						var terrain_kind := "water" if WorldGeneratorScript.hex_distance(Vector2i.ZERO, source_cell) > radius else CampaignState.get_world_terrain(source_cell)
						terrain_counts[terrain_kind] = int(terrain_counts.get(terrain_kind, 0)) + 1
				else:
					for sample_q in range(target_lod_step):
						for sample_r in range(target_lod_step):
							var source_cell := sample_origin + Vector2i(sample_q, sample_r)
							var terrain_kind := str(terrain_by_cell.get(source_cell, "water"))
							terrain_counts[terrain_kind] = int(terrain_counts.get(terrain_kind, 0)) + 1
				var selected_terrain := "water"
				var selected_count := -1
				for terrain_key in terrain_counts.keys():
					var candidate_count := int(terrain_counts[terrain_key])
					var candidate_kind := str(terrain_key)
					if candidate_count > selected_count or (candidate_count == selected_count and candidate_kind == "water"):
						selected_count = candidate_count
						selected_terrain = candidate_kind
				render_terrain_by_cell[coarse_cell] = selected_terrain
				render_cells.append(coarse_cell)
				coarse_processed += 1
				if coarse_processed % 8 == 0:
					_terrain_build_progress_percent = 20.0 + 20.0 * float(coarse_processed) / float(coarse_total)
				if coarse_processed % 8 == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_TILE_SLICE_USEC:
					_last_window_prepare_ms += float(Time.get_ticks_usec() - slice_started_usec) / 1000.0
					_record_performance_sample("tilemap_window_prepare_slice", slice_started_usec)
					await get_tree().process_frame
					if not is_instance_valid(self):
						return
					if generation != _live_world_rebuild_generation or not is_inside_tree():
						next_ground_layer.queue_free()
						next_feature_layer.queue_free()
						_live_world_rebuild_running = false
						return
					slice_started_usec = Time.get_ticks_usec()
	else:
		render_cells.append_array(cells)
		render_cells.append_array(outer_ocean_cells)

	_terrain_build_progress_percent = 40.0
	_terrain_build_progress_phase = "Расчёт переходов рельефа"
	var ground_by_cell: Dictionary = {}
	for index in range(render_cells.size()):
		var cell: Vector2i = render_cells[index]
		ground_by_cell[cell] = _terrain_id_for_cell(cell, str(render_terrain_by_cell.get(cell, "plain")), render_terrain_by_cell)
		if index % 32 == 0:
			_terrain_build_progress_percent = 40.0 + 10.0 * float(index + 1) / float(maxi(1, render_cells.size()))
		if index % 32 == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_TILE_SLICE_USEC:
			_last_window_prepare_ms += float(Time.get_ticks_usec() - slice_started_usec) / 1000.0
			_record_performance_sample("tilemap_window_prepare_slice", slice_started_usec)
			await get_tree().process_frame
			if not is_instance_valid(self):
				return
			if generation != _live_world_rebuild_generation or not is_inside_tree():
				next_ground_layer.queue_free()
				next_feature_layer.queue_free()
				_live_world_rebuild_running = false
				return
			slice_started_usec = Time.get_ticks_usec()

	_terrain_build_progress_percent = 50.0
	_terrain_build_progress_phase = "Укладка тайлов земли"
	var terrain_apply_ok := await _apply_terrain_cells_chunked(
		next_ground_layer,
		render_cells,
		ground_by_cell,
		generation,
		true
	)
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if not terrain_apply_ok:
		next_ground_layer.queue_free()
		next_feature_layer.queue_free()
		_live_world_rebuild_running = false
		return

	if target_lod_step == 1:
		_terrain_build_progress_percent = 90.0
		_terrain_build_progress_phase = "Детали рельефа"
		var feature_apply_ok := await _place_live_world_features_sliced(
			next_feature_layer,
			render_cells,
			ground_by_cell,
			render_terrain_by_cell,
			generation,
			true
		)
		if not is_instance_valid(self) or not is_inside_tree():
			return
		if not feature_apply_ok:
			next_ground_layer.queue_free()
			next_feature_layer.queue_free()
			_live_world_rebuild_running = false
			return

	# TileMapLayer batches internal quadrant updates at frame boundaries. Do not
	# force a whole-layer update_internals() here; let the engine finish its
	# incremental work while the previous complete window remains visible.
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_instance_valid(next_ground_layer) or not is_inside_tree():
		return
	if generation != _live_world_rebuild_generation:
		next_ground_layer.queue_free()
		next_feature_layer.queue_free()
		_live_world_rebuild_running = false
		return
	_last_tilemap_update_ms = 0.0
	_terrain_build_progress_percent = 100.0
	_terrain_build_progress_phase = "Первый слой готов"
	_last_window_render_cell_count = render_cells.size()
	if generation != _live_world_rebuild_generation or not is_inside_tree():
		next_ground_layer.queue_free()
		next_feature_layer.queue_free()
		_live_world_rebuild_running = false
		return
	if world_seed != CampaignState.world_seed or generation_version != CampaignState.world_generation_version or radius != WorldGeneratorScript.get_active_world_radius():
		next_ground_layer.queue_free()
		next_feature_layer.queue_free()
		_live_world_rebuild_running = false
		_queue_camera_cache_refresh(false)
		return

	# Do not swap in a tile window which no longer covers the viewport after a
	# long pinch/pan gesture. Keep the old image, then bake once around the latest camera.
	if (
		(not initial_coarse_preview and _get_live_world_lod_step(_last_zoom) != target_lod_step)
		or (not initial_coarse_preview and not _terrain_view_fits_coverage(_last_zoom, _last_camera_center_world, _last_viewport_size, build_camera_center, build_coverage_half_extent))
	):
		next_ground_layer.queue_free()
		next_feature_layer.queue_free()
		_live_world_rebuild_running = false
		_queue_camera_cache_refresh(false)
		return

	# Position the staging layers for the latest camera state before the atomic swap.
	var tile_scale := Vector2(51.961524 / 64.0, 45.0 / 48.0) * maxf(_last_zoom, 0.001)
	var screen_origin := _last_viewport_size * 0.5 - _last_camera_center_world * _last_zoom
	var ground_scale := tile_scale * float(target_lod_step)
	var ground_zero := next_ground_layer.map_to_local(Vector2i.ZERO)
	var feature_zero := next_feature_layer.map_to_local(Vector2i.ZERO)
	var coarse_offset := _coarse_lod_center_offset_world(target_lod_step) * _last_zoom
	next_ground_layer.scale = ground_scale
	next_ground_layer.position = screen_origin + coarse_offset - ground_zero * ground_scale
	next_feature_layer.scale = tile_scale
	next_feature_layer.position = screen_origin - feature_zero * tile_scale

	var previous_ground_layer := _ground_layer
	var previous_feature_layer := _feature_layer
	next_ground_layer.visible = false
	next_feature_layer.visible = false
	_ground_layer = next_ground_layer
	_feature_layer = next_feature_layer
	_last_lod_step = target_lod_step
	_last_rendered_count = render_cells.size()
	_last_feature_count = _last_tilemap_feature_set_cell_calls
	_last_source_cell_count = source_cell_count
	_last_world_seed = world_seed
	_last_generation_version = generation_version
	_last_explored_count = CampaignState.explored_cells.size()
	_last_observer_mode = true
	_last_world_radius = radius
	_last_window_static_memory_delta_bytes = int(Performance.get_monitor(Performance.MEMORY_STATIC)) - window_static_memory_before
	_last_window_object_delta = int(Performance.get_monitor(Performance.OBJECT_COUNT)) - window_object_count_before
	_terrain_cache_center_world = build_camera_center
	_terrain_cache_half_extent_world = build_coverage_half_extent
	_terrain_cache_viewport_size = build_viewport_size
	_last_rebuild_ms = float(Time.get_ticks_usec() - started_usec) / 1000.0
	_last_coarse_source_count = render_cells.size()
	_lod_rebuild_count += 1
	if initial_coarse_preview:
		_world_overview_ground_layer = next_ground_layer
		_world_overview_feature_layer = next_feature_layer
		_world_overview_world_seed = world_seed
		_world_overview_generation_version = generation_version
		_world_overview_radius = radius
	if _initial_terrain_preview_ms <= 0.0:
		_initial_terrain_preview_ms = float(Time.get_ticks_usec() - _scene_started_usec) / 1000.0
	if _initial_terrain_preview_lod_step <= 0:
		_initial_terrain_preview_lod_step = target_lod_step
	if target_lod_step == requested_lod_step and _initial_requested_lod_ready_ms <= 0.0:
		_initial_requested_lod_ready_ms = float(Time.get_ticks_usec() - _scene_started_usec) / 1000.0
	var replaced_entry: Dictionary = _terrain_lod_window_cache.get(target_lod_step, {})
	_terrain_lod_window_cache[target_lod_step] = {
		"ground_layer": _ground_layer,
		"feature_layer": _feature_layer,
		"cache_center": _terrain_cache_center_world,
		"cache_half_extent": _terrain_cache_half_extent_world,
		"viewport_size": _terrain_cache_viewport_size,
		"world_seed": world_seed,
		"generation_version": generation_version,
		"radius": radius,
		"source_cells": _last_source_cell_count,
		"rendered_tiles": _last_rendered_count,
		"feature_tiles": _last_feature_count,
	}
	if is_instance_valid(previous_ground_layer) and previous_ground_layer != _ground_layer and not _is_terrain_layer_cached(previous_ground_layer):
		previous_ground_layer.visible = false
		previous_ground_layer.queue_free()
	if is_instance_valid(previous_feature_layer) and previous_feature_layer != _feature_layer and not _is_terrain_layer_cached(previous_feature_layer):
		previous_feature_layer.visible = false
		previous_feature_layer.queue_free()
	var replaced_ground := replaced_entry.get("ground_layer") as TileMapLayer
	var replaced_features := replaced_entry.get("feature_layer") as TileMapLayer
	if is_instance_valid(replaced_ground) and replaced_ground != _ground_layer and replaced_ground != previous_ground_layer and not _is_terrain_layer_cached(replaced_ground):
		replaced_ground.queue_free()
	if is_instance_valid(replaced_features) and replaced_features != _feature_layer and replaced_features != previous_feature_layer and not _is_terrain_layer_cached(replaced_features):
		replaced_features.queue_free()
	_prune_inactive_lod_windows(target_lod_step)
	_apply_map_transform(_last_zoom, _last_camera_center_world, _last_viewport_size)
	_sync_active_lod_visibility()
	_live_world_rebuild_running = false

	# Pan-only movement within the pre-baked margin remains transform-only.
	# If zoom-out or a large pan has exposed the cache edge, schedule one new window.
	if (
		not _terrain_view_is_covered(_last_zoom, _last_camera_center_world, _last_viewport_size, _get_live_world_lod_step(_last_zoom))
		or not _terrain_view_has_prefetch_margin(_last_zoom, _last_camera_center_world, _last_viewport_size)
	):
		_queue_camera_cache_refresh(false)
	else:
		_camera_cache_refresh_pending = false
		set_process(false)

func _record_performance_elapsed(scope_name: String, elapsed_usec: int) -> void:
	var parent := get_parent()
	if not is_instance_valid(parent) or not parent.has_method("get_performance_cost_tracker"):
		return
	var tracker_value: Variant = parent.call("get_performance_cost_tracker")
	if is_instance_valid(tracker_value) and tracker_value.has_method("record_usec"):
		tracker_value.call("record_usec", scope_name, maxi(0, elapsed_usec))


func _is_terrain_apply_valid(
		target_layer: TileMapLayer,
		generation: int,
		validate_generation: bool,
		validate_explored_generation: bool = false
) -> bool:
	if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(target_layer):
		return false
	if validate_generation and generation != _live_world_rebuild_generation:
		return false
	if validate_explored_generation and generation != _explored_rebuild_generation:
		return false
	return true


func _apply_terrain_cells_chunked(
		target_layer: TileMapLayer,
		render_cells: Array[Vector2i],
		ground_by_cell: Dictionary,
		generation: int = -1,
		validate_generation: bool = false,
		validate_explored_generation: bool = false
) -> bool:
	var terrain_0: Array[Vector2i] = []
	var terrain_7: Array[Vector2i] = []
	var terrain_8: Array[Vector2i] = []
	var terrain_9: Array[Vector2i] = []
	var terrain_10: Array[Vector2i] = []
	var terrain_11: Array[Vector2i] = []
	var terrain_12: Array[Vector2i] = []
	var terrain_groups: Array = [terrain_0, terrain_7, terrain_8, terrain_9, terrain_10, terrain_11, terrain_12]
	var precomputed_cells: Array[Vector2i] = []
	var precomputed_source_ids := PackedInt32Array()
	var precomputed_atlas_coords: Array[Vector2i] = []
	var precomputed_uniform_flags := PackedByteArray()
	var frame_slice_started_usec := Time.get_ticks_usec()

	# Resolve exact six-sided patterns against the authored TileSet atlas first.
	# Store direct writes until after fallback Terrain Connect calls: those calls
	# can re-evaluate adjacent cells, so exact atlas cells must be applied last.
	for index in range(render_cells.size()):
		if not _is_terrain_apply_valid(target_layer, generation, validate_generation, validate_explored_generation):
			return false
		var cell: Vector2i = render_cells[index]
		var terrain_id := int(ground_by_cell.get(cell, 7))
		var neighbor_terrains_by_direction: Array[int] = []
		var is_uniform_pattern := true
		for direction in NEIGHBORS:
			var neighbor_cell: Vector2i = cell + direction
			# A missing outer-window neighbor is treated as the same terrain. The
			# window has an ocean/prefetch margin, so this only affects its hidden rim.
			var neighbor_terrain := int(ground_by_cell.get(neighbor_cell, terrain_id))
			neighbor_terrains_by_direction.append(neighbor_terrain)
			if neighbor_terrain != terrain_id:
				is_uniform_pattern = false
		var neighbor_terrains_for_pattern: Array[int] = []
		if _terrain_pattern_neighbor_indices.size() == NEIGHBORS.size():
			for direction_index in _terrain_pattern_neighbor_indices:
				neighbor_terrains_for_pattern.append(neighbor_terrains_by_direction[direction_index])
		else:
			neighbor_terrains_for_pattern = neighbor_terrains_by_direction
		var pattern_key := _make_terrain_pattern_key(terrain_id, neighbor_terrains_for_pattern)
		var choices_value: Variant = _terrain_pattern_lookup.get(pattern_key, []) if _terrain_pattern_neighbor_indices.size() == NEIGHBORS.size() else []
		if _terrain_pattern_neighbor_indices.size() != NEIGHBORS.size() and is_uniform_pattern:
			choices_value = _terrain_base_lookup.get(terrain_id, [])
		var used_precomputed_pattern := false
		if choices_value is Array and not (choices_value as Array).is_empty():
			var pattern_choices: Array = choices_value
			var variation_key := (cell.x * 73856093) ^ (cell.y * 19349663) ^ (CampaignState.world_seed * 83492791)
			var pattern_info: Dictionary = pattern_choices[posmod(variation_key, pattern_choices.size())]
			var pattern_source_id := int(pattern_info.get("source_id", -1))
			var pattern_atlas_coords: Vector2i = pattern_info.get("atlas_coords", Vector2i.ZERO)
			precomputed_cells.append(cell)
			precomputed_source_ids.append(pattern_source_id)
			precomputed_atlas_coords.append(pattern_atlas_coords)
			precomputed_uniform_flags.append(1 if is_uniform_pattern else 0)
			used_precomputed_pattern = true
		if not used_precomputed_pattern:
			_append_ground_cell_to_batches(
				terrain_id,
				_axial_to_offset(cell),
				terrain_0, terrain_7, terrain_8, terrain_9, terrain_10, terrain_11, terrain_12
			)
			_last_tilemap_transition_cells += 1
			_benchmark_tilemap_transition_cells += 1
		if Time.get_ticks_usec() - frame_slice_started_usec >= LIVE_WORLD_TILE_FRAME_BUDGET_USEC:
			_record_tilemap_apply_frame_fragment(frame_slice_started_usec)
			await get_tree().process_frame
			if not _is_terrain_apply_valid(target_layer, generation, validate_generation, validate_explored_generation):
				return false
			frame_slice_started_usec = Time.get_ticks_usec()

	# First apply only atlas combinations that are not represented in the bundle.
	# The adaptive batch remains a fallback, not the normal world-rendering path.
	for group_index in range(terrain_groups.size()):
		var terrain_group: Array = terrain_groups[group_index]
		var terrain_id := TERRAIN_IDS[group_index]
		if terrain_group.is_empty():
			continue
		var group_offset := 0
		while group_offset < terrain_group.size():
			if not _is_terrain_apply_valid(target_layer, generation, validate_generation, validate_explored_generation):
				return false
			var call_count := mini(_terrain_connect_adaptive_cells_per_call, terrain_group.size() - group_offset)
			var terrain_chunk: Array[Vector2i] = []
			for cell_index in range(group_offset, group_offset + call_count):
				var terrain_cell: Vector2i = terrain_group[cell_index]
				terrain_chunk.append(terrain_cell)
			var call_started_usec := Time.get_ticks_usec()
			target_layer.set_cells_terrain_connect(terrain_chunk, 0, terrain_id, false)
			var call_elapsed_usec := Time.get_ticks_usec() - call_started_usec
			var call_elapsed_ms := float(call_elapsed_usec) / 1000.0
			_last_tilemap_connect_ms += call_elapsed_ms
			_last_tilemap_connect_calls += 1
			_last_tilemap_connect_max_call_ms = maxf(_last_tilemap_connect_max_call_ms, call_elapsed_ms)
			_last_tilemap_connect_max_cells = maxi(_last_tilemap_connect_max_cells, terrain_chunk.size())
			_benchmark_tilemap_connect_ms += call_elapsed_ms
			_benchmark_tilemap_connect_calls += 1
			_benchmark_tilemap_connect_max_call_ms = maxf(_benchmark_tilemap_connect_max_call_ms, call_elapsed_ms)
			_benchmark_tilemap_connect_max_cells = maxi(_benchmark_tilemap_connect_max_cells, terrain_chunk.size())
			_record_performance_elapsed("tilemap_set_cells_terrain_connect", call_elapsed_usec)
			_record_tilemap_window_apply_batch(call_elapsed_usec)
			if call_elapsed_usec > 2000:
				_terrain_connect_adaptive_cells_per_call = maxi(1, floori(float(_terrain_connect_adaptive_cells_per_call) * 0.5))
				_terrain_connect_fast_streak = 0
			elif call_elapsed_usec < 650:
				_terrain_connect_fast_streak += 1
				if _terrain_connect_fast_streak >= 12:
					_terrain_connect_adaptive_cells_per_call = mini(LIVE_WORLD_TILE_CONNECT_MAX_CELLS, _terrain_connect_adaptive_cells_per_call + 1)
					_terrain_connect_fast_streak = 0
			else:
				_terrain_connect_fast_streak = 0
			group_offset += terrain_chunk.size()
			if Time.get_ticks_usec() - frame_slice_started_usec >= LIVE_WORLD_TILE_FRAME_BUDGET_USEC:
				_record_tilemap_apply_frame_fragment(frame_slice_started_usec)
				await get_tree().process_frame
				if not _is_terrain_apply_valid(target_layer, generation, validate_generation, validate_explored_generation):
					return false
				frame_slice_started_usec = Time.get_ticks_usec()

	# Apply every exact atlas tile last, so a fallback connection pass cannot
	# overwrite a neighboring precomputed coast, corner or biome transition.
	var set_cell_batch_usec := 0
	var set_cell_batch_count := 0
	for precomputed_index in range(precomputed_cells.size()):
		if not _is_terrain_apply_valid(target_layer, generation, validate_generation, validate_explored_generation):
			return false
		var cell := precomputed_cells[precomputed_index]
		var set_cell_started_usec := Time.get_ticks_usec()
		target_layer.set_cell(
			_axial_to_offset(cell),
			precomputed_source_ids[precomputed_index],
			precomputed_atlas_coords[precomputed_index]
		)
		var set_cell_elapsed_usec := Time.get_ticks_usec() - set_cell_started_usec
		var set_cell_elapsed_ms := float(set_cell_elapsed_usec) / 1000.0
		_last_tilemap_ground_set_cell_ms += set_cell_elapsed_ms
		_last_tilemap_ground_set_cell_calls += 1
		_last_tilemap_ground_set_cell_max_call_ms = maxf(_last_tilemap_ground_set_cell_max_call_ms, set_cell_elapsed_ms)
		_benchmark_tilemap_ground_set_cell_ms += set_cell_elapsed_ms
		_benchmark_tilemap_ground_set_cell_calls += 1
		_benchmark_tilemap_ground_set_cell_max_call_ms = maxf(_benchmark_tilemap_ground_set_cell_max_call_ms, set_cell_elapsed_ms)
		_record_performance_elapsed("tilemap_ground_set_cell_precomputed", set_cell_elapsed_usec)
		set_cell_batch_usec += set_cell_elapsed_usec
		set_cell_batch_count += 1
		if precomputed_uniform_flags[precomputed_index] == 1:
			_last_tilemap_precomputed_cells += 1
			_benchmark_tilemap_precomputed_cells += 1
		else:
			_last_tilemap_precomputed_transition_cells += 1
			_benchmark_tilemap_precomputed_transition_cells += 1
		if set_cell_batch_count >= LIVE_WORLD_TILE_BATCH_CELLS:
			_record_tilemap_window_apply_batch(set_cell_batch_usec)
			set_cell_batch_usec = 0
			set_cell_batch_count = 0
		if Time.get_ticks_usec() - frame_slice_started_usec >= LIVE_WORLD_TILE_FRAME_BUDGET_USEC:
			_record_tilemap_apply_frame_fragment(frame_slice_started_usec)
			await get_tree().process_frame
			if not _is_terrain_apply_valid(target_layer, generation, validate_generation, validate_explored_generation):
				return false
			frame_slice_started_usec = Time.get_ticks_usec()
	if set_cell_batch_count > 0:
		_record_tilemap_window_apply_batch(set_cell_batch_usec)
	_record_tilemap_apply_frame_fragment(frame_slice_started_usec)
	return true

func _record_tilemap_window_apply_batch(batch_cpu_usec: int) -> void:
	var elapsed_ms := float(maxi(0, batch_cpu_usec)) / 1000.0
	_last_tilemap_batch_apply_ms += elapsed_ms
	_last_tilemap_batch_apply_max_ms = maxf(_last_tilemap_batch_apply_max_ms, elapsed_ms)
	_last_window_apply_batch_count += 1
	_benchmark_tilemap_window_apply_ms += elapsed_ms
	_benchmark_tilemap_window_apply_max_ms = maxf(_benchmark_tilemap_window_apply_max_ms, elapsed_ms)
	_benchmark_tilemap_window_apply_batches += 1
	_record_performance_elapsed("tilemap_window_apply_batch", maxi(0, batch_cpu_usec))


func _record_tilemap_apply_frame_fragment(frame_started_usec: int) -> void:
	var elapsed_usec := maxi(0, Time.get_ticks_usec() - frame_started_usec)
	var elapsed_ms := float(elapsed_usec) / 1000.0
	_last_tilemap_apply_frame_fragment_max_ms = maxf(_last_tilemap_apply_frame_fragment_max_ms, elapsed_ms)
	_benchmark_tilemap_apply_frame_fragment_max_ms = maxf(_benchmark_tilemap_apply_frame_fragment_max_ms, elapsed_ms)


func _place_live_world_features_sliced(
		target_layer: TileMapLayer,
		render_cells: Array[Vector2i],
		ground_by_cell: Dictionary,
		terrain_by_cell: Dictionary,
		generation: int,
		validate_generation: bool,
		validate_explored_generation: bool = false
) -> bool:
	var frame_slice_started_usec := Time.get_ticks_usec()
	for index in range(render_cells.size()):
		if not _is_terrain_apply_valid(target_layer, generation, validate_generation, validate_explored_generation):
			return false
		var cell: Vector2i = render_cells[index]
		if validate_generation and index % 32 == 0:
			_terrain_build_progress_percent = 90.0 + 9.0 * float(index + 1) / float(maxi(1, render_cells.size()))
		if WorldGeneratorScript.is_inside_world(cell) and _is_uniform_ground_cell(cell, ground_by_cell):
			_try_place_feature(cell, str(terrain_by_cell.get(cell, "plain")), LIVE_WORLD_FEATURE_DENSITY, target_layer)
		if Time.get_ticks_usec() - frame_slice_started_usec >= LIVE_WORLD_TILE_FRAME_BUDGET_USEC:
			await get_tree().process_frame
			if not _is_terrain_apply_valid(target_layer, generation, validate_generation, validate_explored_generation):
				return false
			frame_slice_started_usec = Time.get_ticks_usec()
	return true


func _append_ground_cell_to_batches(
		terrain_id: int,
		cell: Vector2i,
		terrain_0: Array[Vector2i],
		terrain_7: Array[Vector2i],
		terrain_8: Array[Vector2i],
		terrain_9: Array[Vector2i],
		terrain_10: Array[Vector2i],
		terrain_11: Array[Vector2i],
		terrain_12: Array[Vector2i]
) -> void:
	match terrain_id:
		0:
			terrain_0.append(cell)
		7:
			terrain_7.append(cell)
		8:
			terrain_8.append(cell)
		9:
			terrain_9.append(cell)
		10:
			terrain_10.append(cell)
		11:
			terrain_11.append(cell)
		12:
			terrain_12.append(cell)
		_:
			terrain_11.append(cell)


func _rebuild_explored_world() -> void:
	_rebuild_queued = false
	if not is_instance_valid(_ground_layer) or not is_instance_valid(_feature_layer) or _explored_rebuild_running:
		return
	_explored_rebuild_running = true
	_explored_rebuild_generation += 1
	var generation := _explored_rebuild_generation
	var started_usec := Time.get_ticks_usec()
	var next_ground_layer := _create_ground_staging_layer(generation)
	var next_feature_layer := _create_feature_staging_layer(generation)
	_last_tilemap_batch_apply_ms = 0.0
	_last_tilemap_batch_apply_max_ms = 0.0
	_last_tilemap_connect_ms = 0.0
	_last_tilemap_connect_calls = 0
	_last_tilemap_connect_max_call_ms = 0.0
	_last_tilemap_connect_max_cells = 0
	_last_tilemap_ground_set_cell_ms = 0.0
	_last_tilemap_ground_set_cell_calls = 0
	_last_tilemap_ground_set_cell_max_call_ms = 0.0
	_last_tilemap_precomputed_cells = 0
	_last_tilemap_precomputed_transition_cells = 0
	_last_tilemap_transition_cells = 0
	_last_tilemap_apply_frame_fragment_max_ms = 0.0
	_last_window_apply_batch_count = 0
	_last_tilemap_feature_set_cell_ms = 0.0
	_last_tilemap_feature_set_cell_calls = 0
	_last_tilemap_feature_set_cell_max_call_ms = 0.0
	var cells: Array[Vector2i] = []
	var terrain_by_cell: Dictionary = {}
	var frame_slice_started_usec := Time.get_ticks_usec()
	if CampaignState.live_world_observer_mode:
		# Observer visibility is intentionally virtual: do not populate the normal
		# explored_cells save data. Build the terrain atlas from the full active world.
		var radius := WorldGeneratorScript.get_active_world_radius()
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var cell := Vector2i(q, r)
				if not WorldGeneratorScript.is_inside_world(cell):
					continue
				cells.append(cell)
				terrain_by_cell[cell] = CampaignState.get_world_terrain(cell)
				if cells.size() % 32 == 0 and Time.get_ticks_usec() - frame_slice_started_usec >= LIVE_WORLD_TILE_FRAME_BUDGET_USEC:
					await get_tree().process_frame
					if not is_instance_valid(self) or generation != _explored_rebuild_generation:
						next_ground_layer.queue_free()
						next_feature_layer.queue_free()
						_explored_rebuild_running = false
						return
					frame_slice_started_usec = Time.get_ticks_usec()
	else:
		for encoded_value in CampaignState.explored_cells.keys():
			var cell := WorldGeneratorScript.decode_cell(int(encoded_value))
			if cell == Vector2i(9999, 9999):
				continue
			cells.append(cell)
			terrain_by_cell[cell] = CampaignState.get_world_terrain(cell)
			if cells.size() % 32 == 0 and Time.get_ticks_usec() - frame_slice_started_usec >= LIVE_WORLD_TILE_FRAME_BUDGET_USEC:
				await get_tree().process_frame
				if not is_instance_valid(self) or generation != _explored_rebuild_generation:
					next_ground_layer.queue_free()
					next_feature_layer.queue_free()
					_explored_rebuild_running = false
					return
				frame_slice_started_usec = Time.get_ticks_usec()
	if not CampaignState.live_world_observer_mode:
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			if a.x == b.x:
				return a.y < b.y
			return a.x < b.x
		)

	var ground_by_cell: Dictionary = {}
	for cell in cells:
		ground_by_cell[cell] = _terrain_id_for_cell(cell, str(terrain_by_cell.get(cell, "plain")), terrain_by_cell)
		if Time.get_ticks_usec() - frame_slice_started_usec >= LIVE_WORLD_TILE_FRAME_BUDGET_USEC:
			await get_tree().process_frame
			if not is_instance_valid(self) or generation != _explored_rebuild_generation:
				next_ground_layer.queue_free()
				next_feature_layer.queue_free()
				_explored_rebuild_running = false
				return
			frame_slice_started_usec = Time.get_ticks_usec()

	var terrain_apply_ok := await _apply_terrain_cells_chunked(
		next_ground_layer, cells, ground_by_cell, generation, false, true
	)
	if not terrain_apply_ok or not is_instance_valid(self) or generation != _explored_rebuild_generation:
		next_ground_layer.queue_free()
		next_feature_layer.queue_free()
		_explored_rebuild_running = false
		return
	if not CampaignState.live_world_observer_mode:
		var feature_apply_ok := await _place_live_world_features_sliced(
			next_feature_layer, cells, ground_by_cell, terrain_by_cell, generation, false, true
		)
		if not is_instance_valid(self) or not is_inside_tree():
			return
		if not feature_apply_ok:
			next_ground_layer.queue_free()
			next_feature_layer.queue_free()
			_explored_rebuild_running = false
			return

	# Allow TileMapLayer's deferred quadrant work to complete without forcing a
	# synchronous full-layer update_internals() on the main thread.
	await get_tree().process_frame
	if not is_instance_valid(self) or generation != _explored_rebuild_generation:
		next_ground_layer.queue_free()
		next_feature_layer.queue_free()
		_explored_rebuild_running = false
		return
	var previous_ground := _ground_layer
	var previous_features := _feature_layer
	next_ground_layer.visible = true
	next_feature_layer.visible = _last_zoom >= LIVE_WORLD_FEATURE_MIN_ZOOM and not CampaignState.live_world_observer_mode
	_ground_layer = next_ground_layer
	_feature_layer = next_feature_layer
	_last_rendered_count = cells.size()
	_last_feature_count = _last_tilemap_feature_set_cell_calls
	_last_world_seed = CampaignState.world_seed
	_last_generation_version = CampaignState.world_generation_version
	_last_explored_count = CampaignState.explored_cells.size()
	_last_observer_mode = CampaignState.live_world_observer_mode
	_last_rebuild_ms = float(Time.get_ticks_usec() - started_usec) / 1000.0
	_apply_map_transform(_last_zoom, _last_camera_center_world, _last_viewport_size)
	if is_instance_valid(previous_ground) and previous_ground != _ground_layer:
		previous_ground.visible = false
		previous_ground.queue_free()
	if is_instance_valid(previous_features) and previous_features != _feature_layer:
		previous_features.visible = false
		previous_features.queue_free()
	_explored_rebuild_running = false
	if _explored_rebuild_pending:
		_explored_rebuild_pending = false
		_rebuild_queued = true
		call_deferred("_rebuild_explored_world")


func _terrain_id_for_cell(cell: Vector2i, terrain_kind: String, terrain_by_cell: Dictionary) -> int:
	match terrain_kind:
		"water":
			return 8 if _has_explored_land_neighbor(cell, terrain_by_cell) else 7
		"farmland":
			# A narrow sandy rim makes the land/water transition readable at
			# continent scale without changing the simulation terrain value.
			if _has_neighbor_kind(cell, terrain_by_cell, ["water"]):
				return 9
			# Dirt blends into grass. Where it would touch an unsupported ground
			# (rock or marsh), use grass for this edge cell as a connector.
			return 11 if _has_neighbor_kind(cell, terrain_by_cell, ["hills", "marsh"]) else 0
		"plain", "forest":
			return 9 if _has_neighbor_kind(cell, terrain_by_cell, ["water"]) else 11
		"hills":
			return 11 if _has_neighbor_kind(cell, terrain_by_cell, ["water", "marsh", "farmland"]) else 12
		"marsh":
			return 11 if _has_neighbor_kind(cell, terrain_by_cell, ["hills", "farmland"]) else 10
		_:
			return 11


func _has_neighbor_kind(cell: Vector2i, terrain_by_cell: Dictionary, kinds: Array) -> bool:
	for direction in NEIGHBORS:
		var neighbor: Vector2i = cell + direction
		if terrain_by_cell.has(neighbor) and kinds.has(str(terrain_by_cell[neighbor])):
			return true
	return false


func _has_explored_land_neighbor(cell: Vector2i, terrain_by_cell: Dictionary) -> bool:
	for direction in NEIGHBORS:
		var neighbor: Vector2i = cell + direction
		if not terrain_by_cell.has(neighbor):
			continue
		if str(terrain_by_cell[neighbor]) != "water":
			return true
	return false


func _is_uniform_ground_cell(cell: Vector2i, ground_by_cell: Dictionary) -> bool:
	if not ground_by_cell.has(cell):
		return false
	var center_ground := int(ground_by_cell[cell])
	for direction in NEIGHBORS:
		var neighbor: Vector2i = cell + direction
		if not ground_by_cell.has(neighbor) or int(ground_by_cell[neighbor]) != center_ground:
			return false
	return true


func _axial_to_offset(cell: Vector2i) -> Vector2i:
	# Odd rows shift right by half a tile. floori also handles negative rows.
	return Vector2i(cell.x + floori(float(cell.y) / 2.0), cell.y)


func _offset_to_axial(cell: Vector2i) -> Vector2i:
	return Vector2i(cell.x - floori(float(cell.y) / 2.0), cell.y)


func _build_terrain_base_lookup() -> void:
	_terrain_base_lookup.clear()
	_terrain_pattern_lookup.clear()
	_terrain_pattern_neighbor_indices.clear()
	if not is_instance_valid(_tile_set):
		return
	if is_instance_valid(_ground_layer):
		var origin_offset := _axial_to_offset(Vector2i.ZERO)
		for neighbor_bit in TERRAIN_NEIGHBOR_BITS:
			var neighbor_offset: Vector2i = _ground_layer.get_neighbor_cell(origin_offset, neighbor_bit)
			var neighbor_axial := _offset_to_axial(neighbor_offset)
			var direction_index := NEIGHBORS.find(neighbor_axial)
			if direction_index < 0:
				_terrain_pattern_neighbor_indices.clear()
				break
			_terrain_pattern_neighbor_indices.append(direction_index)
	if _terrain_pattern_neighbor_indices.size() != NEIGHBORS.size():
		EmberDiagnostics.record_warning_once(
			"terrain-neighbor-pattern-map-invalid",
			"Не удалось сопоставить стороны TileSet с соседями гекс-сетки. Для переходов будет использован штатный Terrain Connect.",
			"HexTerrainTileMapRenderer._build_terrain_base_lookup",
			true
		)
	for source_index in range(_tile_set.get_source_count()):
		var source_id := _tile_set.get_source_id(source_index)
		var atlas := _tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas == null:
			continue
		for tile_index in range(atlas.get_tiles_count()):
			var atlas_coords: Vector2i = atlas.get_tile_id(tile_index)
			var tile_data := atlas.get_tile_data(atlas_coords, 0)
			if tile_data == null or tile_data.get_terrain_set() != 0:
				continue
			var terrain_id := tile_data.get_terrain()
			if terrain_id < 0:
				continue
			var neighbor_terrains: Array[int] = []
			var has_complete_pattern := true
			for neighbor_bit in TERRAIN_NEIGHBOR_BITS:
				if not tile_data.is_valid_terrain_peering_bit(neighbor_bit):
					has_complete_pattern = false
					break
				neighbor_terrains.append(tile_data.get_terrain_peering_bit(neighbor_bit))
			if not has_complete_pattern or neighbor_terrains.size() != NEIGHBORS.size():
				continue
			var pattern_key := _make_terrain_pattern_key(terrain_id, neighbor_terrains)
			if not _terrain_pattern_lookup.has(pattern_key):
				_terrain_pattern_lookup[pattern_key] = []
			var pattern_variants: Array = _terrain_pattern_lookup[pattern_key]
			pattern_variants.append({
				"source_id": source_id,
				"atlas_coords": atlas_coords,
			})
			var is_uniform_base := true
			for neighbor_terrain in neighbor_terrains:
				if neighbor_terrain != terrain_id:
					is_uniform_base = false
					break
			if is_uniform_base and TERRAIN_IDS.has(terrain_id):
				if not _terrain_base_lookup.has(terrain_id):
					_terrain_base_lookup[terrain_id] = []
				var base_variants: Array = _terrain_base_lookup[terrain_id]
				base_variants.append({
					"source_id": source_id,
					"atlas_coords": atlas_coords,
				})
	for terrain_id in TERRAIN_IDS:
		if not _terrain_base_lookup.has(terrain_id):
			EmberDiagnostics.record_warning_once(
				"terrain-base-missing-%d" % terrain_id,
				"В атласе не найден базовый тайл для типа рельефа %d. Для этих клеток будет использован Terrain Connect." % terrain_id,
				"HexTerrainTileMapRenderer._build_terrain_base_lookup",
				true
			)


func _make_terrain_pattern_key(terrain_id: int, neighbor_terrains: Array[int]) -> int:
	var pattern_key := terrain_id
	for neighbor_terrain in neighbor_terrains:
		pattern_key = pattern_key * TERRAIN_PATTERN_KEY_BASE + neighbor_terrain
	return pattern_key


func _build_feature_lookup() -> void:
	_feature_lookup.clear()
	for source_index in range(_tile_set.get_source_count()):
		var source_id := _tile_set.get_source_id(source_index)
		var atlas := _tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas == null:
			continue
		# TileSetAtlasSource inherits TileSetSource; enumerate its indexed tile IDs.
		for tile_index in range(atlas.get_tiles_count()):
			var atlas_coords: Vector2i = atlas.get_tile_id(tile_index)
			var tile_data := atlas.get_tile_data(atlas_coords, 0)
			if tile_data == null:
				continue
			var full_name := str(tile_data.get_custom_data("tile_name"))
			if full_name.is_empty():
				continue
			var name_parts := full_name.split("/")
			var short_name := str(name_parts[name_parts.size() - 1])
			_feature_lookup[short_name] = {
				"source_id": source_id,
				"atlas_coords": atlas_coords,
			}


func _try_place_feature(cell: Vector2i, terrain_kind: String, chance_scale: float = 1.0, target_layer: TileMapLayer = null) -> void:
	if not FEATURE_RULES.has(terrain_kind):
		return
	var rule: Dictionary = FEATURE_RULES[terrain_kind]
	var mixed := (cell.x * 73856093) ^ (cell.y * 19349663) ^ (CampaignState.world_seed * 83492791)
	var feature_chance := clampi(roundi(float(rule["chance"]) * clampf(chance_scale, 0.0, 1.0)), 0, 1000)
	if posmod(mixed, 1000) >= feature_chance:
		return
	var choices: Array = rule["tiles"]
	var tile_name := str(choices[posmod(floori(float(mixed) / 1009.0), choices.size())])
	if not _feature_lookup.has(tile_name):
		return
	var info: Dictionary = _feature_lookup[tile_name]
	var destination_layer := target_layer if is_instance_valid(target_layer) else _feature_layer
	if is_instance_valid(destination_layer):
		var set_cell_started_usec := Time.get_ticks_usec()
		destination_layer.set_cell(_axial_to_offset(cell), int(info["source_id"]), info["atlas_coords"])
		var set_cell_elapsed_usec := Time.get_ticks_usec() - set_cell_started_usec
		var set_cell_elapsed_ms := float(set_cell_elapsed_usec) / 1000.0
		_last_tilemap_feature_set_cell_ms += set_cell_elapsed_ms
		_last_tilemap_feature_set_cell_calls += 1
		_last_tilemap_feature_set_cell_max_call_ms = maxf(_last_tilemap_feature_set_cell_max_call_ms, set_cell_elapsed_ms)
		_benchmark_tilemap_feature_set_cell_ms += set_cell_elapsed_ms
		_benchmark_tilemap_feature_set_cell_calls += 1
		_benchmark_tilemap_feature_set_cell_max_call_ms = maxf(_benchmark_tilemap_feature_set_cell_max_call_ms, set_cell_elapsed_ms)
		_record_performance_elapsed("tilemap_feature_set_cell", set_cell_elapsed_usec)


func get_tile_set() -> TileSet:
	return _tile_set


func get_terrain_base_lookup_stats() -> Dictionary:
	var variant_count := 0
	for variants_value in _terrain_base_lookup.values():
		if variants_value is Array:
			variant_count += (variants_value as Array).size()
	var pattern_variant_count := 0
	for pattern_variants_value in _terrain_pattern_lookup.values():
		if pattern_variants_value is Array:
			pattern_variant_count += (pattern_variants_value as Array).size()
	return {
		"terrain_count": _terrain_base_lookup.size(),
		"variant_count": variant_count,
		"terrain_ids": _terrain_base_lookup.keys(),
		"exact_pattern_count": _terrain_pattern_lookup.size(),
		"exact_pattern_variant_count": pattern_variant_count,
		"neighbor_direction_mapping_valid": _terrain_pattern_neighbor_indices.size() == NEIGHBORS.size(),
	}


func get_atlas_source_count() -> int:
	return _tile_set.get_source_count() if is_instance_valid(_tile_set) else 0


func get_atlas_tile_count() -> int:
	if not is_instance_valid(_tile_set):
		return 0
	var total := 0
	for source_index in range(_tile_set.get_source_count()):
		var source_id := _tile_set.get_source_id(source_index)
		var atlas := _tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas != null:
			total += atlas.get_tiles_count()
	return total


func get_rendered_cell_count() -> int:
	return _last_rendered_count


func get_feature_cell_count() -> int:
	return _last_feature_count


func get_last_rebuild_ms() -> float:
	return _last_rebuild_ms


func get_initial_terrain_preview_ms() -> float:
	return _initial_terrain_preview_ms


func get_initial_requested_lod_ready_ms() -> float:
	return _initial_requested_lod_ready_ms


func get_initial_terrain_preview_lod_step() -> int:
	return _initial_terrain_preview_lod_step


# Compatibility methods keep the existing performance report useful.
func get_tile_instance_count() -> int:
	return _last_rendered_count


func get_source_cell_count() -> int:
	return _last_source_cell_count


func reset_performance_benchmark_metrics() -> void:
	_benchmark_tilemap_connect_ms = 0.0
	_benchmark_tilemap_connect_calls = 0
	_benchmark_tilemap_connect_max_call_ms = 0.0
	_benchmark_tilemap_connect_max_cells = 0
	_benchmark_tilemap_ground_set_cell_ms = 0.0
	_benchmark_tilemap_ground_set_cell_calls = 0
	_benchmark_tilemap_ground_set_cell_max_call_ms = 0.0
	_benchmark_tilemap_precomputed_cells = 0
	_benchmark_tilemap_precomputed_transition_cells = 0
	_benchmark_tilemap_transition_cells = 0
	_benchmark_tilemap_apply_frame_fragment_max_ms = 0.0
	_benchmark_tilemap_window_apply_ms = 0.0
	_benchmark_tilemap_window_apply_max_ms = 0.0
	_benchmark_tilemap_window_apply_batches = 0
	_benchmark_tilemap_feature_set_cell_ms = 0.0
	_benchmark_tilemap_feature_set_cell_calls = 0
	_benchmark_tilemap_feature_set_cell_max_call_ms = 0.0


func request_initial_terrain_preview_retry() -> void:
	if not is_inside_tree() or not is_instance_valid(_ground_layer) or not is_instance_valid(_feature_layer):
		return
	# Reuse the normal coalesced builder; never clear or replace the visible
	# overview while the user is requesting a retry.
	_queue_camera_cache_refresh(true)


func get_terrain_build_progress() -> Dictionary:
	return {
		"progress": _terrain_build_progress_percent,
		"phase": _terrain_build_progress_phase,
		"running": _live_world_rebuild_running,
	}


func get_live_world_terrain_cache_stats() -> Dictionary:
	var visible_layer_stats := _count_visible_terrain_layers()
	return {
		"source_cells": _last_source_cell_count,
		"rendered_tiles": _last_rendered_count,
		"cache_center": _terrain_cache_center_world,
		"cache_half_extent": _terrain_cache_half_extent_world,
		"covers_current_view": _terrain_view_is_covered(_last_zoom, _last_camera_center_world, _last_viewport_size, _get_live_world_lod_step(_last_zoom)),
		"active_layer_covers_view": _terrain_view_is_covered(_last_zoom, _last_camera_center_world, _last_viewport_size, _last_lod_step),
		"world_overview_ready": _world_overview_is_valid(),
		"world_overview_visible": is_instance_valid(_world_overview_ground_layer) and _world_overview_ground_layer.visible,
		"world_overview_seed": _world_overview_world_seed,
		"world_overview_generation_version": _world_overview_generation_version,
		"world_overview_radius": _world_overview_radius,
		"lod_step": _last_lod_step,
		"cached_lod_windows": _terrain_lod_window_cache.size(),
		"window_prepare_ms": _last_window_prepare_ms,
		"tilemap_batch_apply_ms": _last_tilemap_batch_apply_ms,
		"tilemap_window_apply_batch_ms": _last_tilemap_batch_apply_ms,
		"tilemap_window_apply_batch_max_ms": _last_tilemap_batch_apply_max_ms,
		"tilemap_window_apply_batch_count": _last_window_apply_batch_count,
		"tilemap_set_cells_terrain_connect_ms": _last_tilemap_connect_ms,
		"tilemap_set_cells_terrain_connect_calls": _last_tilemap_connect_calls,
		"tilemap_set_cells_terrain_connect_max_call_ms": _last_tilemap_connect_max_call_ms,
		"tilemap_set_cells_terrain_connect_max_cells": _last_tilemap_connect_max_cells,
		"tilemap_set_cells_terrain_connect_total_ms": _benchmark_tilemap_connect_ms,
		"tilemap_set_cells_terrain_connect_total_calls": _benchmark_tilemap_connect_calls,
		"tilemap_set_cells_terrain_connect_total_max_call_ms": _benchmark_tilemap_connect_max_call_ms,
		"tilemap_set_cells_terrain_connect_total_max_cells": _benchmark_tilemap_connect_max_cells,
		"tilemap_ground_set_cell_total_ms": _benchmark_tilemap_ground_set_cell_ms,
		"tilemap_ground_set_cell_total_calls": _benchmark_tilemap_ground_set_cell_calls,
		"tilemap_ground_set_cell_total_max_call_ms": _benchmark_tilemap_ground_set_cell_max_call_ms,
		"tilemap_precomputed_base_cells": _benchmark_tilemap_precomputed_cells,
		"tilemap_precomputed_transition_cells": _benchmark_tilemap_precomputed_transition_cells,
		"tilemap_transition_cells": _benchmark_tilemap_transition_cells,
		"tilemap_precomputed_base_terrain_count": _terrain_base_lookup.size(),
		"tilemap_precomputed_exact_pattern_count": _terrain_pattern_lookup.size(),
		"tilemap_window_apply_frame_fragment_max_ms": _benchmark_tilemap_apply_frame_fragment_max_ms,
		"tilemap_window_apply_batch_total_ms": _benchmark_tilemap_window_apply_ms,
		"tilemap_window_apply_batch_total_max_ms": _benchmark_tilemap_window_apply_max_ms,
		"tilemap_window_apply_batch_total_count": _benchmark_tilemap_window_apply_batches,
		"tilemap_feature_set_cell_ms": _last_tilemap_feature_set_cell_ms,
		"tilemap_feature_set_cell_calls": _last_tilemap_feature_set_cell_calls,
		"tilemap_feature_set_cell_max_call_ms": _last_tilemap_feature_set_cell_max_call_ms,
		"tilemap_feature_set_cell_total_ms": _benchmark_tilemap_feature_set_cell_ms,
		"tilemap_feature_set_cell_total_calls": _benchmark_tilemap_feature_set_cell_calls,
		"tilemap_feature_set_cell_total_max_call_ms": _benchmark_tilemap_feature_set_cell_max_call_ms,
		"tilemap_connect_adaptive_cells_per_call": _terrain_connect_adaptive_cells_per_call,
		"tilemap_frame_budget_ms": float(LIVE_WORLD_TILE_FRAME_BUDGET_USEC) / 1000.0,
		"tilemap_update_internals_ms": _last_tilemap_update_ms,
		"tilemap_tileset_load_ms": _last_tilemap_tileset_load_ms,
		"window_render_cells": _last_window_render_cell_count,
		"window_static_memory_delta_kb": float(_last_window_static_memory_delta_bytes) / 1024.0,
		"window_object_delta": _last_window_object_delta,
		"visible_ground_layers": int(visible_layer_stats.get("visible_ground_layers", 0)),
		"visible_feature_layers": int(visible_layer_stats.get("visible_feature_layers", 0)),
		"visible_tilemap_layers": int(visible_layer_stats.get("visible_tilemap_layers", 0)),
		"active_lod_step": _last_lod_step,
		"requested_lod_step": _get_live_world_lod_step(_last_zoom),
	}


func get_lod_chunk_size() -> int:
	return _last_lod_step


func get_feature_instance_count() -> int:
	return _last_feature_count


func get_rendering_quadrant_size() -> int:
	return LIVE_WORLD_GROUND_QUADRANT_SIZE


func get_lod_rebuild_count() -> int:
	return _lod_rebuild_count


func get_requested_lod_step() -> int:
	return _get_live_world_lod_step(_last_zoom)


func is_live_world_rebuild_running() -> bool:
	return _live_world_rebuild_running or _rebuild_queued


func get_last_zoom() -> float:
	return _last_zoom


func get_batched_draw_count() -> int:
	return 2 if _last_rendered_count > 0 else 0
