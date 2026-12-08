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


func _wait_for_cache(map: Node, target_rebuilds: int, max_frames: int = 1800) -> bool:
	for _frame in range(max_frames):
		var stats: Dictionary = map.call("get_live_world_cached_layer_stats")
		if not bool(stats.get("static_cache_building", false)) and int(stats.get("static_cache_rebuild_count", 0)) >= target_rebuilds and int(stats.get("fill_revision", 0)) > 0:
			return true
		await get_tree().process_frame
	return false


func _run() -> void:
	var campaign_ready := await _wait_for_campaign_startup()
	_check(campaign_ready, "CampaignState startup workers finish before the layer-visual fixture")
	if not campaign_ready:
		get_tree().quit(1)
		return
	AppSession.live_world_resume_requested = false
	var live_world := LiveWorldScene.instantiate()
	get_tree().root.add_child(live_world)
	var map := await _wait_for_live_world_map(live_world)
	_check(is_instance_valid(map), "layer visual test uses the production Live World strategic map")
	if not is_instance_valid(map):
		live_world.queue_free()
		await get_tree().process_frame
		get_tree().quit(1)
		return
	live_world.set("_simulation_running", false)

	var initial_cache_stats: Dictionary = map.call("get_live_world_cached_layer_stats")
	var initial_cache_ready := await _wait_for_cache(map, maxi(1, int(initial_cache_stats.get("static_cache_rebuild_count", 0))))
	_check(initial_cache_ready, "initial world-space layers are built in frame-budgeted slices")

	# The display-only ownership map partitions land without touching the actual territory lookup.
	var active_radius := WorldGeneratorScript.get_active_world_radius()
	var world_cells: Array[Vector2i] = []
	var land_count := 0
	for q in range(-active_radius, active_radius + 1):
		for r in range(-active_radius, active_radius + 1):
			var cell := Vector2i(q, r)
			if not WorldGeneratorScript.is_inside_world(cell):
				continue
			world_cells.append(cell)
			if CampaignState.get_world_terrain(cell) != "water":
				land_count += 1
	var real_lookup: Dictionary = map.get("_owner_lookup").duplicate(true)
	var visual_lookup: Dictionary = map.call("_build_live_world_visual_territories", world_cells)
	_check(visual_lookup.size() == world_cells.size(), "visual political map covers every active-world hex, including explicit water cells")
	var visual_land_count := 0
	var water_unowned := true
	var represented_realms: Dictionary = {}
	for cell in world_cells:
		var owner_id := int(visual_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
		if CampaignState.get_world_terrain(cell) == "water":
			if owner_id != TerritoryCatalogScript.OWNER_UNCLAIMED:
				water_unowned = false
		else:
			visual_land_count += 1
			if owner_id >= 0 or owner_id == TerritoryCatalogScript.OWNER_PLAYER:
				represented_realms[owner_id] = true
	_check(visual_land_count == land_count, "every land hex receives a nearest-realm visual region")
	_check(water_unowned, "water remains unpainted in the political territory layer")
	_check(represented_realms.size() >= 6, "visual territory map displays several distinct realms rather than isolated city circles")
	_check(map.get("_owner_lookup") == real_lookup, "visual territory partition never mutates the real gameplay ownership lookup")

	# Each capital belongs to its own displayed realm, and the observer gets its own color.
	var observer_cities: Array = CampaignState.cities
	if not observer_cities.is_empty():
		var observer_capital := WorldGeneratorScript.array_to_cell(observer_cities[0].get("cell", []), Vector2i(9999, 9999))
		_check(int(visual_lookup.get(observer_capital, 999)) == TerritoryCatalogScript.OWNER_PLAYER, "observer capital is assigned to the observer's visual realm")
	for kingdom_id in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_id]
		var cities: Array = kingdom.get("cities", [])
		if cities.is_empty() or not cities[0] is Dictionary:
			continue
		var capital := WorldGeneratorScript.array_to_cell(cities[0].get("cell", []), Vector2i(9999, 9999))
		_check(int(visual_lookup.get(capital, 999)) == kingdom_id, "kingdom %d capital keeps its own visual color" % kingdom_id)

	# Political ownership stays translucent so the underlying pixel terrain remains readable.
	var expected_alpha := {"political": 0.30, "military": 0.30, "diplomatic": 0.64, "economic": 0.76}
	var expected_legend_rows := {"political": 4, "military": 4, "diplomatic": 7, "economic": 6}
	var previous_fill_revision := -1
	for layer_id in ["political", "military", "diplomatic", "economic"]:
		var previous_layer_id := str(map.call("get_live_world_map_layer"))
		var target_rebuilds := int(map.call("get_live_world_cached_layer_stats").get("static_cache_rebuild_count", 0))
		_check(bool(map.call("set_live_world_map_layer", layer_id)), "%s layer activates" % layer_id)
		if layer_id != previous_layer_id:
			target_rebuilds += 1
		var layer_cache_ready := await _wait_for_cache(map, target_rebuilds)
		_check(layer_cache_ready, "%s map layer cache completes asynchronously" % layer_id)
		var fill_color: Color = map.call("_get_owner_overlay_color", 0)
		_check(absf(fill_color.a - float(expected_alpha[layer_id])) < 0.001, "%s layer uses high-contrast alpha %.2f" % [layer_id, float(expected_alpha[layer_id])])
		var legend_rows: Array = map.call("_get_live_world_layer_legend_rows")
		_check(legend_rows.size() == int(expected_legend_rows[layer_id]), "%s layer exposes a complete on-map legend" % layer_id)
		var retained_stats: Dictionary = map.call("get_live_world_cached_layer_stats")
		_check(int(retained_stats.get("cached_polygon_count", -1)) == 0, "%s layer does not emit per-cell ownership polygons" % layer_id)
		_check(int(retained_stats.get("cached_fill_cell_count", 0)) == land_count, "%s layer preserves the full set of painted land cells" % layer_id)
		_check(int(retained_stats.get("fill_draw_calls", 0)) == 1, "%s layer uses a single ownership-texture draw call" % layer_id)
		_check(int(retained_stats.get("fill_revision", 0)) > previous_fill_revision, "%s layer rebuilds its fill texture only when the layer changes" % layer_id)
		previous_fill_revision = int(retained_stats.get("fill_revision", 0))
		_check(int(retained_stats.get("border_line_vertices", 0)) > 0, "%s layer keeps territory boundaries in a retained child layer" % layer_id)
		_check(int(retained_stats.get("border_line_groups", 0)) == 2, "%s layer batches country borders into shadow and colored passes" % layer_id)
		_check(int(retained_stats.get("border_antialiased_groups", 0)) == 2, "%s layer renders both border passes with antialiasing" % layer_id)
		_check(int(retained_stats.get("border_circle_markers", 0)) == 0, "%s layer does not render country borders as decorative circles" % layer_id)
		_check(int(retained_stats.get("road_revision", 0)) > 0, "%s layer retains the road geometry cache" % layer_id)
		_check(int(retained_stats.get("coast_revision", 0)) > 0, "%s layer retains the coastline geometry cache" % layer_id)
		if layer_id == "diplomatic":
			_check(int(retained_stats.get("diplomacy_revision", 0)) > 0, "diplomatic layer keeps the relation cache warm")
		else:
			_check(is_instance_valid(map.get_node_or_null("LiveWorldDiplomacyCache")), "%s layer retains the diplomacy cache node without forcing visible relation draws" % layer_id)

	# Moving a realm capital is the production ownership-change signal. The static layers
	# must rebuild once after the source change, then remain stable during camera motion.
	var owner_stats_before: Dictionary = map.call("get_live_world_cached_layer_stats")
	var rebuilds_before := int(owner_stats_before.get("static_cache_rebuild_count", 0))
	var dynamic_revision_before := int(owner_stats_before.get("dynamic_state_revision", 0))
	# Mirror a committed simulation revision: the notification consumes revision
	# counters rather than treating an unchanged map state as a visual mutation.
	CampaignState.live_world_revision_armies += 1
	map.call("notify_live_world_state_changed")
	var unchanged_cache_ready := await _wait_for_cache(map, rebuilds_before)
	_check(unchanged_cache_ready, "unchanged owner signature stays ready without a new full-world pass")
	var unchanged_owner_stats: Dictionary = map.call("get_live_world_cached_layer_stats")
	_check(int(unchanged_owner_stats.get("static_cache_rebuild_count", 0)) == rebuilds_before, "dynamic turn notification does not rebuild static map caches when settlements are unchanged")
	_check(int(unchanged_owner_stats.get("fill_revision", 0)) == int(owner_stats_before.get("fill_revision", 0)), "unchanged owner signature reuses the same fill texture")
	_check(int(unchanged_owner_stats.get("dynamic_state_revision", 0)) == dynamic_revision_before + 1, "every simulation notification invalidates dynamic army positions and war arrows")
	CampaignState.live_world_revision_ownership += 1
	map.call("notify_live_world_ownership_changed")
	var compatibility_stats: Dictionary = map.call("get_live_world_cached_layer_stats")
	_check(int(compatibility_stats.get("dynamic_state_revision", 0)) == dynamic_revision_before + 2, "legacy ownership notification remains compatible and also refreshes dynamic world state")
	var mutable_kingdom: Dictionary = CampaignState.kingdoms[0]
	var mutable_cities: Array = mutable_kingdom.get("cities", []).duplicate(true)
	if not mutable_cities.is_empty() and mutable_cities[0] is Dictionary:
		var mutable_city: Dictionary = mutable_cities[0]
		var original_cell: Array = mutable_city.get("cell", []).duplicate(true)
		var replacement_cell := Vector2i(9999, 9999)
		for candidate in world_cells:
			if CampaignState.get_world_terrain(candidate) == "water":
				continue
			if candidate == WorldGeneratorScript.array_to_cell(original_cell, Vector2i(9999, 9999)):
				continue
			replacement_cell = candidate
			break
		if WorldGeneratorScript.is_inside_world(replacement_cell):
			mutable_city["cell"] = [replacement_cell.x, replacement_cell.y]
			mutable_cities[0] = mutable_city
			mutable_kingdom["cities"] = mutable_cities
			CampaignState.kingdoms[0] = mutable_kingdom
			CampaignState.update_live_world_revisions_from_turn_state({"kingdoms": CampaignState.kingdoms})
			map.call("notify_live_world_ownership_changed")
			var added_cache_ready := await _wait_for_cache(map, rebuilds_before + 1)
			_check(added_cache_ready, "capital move rebuilds affected ownership in bounded frame slices")
			var owner_stats_after: Dictionary = map.call("get_live_world_cached_layer_stats")
			_check(int(owner_stats_after.get("static_cache_rebuild_count", 0)) > rebuilds_before, "capital ownership source change triggers a retained cache rebuild")
			_check(int(owner_stats_after.get("fill_revision", 0)) > int(unchanged_owner_stats.get("fill_revision", 0)), "ownership change refreshes the political fill texture")
			mutable_city["cell"] = original_cell
			mutable_cities[0] = mutable_city
			mutable_kingdom["cities"] = mutable_cities
			CampaignState.kingdoms[0] = mutable_kingdom
			CampaignState.update_live_world_revisions_from_turn_state({"kingdoms": CampaignState.kingdoms})
			map.call("notify_live_world_ownership_changed")
			await _wait_for_cache(map, rebuilds_before + 2)
		else:
			_check(false, "ownership-change regression finds a replacement land cell")
	else:
		_check(false, "ownership-change regression has a mutable AI capital")

	# Ten faction colors must not collapse to the same hue.
	var palette_colors: Dictionary = {}
	for owner_index in range(10):
		var color: Color = map.call("_get_live_world_faction_color", owner_index)
		palette_colors[color.to_html(false)] = true
	_check(palette_colors.size() == 10, "all ten realms receive distinct saturated political colors")
	_check(map.has_method("_draw_live_world_territory_borders"), "legacy territory-border helper remains available for compatibility")
	_check(map.has_method("_draw_live_world_diplomatic_links"), "legacy diplomatic-link helper remains available for compatibility")
	_check(is_instance_valid(map.get_node_or_null("LiveWorldTerritoryBorderCache")), "territory borders render from a retained child layer")
	var player_border_color: Color = map.call("_live_world_boundary_color", TerritoryCatalogScript.OWNER_PLAYER, 0)
	var disputed_border_color: Color = map.call("_live_world_boundary_color", TerritoryCatalogScript.OWNER_DISPUTED, 0)
	_check(player_border_color.b > player_border_color.r and player_border_color.b > player_border_color.g * 0.80, "player national borders use a cool blue identity instead of generic gold")
	_check(disputed_border_color.r > disputed_border_color.b and disputed_border_color.g > 0.35, "disputed borders keep a distinct amber warning color")
	var joined_points := PackedVector2Array()
	map.call("_append_live_world_joined_segment", joined_points, Vector2.ZERO, Vector2(30.0, 0.0), 1.6)
	_check(joined_points.size() == 2 and joined_points[0].x < 0.0 and joined_points[1].x > 30.0, "joined boundary segments overlap slightly to avoid raster gaps at hex corners")
	var diplomacy_cache := map.get_node_or_null("LiveWorldDiplomacyCache")
	_check(is_instance_valid(diplomacy_cache), "diplomatic links render from a retained child layer")
	_check(is_instance_valid(diplomacy_cache) and diplomacy_cache.has_method("get_circle_marker_count"), "cached diplomatic links retain their treaty endpoint markers")
	_check(not bool(map.call("_should_show_live_world_diplomatic_link", {"treaty": "peace", "relation": 0})), "neutral diplomatic relations do not draw cluttering map spokes")
	_check(bool(map.call("_should_show_live_world_diplomatic_link", {"treaty": "war", "relation": -10})), "war treaty produces a diplomatic map link")
	_check(bool(map.call("_should_show_live_world_diplomatic_link", {"treaty": "alliance", "relation": 30})), "alliance treaty produces a diplomatic map link")
	_check(bool(map.call("_should_show_live_world_diplomatic_link", {"treaty": "peace", "relation": -55})), "strong hostility produces a diplomatic map link")
	var fill_layer := map.get_node_or_null("LiveWorldPoliticalFillCache")
	var fill_sprite: Sprite2D = null
	if is_instance_valid(fill_layer):
		fill_sprite = fill_layer.get_node_or_null("PoliticalOwnershipTexture") as Sprite2D
	_check(is_instance_valid(fill_sprite) and fill_sprite.texture is ImageTexture, "all four information layers share one ownership ImageTexture renderer")
	if is_instance_valid(fill_sprite) and fill_sprite.texture is ImageTexture:
		var fill_size := (fill_sprite.texture as ImageTexture).get_size()
		_check(fill_size == Vector2(WorldGeneratorScript.get_active_world_radius() * 2 + 1, WorldGeneratorScript.get_active_world_radius() * 2 + 1), "ownership ImageTexture keeps the expected axial texture dimensions")
	var economy_colors: Dictionary = map.get("_live_world_economy_colors")
	_check(economy_colors.size() == CampaignState.kingdoms.size() + 1, "economic heatmap assigns a relative color to every realm")
	var distinct_economy_colors: Dictionary = {}
	for economy_color in economy_colors.values():
		distinct_economy_colors[economy_color.to_html(false)] = true
	_check(distinct_economy_colors.size() >= 6, "economic rank normalization separates similar starting economies into visible bands")
	_check(map.has_method("_draw_live_world_layer_legend"), "active layer draws its compact on-map legend")
	var realm_labels: Array = map.get("_live_world_realm_label_records")
	_check(realm_labels.size() >= 6, "country nameplates are prepared for inhabited realms")
	_check(map.has_method("_draw_live_world_realm_labels"), "country nameplates use the zoom-aware screen-space label pass")
	var terrain_renderer := map.get_node_or_null("HexTerrainTileMapRenderer")
	_check(is_instance_valid(terrain_renderer) and terrain_renderer.has_method("set_live_world_camera"), "Live World camera drives the native pixel-art terrain layer")
	_check(is_instance_valid(terrain_renderer) and terrain_renderer.has_method("get_rendered_cell_count"), "terrain layer exposes full-world bake completion for QA")

	live_world.queue_free()
	await get_tree().process_frame
	if _failures > 0:
		printerr("Live World layer visual tests failed: %d / %d" % [_failures, _checks])
		get_tree().quit(1)
	else:
		print("All Live World layer visual tests passed. Checks: %d." % _checks)
		get_tree().quit(0)
