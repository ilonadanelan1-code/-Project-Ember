extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const CampaignSetupCatalogScript = preload("res://scripts/campaign_setup_catalog.gd")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const LiveWorldSaveWorkerScript = preload("res://scripts/live_world_save_worker.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _build_valid_payload(state: Node) -> Dictionary:
	return {
		"version": LiveWorldSimulatorScript.SAVE_VERSION,
		"world_seed": state.get("world_seed"),
		"world_size_id": state.get("world_size_id"),
		"difficulty_id": state.get("difficulty_id"),
		"world_generation_version": state.get("world_generation_version"),
		"turn_number": state.get("turn_number"),
		"kingdoms": state.get("kingdoms").duplicate(true),
		"observer_kingdom": LiveWorldSimulatorScript.create_observer_kingdom(state),
		"diplomacy_relations": state.get("diplomacy_relations").duplicate(true),
		"live_world_random_event_state": state.get("live_world_random_event_state").duplicate(true),
		"neutral_locations": state.get("neutral_locations").duplicate(true),
		"event_history": [],
		"event_records": [],
		"kingdom_history": [],
		"pending_battles": [],
		"navigation_bookmarks": [],
		"live_world_notification_settings": {},
		"last_save_unix_time": 0,
	}


func _is_valid(payload: Dictionary) -> bool:
	return LiveWorldSimulatorScript.is_valid_save_data(
		payload,
		LiveWorldSimulatorScript.SAVE_VERSION,
		WorldGeneratorScript.KINGDOM_COUNT,
		LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	)


func _encode_cell_for_test(cell: Vector2i) -> int:
	var width := WorldGeneratorScript.WORLD_RADIUS * 2 + 1
	return (cell.x + WorldGeneratorScript.WORLD_RADIUS) * width + cell.y + WorldGeneratorScript.WORLD_RADIUS


func _run() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false, 712903)
	var base := _build_valid_payload(state)
	_check(_is_valid(base), "ordinary generated Live World snapshot remains valid")

	var malformed_army := base.duplicate(true)
	var army_kingdoms: Array = malformed_army["kingdoms"].duplicate(true)
	var army_record: Dictionary = army_kingdoms[0]
	army_record["army_cell"] = ["not-a-number", 0]
	army_kingdoms[0] = army_record
	malformed_army["kingdoms"] = army_kingdoms
	_check(not _is_valid(malformed_army), "Live World rejects a non-numeric kingdom army coordinate")

	var off_map_army := base.duplicate(true)
	var off_map_army_kingdoms: Array = off_map_army["kingdoms"].duplicate(true)
	var off_map_army_record: Dictionary = off_map_army_kingdoms[0]
	off_map_army_record["army_cell"] = [1000, 0]
	off_map_army_kingdoms[0] = off_map_army_record
	off_map_army["kingdoms"] = off_map_army_kingdoms
	_check(not _is_valid(off_map_army), "Live World rejects a kingdom army outside the saved world radius")

	var empty_army_cell := base.duplicate(true)
	var empty_army_kingdoms: Array = empty_army_cell["kingdoms"].duplicate(true)
	var empty_army_record: Dictionary = empty_army_kingdoms[0]
	empty_army_record["army_cell"] = []
	empty_army_kingdoms[0] = empty_army_record
	empty_army_cell["kingdoms"] = empty_army_kingdoms
	_check(not _is_valid(empty_army_cell), "Live World rejects an empty required army coordinate while preserving empty war-target sentinels")

	var malformed_capital := base.duplicate(true)
	var capital_kingdoms: Array = malformed_capital["kingdoms"].duplicate(true)
	var capital_record: Dictionary = capital_kingdoms[0]
	capital_record["capital_cell"] = [1, 2, 3]
	capital_kingdoms[0] = capital_record
	malformed_capital["kingdoms"] = capital_kingdoms
	_check(not _is_valid(malformed_capital), "Live World rejects malformed kingdom capital coordinates")

	var off_map_capital := base.duplicate(true)
	var off_map_capital_kingdoms: Array = off_map_capital["kingdoms"].duplicate(true)
	var off_map_capital_record: Dictionary = off_map_capital_kingdoms[0]
	off_map_capital_record["capital_cell"] = [1000, 0]
	off_map_capital_kingdoms[0] = off_map_capital_record
	off_map_capital["kingdoms"] = off_map_capital_kingdoms
	_check(not _is_valid(off_map_capital), "Live World rejects a kingdom capital outside the saved world radius")

	var malformed_city := base.duplicate(true)
	var city_kingdoms: Array = malformed_city["kingdoms"].duplicate(true)
	var city_kingdom: Dictionary = city_kingdoms[0]
	var cities: Array = city_kingdom.get("cities", []).duplicate(true)
	var city: Dictionary = cities[0]
	city["cell"] = ["bad", 0]
	cities[0] = city
	city_kingdom["cities"] = cities
	city_kingdoms[0] = city_kingdom
	malformed_city["kingdoms"] = city_kingdoms
	_check(not _is_valid(malformed_city), "Live World rejects non-numeric city coordinates")

	var off_map_city := base.duplicate(true)
	var off_map_city_kingdoms: Array = off_map_city["kingdoms"].duplicate(true)
	var off_map_city_kingdom: Dictionary = off_map_city_kingdoms[0]
	var off_map_cities: Array = off_map_city_kingdom.get("cities", []).duplicate(true)
	var off_map_city_record: Dictionary = off_map_cities[0]
	off_map_city_record["cell"] = [1000, 0]
	off_map_cities[0] = off_map_city_record
	off_map_city_kingdom["cities"] = off_map_cities
	off_map_city_kingdoms[0] = off_map_city_kingdom
	off_map_city["kingdoms"] = off_map_city_kingdoms
	_check(not _is_valid(off_map_city), "Live World rejects a city outside the saved world radius")

	var empty_city_cell := base.duplicate(true)
	var empty_city_kingdoms: Array = empty_city_cell["kingdoms"].duplicate(true)
	var empty_city_kingdom: Dictionary = empty_city_kingdoms[0]
	var empty_city_records: Array = empty_city_kingdom.get("cities", []).duplicate(true)
	var empty_city_record: Dictionary = empty_city_records[0]
	empty_city_record["cell"] = []
	empty_city_records[0] = empty_city_record
	empty_city_kingdom["cities"] = empty_city_records
	empty_city_kingdoms[0] = empty_city_kingdom
	empty_city_cell["kingdoms"] = empty_city_kingdoms
	_check(not _is_valid(empty_city_cell), "Live World rejects an empty required city coordinate")

	var off_map_outpost := base.duplicate(true)
	var outpost_kingdoms: Array = off_map_outpost["kingdoms"].duplicate(true)
	var outpost_kingdom: Dictionary = outpost_kingdoms[0]
	outpost_kingdom["outposts"] = [{"id": 0, "cell": [1000, 0], "province_improvements": []}]
	outpost_kingdoms[0] = outpost_kingdom
	off_map_outpost["kingdoms"] = outpost_kingdoms
	_check(not _is_valid(off_map_outpost), "Live World rejects an outpost outside the saved world radius")

	var malformed_location := base.duplicate(true)
	var malformed_locations: Array = malformed_location.get("neutral_locations", []).duplicate(true)
	var malformed_location_record: Dictionary = malformed_locations[0]
	malformed_location_record["cell"] = ["bad", 0]
	malformed_locations[0] = malformed_location_record
	malformed_location["neutral_locations"] = malformed_locations
	_check(not _is_valid(malformed_location), "Live World rejects non-numeric neutral-location coordinates")

	var off_map_location := base.duplicate(true)
	var off_map_locations: Array = off_map_location.get("neutral_locations", []).duplicate(true)
	var off_map_location_record: Dictionary = off_map_locations[0]
	off_map_location_record["cell"] = [1000, 0]
	off_map_locations[0] = off_map_location_record
	off_map_location["neutral_locations"] = off_map_locations
	_check(not _is_valid(off_map_location), "Live World rejects neutral locations outside the saved world radius")

	var empty_location_cell := base.duplicate(true)
	var empty_location_records: Array = empty_location_cell.get("neutral_locations", []).duplicate(true)
	var empty_location_record: Dictionary = empty_location_records[0]
	empty_location_record["cell"] = []
	empty_location_records[0] = empty_location_record
	empty_location_cell["neutral_locations"] = empty_location_records
	_check(not _is_valid(empty_location_cell), "Live World rejects an empty coordinate on an existing neutral location")

	var off_map_war_target := base.duplicate(true)
	var war_kingdoms: Array = off_map_war_target["kingdoms"].duplicate(true)
	var war_record: Dictionary = war_kingdoms[0]
	war_record["war_target_cell"] = [1000, 0]
	war_kingdoms[0] = war_record
	off_map_war_target["kingdoms"] = war_kingdoms
	_check(not _is_valid(off_map_war_target), "Live World rejects a non-empty war target outside the saved world radius")

	var off_map_observer := base.duplicate(true)
	var observer: Dictionary = off_map_observer["observer_kingdom"].duplicate(true)
	observer["army_cell"] = [1000, 0]
	off_map_observer["observer_kingdom"] = observer
	_check(not _is_valid(off_map_observer), "Live World applies the same coordinate validation to the observer kingdom")

	var legacy_optional_cells := base.duplicate(true)
	var legacy_kingdoms: Array = legacy_optional_cells["kingdoms"].duplicate(true)
	var legacy_kingdom: Dictionary = legacy_kingdoms[0]
	legacy_kingdom.erase("war_target_cell")
	legacy_kingdom.erase("army_route_path_target_cell")
	legacy_kingdoms[0] = legacy_kingdom
	legacy_optional_cells["kingdoms"] = legacy_kingdoms
	_check(_is_valid(legacy_optional_cells), "legacy saves without optional route and war-target cells remain compatible")

	var small_world := base.duplicate(true)
	small_world["world_size_id"] = "small"
	var small_kingdoms: Array = small_world["kingdoms"].duplicate(true)
	for kingdom_index in range(small_kingdoms.size()):
		var kingdom: Dictionary = small_kingdoms[kingdom_index]
		kingdom["capital_cell"] = [0, 0]
		kingdom["army_cell"] = [0, 0]
		var kingdom_cities: Array = kingdom.get("cities", []).duplicate(true)
		for city_index in range(kingdom_cities.size()):
			var kingdom_city: Dictionary = kingdom_cities[city_index]
			kingdom_city["cell"] = [0, 0]
			kingdom_cities[city_index] = kingdom_city
		kingdom["cities"] = kingdom_cities
		small_kingdoms[kingdom_index] = kingdom
	small_world["kingdoms"] = small_kingdoms
	var small_observer: Dictionary = small_world["observer_kingdom"].duplicate(true)
	small_observer["capital_cell"] = [0, 0]
	small_observer["army_cell"] = [0, 0]
	var small_observer_cities: Array = small_observer.get("cities", []).duplicate(true)
	for city_index in range(small_observer_cities.size()):
		var small_city: Dictionary = small_observer_cities[city_index]
		small_city["cell"] = [0, 0]
		small_observer_cities[city_index] = small_city
	small_observer["cities"] = small_observer_cities
	small_world["observer_kingdom"] = small_observer
	small_world["neutral_locations"] = [{"id": "radius_test", "cell": [0, 0], "guards": [], "reward": {}}]
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	_check(_is_valid(small_world), "small-world save validation uses the radius stored in the save, not stale global radius")
	var small_world_outside := small_world.duplicate(true)
	small_world_outside["neutral_locations"] = [{"id": "radius_test", "cell": [73, 0], "guards": [], "reward": {}}]
	_check(not _is_valid(small_world_outside), "small-world save rejects coordinates beyond its own radius even when global radius is large")

	var large_world_stale_small := small_world.duplicate(true)
	large_world_stale_small["world_size_id"] = "large"
	large_world_stale_small["neutral_locations"] = [{"id": "radius_test", "cell": [80, 0], "guards": [], "reward": {}}]
	WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius("small"))
	_check(_is_valid(large_world_stale_small), "large-world save accepts an in-world coordinate when the global radius is stale and small")

	var small_world_bad_route := small_world.duplicate(true)
	var small_route_kingdoms: Array = small_world_bad_route["kingdoms"].duplicate(true)
	var small_route_kingdom: Dictionary = small_route_kingdoms[0]
	small_route_kingdom["army_route_target_key"] = "0:city:1"
	small_route_kingdom["army_route_detour_active"] = true
	small_route_kingdom["army_route_path"] = [_encode_cell_for_test(Vector2i(1, 0))]
	small_route_kingdom["army_route_path_target_cell"] = [73, 0]
	small_route_kingdoms[0] = small_route_kingdom
	small_world_bad_route["kingdoms"] = small_route_kingdoms
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	_check(not _is_valid(small_world_bad_route), "small-world save rejects an off-map cached route target when the global radius is large")

	var large_world_valid_route := small_world.duplicate(true)
	large_world_valid_route["world_size_id"] = "large"
	var large_route_kingdoms: Array = large_world_valid_route["kingdoms"].duplicate(true)
	var large_route_kingdom: Dictionary = large_route_kingdoms[0]
	large_route_kingdom["army_cell"] = [80, 0]
	large_route_kingdom["army_route_target_key"] = "0:city:1"
	large_route_kingdom["army_route_detour_active"] = true
	large_route_kingdom["army_route_path"] = [_encode_cell_for_test(Vector2i(81, 0))]
	large_route_kingdom["army_route_path_target_cell"] = [82, 0]
	large_route_kingdoms[0] = large_route_kingdom
	large_world_valid_route["kingdoms"] = large_route_kingdoms
	WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius("small"))
	_check(_is_valid(large_world_valid_route), "large-world cached route remains valid when the global radius is stale and small")

	var writer_invalid_payload := off_map_location.duplicate(true)
	var writer := LiveWorldSaveWorkerScript.new()
	var writer_temp := ProjectSettings.globalize_path("user://live_world_invalid_coordinate.tmp")
	var writer_primary := ProjectSettings.globalize_path("user://live_world_invalid_coordinate.json")
	var writer_backup := ProjectSettings.globalize_path("user://live_world_invalid_coordinate.bak")
	for stale_path in [writer_temp, writer_primary, writer_backup]:
		if FileAccess.file_exists(stale_path):
			DirAccess.remove_absolute(stale_path)
	writer.write_save_snapshot(
		writer_invalid_payload,
		writer_temp,
		writer_primary,
		writer_backup,
		123456,
		false
	)
	var writer_result: Dictionary = writer.take_result()
	_check(not bool(writer_result.get("success", false)), "Live World save worker refuses malformed map coordinates before touching save files")
	_check(not FileAccess.file_exists(writer_temp) and not FileAccess.file_exists(writer_primary) and not FileAccess.file_exists(writer_backup), "rejected Live World snapshot leaves no partial primary, temporary or backup file")

	state.queue_free()
	await process_frame
	if _failures > 0:
		printerr("Live World saved-coordinate validation failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("Live World saved-coordinate validation passed: %d / %d" % [_checks, _checks])
		quit(0)
