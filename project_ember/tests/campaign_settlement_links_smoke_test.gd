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

func _find_route_targets(state: Node, origin: Vector2i, required: int) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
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
					targets.append(candidate)
					break
			if targets.size() >= required:
				break
			if targets.size() >= required:
				break
		if targets.size() >= required:
			break
	return targets

func _run() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false, 42025)
	var origin: Vector2i = state.city_cell
	var route_targets := _find_route_targets(state, origin, 3)
	_check(route_targets.size() == 3, "test world provides three legal land corridors from one city")
	if route_targets.size() == 3:
		state.cities.clear()
		state.cities.append(state._make_city_record(0, "Узел", origin, 5, 0, 0, 0, [], []))
		var fanout_routes: Array[Dictionary] = []
		var incoming_routes: Array[Dictionary] = []
		for index in range(3):
			var city_id := index + 1
			state.cities.append(state._make_city_record(city_id, "Город %d" % city_id, route_targets[index], 5, 0, 0, 0, [], []))
			fanout_routes.append({"from_city_id": 0, "to_city_id": city_id, "created_turn": 2})
			incoming_routes.append({"from_city_id": city_id, "to_city_id": 0, "created_turn": 2})
		var fanout_result: Array[Dictionary] = state._read_trade_routes(fanout_routes)
		_check(fanout_result.size() == CampaignStateScript.MAX_TRADE_ROUTES_PER_CITY, "restore enforces the route cap for a source city")
		var restored_source_count := 0
		for route in fanout_result:
			if int(route.get("from_city_id", -1)) == 0 or int(route.get("to_city_id", -1)) == 0:
				restored_source_count += 1
		_check(restored_source_count == CampaignStateScript.MAX_TRADE_ROUTES_PER_CITY, "source city receives exactly the configured number of restored routes")
		var incoming_result: Array[Dictionary] = state._read_trade_routes(incoming_routes)
		_check(incoming_result.size() == CampaignStateScript.MAX_TRADE_ROUTES_PER_CITY, "restore enforces the route cap for a destination city")
		var restored_destination_count := 0
		for route in incoming_result:
			if int(route.get("from_city_id", -1)) == 0 or int(route.get("to_city_id", -1)) == 0:
				restored_destination_count += 1
		_check(restored_destination_count == CampaignStateScript.MAX_TRADE_ROUTES_PER_CITY, "destination city receives exactly the configured number of restored routes")
		var duplicate_pair_result: Array[Dictionary] = state._read_trade_routes([
			{"from_city_id": 0, "to_city_id": 1},
			{"from_city_id": 1, "to_city_id": 0},
		])
		_check(duplicate_pair_result.size() == 1, "reversed duplicate route pair is still discarded")
		var invalid_reference_result: Array[Dictionary] = state._read_trade_routes([
			{"from_city_id": 0, "to_city_id": 99},
			{"from_city_id": -1, "to_city_id": 0},
		])
		_check(invalid_reference_result.is_empty(), "routes with missing city references are discarded")

	state.cities = [state._make_city_record(0, "Узел", origin, 5, 0, 0, 0, [], [])]
	var first_outpost := Vector2i(9999, 9999)
	var adjacent_outpost := Vector2i(9999, 9999)
	var separated_outpost := Vector2i(9999, 9999)
	var neighbor_offsets: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1)]
	for q in range(-18, 19):
		for r in range(-18, 19):
			var candidate := origin + Vector2i(q, r)
			if not WorldGeneratorScript.is_inside_world(candidate) or state.get_world_terrain(candidate) == "water":
				continue
			if StrategicMapDetailsScript.axial_distance(origin, candidate) < 2:
				continue
			for offset in neighbor_offsets:
				var neighbor: Vector2i = candidate + offset
				if not WorldGeneratorScript.is_inside_world(neighbor) or state.get_world_terrain(neighbor) == "water":
					continue
				if StrategicMapDetailsScript.axial_distance(origin, neighbor) < 2:
					continue
				first_outpost = candidate
				adjacent_outpost = neighbor
				break
			if first_outpost != Vector2i(9999, 9999):
				break
		if first_outpost != Vector2i(9999, 9999):
			break
	if first_outpost != Vector2i(9999, 9999):
		for q in range(-22, 23):
			for r in range(-22, 23):
				var candidate := origin + Vector2i(q, r)
				if not WorldGeneratorScript.is_inside_world(candidate) or state.get_world_terrain(candidate) == "water":
					continue
				if StrategicMapDetailsScript.axial_distance(origin, candidate) < 2:
					continue
				if StrategicMapDetailsScript.axial_distance(first_outpost, candidate) < 2 or StrategicMapDetailsScript.axial_distance(adjacent_outpost, candidate) < 2:
					continue
				separated_outpost = candidate
				break
			if separated_outpost != Vector2i(9999, 9999):
				break
	var water_cell := Vector2i(9999, 9999)
	for q in range(-40, 41):
		for r in range(-40, 41):
			var candidate := origin + Vector2i(q, r)
			if WorldGeneratorScript.is_inside_world(candidate) and state.get_world_terrain(candidate) == "water":
				water_cell = candidate
				break
		if water_cell != Vector2i(9999, 9999):
			break
	_check(first_outpost != Vector2i(9999, 9999) and separated_outpost != Vector2i(9999, 9999), "test world provides separated land outpost sites")
	_check(water_cell != Vector2i(9999, 9999), "test world provides an in-bounds water cell")
	if first_outpost != Vector2i(9999, 9999) and separated_outpost != Vector2i(9999, 9999) and water_cell != Vector2i(9999, 9999):
		var raw_outposts: Array[Dictionary] = [
			{"cell": [water_cell.x, water_cell.y], "name": "Вода"},
			{"cell": [origin.x, origin.y], "name": "Перекрывает город"},
			{"cell": [first_outpost.x, first_outpost.y], "name": "Первый пост"},
			{"cell": [adjacent_outpost.x, adjacent_outpost.y], "name": "Слишком близко"},
			{"cell": [separated_outpost.x, separated_outpost.y], "name": "Второй пост"},
			{"cell": [first_outpost.x + 0.5, first_outpost.y], "name": "Дробная координата"},
		]
		var restored_outposts: Array[Dictionary] = state._read_outposts(raw_outposts)
		_check(restored_outposts.size() == 2, "outpost restore rejects water, city overlap, close duplicates and fractional coordinates")
		_check(str(restored_outposts[0].get("name", "")) == "Первый пост" and str(restored_outposts[1].get("name", "")) == "Второй пост", "outpost restore preserves legal records and stable input order")
		_check(int(restored_outposts[0].get("id", -1)) == 0 and int(restored_outposts[1].get("id", -1)) == 1, "outpost identifiers are compacted after invalid records are removed")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	state.free()
	await process_frame
	print("SETTLEMENT LINKS: %d passed / %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
