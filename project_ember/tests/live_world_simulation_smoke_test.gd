extends Node

const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const LiveWorldScene = preload("res://scenes/live_world.tscn")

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
	# Autoload CampaignState performs its own asynchronous save read and world
	# prewarm before this scene should replace its campaign fixture. Wait for the
	# startup overlay to disappear so the test cannot race that bootstrap.
	var campaign_startup_ready := false
	for _startup_frame in range(7200):
		if not is_instance_valid(CampaignState.get_node_or_null("CampaignStartupLoadingOverlay")):
			campaign_startup_ready = true
			break
		await get_tree().process_frame
	_check(campaign_startup_ready, "CampaignState finishes its asynchronous startup before the Live World fixture replaces campaign state")
	if not campaign_startup_ready:
		get_tree().quit(1)
		return
	CampaignState.world_size_id = "standard"
	CampaignState.difficulty_id = "standard"
	CampaignState.new_campaign(false, 470046)
	CampaignState.live_world_observer_mode = true

	var observer := LiveWorldSimulatorScript.create_observer_kingdom(CampaignState)
	_check(int(observer.get("id", -1)) == WorldGeneratorScript.KINGDOM_COUNT, "observer realm receives a stable tenth kingdom ID")
	_check(not str(observer.get("name", "")).is_empty(), "observer realm has its own kingdom identity")
	_check(observer.get("cities", []).size() == 1, "observer realm starts with the player's capital")
	_check(observer.get("army", []).size() == CampaignState.player_units.size(), "observer realm inherits the initial field army")
	_check(observer.get("diplomacy_profile", {}) is Dictionary and not observer.get("diplomacy_profile", {}).is_empty(), "observer realm gets an AI diplomacy profile")
	var saved_player_capital := CampaignState.player_capital_cell
	var foreign_capital_flag_city: Array[Dictionary] = [{
		"cell": WorldGeneratorScript.cell_to_array(saved_player_capital + Vector2i(1, 0)),
		"is_capital": true,
	}]
	_check(
		not LiveWorldSimulatorScript._contains_capital(foreign_capital_flag_city, saved_player_capital),
		"a foreign capital flag cannot prevent the observer from recording loss of its own saved capital coordinate"
	)
	var own_capital_without_flag: Array[Dictionary] = [{
		"cell": WorldGeneratorScript.cell_to_array(saved_player_capital),
		"is_capital": false,
	}]
	_check(
		LiveWorldSimulatorScript._contains_capital(own_capital_without_flag, saved_player_capital),
		"observer capital ownership is resolved by its stable coordinate even when a city flag is absent or false"
	)

	var combined := LiveWorldSimulatorScript.build_combined_kingdoms(CampaignState, observer)
	_check(combined.size() == 10, "combined observer world contains all nine AI kingdoms plus the autonomous player realm")
	var development_fixture: Array[Dictionary] = [{
		"id": 0,
		"name": "Тестовая держава",
		"cities": [{"name": "Старый Брод", "population": 7}],
	}]
	var development_before: Dictionary = LiveWorldSimulatorScript._capture_city_development_levels(development_fixture)
	development_fixture[0]["cities"][0]["population"] = 8
	var city_level_events: Array[String] = LiveWorldSimulatorScript._collect_city_development_events(development_fixture, development_before)
	_check(city_level_events.size() == 1 and city_level_events[0].contains("Город"), "settlement development emits a city milestone when population reaches level two")
	development_before = LiveWorldSimulatorScript._capture_city_development_levels(development_fixture)
	development_fixture[0]["cities"][0]["population"] = 14
	city_level_events = LiveWorldSimulatorScript._collect_city_development_events(development_fixture, development_before)
	_check(city_level_events.size() == 1 and city_level_events[0].contains("Метрополия"), "settlement development emits a metropolis milestone when population reaches level three")
	CampaignState.diplomacy_relations = DiplomacyCatalogScript.create_initial_relations(combined.size(), CampaignState.world_seed, combined, {})
	_check(CampaignState.diplomacy_relations.has("0:9"), "initial diplomacy contains relationships between all ten realms")

	var old_turn := CampaignState.turn_number
	var result := LiveWorldSimulatorScript.advance_turn(CampaignState, observer)
	_check(bool(result.get("success", false)), "the autonomous world advances a complete turn")
	var simulation_phases: Variant = result.get("phase_usec", {})
	_check(simulation_phases is Dictionary and simulation_phases.has("diplomacy") and simulation_phases.has("kingdom_ai") and simulation_phases.has("finalization"), "worker turn reports diplomacy, kingdom AI and finalization timings separately")
	_check(CampaignState.turn_number == old_turn + 1, "observer turn counter advances once")
	_check(CampaignState.kingdoms.size() == WorldGeneratorScript.KINGDOM_COUNT, "the nine standard kingdoms remain in the campaign's normal slots")
	_check(int(result.get("observer_kingdom", {}).get("id", -1)) == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID, "observer realm survives as an independent tenth record")
	var history_point_value: Variant = result.get("kingdom_history_point", {})
	_check(history_point_value is Dictionary and int(history_point_value.get("turn", -1)) == old_turn + 1, "worker returns the exact-turn kingdom history summary")
	if history_point_value is Dictionary:
		var history_populations: Array = history_point_value.get("population", [])
		var history_city_counts: Array = history_point_value.get("cities", [])
		var history_kingdoms: Array[Dictionary] = CampaignState.kingdoms.duplicate()
		history_kingdoms.append(result.get("observer_kingdom", {}))
		var history_matches_state := history_populations.size() == 10 and history_city_counts.size() == 10
		for kingdom_index in range(mini(10, history_kingdoms.size())):
			var kingdom: Dictionary = history_kingdoms[kingdom_index]
			var cities_value: Variant = kingdom.get("cities", [])
			var cities: Array = cities_value if cities_value is Array else []
			var population := 0
			for city_value in cities:
				if city_value is Dictionary:
					population += int(city_value.get("population", 0))
			history_matches_state = history_matches_state and int(history_populations[kingdom_index]) == population and int(history_city_counts[kingdom_index]) == cities.size()
		_check(history_matches_state, "worker history summary matches every post-turn kingdom city and population")
	var army_positions_value: Variant = result.get("army_positions", {})
	var expected_army_positions := LiveWorldSimulatorScript._build_army_position_snapshot(CampaignState)
	_check(army_positions_value is Dictionary and army_positions_value == expected_army_positions, "worker returns the exact post-turn army-position snapshot for a constant-time main-thread transfer")
	_check(CampaignState.cities.size() == 1, "observer realm city records are synchronized back to the map")
	_check(CampaignState.player_armies.size() == 1, "observer realm army records are synchronized back to the map")
	_check(CampaignState.live_world_observer_mode and CampaignState.is_cell_visible(CampaignState.player_cell) and CampaignState.is_cell_explored(CampaignState.player_cell), "observer mode keeps the full world visible without mutating fog data")
	_check(CampaignState._prevent_save_overwrite, "live-world simulation keeps the normal campaign save protected")

	# A second turn verifies that the observer record can be reconstructed after
	# being split from the nine regular AI kingdom slots.
	var second_result := LiveWorldSimulatorScript.advance_turn(CampaignState, result.get("observer_kingdom", {}))
	_check(bool(second_result.get("success", false)) and CampaignState.turn_number == old_turn + 2, "the tenth realm remains autonomous across consecutive turns")

	# Exercise the real observer scene: it must build the read-only map and
	# controls, then restore the in-memory campaign snapshot when it closes.
	var campaign_turn_before_scene := CampaignState.turn_number
	var normal_save_before := ""
	if FileAccess.file_exists("user://campaign_save.json"):
		var normal_file := FileAccess.open("user://campaign_save.json", FileAccess.READ)
		if normal_file != null:
			normal_save_before = normal_file.get_as_text()
			normal_file.close()
	CampaignState.live_world_observer_mode = false
	var live_scene := LiveWorldScene.instantiate()
	live_scene.name = "LiveWorldUnderTest"
	get_tree().root.add_child(live_scene)
	var observer_scene_ready := false
	# Live World awaits worker-thread campaign snapshots and location prewarm before
	# creating StrategyMap and its HUD. Do not assert on scene children after only
	# three frames: that races asynchronous bootstrap on slower/headless machines.
	for _frame_index in range(7200):
		if bool(live_scene.get("_live_world_initialized")) \
				and live_scene.get_node_or_null("StrategyMap") is Node2D \
				and live_scene.get_node_or_null("LiveWorldOverlay") is CanvasLayer:
			observer_scene_ready = true
			break
		await get_tree().process_frame
	_check(observer_scene_ready, "Live World completes asynchronous bootstrap and creates the map before scene assertions")
	if observer_scene_ready:
		await get_tree().process_frame
		_check(bool(live_scene.get("_simulation_running")), "a new observer session starts simulating without any map interaction")
		var bootstrap_snapshot: Dictionary = live_scene.call("get_live_world_performance_snapshot")
		_check(float(bootstrap_snapshot.get("world_state_bootstrap_ms", 0.0)) > 0.0, "Live World records campaign-state bootstrap time before terrain rendering begins")

	# Isolate selected-speed arithmetic from any adaptive floor accumulated by
	# previous worker turns. The production adaptive interval is tested elsewhere.
	live_scene.set("_turn_interval", 1.15)
	live_scene.set("_adaptive_turn_interval_seconds", 0.0)
	_check(is_equal_approx(float(live_scene.call("_get_simulation_turn_interval")), 1.15), "the default simulation interval is fixed by the selected game speed, not worker processing time")
	live_scene.set("_last_turn_duration_ms", 1500.0)
	_check(is_equal_approx(float(live_scene.call("_get_simulation_turn_interval")), 1.15), "slow worker processing does not silently stretch the selected simulation speed")
	live_scene.set("_speed_multiplier", 2.0)
	_check(is_equal_approx(float(live_scene.call("_get_simulation_turn_interval")), 0.575), "x2 speed halves the requested world-turn interval")
	live_scene.set("_speed_multiplier", 4.0)
	_check(is_equal_approx(float(live_scene.call("_get_simulation_turn_interval")), 0.2875), "x4 speed quarters the requested world-turn interval")
	live_scene.set("_speed_multiplier", 1.0)
	live_scene.set("_turn_interval", 100000.0)
	if observer_scene_ready:
		var strategy_map := live_scene.get_node_or_null("StrategyMap")
		var terrain_renderer := live_scene.get_node_or_null("StrategyMap/HexTerrainTileMapRenderer")
		var rendered_terrain_cells := 0
		var source_terrain_cells := 0
		var terrain_bake_ready := false
		if is_instance_valid(terrain_renderer) and terrain_renderer.has_method("get_rendered_cell_count"):
			for _terrain_frame in range(1800):
				rendered_terrain_cells = int(terrain_renderer.call("get_rendered_cell_count"))
				source_terrain_cells = int(terrain_renderer.call("get_source_cell_count"))
				var lod_busy := bool(terrain_renderer.call("is_live_world_rebuild_running")) if terrain_renderer.has_method("is_live_world_rebuild_running") else true
				if not lod_busy and source_terrain_cells > 0 and rendered_terrain_cells > 0:
					terrain_bake_ready = true
					break
				await get_tree().process_frame
		_check(terrain_bake_ready, "Live World incrementally bakes a visible terrain window and a zoom-appropriate LOD")
		if terrain_bake_ready:
			var active_lod_step := int(terrain_renderer.call("get_lod_chunk_size"))
			_check(active_lod_step >= 2, "continent overview starts with a reduced ground LOD")
			_check(rendered_terrain_cells < source_terrain_cells, "overview ground cell count is lower than the terrain source window")
			_check(bool(terrain_renderer.call("is_terrain_view_covered", float(terrain_renderer.call("get_last_zoom")), strategy_map.get("_camera_center_world"), get_viewport().get_visible_rect().size)), "initial terrain window covers the current Live World viewport")
		_check(CampaignState.explored_cells.size() < WorldGeneratorScript.get_active_world_hex_count(), "observer visibility does not convert the normal campaign fog data into a permanent full-map reveal")
		_check(live_scene.find_child("LiveWorldTransportPanel", true, false) is PanelContainer, "Live World exposes pause, speed and map-zoom controls")
		_check(live_scene.find_child("LiveWorldEventPanel", true, false) is PanelContainer, "Live World exposes the event feed")
		_check(AppSession.live_world_mode and CampaignState.live_world_observer_mode, "the active observer scene enables the full-map read-only mode")
		if is_instance_valid(strategy_map):
			strategy_map.call("set_live_world_zoom", float(strategy_map.call("get_live_world_zoom")) * 1.05)
		_check(bool(strategy_map.get("_map_motion_active")) if is_instance_valid(strategy_map) else false, "Live World zoom uses the reduced-detail camera-motion path")

	live_scene.set("_simulation_running", false)
	live_scene.queue_free()
	await get_tree().process_frame
	_check(not AppSession.live_world_mode and not CampaignState.live_world_observer_mode, "leaving Live World clears its runtime-only observer flags")
	_check(CampaignState.turn_number == campaign_turn_before_scene, "leaving Live World restores the previous campaign turn")
	_check(CampaignState._prevent_save_overwrite, "leaving Live World restores the normal campaign save protection state")
	if observer_scene_ready:
		_check(FileAccess.file_exists("user://live_world_save.json"), "Live World writes an independent observer save on exit")
	var normal_save_after := ""
	if FileAccess.file_exists("user://campaign_save.json"):
		var normal_file_after := FileAccess.open("user://campaign_save.json", FileAccess.READ)
		if normal_file_after != null:
			normal_save_after = normal_file_after.get_as_text()
			normal_file_after.close()
	_check(normal_save_before == normal_save_after, "Live World leaves the regular campaign save byte-for-byte unchanged")

	if _failures > 0:
		printerr("Live World simulation tests failed: %d" % _failures)
		get_tree().quit(1)
	else:
		print("All Live World simulation smoke tests passed.")
		get_tree().quit(0)
