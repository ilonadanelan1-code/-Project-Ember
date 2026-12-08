extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const ConquestCatalog = preload("res://scripts/conquest_catalog.gd")

const TEST_SEED := 520052
const INVALID_CELL := Vector2i(9999, 9999)
const NEIGHBORS: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, -1),
	Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1),
]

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


func _is_land(cell: Vector2i) -> bool:
	return World.is_inside_world(cell) and World.terrain_at(cell, TEST_SEED, World.WORLD_GENERATION_VERSION) != "water"


func _collect_reserved_cells(kingdoms: Array[Dictionary]) -> Dictionary:
	var reserved: Dictionary = {}
	for kingdom in kingdoms:
		var army_cell := World.array_to_cell(kingdom.get("army_cell", []), INVALID_CELL)
		if World.is_inside_world(army_cell):
			reserved[army_cell] = true
		for city_value in kingdom.get("cities", []):
			if city_value is Dictionary:
				var city_cell := World.array_to_cell(city_value.get("cell", []), INVALID_CELL)
				if World.is_inside_world(city_cell):
					reserved[city_cell] = true
		for outpost_value in kingdom.get("outposts", []):
			if outpost_value is Dictionary:
				var outpost_cell := World.array_to_cell(outpost_value.get("cell", []), INVALID_CELL)
				if World.is_inside_world(outpost_cell):
					reserved[outpost_cell] = true
	return reserved


func _find_city_army_pair(reserved: Dictionary, separated_from: Vector2i = INVALID_CELL) -> Dictionary:
	for q in range(-World.WORLD_RADIUS + 3, World.WORLD_RADIUS - 2):
		for r in range(-World.WORLD_RADIUS + 3, World.WORLD_RADIUS - 2):
			var city_cell := Vector2i(q, r)
			if not _is_land(city_cell) or reserved.has(city_cell):
				continue
			if World.is_inside_world(separated_from) and World.hex_distance(city_cell, separated_from) < 10:
				continue
			for offset in NEIGHBORS:
				var army_cell := city_cell + offset
				if not _is_land(army_cell) or reserved.has(army_cell):
					continue
				reserved[city_cell] = true
				reserved[army_cell] = true
				return {"city": city_cell, "army": army_cell}
	return {}


func _make_force(experience_start: int, count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for unit_index in range(count):
		result.append({
			"role": UnitCatalog.ROLE_MELEE,
			"health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE),
			"experience": experience_start + unit_index,
		})
	return result


func _set_city_war_order(kingdom: Dictionary, target_kingdom_id: int, city_index: int, city_cell: Vector2i) -> Dictionary:
	kingdom["war_target_kingdom_id"] = target_kingdom_id
	kingdom["war_target_kind"] = "city"
	kingdom["war_target_city_index"] = city_index
	kingdom["war_target_cell"] = World.cell_to_array(city_cell)
	kingdom["war_target_key"] = "%d:city:%d" % [target_kingdom_id, city_index]
	kingdom["war_target_lock_until_turn"] = 1000
	kingdom["target_kingdom_id"] = target_kingdom_id
	kingdom["army_route_target_key"] = "%d:city:%d" % [target_kingdom_id, city_index]
	kingdom["army_route_detour_active"] = false
	kingdom["army_route_path"] = []
	kingdom["army_route_path_target_cell"] = []
	kingdom["next_move_turn"] = 1
	return kingdom


func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED, "standard")
	var reserved := _collect_reserved_cells(kingdoms)
	var first_pair := _find_city_army_pair(reserved)
	var second_pair: Dictionary = {}
	if not first_pair.is_empty():
		second_pair = _find_city_army_pair(reserved, first_pair["city"])
	_check(not first_pair.is_empty() and not second_pair.is_empty(), "fixture finds two distant, valid land city/army pairs")
	if first_pair.is_empty() or second_pair.is_empty():
		_finish()
		return

	var first_city_cell: Vector2i = first_pair["city"]
	var second_city_cell: Vector2i = second_pair["city"]
	var attacker_one_cell: Vector2i = first_pair["army"]
	var attacker_two_cell: Vector2i = second_pair["army"]

	var defender: Dictionary = kingdoms[1].duplicate(true)
	var defender_cities: Array = [
		KingdomAI._make_city_record(0, "Первый одновременный захват", first_city_cell, 4, 8, 30),
		KingdomAI._make_city_record(1, "Второй одновременный захват", second_city_cell, 4, 8, 30),
	]
	for city_value in defender_cities:
		city_value["garrison"] = []
		city_value["siege_state"] = {}
	defender["cities"] = defender_cities
	defender["army"] = []
	defender["next_move_turn"] = 100000
	defender["next_expansion_turn"] = 100000
	kingdoms[1] = defender

	var attacker_one: Dictionary = kingdoms[0].duplicate(true)
	attacker_one["army"] = _make_force(0, 16)
	attacker_one["army_cell"] = World.cell_to_array(attacker_one_cell)
	attacker_one = _set_city_war_order(attacker_one, 1, 0, first_city_cell)
	attacker_one["next_expansion_turn"] = 100000
	kingdoms[0] = attacker_one

	var attacker_two: Dictionary = kingdoms[2].duplicate(true)
	attacker_two["army"] = _make_force(100, 16)
	attacker_two["army_cell"] = World.cell_to_array(attacker_two_cell)
	attacker_two = _set_city_war_order(attacker_two, 1, 1, second_city_cell)
	attacker_two["next_expansion_turn"] = 100000
	kingdoms[2] = attacker_two

	for kingdom_index in range(kingdoms.size()):
		if kingdom_index in [0, 1, 2]:
			continue
		var inactive: Dictionary = kingdoms[kingdom_index]
		inactive["next_move_turn"] = 100000
		inactive["next_expansion_turn"] = 100000
		kingdoms[kingdom_index] = inactive

	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	Diplomacy.set_treaty(relations, 0, 1, "war", 1)
	Diplomacy.set_treaty(relations, 2, 1, "war", 1)
	var empty_cells: Array[Vector2i] = []
	var empty_cities: Array[Dictionary] = []
	var empty_locations: Array[Dictionary] = []
	var reports: Array[Dictionary] = []
	var events: Array[String] = []
	var all_events: Array[String] = []
	for turn_number in range(1, 4):
		events = KingdomAI.process_turns(
			kingdoms,
			turn_number,
			INVALID_CELL,
			empty_cells,
			TEST_SEED,
			World.WORLD_GENERATION_VERSION,
			empty_cells,
			relations,
			empty_locations,
			empty_cells,
			empty_cities,
			"auto",
			"standard",
			reports
		)
		all_events.append_array(events)
		if turn_number == 1:
			var first_siege_city: Dictionary = (kingdoms[1].get("cities", []) as Array)[0]
			var second_siege_city: Dictionary = (kingdoms[1].get("cities", []) as Array)[1]
			_check(not (first_siege_city.get("siege_state", {}) as Dictionary).is_empty() and not (second_siege_city.get("siege_state", {}) as Dictionary).is_empty(), "both independent fronts establish siege state in the same turn")

	var defender_after: Dictionary = kingdoms[1]
	var attacker_one_after: Dictionary = kingdoms[0]
	var attacker_two_after: Dictionary = kingdoms[2]
	var attacker_one_cities: Array = attacker_one_after.get("cities", [])
	var attacker_two_cities: Array = attacker_two_after.get("cities", [])
	var first_captured_city: Dictionary = attacker_one_cities[1] if attacker_one_cities.size() > 1 and attacker_one_cities[1] is Dictionary else {}
	var second_captured_city: Dictionary = attacker_two_cities[1] if attacker_two_cities.size() > 1 and attacker_two_cities[1] is Dictionary else {}
	_check(not bool(defender_after.get("alive", true)) and (defender_after.get("cities", []) as Array).is_empty(), "two different AI armies can capture both settlements of one defender in the same campaign turn")
	_check(attacker_one_cities.size() == 2 and attacker_two_cities.size() == 2, "both attackers receive their separately captured settlement")
	_check(not first_captured_city.is_empty() and int(first_captured_city.get("id", -1)) == 1 and not second_captured_city.is_empty() and int(second_captured_city.get("id", -1)) == 1, "captured city IDs remain contiguous for both attackers")
	_check(not first_captured_city.is_empty() and World.array_to_cell(first_captured_city.get("cell", [])) == first_city_cell, "first attacker receives the first city's original map cell")
	_check(not second_captured_city.is_empty() and World.array_to_cell(second_captured_city.get("cell", [])) == second_city_cell, "second attacker follows the remapped second city and captures its original map cell")

	var first_garrison: Array = first_captured_city.get("garrison", [])
	var second_garrison: Array = second_captured_city.get("garrison", [])
	var first_field_army: Array = attacker_one_after.get("army", [])
	var second_field_army: Array = attacker_two_after.get("army", [])
	_check(first_garrison.size() == ConquestCatalog.GARRISON_CAPACITY, "first captured city receives the capped garrison from its survivors")
	_check(second_garrison.size() == ConquestCatalog.GARRISON_CAPACITY, "second captured city receives the capped garrison from its survivors")
	_check(first_field_army.size() == 4 and second_field_army.size() == 4, "surviving units beyond the garrison capacity remain in each field army")
	var first_ids: Array[int] = []
	var second_ids: Array[int] = []
	for unit in first_garrison:
		first_ids.append(int(unit.get("experience", -1)))
	for unit in first_field_army:
		first_ids.append(int(unit.get("experience", -1)))
	for unit in second_garrison:
		second_ids.append(int(unit.get("experience", -1)))
	for unit in second_field_army:
		second_ids.append(int(unit.get("experience", -1)))
	first_ids.sort()
	second_ids.sort()
	var expected_first: Array[int] = []
	var expected_second: Array[int] = []
	for value in range(16):
		expected_first.append(value)
		expected_second.append(100 + value)
	_check(first_ids == expected_first, "first capture preserves every surviving unit exactly once across garrison and field army")
	_check(second_ids == expected_second, "second capture preserves every surviving unit exactly once across garrison and field army")
	_check(int(attacker_two_after.get("war_target_city_index", -1)) == -1, "eliminating the defender clears the second attacker's now-obsolete city order")
	_check(Diplomacy.get_record(relations, 0, 1).get("treaty", "peace") == "peace" and Diplomacy.get_record(relations, 2, 1).get("treaty", "peace") == "peace", "elimination clears both wars after the same-turn captures")
	var first_capture_event := false
	var second_capture_event := false
	for event in all_events:
		var event_text := str(event)
		if event_text.contains("Первый одновременный захват"):
			first_capture_event = true
		if event_text.contains("Второй одновременный захват"):
			second_capture_event = true
	_check(first_capture_event and second_capture_event, "the multi-turn event stream includes both captures")

	# The same surviving field army must be able to select a second active front
	# after its original target realm is eliminated and its city order is cleared.
	_check(
		str(attacker_one_after.get("war_target_kind", "")).is_empty()
		and int(attacker_one_after.get("war_target_kingdom_id", -99)) == -99
		and first_field_army.size() == 4,
		"first attacker keeps its field survivors and releases the eliminated defender's front"
	)
	var second_front_cell := INVALID_CELL
	for offset in NEIGHBORS:
		var candidate := first_city_cell + offset
		if not _is_land(candidate) or reserved.has(candidate):
			continue
		second_front_cell = candidate
		break
	_check(World.is_inside_world(second_front_cell), "fixture finds a free neighboring cell for a second enemy front")
	if World.is_inside_world(second_front_cell):
		var second_front_kingdom: Dictionary = kingdoms[3].duplicate(true)
		var second_front_city := KingdomAI._make_city_record(0, "Второй фронт", second_front_cell, 3, 5, 10)
		second_front_city["garrison"] = []
		second_front_kingdom["cities"] = [second_front_city]
		second_front_kingdom["army"] = []
		second_front_kingdom["alive"] = true
		kingdoms[3] = second_front_kingdom
		Diplomacy.set_treaty(relations, 0, 3, "war", 4)
		var retasking_kingdom: Dictionary = kingdoms[0]
		var army_cell_before_retask := World.array_to_cell(retasking_kingdom.get("army_cell", []), INVALID_CELL)
		var army_before_retask: Array = (retasking_kingdom.get("army", []) as Array).duplicate(true)
		KingdomAI._move_army(
			retasking_kingdom,
			kingdoms,
			INVALID_CELL,
			empty_cells,
			TEST_SEED,
			World.WORLD_GENERATION_VERSION,
			empty_cells,
			relations,
			empty_locations,
			10,
			empty_cities,
			"auto",
			reports,
			empty_cells
		)
		var retasked_kingdom: Dictionary = kingdoms[0]
		_check(
			int(retasked_kingdom.get("war_target_kingdom_id", -99)) == 3
			and str(retasked_kingdom.get("war_target_kind", "")) == "city"
			and int(retasked_kingdom.get("war_target_city_index", -1)) == 0,
			"after taking one front, the surviving field army selects a different active enemy city"
		)
		_check(
			(retasked_kingdom.get("army", []) as Array).size() == army_before_retask.size()
			and (retasked_kingdom.get("army", []) as Array) == army_before_retask,
			"retasking between fronts preserves every surviving field unit"
		)
		_check(
			World.hex_distance(army_cell_before_retask, second_front_cell) == 1,
			"second-front fixture is an immediate neighboring strategic target"
		)

	_finish()


func _finish() -> void:
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("AI simultaneous settlement capture / army split failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("AI simultaneous settlement capture / army split passed: %d checks." % _checks)
		quit(0)
