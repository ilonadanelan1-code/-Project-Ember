extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const StrategicAIScript = preload("res://scripts/strategic_ai_planner.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _find_land_fixture(world_seed: int) -> Dictionary:
	var start := Vector2i(9999, 9999)
	for q in range(-WorldGeneratorScript.WORLD_RADIUS + 2, WorldGeneratorScript.WORLD_RADIUS - 1):
		for r in range(-WorldGeneratorScript.WORLD_RADIUS + 2, WorldGeneratorScript.WORLD_RADIUS - 1):
			var candidate := Vector2i(q, r)
			if not WorldGeneratorScript.is_inside_world(candidate):
				continue
			if WorldGeneratorScript.terrain_at(candidate, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) == "water":
				continue
			var all_neighbors_land := true
			for offset in WorldGeneratorScript.neighbors():
				var neighbor := candidate + offset
				if not WorldGeneratorScript.is_inside_world(neighbor) or WorldGeneratorScript.terrain_at(neighbor, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) == "water":
					all_neighbors_land = false
					break
			if all_neighbors_land:
				start = candidate
				break
		if WorldGeneratorScript.is_inside_world(start):
			break
	if not WorldGeneratorScript.is_inside_world(start):
		return {}

	var target := Vector2i(9999, 9999)
	for q in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
		for r in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
			var candidate := Vector2i(q, r)
			if not WorldGeneratorScript.is_inside_world(candidate) or WorldGeneratorScript.hex_distance(start, candidate) < 12:
				continue
			if WorldGeneratorScript.terrain_at(candidate, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) != "water":
				target = candidate
				break
		if WorldGeneratorScript.is_inside_world(target):
			break
	return {"start": start, "target": target} if WorldGeneratorScript.is_inside_world(target) else {}


func _run() -> void:
	var world_seed := 480049
	var fixture := _find_land_fixture(world_seed)
	_check(not fixture.is_empty(), "test fixture finds an interior land cell with six land neighbors and a distant land target")
	if fixture.is_empty():
		_finish()
		return
	var start: Vector2i = fixture["start"]
	var target: Vector2i = fixture["target"]
	var kingdoms: Array[Dictionary] = []
	var no_cells: Array[Vector2i] = []
	var invalid_player_cell := Vector2i(9999, 9999)

	var route := KingdomAIScript._find_land_path_cell_ids(
		start, target, kingdoms, invalid_player_cell, no_cells, no_cells, no_cells,
		world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION
	)
	_check(not route.is_empty(), "baseline BFS finds a route over connected land")
	var path_is_contiguous := true
	var previous := start
	for cell_id in route:
		var cell := WorldGeneratorScript.decode_cell(cell_id)
		if not WorldGeneratorScript.is_inside_world(cell) or WorldGeneratorScript.hex_distance(previous, cell) != 1:
			path_is_contiguous = false
			break
		if WorldGeneratorScript.terrain_at(cell, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) == "water":
			path_is_contiguous = false
			break
		previous = cell
	_check(path_is_contiguous, "baseline route consists of contiguous land cells")
	_check(WorldGeneratorScript.hex_distance(previous, target) <= 1, "baseline route terminates adjacent to the target")
	if route.is_empty():
		_finish()
		return

	var first_step := WorldGeneratorScript.decode_cell(route[0])
	var blockers: Array[Vector2i] = [first_step]
	var rerouted := KingdomAIScript._select_next_land_movement_step(
		start, target, kingdoms, invalid_player_cell, no_cells, blockers, no_cells,
		world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, true, route,
		target
	)
	var rerouted_cell: Vector2i = rerouted.get("cell", Vector2i(9999, 9999))
	_check(WorldGeneratorScript.is_inside_world(rerouted_cell), "a newly blocked cached step triggers an alternate route")
	_check(rerouted_cell != first_step, "rerouting does not enter the newly occupied cell")
	_check(WorldGeneratorScript.hex_distance(start, rerouted_cell) == 1, "alternate route begins with an adjacent movement step")

	var all_neighbor_blockers: Array[Vector2i] = []
	for offset in WorldGeneratorScript.neighbors():
		all_neighbor_blockers.append(start + offset)
	var blocked := KingdomAIScript._select_next_land_movement_step(
		start, target, kingdoms, invalid_player_cell, no_cells, all_neighbor_blockers, no_cells,
		world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, true, [], target
	)
	var blocked_cell: Vector2i = blocked.get("cell", Vector2i(9999, 9999))
	_check(not WorldGeneratorScript.is_inside_world(blocked_cell), "fully blocked exits produce a no-path result instead of a false move")
	_check(bool(blocked.get("pathfinding_active", false)), "blocked army keeps pathfinding active for later retries")
	_check((blocked.get("route_path", []) as Array).is_empty(), "no-path result does not preserve a stale route")

	var reopened_blockers := all_neighbor_blockers.duplicate()
	reopened_blockers.pop_back()
	var reopened := KingdomAIScript._select_next_land_movement_step(
		start, target, kingdoms, invalid_player_cell, no_cells, reopened_blockers, no_cells,
		world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, true, [], target
	)
	var reopened_cell: Vector2i = reopened.get("cell", Vector2i(9999, 9999))
	_check(WorldGeneratorScript.is_inside_world(reopened_cell), "reopening one exit makes the target reachable again")
	_check(WorldGeneratorScript.hex_distance(start, reopened_cell) == 1, "reopened route starts with a legal adjacent cell")

	var current := start
	var cached_path := route.duplicate()
	var reached_target := false
	var movement_steps := 0
	while WorldGeneratorScript.hex_distance(current, target) > 1 and movement_steps < route.size() + 2:
		var step_result := KingdomAIScript._select_next_land_movement_step(
			current, target, kingdoms, invalid_player_cell, no_cells, no_cells, no_cells,
			world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, true, cached_path, target
		)
		var step_cell: Vector2i = step_result.get("cell", Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(step_cell) or WorldGeneratorScript.hex_distance(current, step_cell) != 1:
			break
		current = step_cell
		cached_path = step_result.get("route_path", [])
		movement_steps += 1
	reached_target = WorldGeneratorScript.hex_distance(current, target) <= 1
	_check(reached_target, "cached movement completes at an adjacent siege or engagement position")
	_check(movement_steps > 0 and movement_steps <= route.size(), "movement consumes the route without exceeding its cached length")

	_test_target_disappears_and_reappears(world_seed)
	_finish()


func _test_target_disappears_and_reappears(world_seed: int) -> void:
	var initial := KingdomAIScript.create_initial_kingdoms(world_seed)
	_check(initial.size() >= 2, "target lifecycle fixture has two kingdoms")
	if initial.size() < 2:
		return
	var attacker: Dictionary = initial[0].duplicate(true)
	var defender: Dictionary = initial[1].duplicate(true)
	var defender_army: Array = defender.get("army", []).duplicate(true)
	_check(not defender_army.is_empty(), "target lifecycle fixture has a living field army")
	if defender_army.is_empty():
		return
	var attacker_army: Array = []
	for repeat_index in range(4):
		for unit_value in attacker.get("army", []):
			attacker_army.append(unit_value.duplicate(true))
	attacker["army"] = attacker_army
	var original_target_cell := WorldGeneratorScript.array_to_cell(defender.get("army_cell", []))
	attacker["war_target_kingdom_id"] = 1
	attacker["war_target_kind"] = "army"
	attacker["war_target_city_index"] = -1
	attacker["war_target_cell"] = WorldGeneratorScript.cell_to_array(original_target_cell)
	var kingdoms: Array[Dictionary] = [attacker, defender]
	var relations := DiplomacyCatalogScript.create_initial_relations(initial.size(), world_seed, initial)
	var key := DiplomacyCatalogScript.pair_key(0, 1)
	var war_record: Dictionary = relations.get(key, {}).duplicate(true)
	war_record["treaty"] = "war"
	relations[key] = war_record
	var resolved := StrategicAIScript.resolve_existing_war_target(
		kingdoms[0], kingdoms, relations, Vector2i(9999, 9999), []
	)
	_check(bool(resolved.get("has_target", false)) and resolved.get("cell", Vector2i(9999, 9999)) == original_target_cell, "existing enemy army target remains valid while the army exists")

	var vanished: Dictionary = kingdoms[1].duplicate(true)
	vanished["army"] = []
	kingdoms[1] = vanished
	var lost_target := StrategicAIScript.resolve_existing_war_target(
		kingdoms[0], kingdoms, relations, Vector2i(9999, 9999), []
	)
	_check(lost_target.is_empty(), "destroyed field army releases its saved target")

	var returned: Dictionary = kingdoms[1].duplicate(true)
	returned["army"] = defender_army.duplicate(true)
	var moved_target := original_target_cell
	for offset in WorldGeneratorScript.neighbors():
		var candidate := original_target_cell + offset
		if WorldGeneratorScript.is_inside_world(candidate) and WorldGeneratorScript.terrain_at(candidate, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) != "water":
			moved_target = candidate
			break
	returned["army_cell"] = WorldGeneratorScript.cell_to_array(moved_target)
	kingdoms[1] = returned
	var reappeared := StrategicAIScript.resolve_existing_war_target(
		kingdoms[0], kingdoms, relations, Vector2i(9999, 9999), []
	)
	_check(bool(reappeared.get("has_target", false)), "a newly recruited army can become a valid target again")
	_check(reappeared.get("cell", Vector2i(9999, 9999)) == moved_target, "reappeared target refreshes to the army's current cell")


func _finish() -> void:
	var audio_manager := root.get_node_or_null("AudioManager")
	if audio_manager != null:
		audio_manager.call("_shutdown_audio")
	if _failures > 0:
		printerr("AI army movement recovery tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All AI army movement recovery tests passed: %d checks." % _checks)
		quit(0)
