extends Node

const RendererScript = preload("res://scripts/hex_terrain_tilemap_renderer.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	CampaignState.new_campaign(false)
	var visible_cells: Array[Vector2i] = []
	for encoded_value in CampaignState.explored_cells.keys():
		var cell := WorldGeneratorScript.decode_cell(int(encoded_value))
		if cell != Vector2i(9999, 9999):
			visible_cells.append(cell)
	var renderer := RendererScript.new()
	# Submit the ordinary campaign-map request before the asynchronous TileSet
	# _ready() finishes. The renderer must retain and replay this newest request.
	renderer.set_map_tiles(visible_cells, 0.9, Vector2.ZERO, Vector2(1280.0, 720.0))
	_check(bool(renderer.get("_pending_map_tiles_request")), "campaign terrain request is retained before TileSet layers exist")
	add_child(renderer)
	var renderer_ready := false
	var wait_started_msec := Time.get_ticks_msec()
	while Time.get_ticks_msec() - wait_started_msec < 5000:
		if renderer.get_tile_set() != null:
			renderer_ready = true
			break
		await get_tree().process_frame
	_check(renderer_ready, "threaded TileSet loading completes within five seconds")
	if renderer_ready:
		await get_tree().process_frame
		_check(not bool(renderer.get("_pending_map_tiles_request")), "pending campaign terrain request is replayed after TileMapLayer creation")
		var initial_ground_layer := renderer.get("_ground_layer") as TileMapLayer
		_check(is_instance_valid(initial_ground_layer) and initial_ground_layer.visible, "ordinary campaign ground remains visible after async TileSet loading")
		var initial_feature_layer := renderer.get("_feature_layer") as TileMapLayer
		_check(is_instance_valid(initial_feature_layer), "ordinary campaign feature layer remains available after async TileSet loading")
		_check(not bool(renderer.get("_live_world_map_active")), "campaign renderer stays outside Live World observer LOD mode")

	var tile_set := renderer.get_tile_set() as TileSet
	_check(tile_set != null, "combined Hex Terrain TileSet loads")
	_check(renderer.get_atlas_source_count() == 6, "six biome atlas sources are available")
	_check(renderer.get_atlas_tile_count() == 448, "all 448 authored hex tiles are present")
	var base_lookup: Dictionary = renderer.get_terrain_base_lookup_stats()
	_check(int(base_lookup.get("terrain_count", 0)) == 7, "precomputed base lookup covers all seven used terrain IDs")
	var base_terrain_ids: Array = base_lookup.get("terrain_ids", [])
	for expected_terrain_id in [0, 7, 8, 9, 10, 11, 12]:
		_check(base_terrain_ids.has(expected_terrain_id), "precomputed base tile exists for terrain %d" % expected_terrain_id)
	_check(int(base_lookup.get("variant_count", 0)) >= 7, "base lookup keeps authored texture variants")
	_check(int(base_lookup.get("exact_pattern_count", 0)) >= 100, "exact lookup covers authored six-sided transition patterns")
	_check(int(base_lookup.get("exact_pattern_variant_count", 0)) >= 300, "exact lookup retains authored pattern variants")
	_check(bool(base_lookup.get("neighbor_direction_mapping_valid", false)), "TileSet side directions map to the axial hex neighbors")
	if tile_set != null:
		_check(tile_set.tile_size == Vector2i(64, 64), "renderer uses the authored 64px tile size")
		_check(int(tile_set.tile_shape) == 3, "TileSet uses pointy-top hexagons")
		_check(int(tile_set.tile_offset_axis) == 0, "TileSet uses horizontal offset rows")
		_check(tile_set.get_terrain_sets_count() == 1, "one shared TerrainConnect set spans all six atlases")

	var render_wait_started_msec := Time.get_ticks_msec()
	while Time.get_ticks_msec() - render_wait_started_msec < 20000:
		if renderer.get_rendered_cell_count() == visible_cells.size():
			break
		await get_tree().process_frame
	_check(renderer.get_rendered_cell_count() == visible_cells.size(), "every explored world cell is rendered once")
	_check(renderer.get_feature_cell_count() > 0, "deterministic biome features are placed on safe interior cells")
	_check(renderer.get_feature_cell_count() < renderer.get_rendered_cell_count(), "feature layer does not replace the ground layer")
	_check(renderer.get_last_rebuild_ms() >= 0.0, "TileMap rebuild time is recorded")
	_check(renderer.get_tile_instance_count() > 0, "performance overlay receives a non-zero map count")

	renderer.queue_free()
	await get_tree().process_frame
	if _failures > 0:
		printerr("Hex TileSet renderer tests failed: %d" % _failures)
		get_tree().quit(1)
	else:
		print("All Hex TileSet renderer tests passed.")
		get_tree().quit(0)
