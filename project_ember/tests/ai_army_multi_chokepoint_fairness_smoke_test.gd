extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

const WORLD_SEED := 480049
const MAX_TURNS := 72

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

func _shutdown_audio() -> void:
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")

func _processing_order(count: int, mode: int) -> Array[int]:
	var order: Array[int] = []
	for index in range(count):
		order.append(index)
	if mode == 1:
		order.reverse()
	elif mode == 2:
		var rotation := maxi(1, count / 2)
		var rotated: Array[int] = []
		for offset in range(count):
			rotated.append((offset + rotation) % count)
		order = rotated
	elif mode == 3:
		var low := 0
		var high := count - 1
		while low <= high:
			order.append(low)
			if high != low:
				order.append(high)
			low += 1
			high -= 1
	return order

func _run_scenario(count: int, mode: int) -> Dictionary:
	var positions: Array[Vector2i] = [
		Vector2i(-2, 0), Vector2i(5, 0), Vector2i(-1, 0),
		Vector2i(4, 0), Vector2i(0, 0), Vector2i(3, 0)
	]
	var targets: Array[Vector2i] = [
		Vector2i(9, 0), Vector2i(-5, 0), Vector2i(9, 2),
		Vector2i(-5, 2), Vector2i(9, -2), Vector2i(-5, -2)
	]
	var corridor_cells: Array[Vector2i] = []
	for q in range(-3, 8):
		corridor_cells.append(Vector2i(q, 0))
	for branch_cell in [
		Vector2i(-4, 0), Vector2i(-3, 1), Vector2i(-4, 1), Vector2i(-4, 2),
		Vector2i(-3, -1), Vector2i(-4, -1), Vector2i(-4, -2),
		Vector2i(8, 0), Vector2i(7, 1), Vector2i(8, 1), Vector2i(8, 2),
		Vector2i(7, -1), Vector2i(8, -1), Vector2i(8, -2),
		Vector2i(9, 0), Vector2i(-5, 0), Vector2i(9, 2), Vector2i(-5, 2),
		Vector2i(9, -2), Vector2i(-5, -2)
	]:
		if not corridor_cells.has(branch_cell):
			corridor_cells.append(branch_cell)
	var targets_for_count: Array[Vector2i] = []
	for index in range(count):
		targets_for_count.append(targets[index])

	var all_land := true
	for cell in corridor_cells:
		if WorldGeneratorScript.terrain_at(cell, WORLD_SEED, WorldGeneratorScript.WORLD_GENERATION_VERSION) == "water":
			all_land = false
	# A one-cell blocked perimeter isolates the corridor without allocating the
	# entire 24k-cell world as an occupancy list. This keeps BFS test cost small.
	var blocker_lookup: Dictionary = {}
	for corridor_cell in corridor_cells:
		for offset in WorldGeneratorScript.neighbors():
			var candidate := corridor_cell + offset
			if WorldGeneratorScript.is_inside_world(candidate) and not corridor_cells.has(candidate):
				blocker_lookup["%d:%d" % [candidate.x, candidate.y]] = candidate
	var blockers: Array[Vector2i] = []
	for blocker_value in blocker_lookup.values():
		blockers.append(blocker_value)

	var base_kingdoms := KingdomAIScript.create_initial_kingdoms(WORLD_SEED)
	var kingdoms: Array[Dictionary] = []
	for index in range(count):
		var record: Dictionary = base_kingdoms[index].duplicate(true)
		record["id"] = index
		record["alive"] = true
		record["army"] = [
			{"role": "melee", "health": 125},
			{"role": "melee", "health": 125},
			{"role": "ranged", "health": 90},
			{"role": "cavalry", "health": 110}
		]
		record["cities"] = []
		record["outposts"] = []
		record["capital_cell"] = [20 + index, 0]
		record["army_cell"] = WorldGeneratorScript.cell_to_array(positions[index])
		record["neutral_target_id"] = "target_%d" % index
		record["army_route_path"] = []
		record["army_route_path_target_cell"] = []
		record["army_route_detour_active"] = false
		record["hero"] = {}
		record["next_move_turn"] = 2 + (index % 3)
		kingdoms.append(record)

	var relations := DiplomacyCatalogScript.create_initial_relations(count, WORLD_SEED, kingdoms)
	for left in range(count):
		for right in range(left + 1, count):
			var relation := DiplomacyCatalogScript.get_record(relations, left, right)
			relation["treaty"] = "peace"
			DiplomacyCatalogScript.set_record(relations, left, right, relation)
	var neutral_locations: Array[Dictionary] = []
	for index in range(count):
		neutral_locations.append({
			"id": "target_%d" % index,
			"cell": WorldGeneratorScript.cell_to_array(targets[index]),
			"cleared": false,
			"type": "ancient_ruins",
			"guard_tier": 1,
			"guards": [],
			"guardian_health": 0.0,
			"reward": {"gold": 10}
		})

	var order := _processing_order(count, mode)
	var unique_occupancy := true
	var max_population_ever := 0
	for turn_number in range(1, MAX_TURNS + 1):
		for kingdom_index in order:
			var scheduled_kingdom: Dictionary = kingdoms[kingdom_index]
			if turn_number < int(scheduled_kingdom.get("next_move_turn", 2)):
				continue
			KingdomAIScript._move_army(
				scheduled_kingdom, kingdoms,
				Vector2i(9999, 9999), blockers,
				WORLD_SEED, WorldGeneratorScript.WORLD_GENERATION_VERSION,
				targets_for_count, relations, neutral_locations,
				turn_number, [], "auto", [], []
			)
			var updated_kingdom: Dictionary = kingdoms[kingdom_index]
			updated_kingdom["next_move_turn"] = turn_number + 2 + (kingdom_index % 3)
			kingdoms[kingdom_index] = updated_kingdom
		var occupied: Dictionary = {}
		for kingdom in kingdoms:
			if (kingdom.get("army", []) as Array).is_empty():
				continue
			var cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
			var key := "%d:%d" % [cell.x, cell.y]
			occupied[key] = int(occupied.get(key, 0)) + 1
			max_population_ever = maxi(max_population_ever, int(occupied[key]))
			if int(occupied[key]) > 1:
				unique_occupancy = false
		var all_destinations_cleared := true
		for location in neutral_locations:
			if not bool(location.get("cleared", false)):
				all_destinations_cleared = false
				break
		if all_destinations_cleared:
			break

	var reached_count := 0
	var cleared_turns: Array[int] = []
	var cleared_by: Array[int] = []
	for index in range(count):
		var location := neutral_locations[index]
		if bool(location.get("cleared", false)) and int(location.get("cleared_by", -1)) == index:
			reached_count += 1
		cleared_turns.append(int(location.get("cleared_turn", -1)))
		cleared_by.append(int(location.get("cleared_by", -1)))
	return {
		"all_land": all_land,
		"unique_occupancy": unique_occupancy,
		"max_population": max_population_ever,
		"reached_count": reached_count,
		"cleared_turns": cleared_turns,
		"cleared_by": cleared_by,
		"order": order,
	}

func _run() -> void:
	var baseline_results: Dictionary = {}
	var maximum_order_turn_delta := 0
	for army_count in [4, 5, 6]:
		for order_mode in range(3):
			var result := _run_scenario(army_count, order_mode)
			var label := "%d armies / order %d" % [army_count, order_mode]
			_check(bool(result["all_land"]), label + ": all corridor and target cells are land")
			_check(bool(result["unique_occupancy"]), label + ": no two active armies ever occupy the same cell")
			_check(int(result["max_population"]) == 1, label + ": per-cell army occupancy never exceeds one")
			_check(int(result["reached_count"]) == army_count, label + ": every army clears its own assigned destination")
			var cleared_by: Array = result["cleared_by"]
			var exact_ownership := true
			for index in range(army_count):
				if int(cleared_by[index]) != index:
					exact_ownership = false
			_check(exact_ownership, label + ": target ownership is preserved for every kingdom")
			if order_mode == 0:
				baseline_results[army_count] = result
			else:
				var baseline: Dictionary = baseline_results.get(army_count, {})
				var baseline_owners: Array = baseline.get("cleared_by", [])
				var result_owners: Array = result.get("cleared_by", [])
				var same_owners: bool = baseline_owners == result_owners
				_check(same_owners, label + ": changing processing order does not reassign any destination")
				var baseline_turns: Array = baseline.get("cleared_turns", [])
				var variant_turns: Array = result.get("cleared_turns", [])
				var within_turn_window := baseline_turns.size() == variant_turns.size()
				if within_turn_window:
					for index in range(baseline_turns.size()):
						var turn_delta: int = absi(int(baseline_turns[index]) - int(variant_turns[index]))
						maximum_order_turn_delta = maxi(maximum_order_turn_delta, turn_delta)
						if turn_delta > 12:
							within_turn_window = false
				_check(within_turn_window, label + ": destination completion stays within twelve turns of baseline order (three maximum movement intervals)")

	print("Maximum completion-time variance across processing orders: %d turns (limit 12)." % maximum_order_turn_delta)
	_shutdown_audio()
	await process_frame
	await create_timer(0.15).timeout
	if _failures > 0:
		printerr("AI multi-army fairness tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("AI multi-army fairness tests passed: %d checks." % _checks)
		quit(0)
