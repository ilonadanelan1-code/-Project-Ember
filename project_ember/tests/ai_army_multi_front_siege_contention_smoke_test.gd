extends SceneTree

const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const StrategicAI = preload("res://scripts/strategic_ai_planner.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const World = preload("res://scripts/world_generator.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const CitySiegeCatalog = preload("res://scripts/city_siege_catalog.gd")

const TEST_SEED := 502467
const INVALID_CELL := Vector2i(9999, 9999)

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		push_error("TEST FAILED: " + label)


func _make_force(count: int, experience_start: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for unit_index in range(count):
		result.append({
			"role": UnitCatalog.ROLE_MELEE,
			"health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE),
			"experience": experience_start + unit_index,
		})
	return result


func _make_city(cell: Vector2i, city_id: int, name: String) -> Dictionary:
	var city := KingdomAI._make_city_record(city_id, name, cell, 8, 24, 0)
	city["garrison"] = _make_force(2)
	city["siege_state"] = {}
	return city


func _make_ai_siege_fixture() -> Dictionary:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED, "standard")
	var city_a_cell := Vector2i(0, 0)
	var city_b_cell := Vector2i(5, 0)
	var city_a := _make_city(city_a_cell, 0, "Уже осаждённый город")
	city_a["siege_state"] = CitySiegeCatalog.create_siege_state(0, 2, 0)
	city_a["siege_state"]["last_progress_turn"] = 4
	city_a["siege_state"]["progress"] = 52.0
	city_a["siege_state"]["ticks"] = 3
	var city_b := _make_city(city_b_cell, 1, "Свободный второй фронт")
	var defender: Dictionary = kingdoms[1].duplicate(true)
	defender["cities"] = [city_a, city_b]
	defender["army"] = []
	defender["alive"] = true
	kingdoms[1] = defender

	var first_attacker: Dictionary = kingdoms[0].duplicate(true)
	first_attacker["army"] = _make_force(8)
	first_attacker["army_cell"] = World.cell_to_array(Vector2i(-1, 0))
	first_attacker["war_target_kingdom_id"] = 1
	first_attacker["war_target_kind"] = "city"
	first_attacker["war_target_city_index"] = 0
	first_attacker["war_target_cell"] = World.cell_to_array(city_a_cell)
	first_attacker["war_target_key"] = "1:city:0"
	first_attacker["war_target_lock_until_turn"] = 100
	kingdoms[0] = first_attacker

	var second_attacker: Dictionary = kingdoms[2].duplicate(true)
	second_attacker["army"] = _make_force(8, 100)
	second_attacker["army_cell"] = World.cell_to_array(Vector2i(1, 0))
	second_attacker["war_target_kingdom_id"] = 1
	second_attacker["war_target_kind"] = "city"
	second_attacker["war_target_city_index"] = 0
	second_attacker["war_target_cell"] = World.cell_to_array(city_a_cell)
	second_attacker["war_target_key"] = "1:city:0"
	second_attacker["war_target_lock_until_turn"] = 100
	second_attacker["army_route_target_key"] = "1:city:0"
	second_attacker["next_move_turn"] = 1
	kingdoms[2] = second_attacker

	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	Diplomacy.set_treaty(relations, 0, 1, "war", 1)
	Diplomacy.set_treaty(relations, 2, 1, "war", 1)
	return {
		"kingdoms": kingdoms,
		"relations": relations,
		"city_a": city_a_cell,
		"city_b": city_b_cell,
	}


func _run() -> void:
	var fixture := _make_ai_siege_fixture()
	var kingdoms: Array[Dictionary] = fixture["kingdoms"]
	var relations: Dictionary = fixture["relations"]
	var city_a: Vector2i = fixture["city_a"]
	var city_b: Vector2i = fixture["city_b"]

	var retained := StrategicAI.resolve_existing_war_target(kingdoms[2], kingdoms, relations, INVALID_CELL, [])
	_check(retained.is_empty(), "a locked target is released when another living army owns the city's active siege")

	var selected := StrategicAI.select_war_target(kingdoms[2], kingdoms, relations, INVALID_CELL, [])
	_check(str(selected.get("target_kind", "")) == "city" and int(selected.get("city_index", -1)) == 1, "the second attacker selects the defender's unbesieged city as its independent front")
	_check(selected.get("cell", INVALID_CELL) == city_b, "the replacement front points to the second city's exact map cell")

	var owner_plan := StrategicAI.resolve_existing_war_target(kingdoms[0], kingdoms, relations, INVALID_CELL, [])
	_check(bool(owner_plan.get("retained", false)) and int(owner_plan.get("city_index", -1)) == 0, "the army that owns the siege retains its original city target")

	var empty_cells: Array[Vector2i] = []
	var empty_cities: Array[Dictionary] = []
	var empty_locations: Array[Dictionary] = []
	var reports: Array[Dictionary] = []
	KingdomAI._move_army(
		kingdoms[2], kingdoms, INVALID_CELL, empty_cells, TEST_SEED,
		World.WORLD_GENERATION_VERSION, empty_cells, relations, empty_locations, 5,
		empty_cities, "auto", reports, empty_cells
	)
	var retasked: Dictionary = kingdoms[2]
	_check(int(retasked.get("war_target_city_index", -1)) == 1, "live army movement applies the new city index instead of retaining the contested front")
	_check(World.array_to_cell(retasked.get("war_target_cell", []), INVALID_CELL) == city_b, "live army movement stores the replacement city's coordinates")
	_check(int(retasked.get("war_target_lock_until_turn", 0)) < 100, "retargeting replaces the stale six-turn target lock")

	# A stale siege record must not block a city when its former siege owner has
	# moved away from the city; the caller will clear that orphaned state during
	# the normal end-of-turn cleanup.
	var stale_kingdoms: Array[Dictionary] = kingdoms.duplicate(true)
	var stale_owner: Dictionary = stale_kingdoms[0]
	stale_owner["army_cell"] = World.cell_to_array(Vector2i(10, 10))
	stale_kingdoms[0] = stale_owner
	var stale_plan := StrategicAI.select_war_target(stale_kingdoms[2], stale_kingdoms, relations, INVALID_CELL, [])
	_check(int(stale_plan.get("city_index", -1)) == 0, "an abandoned siege marker does not reserve the city after its owner moves away")

	# Likewise, a defeated or empty siege owner cannot reserve a city.
	var defeated_kingdoms: Array[Dictionary] = kingdoms.duplicate(true)
	var defeated_owner: Dictionary = defeated_kingdoms[0]
	defeated_owner["army"] = []
	defeated_kingdoms[0] = defeated_owner
	var defeated_plan := StrategicAI.select_war_target(defeated_kingdoms[2], defeated_kingdoms, relations, INVALID_CELL, [])
	_check(int(defeated_plan.get("city_index", -1)) == 0, "an empty siege army does not keep a city reserved")
	var exhausted_kingdoms: Array[Dictionary] = kingdoms.duplicate(true)
	var exhausted_owner: Dictionary = exhausted_kingdoms[0]
	var exhausted_force: Array = exhausted_owner.get("army", []).duplicate(true)
	for unit_index in range(exhausted_force.size()):
		var exhausted_unit: Dictionary = exhausted_force[unit_index]
		exhausted_unit["health"] = 0.0
		exhausted_force[unit_index] = exhausted_unit
	exhausted_owner["army"] = exhausted_force
	exhausted_kingdoms[0] = exhausted_owner
	var exhausted_plan := StrategicAI.select_war_target(exhausted_kingdoms[2], exhausted_kingdoms, relations, INVALID_CELL, [])
	_check(int(exhausted_plan.get("city_index", -1)) == 0, "a non-empty but combat-exhausted siege army does not reserve the city")

	_test_player_city_fronts(kingdoms)
	_test_integrated_siege_ownership()

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("AI multi-front siege contention failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("AI multi-front siege contention passed: %d checks." % _checks)
		quit(0)


func _test_integrated_siege_ownership() -> void:
	var active_fixture := _make_ai_siege_fixture()
	var active_kingdoms: Array[Dictionary] = active_fixture["kingdoms"]
	var active_relations: Dictionary = active_fixture["relations"]
	var empty_cells: Array[Vector2i] = []
	var empty_player_cities: Array[Dictionary] = []
	var active_city_cell: Vector2i = active_fixture["city_a"]
	var active_city_before: Dictionary = ((active_kingdoms[1].get("cities", []) as Array)[0] as Dictionary).duplicate(true)
	var active_attacker: Dictionary = active_kingdoms[2]
	var active_reports: Array[Dictionary] = []
	var contested_action := KingdomAI._advance_city_siege(
		active_attacker, active_kingdoms, 1, 0, Vector2i(1, 0), 5, TEST_SEED,
		World.WORLD_GENERATION_VERSION, active_relations, empty_player_cities, "auto", active_reports
	)
	var active_city_after: Dictionary = (active_kingdoms[1].get("cities", []) as Array)[0]
	var active_siege_after: Dictionary = active_city_after.get("siege_state", {})
	_check(contested_action.contains("другой армией"), "an active foreign besieger still blocks takeover at the integrated siege entry point")
	_check(int(active_siege_after.get("attacker_id", -99)) == 0 and is_equal_approx(float(active_siege_after.get("progress", -1.0)), float(active_city_before.get("siege_state", {}).get("progress", -2.0))), "contested siege preserves its owning army and accumulated progress")

	var stale_fixture := _make_ai_siege_fixture()
	var stale_kingdoms: Array[Dictionary] = stale_fixture["kingdoms"]
	var stale_relations: Dictionary = stale_fixture["relations"]
	var former_owner: Dictionary = stale_kingdoms[0]
	former_owner["army"] = []
	stale_kingdoms[0] = former_owner
	var replacement_attacker: Dictionary = stale_kingdoms[2]
	var stale_reports: Array[Dictionary] = []
	var reclaim_action := KingdomAI._advance_city_siege(
		replacement_attacker, stale_kingdoms, 1, 0, Vector2i(1, 0), 5, TEST_SEED,
		World.WORLD_GENERATION_VERSION, stale_relations, empty_player_cities, "auto", stale_reports
	)
	var reclaimed_city: Dictionary = (stale_kingdoms[1].get("cities", []) as Array)[0]
	var reclaimed_siege: Dictionary = reclaimed_city.get("siege_state", {})
	_check(reclaim_action.contains("осаду"), "a new attacker can immediately establish a siege after the former owner's army is destroyed")
	_check(int(reclaimed_siege.get("attacker_id", -99)) == 2 and int(reclaimed_siege.get("ticks", 0)) == 1, "orphaned siege progress is cleared before the new front advances its first tick")


func _test_player_city_fronts(kingdoms: Array[Dictionary]) -> void:
	var player_cities: Array[Dictionary] = [
		_make_city(Vector2i(0, 0), 0, "Игрок · занятый фронт"),
		_make_city(Vector2i(5, 0), 1, "Игрок · свободный фронт"),
	]
	player_cities[0]["siege_state"] = CitySiegeCatalog.create_siege_state(0, 3, 0)
	player_cities[0]["siege_state"]["last_progress_turn"] = 4
	player_cities[0]["siege_state"]["progress"] = 30.0
	player_cities[0]["siege_state"]["ticks"] = 2
	var player_city_cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(5, 0)]
	var player_relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	Diplomacy.set_treaty(player_relations, Diplomacy.PLAYER_ID, 0, "war", 1)
	Diplomacy.set_treaty(player_relations, Diplomacy.PLAYER_ID, 2, "war", 1)
	var attacker: Dictionary = kingdoms[2].duplicate(true)
	attacker["army_cell"] = World.cell_to_array(Vector2i(1, 0))
	attacker["war_target_kingdom_id"] = Diplomacy.PLAYER_ID
	attacker["war_target_kind"] = "city"
	attacker["war_target_city_index"] = 0
	attacker["war_target_cell"] = World.cell_to_array(Vector2i(0, 0))
	attacker["war_target_lock_until_turn"] = 100
	var retained_player := StrategicAI.resolve_existing_war_target(
		attacker, kingdoms, player_relations, INVALID_CELL, player_city_cells, player_cities
	)
	_check(retained_player.is_empty(), "a player-city target is released when another attacker's live siege already owns that city")
	var player_plan := StrategicAI.select_war_target(
		attacker, kingdoms, player_relations, INVALID_CELL, player_city_cells, player_cities
	)
	_check(str(player_plan.get("target_kind", "")) == "city" and int(player_plan.get("city_index", -1)) == 1, "AI attacking the player selects the player's unbesieged city as a separate front")
	_check(player_plan.get("cell", INVALID_CELL) == Vector2i(5, 0), "player-front retargeting preserves the free city's exact cell")
