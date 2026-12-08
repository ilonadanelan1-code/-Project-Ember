extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const StrategicMapDetailsScript = preload("res://scripts/strategic_map_details.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)

func _find_route_target(state: Node, origin: Vector2i) -> Vector2i:
	for distance in range(2, 12):
		for q in range(-distance, distance + 1):
			for r in range(-distance, distance + 1):
				var candidate := origin + Vector2i(q, r)
				if StrategicMapDetailsScript.axial_distance(origin, candidate) != distance:
					continue
				if not WorldGeneratorScript.is_inside_world(candidate):
					continue
				var path: Array[Vector2i] = StrategicMapDetailsScript.axial_line(origin, candidate)
				var valid := path.size() == distance + 1
				for cell in path:
					if not WorldGeneratorScript.is_inside_world(cell) or state.get_world_terrain(cell) == "water":
						valid = false
						break
				if valid:
					return candidate
	return Vector2i(9999, 9999)

func _read_save_dictionary() -> Dictionary:
	var file := FileAccess.open(CampaignStateScript.SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parser := JSON.new()
	var error: Error = parser.parse(file.get_as_text())
	file.close()
	return parser.data if error == OK and parser.data is Dictionary else {}

func _write_save_dictionary(data: Dictionary) -> bool:
	var file := FileAccess.open(CampaignStateScript.SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return true

func _run() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(true, 42027)
	var capital_cell: Vector2i = state.city_cell
	var second_cell := _find_route_target(state, capital_cell)
	_check(second_cell != Vector2i(9999, 9999), "test campaign provides a connected land route")
	if second_cell == Vector2i(9999, 9999):
		state.free()
		quit(1)
		return

	state.cities.clear()
	state.cities.append(state._make_city_record(0, "Capital", capital_cell, 5, 6, 70, 2, [], []))
	state.cities.append(state._make_city_record(1, "Second city", second_cell, 4, 3, 35, 1, [], []))
	state.active_city_id = 1
	state._load_active_city()
	state.player_capital_cell = capital_cell
	state.settler_active = true
	state.settler_cell = capital_cell
	state.settler_origin_city_id = 1
	state.trade_routes = state._read_trade_routes([{"from_city_id": 0, "to_city_id": 1, "created_turn": 2}])
	_check(state.trade_routes.size() == 1, "test campaign creates one real trade route")
	_check(state.save_campaign(), "test campaign writes an atomic save")

	var save_data := _read_save_dictionary()
	_check(not save_data.is_empty(), "test save can be parsed before corruption injection")
	if save_data.is_empty():
		state.free()
		quit(1)
		return
	var original_cities: Array = save_data.get("cities", [])
	if original_cities.size() != 2:
		_check(false, "test save contains the expected two cities")
		state.free()
		quit(1)
		return
	var raw_city_a: Dictionary = original_cities[0].duplicate(true)
	var raw_city_b: Dictionary = original_cities[1].duplicate(true)
	var duplicate_city_a: Dictionary = raw_city_a.duplicate(true)
	duplicate_city_a["name"] = "Duplicate capital"
	var invalid_cells: Array = [
		{"name": "Out of bounds", "cell": [9999, 9999]},
		raw_city_a,
		duplicate_city_a,
		raw_city_b,
	]
	save_data["cities"] = invalid_cells
	save_data["active_city_id"] = 3
	save_data["city_cell"] = raw_city_b.get("cell", [])
	save_data["settler_active"] = true
	save_data["settler_origin_city_id"] = 3
	save_data["trade_routes"] = [
		{"from_city_id": 1, "to_city_id": 3, "created_turn": 2},
		{"from_city_id": 0, "to_city_id": 1, "created_turn": 2},
	]
	_check(_write_save_dictionary(save_data), "corrupt coordinate fixture is written")
	_check(state.load_campaign(), "campaign loads after filtering malformed city records")
	_check(state.cities.size() == 2, "load keeps both unique valid cities")
	_check(state.active_city_id == 1 and state.city_name == "Second city" and state.city_cell == second_cell, "active city remains the original selected city after compacting indices")
	_check(state.settler_origin_city_id == 1, "settler origin follows the remapped source city")
	_check(state.trade_routes.size() == 1 and state.trade_routes[0].get("from_city_id", -1) == 0 and state.trade_routes[0].get("to_city_id", -1) == 1, "trade route endpoints follow remapped city indices")

	# When every city record is malformed, recover only from a valid legacy active cell.
	save_data = _read_save_dictionary()
	save_data["cities"] = [{"name": "Broken record", "cell": [9999, 9999]}]
	save_data["active_city_id"] = 0
	save_data["city_cell"] = [second_cell.x, second_cell.y]
	save_data["city_name"] = "Recovered legacy city"
	save_data["city_founded"] = true
	_check(_write_save_dictionary(save_data), "all-invalid city fixture with a valid legacy cell is written")
	_check(state.load_campaign(), "all-invalid city list recovers from a valid legacy active city")
	_check(state.cities.size() == 1 and state.city_name == "Recovered legacy city" and state.city_cell == second_cell, "legacy fallback preserves the active city's cell and display name")

	# Do not auto-save a campaign defeat when every city coordinate and the legacy fallback are invalid.
	save_data = _read_save_dictionary()
	save_data["cities"] = [{"name": "Broken record", "cell": [9999, 9999]}]
	save_data["city_cell"] = [9999, 9999]
	save_data["city_founded"] = false
	_check(_write_save_dictionary(save_data), "unrecoverable city fixture is written")
	var save_before_failed_load := FileAccess.get_file_as_string(CampaignStateScript.SAVE_PATH)
	_check(not state.load_campaign(), "unrecoverable city data aborts loading")
	var save_after_failed_load := FileAccess.get_file_as_string(CampaignStateScript.SAVE_PATH)
	_check(save_after_failed_load == save_before_failed_load, "failed city recovery does not overwrite the source save")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	state.free()
	await process_frame
	print("CITY LOAD REMAP: %d passed / %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
