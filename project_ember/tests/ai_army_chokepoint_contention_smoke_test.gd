extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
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


func _run() -> void:
	const world_seed := 480049
	var corridor_cells: Array[Vector2i] = []
	for q in range(-1, 6):
		corridor_cells.append(Vector2i(q, 0))
	var all_land := true
	for cell in corridor_cells:
		if WorldGeneratorScript.terrain_at(cell, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) == "water":
			all_land = false
	_check(all_land, "fixture corridor consists of land cells")

	var blockers: Array[Vector2i] = []
	for q in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
		for r in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
			var cell := Vector2i(q, r)
			if not WorldGeneratorScript.is_inside_world(cell):
				continue
			if corridor_cells.has(cell) or cell == Vector2i(-2, 0) or cell == Vector2i(6, 0):
				continue
			blockers.append(cell)
	_check(not blockers.is_empty(), "fixture creates blocked terrain around the one-cell corridor")

	var kingdoms: Array[Dictionary] = [
		{
			"id": 0, "alive": true, "capital_cell": [10, 0],
			"army": [{"role": "melee", "health": 125}],
			"army_cell": [-1, 0], "neutral_target_id": "east_goal"
		},
		{
			"id": 1, "alive": true, "capital_cell": [11, 0],
			"army": [{"role": "melee", "health": 125}],
			"army_cell": [5, 0], "neutral_target_id": "west_goal"
		}
	]
	var invalid_player_cell := Vector2i(9999, 9999)
	var no_cells: Array[Vector2i] = []
	var east_goal := Vector2i(6, 0)
	var west_goal := Vector2i(-2, 0)

	# Simulate alternating movement opportunities. The real path selection helper
	# reads the live army positions from the kingdoms array after each move.
	var first_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
		Vector2i(-1, 0), east_goal, kingdoms, invalid_player_cell, blockers, no_cells,
		no_cells, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION
	)
	var first_cell: Vector2i = first_step.get("cell", Vector2i(9999, 9999))
	_check(first_cell == Vector2i(0, 0), "western army enters the corridor through its free first cell")
	kingdoms[0]["army_cell"] = WorldGeneratorScript.cell_to_array(first_cell)

	var second_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
		Vector2i(5, 0), west_goal, kingdoms, invalid_player_cell, blockers, no_cells,
		no_cells, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION
	)
	var second_cell: Vector2i = second_step.get("cell", Vector2i(9999, 9999))
	_check(second_cell == Vector2i(4, 0), "eastern army enters the opposite end of the corridor")
	kingdoms[1]["army_cell"] = WorldGeneratorScript.cell_to_array(second_cell)

	var western_current := Vector2i.ZERO
	var western_next: Vector2i = Vector2i(9999, 9999)
	for movement_index in range(2):
		var west_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
			western_current, east_goal, kingdoms, invalid_player_cell, blockers, no_cells,
			no_cells, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION
		)
		western_next = west_step.get("cell", Vector2i(9999, 9999))
		if WorldGeneratorScript.is_inside_world(western_next):
			western_current = western_next
			kingdoms[0]["army_cell"] = WorldGeneratorScript.cell_to_array(western_current)
		var east_current := WorldGeneratorScript.array_to_cell(kingdoms[1]["army_cell"])
		var east_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
			east_current, west_goal, kingdoms, invalid_player_cell, blockers, no_cells,
			no_cells, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION
		)
		var east_next: Vector2i = east_step.get("cell", Vector2i(9999, 9999))
		if WorldGeneratorScript.is_inside_world(east_next):
			kingdoms[1]["army_cell"] = WorldGeneratorScript.cell_to_array(east_next)

	var west_final := WorldGeneratorScript.array_to_cell(kingdoms[0]["army_cell"])
	var east_final := WorldGeneratorScript.array_to_cell(kingdoms[1]["army_cell"])
	var west_retry: Dictionary = KingdomAIScript._select_next_land_movement_step(
		west_final, east_goal, kingdoms, invalid_player_cell, blockers, no_cells,
		no_cells, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, true
	)
	var east_retry: Dictionary = KingdomAIScript._select_next_land_movement_step(
		east_final, west_goal, kingdoms, invalid_player_cell, blockers, no_cells,
		no_cells, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, true
	)
	var west_blocked := not WorldGeneratorScript.is_inside_world(west_retry.get("cell", Vector2i(9999, 9999)))
	var east_blocked := not WorldGeneratorScript.is_inside_world(east_retry.get("cell", Vector2i(9999, 9999)))
	_check(west_blocked and east_blocked, "reproduction confirms both peaceful armies become mutually blocked")
	_check(WorldGeneratorScript.hex_distance(west_final, east_final) == 1, "the blocked armies occupy adjacent cells without overlapping")
	_check(bool(west_retry.get("pathfinding_active", false)) and bool(east_retry.get("pathfinding_active", false)), "both blocked armies retain pathfinding retry state")

	var diplomacy := DiplomacyCatalogScript.create_initial_relations(2, world_seed, kingdoms)
	var neutral_locations: Array[Dictionary] = [
		{"id": "east_goal", "cell": [6, 0], "cleared": false},
		{"id": "west_goal", "cell": [-2, 0], "cleared": false},
	]
	var swap_result := KingdomAIScript._try_swap_peaceful_ai_armies(
		kingdoms[0], 0, kingdoms, west_final, east_goal, invalid_player_cell,
		no_cells, diplomacy, neutral_locations, 10
	)
	_check(bool(swap_result.get("swapped", false)), "mutually blocked peaceful armies perform a coordinated adjacent-cell swap")
	var swapped_west := WorldGeneratorScript.array_to_cell(kingdoms[0].get("army_cell", []))
	var swapped_east := WorldGeneratorScript.array_to_cell(kingdoms[1].get("army_cell", []))
	_check(swapped_west == east_final and swapped_east == west_final, "the two armies exchange positions atomically without stacking")
	_check(swapped_west != swapped_east, "the swap never places both armies on one cell")
	_check((kingdoms[0].get("army_route_path", []) as Array).is_empty() and (kingdoms[1].get("army_route_path", []) as Array).is_empty(), "both stale route caches are cleared after the crossing")
	var west_follow_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
		swapped_west, east_goal, kingdoms, invalid_player_cell, blockers, no_cells,
		no_cells, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION
	)
	var east_follow_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
		swapped_east, west_goal, kingdoms, invalid_player_cell, blockers, no_cells,
		no_cells, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION
	)
	_check(WorldGeneratorScript.is_inside_world(west_follow_step.get("cell", Vector2i(9999, 9999))), "western army can continue toward its own target after yielding")
	_check(WorldGeneratorScript.is_inside_world(east_follow_step.get("cell", Vector2i(9999, 9999))), "eastern army can continue toward its own target after yielding")

	# Exercise the integration branch through _move_army, not just the helper.
	var initial_kingdoms := KingdomAIScript.create_initial_kingdoms(world_seed)
	var integration_kingdoms: Array[Dictionary] = [initial_kingdoms[0].duplicate(true), initial_kingdoms[1].duplicate(true)]
	integration_kingdoms[0]["capital_cell"] = [20, 0]
	integration_kingdoms[1]["capital_cell"] = [21, 0]
	integration_kingdoms[0]["cities"] = []
	integration_kingdoms[1]["cities"] = []
	integration_kingdoms[0]["outposts"] = []
	integration_kingdoms[1]["outposts"] = []
	integration_kingdoms[0]["army_cell"] = [-1, 0]
	integration_kingdoms[1]["army_cell"] = [5, 0]
	integration_kingdoms[0]["neutral_target_id"] = "east_goal"
	integration_kingdoms[1]["neutral_target_id"] = "west_goal"
	var integration_relations := DiplomacyCatalogScript.create_initial_relations(2, world_seed, integration_kingdoms)
	var integration_relation := DiplomacyCatalogScript.get_record(integration_relations, 0, 1)
	integration_relation["treaty"] = "peace"
	DiplomacyCatalogScript.set_record(integration_relations, 0, 1, integration_relation)
	var integration_locations: Array[Dictionary] = [
		{"id": "east_goal", "cell": [6, 0], "cleared": false, "type": "ancient_ruins", "guard_tier": 1, "guards": [], "guardian_health": 0.0, "reward": {}},
		{"id": "west_goal", "cell": [-2, 0], "cleared": false, "type": "ancient_ruins", "guard_tier": 1, "guards": [], "guardian_health": 0.0, "reward": {}},
	]
	var neutral_cells: Array[Vector2i] = [east_goal, west_goal]
	for movement_turn in range(1, 4):
		KingdomAIScript._move_army(
			integration_kingdoms[0], integration_kingdoms, invalid_player_cell, blockers,
			world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, neutral_cells,
			integration_relations, integration_locations, movement_turn, [], "auto", [], []
		)
		KingdomAIScript._move_army(
			integration_kingdoms[1], integration_kingdoms, invalid_player_cell, blockers,
			world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, neutral_cells,
			integration_relations, integration_locations, movement_turn, [], "auto", [], []
		)
	var integrated_west := WorldGeneratorScript.array_to_cell(integration_kingdoms[0].get("army_cell", []))
	var integrated_east := WorldGeneratorScript.array_to_cell(integration_kingdoms[1].get("army_cell", []))
	_check(integrated_west == Vector2i(3, 0) and integrated_east == Vector2i(2, 0), "_move_army integration performs the coordinated passage crossing")
	_check(integrated_west != integrated_east, "integrated movement keeps army occupancy unique after the swap")
	KingdomAIScript._move_army(
		integration_kingdoms[0], integration_kingdoms, invalid_player_cell, blockers,
		world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, neutral_cells,
		integration_relations, integration_locations, 4, [], "auto", [], []
	)
	KingdomAIScript._move_army(
		integration_kingdoms[1], integration_kingdoms, invalid_player_cell, blockers,
		world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION, neutral_cells,
		integration_relations, integration_locations, 4, [], "auto", [], []
	)
	var integrated_west_after := WorldGeneratorScript.array_to_cell(integration_kingdoms[0].get("army_cell", []))
	var integrated_east_after := WorldGeneratorScript.array_to_cell(integration_kingdoms[1].get("army_cell", []))
	_check(WorldGeneratorScript.hex_distance(integrated_west, integrated_west_after) == 1, "western expedition resumes movement after passing")
	_check(WorldGeneratorScript.hex_distance(integrated_east, integrated_east_after) == 1, "eastern expedition resumes movement after passing")
	_check(integration_kingdoms[0].get("neutral_target_id", "") == "east_goal" and integration_kingdoms[1].get("neutral_target_id", "") == "west_goal", "both expeditions retain their independent destinations across the crossing")

	var war_kingdoms: Array[Dictionary] = [kingdoms[0].duplicate(true), kingdoms[1].duplicate(true)]
	war_kingdoms[0]["army_cell"] = [2, 0]
	war_kingdoms[1]["army_cell"] = [3, 0]
	var war_relations := DiplomacyCatalogScript.create_initial_relations(2, world_seed, war_kingdoms)
	var war_record := DiplomacyCatalogScript.get_record(war_relations, 0, 1)
	war_record["treaty"] = "war"
	DiplomacyCatalogScript.set_record(war_relations, 0, 1, war_record)
	var forbidden_war_swap := KingdomAIScript._try_swap_peaceful_ai_armies(
		war_kingdoms[0], 0, war_kingdoms, Vector2i(2, 0), east_goal,
		invalid_player_cell, no_cells, war_relations, neutral_locations, 20
	)
	_check(forbidden_war_swap.is_empty(), "hostile armies never use peaceful position-swap movement")

	var same_direction_kingdoms: Array[Dictionary] = [kingdoms[0].duplicate(true), kingdoms[1].duplicate(true)]
	same_direction_kingdoms[0]["army_cell"] = [2, 0]
	same_direction_kingdoms[1]["army_cell"] = [3, 0]
	same_direction_kingdoms[1]["neutral_target_id"] = "further_east_goal"
	var same_direction_locations: Array[Dictionary] = neutral_locations.duplicate(true)
	same_direction_locations.append({"id": "further_east_goal", "cell": [8, 0], "cleared": false})
	var same_direction_result := KingdomAIScript._try_swap_peaceful_ai_armies(
		same_direction_kingdoms[0], 0, same_direction_kingdoms, Vector2i(2, 0), east_goal,
		invalid_player_cell, no_cells, diplomacy, same_direction_locations, 21
	)
	_check(same_direction_result.is_empty(), "armies moving in the same direction are not unnecessarily swapped")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
	await process_frame
	await create_timer(0.15).timeout
	if _failures > 0:
		printerr("AI army chokepoint contention tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("AI army chokepoint contention tests passed: %d checks." % _checks)
		quit(0)
