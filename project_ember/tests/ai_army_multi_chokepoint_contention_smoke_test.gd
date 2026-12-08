extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

var _checks: int = 0
var _failures: int = 0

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

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	const world_seed := 480049
	var corridor_cells: Array[Vector2i] = []
	for q in range(-2, 7):
		corridor_cells.append(Vector2i(q, 0))
	corridor_cells.append(Vector2i(-2, 1))
	corridor_cells.append(Vector2i(-3, 0))
	corridor_cells.append(Vector2i(-3, 2))
	corridor_cells.append(Vector2i(7, 0))
	var all_land := true
	for cell in corridor_cells:
		if WorldGeneratorScript.terrain_at(cell, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) == "water":
			all_land = false
	_check(all_land, "multi-army corridor fixture is all land")
	var blockers: Array[Vector2i] = []
	for q in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
		for r in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
			var cell := Vector2i(q, r)
			if not WorldGeneratorScript.is_inside_world(cell):
				continue
			if corridor_cells.has(cell):
				continue
			blockers.append(cell)
	_check(not blockers.is_empty(), "surrounding terrain is blocked to form one shared chokepoint")

	var base_kingdoms := KingdomAIScript.create_initial_kingdoms(world_seed)
	var kingdoms: Array[Dictionary] = []
	for index in range(3):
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
		record["army_route_path"] = []
		record["army_route_path_target_cell"] = []
		record["army_route_detour_active"] = false
		kingdoms.append(record)

	# One army approaches from the west. Two armies form a westbound convoy
	# from the east, so at least two pairwise crossings are needed in one lane.
	kingdoms[0]["army_cell"] = [-1, 0]
	kingdoms[0]["neutral_target_id"] = "west_to_east"
	kingdoms[1]["army_cell"] = [5, 0]
	kingdoms[1]["neutral_target_id"] = "east_to_west_a"
	kingdoms[2]["army_cell"] = [4, 0]
	kingdoms[2]["neutral_target_id"] = "east_to_west_b"
	var relations := DiplomacyCatalogScript.create_initial_relations(3, world_seed, kingdoms)
	for left in range(3):
		for right in range(left + 1, 3):
			var relation := DiplomacyCatalogScript.get_record(relations, left, right)
			relation["treaty"] = "peace"
			DiplomacyCatalogScript.set_record(relations, left, right, relation)
	var locations: Array[Dictionary] = [
		{"id": "west_to_east", "cell": [7, 0], "cleared": false, "type": "ancient_ruins", "guard_tier": 1, "guards": [], "guardian_health": 0.0, "reward": {}},
		{"id": "east_to_west_a", "cell": [-3, 0], "cleared": false, "type": "ancient_ruins", "guard_tier": 1, "guards": [], "guardian_health": 0.0, "reward": {}},
		{"id": "east_to_west_b", "cell": [-3, 2], "cleared": false, "type": "ancient_ruins", "guard_tier": 1, "guards": [], "guardian_health": 0.0, "reward": {}}
	]
	var invalid_player_cell := Vector2i(9999, 9999)
	var neutral_cells: Array[Vector2i] = [Vector2i(7, 0), Vector2i(-3, 0), Vector2i(-3, 2)]
	var all_unique_each_turn := true
	var first_turn_positions: Array[Vector2i] = []
	var max_ticks := 24
	for tick in range(1, max_ticks + 1):
		for kingdom_index in range(3):
			KingdomAIScript._move_army(
				kingdoms[kingdom_index], kingdoms, invalid_player_cell, blockers,
				world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, neutral_cells,
				relations, locations, tick, [], "auto", [], []
			)
		var occupied: Array[Vector2i] = []
		for record in kingdoms:
			var position := WorldGeneratorScript.array_to_cell(record.get("army_cell", []), Vector2i(9999, 9999))
			if occupied.has(position):
				all_unique_each_turn = false
			occupied.append(position)
		if tick == 1:
			for record in kingdoms:
				first_turn_positions.append(WorldGeneratorScript.array_to_cell(record.get("army_cell", [])))
	_check(all_unique_each_turn, "three-army movement never stacks two armies on the same cell")
	_check(first_turn_positions.size() == 3 and first_turn_positions[0] != first_turn_positions[1] and first_turn_positions[1] != first_turn_positions[2] and first_turn_positions[0] != first_turn_positions[2], "initial movement preserves unique occupancy across all three armies")

	var final_positions: Array[Vector2i] = []
	for record in kingdoms:
		final_positions.append(WorldGeneratorScript.array_to_cell(record.get("army_cell", []), Vector2i(9999, 9999)))
	var reached_targets := 0
	var target_cells := [Vector2i(7, 0), Vector2i(-3, 0), Vector2i(-3, 2)]
	for index in range(3):
		if WorldGeneratorScript.hex_distance(final_positions[index], target_cells[index]) <= 1:
			reached_targets += 1
	_check(reached_targets == 3, "all three armies reach their own side of the chokepoint without permanent deadlock")
	_check(final_positions[0].x > 0 and final_positions[1].x < 0 and final_positions[2].x < 0, "all three armies complete the opposing-direction crossing")
	_check(bool(locations[0].get("cleared", false)) and int(locations[0].get("cleared_by", -1)) == 0 and bool(locations[1].get("cleared", false)) and int(locations[1].get("cleared_by", -1)) == 1 and bool(locations[2].get("cleared", false)) and int(locations[2].get("cleared_by", -1)) == 2, "each army resolves its own independent destination after repeated crossings")

	# Negative case: three armies in war must not use the peaceful swap mechanic.
	var war_kingdoms: Array[Dictionary] = []
	for index in range(3):
		war_kingdoms.append(kingdoms[index].duplicate(true))
	var war_relations := DiplomacyCatalogScript.create_initial_relations(3, world_seed, war_kingdoms)
	var war_relation := DiplomacyCatalogScript.get_record(war_relations, 0, 1)
	war_relation["treaty"] = "war"
	DiplomacyCatalogScript.set_record(war_relations, 0, 1, war_relation)
	var forbidden_swap := KingdomAIScript._try_swap_peaceful_ai_armies(
		war_kingdoms[0], 0, war_kingdoms, Vector2i(0, 0), Vector2i(7, 0),
		invalid_player_cell, [], war_relations, locations, 40
	)
	_check(forbidden_swap.is_empty(), "three-army war scenario never invokes peaceful crossing")

	_shutdown_audio()
	await process_frame
	await create_timer(0.15).timeout
	if _failures > 0:
		printerr("AI multi-army chokepoint contention tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("AI multi-army chokepoint contention tests passed: %d checks." % _checks)
		quit(0)
