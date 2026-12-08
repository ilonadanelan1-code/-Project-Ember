extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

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

func _find_land_cell(state: Node, origin: Vector2i, excluded: Dictionary) -> Vector2i:
	for radius in range(1, 18):
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var cell := origin + Vector2i(q, r)
				if WorldGeneratorScript.hex_distance(origin, cell) != radius:
					continue
				if not WorldGeneratorScript.is_inside_world(cell) or state.get_world_terrain(cell) == "water":
					continue
				if not excluded.has("%d:%d" % [cell.x, cell.y]):
					return cell
	return Vector2i(9999, 9999)

func _find_water_cell(state: Node, origin: Vector2i) -> Vector2i:
	for radius in range(1, 28):
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var cell := origin + Vector2i(q, r)
				if WorldGeneratorScript.hex_distance(origin, cell) != radius:
					continue
				if WorldGeneratorScript.is_inside_world(cell) and state.get_world_terrain(cell) == "water":
					return cell
	return Vector2i(9999, 9999)

func _run() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false, 42026)
	var first_cell: Vector2i = state.city_cell
	var second_cell := _find_land_cell(state, first_cell, {"%d:%d" % [first_cell.x, first_cell.y]: true})
	var water_cell := _find_water_cell(state, first_cell)
	var outside_cell := Vector2i(9999, 9999)
	_check(WorldGeneratorScript.is_inside_world(first_cell) and state.get_world_terrain(first_cell) != "water", "new campaign capital uses a legal land cell")
	_check(second_cell != outside_cell, "test world provides a second unique land cell")
	_check(water_cell != outside_cell, "test world provides an in-bounds water cell")

	if second_cell != outside_cell and water_cell != outside_cell:
		var raw_cities: Array[Dictionary] = [
			{"name": "Out of bounds", "cell": [9999, 9999]},
			{"name": "Capital", "cell": [first_cell.x, first_cell.y]},
			{"name": "Duplicate capital", "cell": [first_cell.x, first_cell.y]},
			{"name": "Fractional", "cell": [second_cell.x + 0.5, second_cell.y]},
			{"name": "Water", "cell": [water_cell.x, water_cell.y]},
			{"name": "Second city", "cell": [second_cell.x, second_cell.y]},
			{"name": "Short coordinate", "cell": [1]},
		]
		var normalized_result: Dictionary = state._read_player_city_records(raw_cities)
		var normalized_cities: Array = normalized_result.get("cities", [])
		var index_map: Dictionary = normalized_result.get("index_map", {})
		_check(normalized_cities.size() == 2, "out-of-bounds, duplicate, fractional, water and malformed cities are rejected")
		_check(str(normalized_cities[0].get("name", "")) == "Capital" and str(normalized_cities[1].get("name", "")) == "Second city", "valid cities retain stable source order")
		_check(index_map.get(1, -1) == 0 and index_map.get(5, -1) == 1 and index_map.size() == 2, "source city indices map to compact normalized indices")

		state.cities.clear()
		for city_value in normalized_cities:
			state.cities.append(city_value)
		_check(state._resolve_saved_active_city_index(5, index_map, first_cell) == 1, "active city index follows the surviving source city")
		_check(state._resolve_saved_active_city_index(4, index_map, second_cell) == 1, "active city falls back to the legacy active cell when its source entry was discarded")
		_check(state._remap_saved_city_index(5, index_map, 0) == 1 and state._remap_saved_city_index(4, index_map, 0) == 0, "settler origin remaps valid city ids and safely falls back for a removed origin")

		var remapped_routes: Array[Dictionary] = state._remap_saved_trade_route_city_indices([
			{"from_city_id": 1, "to_city_id": 5},
			{"from_city_id": 0, "to_city_id": 1},
			{"from_city_id": 5, "to_city_id": 5},
			{"from_city_id": 3, "to_city_id": 5},
		], index_map)
		_check(remapped_routes.size() == 1, "trade routes referencing discarded cities are removed")
		_check(remapped_routes[0].get("from_city_id", -1) == 0 and remapped_routes[0].get("to_city_id", -1) == 1, "trade route references follow normalized city indices")

		var settler_queue := state._read_city_queue([{"kind": "settler", "id": "settler"}], 1)
		_check(settler_queue.size() == 1 and settler_queue[0].get("origin_city_id", -1) == 1, "city-owned settler orders default to their normalized owning city")

		var normalized_cells: Dictionary = {}
		var all_cells_legal := true
		for city_value in normalized_cities:
			var cell := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), outside_cell)
			var key := "%d:%d" % [cell.x, cell.y]
			if not WorldGeneratorScript.is_inside_world(cell) or state.get_world_terrain(cell) == "water" or normalized_cells.has(key):
				all_cells_legal = false
			normalized_cells[key] = true
		_check(all_cells_legal, "normalized player cities have unique in-bounds land coordinates")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	state.free()
	await process_frame
	print("CITY CELL NORMALIZATION: %d passed / %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
