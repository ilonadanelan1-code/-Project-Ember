extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldScript = preload("res://scripts/world_generator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")

const WORLD_SEED := 480049
const TEST_TURN := 37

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

func _make_force(unit_count: int) -> Array[Dictionary]:
	var force: Array[Dictionary] = []
	for _index in range(unit_count):
		force.append({"role": UnitCatalogScript.ROLE_MELEE, "health": UnitCatalogScript.get_max_health(UnitCatalogScript.ROLE_MELEE)})
	return force

func _find_three_land_cells() -> Array[Vector2i]:
	for q in range(-40, 41):
		for r in range(-40, 41):
			var defender_cell := Vector2i(q, r)
			if not WorldScript.is_inside_world(defender_cell):
				continue
			if WorldScript.terrain_at(defender_cell, WORLD_SEED, WorldScript.WORLD_GENERATION_VERSION) == "water":
				continue
			var land_neighbors: Array[Vector2i] = []
			for offset in WorldScript.neighbors():
				var neighbor := defender_cell + offset
				if WorldScript.is_inside_world(neighbor) and WorldScript.terrain_at(neighbor, WORLD_SEED, WorldScript.WORLD_GENERATION_VERSION) != "water":
					land_neighbors.append(neighbor)
			if land_neighbors.size() >= 2:
				return [defender_cell, land_neighbors[0], land_neighbors[1]]
	return []

func _set_forced_army_target(kingdom: Dictionary, defender_id: int, defender_cell: Vector2i) -> Dictionary:
	kingdom["war_target_kingdom_id"] = defender_id
	kingdom["war_target_kind"] = "army"
	kingdom["war_target_city_index"] = -1
	kingdom["war_target_cell"] = WorldScript.cell_to_array(defender_cell)
	kingdom["war_target_key"] = "%d:army:-1" % defender_id
	kingdom["war_target_lock_until_turn"] = TEST_TURN + 20
	kingdom["army_route_target_key"] = "%d:army:-1" % defender_id
	kingdom["army_route_path"] = []
	kingdom["army_route_path_target_cell"] = []
	kingdom["army_route_detour_active"] = false
	kingdom["cities"] = []
	kingdom["outposts"] = []
	return kingdom

func _run() -> void:
	var cells := _find_three_land_cells()
	_check(cells.size() == 3, "fixture finds one defender cell and two adjacent land attacker cells")
	if cells.size() != 3:
		quit(1)
		return
	var defender_cell: Vector2i = cells[0]
	var first_attacker_cell: Vector2i = cells[1]
	var second_attacker_cell: Vector2i = cells[2]
	_check(WorldScript.hex_distance(defender_cell, first_attacker_cell) == 1, "first attacker begins adjacent to defender")
	_check(WorldScript.hex_distance(defender_cell, second_attacker_cell) == 1, "second attacker begins adjacent to defender")

	var kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(WORLD_SEED)
	var first_attacker: Dictionary = kingdoms[0]
	var defender: Dictionary = kingdoms[1]
	var second_attacker: Dictionary = kingdoms[2]
	first_attacker["army"] = _make_force(20)
	defender["army"] = _make_force(24)
	second_attacker["army"] = _make_force(20)
	first_attacker["army_cell"] = WorldScript.cell_to_array(first_attacker_cell)
	defender["army_cell"] = WorldScript.cell_to_array(defender_cell)
	second_attacker["army_cell"] = WorldScript.cell_to_array(second_attacker_cell)
	first_attacker = _set_forced_army_target(first_attacker, 1, defender_cell)
	second_attacker = _set_forced_army_target(second_attacker, 1, defender_cell)
	kingdoms[0] = first_attacker
	kingdoms[1] = defender
	kingdoms[2] = second_attacker

	var relations := DiplomacyCatalogScript.create_initial_relations(kingdoms.size(), WORLD_SEED, kingdoms)
	for left_id in range(-1, kingdoms.size()):
		for right_id in range(left_id + 1, kingdoms.size()):
			var relation := DiplomacyCatalogScript.get_record(relations, left_id, right_id)
			relation["treaty"] = "peace"
			DiplomacyCatalogScript.set_record(relations, left_id, right_id, relation)
	for attacker_id in [0, 2]:
		var war_relation := DiplomacyCatalogScript.get_record(relations, attacker_id, 1)
		war_relation["treaty"] = "war"
		DiplomacyCatalogScript.set_record(relations, attacker_id, 1, war_relation)

	var battle_reports: Array[Dictionary] = []
	KingdomAIScript._move_army(
		kingdoms[0], kingdoms, Vector2i(9999, 9999), [], WORLD_SEED,
		WorldScript.WORLD_GENERATION_VERSION, [], relations, [], TEST_TURN,
		[], "auto", battle_reports, []
	)
	_check(int(kingdoms[1].get("last_field_battle_turn", -1)) == TEST_TURN, "first field battle locks the defender for the current turn")
	_check(not (kingdoms[1].get("army", []) as Array).is_empty(), "defender retains a field army after the first engagement")
	_check(battle_reports.size() == 1, "first engagement emits exactly one battle report")

	var defender_army_after_first: Array = (kingdoms[1].get("army", []) as Array).duplicate(true)
	var second_attacker_army_before: Array = (kingdoms[2].get("army", []) as Array).duplicate(true)
	KingdomAIScript._move_army(
		kingdoms[2], kingdoms, Vector2i(9999, 9999), [], WORLD_SEED,
		WorldScript.WORLD_GENERATION_VERSION, [], relations, [], TEST_TURN,
		[], "auto", battle_reports, []
	)
	_check(battle_reports.size() == 1, "a second attacker cannot initiate another field battle against the same defender this turn")
	_check((kingdoms[1].get("army", []) as Array) == defender_army_after_first, "blocked second engagement does not apply additional defender casualties")
	_check((kingdoms[2].get("army", []) as Array) == second_attacker_army_before, "blocked second engagement does not apply attacker casualties")
	_check(int(kingdoms[1].get("last_field_battle_turn", -1)) == TEST_TURN, "defender battle lock remains intact after blocked re-engagement")
	_check(int(kingdoms[2].get("last_field_battle_turn", -1)) != TEST_TURN, "a waiting attacker is not marked as having fought")

	KingdomAIScript._move_army(
		kingdoms[2], kingdoms, Vector2i(9999, 9999), [], WORLD_SEED,
		WorldScript.WORLD_GENERATION_VERSION, [], relations, [], TEST_TURN + 1,
		[], "auto", battle_reports, []
	)
	_check(battle_reports.size() == 2, "the waiting attacker can engage that defender on the next turn")

	_shutdown_audio()
	await process_frame
	await create_timer(0.15).timeout
	if _failures > 0:
		printerr("AI defender single-battle-per-turn tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("AI defender single-battle-per-turn tests passed: %d checks." % _checks)
		quit(0)
