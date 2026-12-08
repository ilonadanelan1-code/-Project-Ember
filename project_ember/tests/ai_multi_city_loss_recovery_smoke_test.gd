extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const Planner = preload("res://scripts/strategic_ai_planner.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")

const TEST_SEED := 620053
const INVALID_CELL := Vector2i(9999, 9999)

var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("TEST FAILED: " + message)

func _make_force(count: int, experience_start: int) -> Array[Dictionary]:
	var force: Array[Dictionary] = []
	for index in range(count):
		force.append({
			"role": UnitCatalog.ROLE_MELEE,
			"health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE),
			"experience": experience_start + index,
		})
	return force

func _is_land(cell: Vector2i) -> bool:
	return World.is_inside_world(cell) and World.terrain_at(cell, TEST_SEED, World.WORLD_GENERATION_VERSION) not in ["water", "void"]

func _find_two_city_cells(capital: Vector2i, kingdoms: Array[Dictionary]) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for radius in range(3, 10):
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var offset := Vector2i(q, r)
				if World.hex_distance(Vector2i.ZERO, offset) != radius:
					continue
				var candidate := capital + offset
				if not _is_land(candidate):
					continue
				if KingdomAI._cell_occupied(candidate, kingdoms, INVALID_CELL, [], []):
					continue
				candidates.append(candidate)
			if not candidates.is_empty():
				break
		if not candidates.is_empty():
			break
	if candidates.is_empty():
		return []
	var first := candidates[0]
	for radius in range(3, 10):
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var offset := Vector2i(q, r)
				if World.hex_distance(Vector2i.ZERO, offset) != radius:
					continue
				var candidate := capital + offset
				if candidate == first or not _is_land(candidate):
					continue
				if World.hex_distance(first, candidate) < 3:
					continue
				if KingdomAI._cell_occupied(candidate, kingdoms, INVALID_CELL, [], []):
					continue
				return [first, candidate]
	return []

func _configure_city_for_recovery(city_value: Dictionary) -> Dictionary:
	var city := city_value.duplicate(true)
	city["gold"] = 10000
	city["food"] = 100
	city["population"] = 18
	city["production_bank"] = 500
	city["buildings"] = ["market", "farm", "workshop", "barracks", "archery_range", "stable"]
	city["building_levels"] = {
		"market": 3,
		"farm": 3,
		"workshop": 3,
		"barracks": 3,
		"archery_range": 3,
		"stable": 3,
	}
	city["build_queue"] = []
	return city

func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED)
	var defender: Dictionary = kingdoms[1].duplicate(true)
	var capital_city: Dictionary = (defender.get("cities", []) as Array)[0].duplicate(true)
	var capital_cell := World.array_to_cell(capital_city.get("cell", []), INVALID_CELL)
	var extra_cells := _find_two_city_cells(capital_cell, kingdoms)
	_check(extra_cells.size() == 2, "fixture finds two valid additional settlements for the defending AI realm")
	if extra_cells.size() != 2:
		_finish()
		return

	capital_city["gold"] = 300
	capital_city["garrison"] = _make_force(3, 200)
	capital_city["is_capital"] = true
	var first_lost_city := KingdomAI._make_city_record(1, "Первая потерянная провинция", extra_cells[0], 5, 20, 200)
	var second_lost_city := KingdomAI._make_city_record(2, "Последний оплот", extra_cells[1], 8, 40, 10000)
	second_lost_city["garrison"] = _make_force(3, 300)
	second_lost_city = _configure_city_for_recovery(second_lost_city)
	defender["cities"] = [capital_city, first_lost_city, second_lost_city]
	defender["army"] = []
	defender["outposts"] = []
	defender["next_move_turn"] = 100000
	defender["next_expansion_turn"] = 100000
	kingdoms[1] = defender

	for kingdom_index in range(kingdoms.size()):
		var other: Dictionary = kingdoms[kingdom_index]
		other["next_move_turn"] = 100000
		other["next_expansion_turn"] = 100000
		kingdoms[kingdom_index] = other

	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms)
	for attacker_id in [0, 2, 3, 4]:
		Diplomacy.set_treaty(relations, attacker_id, 1, "war", 10)

	var empty_player_cities: Array[Dictionary] = []
	var first_survivors := _make_force(16, 0)
	var second_survivors := _make_force(16, 100)
	KingdomAI._capture_city_for_kingdom(kingdoms, 0, 1, 0, empty_player_cities, first_survivors, 10, relations)
	_check((kingdoms[1].get("cities", []) as Array).size() == 2, "first loss removes the historic capital but the defender remains alive")
	KingdomAI._capture_city_for_kingdom(kingdoms, 3, 1, 0, empty_player_cities, second_survivors, 10, relations)

	defender = kingdoms[1]
	var surviving_cities: Array = defender.get("cities", [])
	_check(bool(defender.get("alive", false)) and surviving_cities.size() == 1, "two losses in one campaign turn leave the realm alive with exactly one city")
	_check(surviving_cities.size() == 1 and int((surviving_cities[0] as Dictionary).get("id", -1)) == 0, "the final surviving city is reindexed to zero")
	_check(surviving_cities.size() == 1 and not bool((surviving_cities[0] as Dictionary).get("is_capital", true)), "the lost historic capital is not falsely reassigned to the remaining settlement")
	_check(surviving_cities.size() == 1 and World.array_to_cell((surviving_cities[0] as Dictionary).get("cell", [])) == extra_cells[1], "the remaining city is the original third settlement, not a stale array entry")
	_check(defender.get("army", []).is_empty(), "the near-eliminated realm can retain its city even after losing its field army")
	_check((surviving_cities[0] as Dictionary).get("garrison", []).size() == 3, "the surviving city's existing garrison is not consumed by losses elsewhere")

	var first_attacker: Dictionary = kingdoms[0]
	var second_attacker: Dictionary = kingdoms[3]
	_check((first_attacker.get("cities", []) as Array).size() == 2 and (second_attacker.get("cities", []) as Array).size() == 2, "both attackers receive their separately conquered settlements")
	_check((first_attacker.get("cities", []) as Array)[1].get("garrison", []).size() == 12, "first attacker receives the normal capped occupation garrison")
	_check((second_attacker.get("cities", []) as Array)[1].get("garrison", []).size() == 12, "second attacker receives the normal capped occupation garrison")
	_check(first_attacker.get("army", []).size() == 4 and second_attacker.get("army", []).size() == 4, "survivors beyond the garrison cap stay in their field armies")

	# The two captors are no longer field threats; the surviving AI now faces a
	# weak nearby enemy and a much stronger second front farther away.
	for empty_attacker_id in [0, 3]:
		var empty_attacker: Dictionary = kingdoms[empty_attacker_id]
		empty_attacker["army"] = []
		kingdoms[empty_attacker_id] = empty_attacker
	var weak_enemy: Dictionary = kingdoms[2]
	weak_enemy["army"] = _make_force(1, 400)
	weak_enemy["army_cell"] = World.cell_to_array(extra_cells[1] + Vector2i(1, 0))
	kingdoms[2] = weak_enemy
	var strong_enemy: Dictionary = kingdoms[4]
	strong_enemy["army"] = _make_force(12, 500)
	strong_enemy["army_cell"] = World.cell_to_array(extra_cells[1] + Vector2i(5, 0))
	kingdoms[4] = strong_enemy

	defender = kingdoms[1]
	var plan := Planner.evaluate_kingdom(defender, kingdoms, relations, 20, INVALID_CELL, [])
	_check(bool(plan.get("war_active", false)) and bool(plan.get("threatened", false)), "the surviving one-city realm detects active war and a genuine field threat")
	_check(int(plan.get("nearest_threat_distance", 999999)) == 1, "the weak nearby enemy remains the nearest threat")
	_check(float(plan.get("strongest_threat_strength", 0.0)) > float(plan.get("army_strength", 0.0)), "a stronger second front is included in the military threat assessment")
	_check(not bool(plan.get("expansion_allowed", true)), "a one-city realm does not expand while its field strength is below the strongest nearby enemy")
	_check(bool(plan.get("can_recruit", false)) and int(plan.get("desired_army_size", 0)) > 0, "the surviving realm is allowed to rebuild its field army")

	var recovery_city: Dictionary = (defender.get("cities", []) as Array)[0]
	var recruit_event := KingdomAI._queue_next_order(
		recovery_city, defender, defender.get("army", []), 20, 0,
		TEST_SEED, World.WORLD_GENERATION_VERSION, plan
	)
	var recovery_queue: Array = recovery_city.get("build_queue", [])
	_check(not recruit_event.is_empty() and not recovery_queue.is_empty(), "the remaining city accepts a replacement-army order")
	_check(not recovery_queue.is_empty() and str(recovery_queue[0].get("kind", "")) == "recruit", "the threatened last city prioritizes recruitment instead of another expansion order")
	if not recovery_queue.is_empty():
		recovery_city["production_bank"] = 500
		var defender_cities_after_queue: Array = defender.get("cities", [])
		defender_cities_after_queue[0] = recovery_city
		defender["cities"] = defender_cities_after_queue
		kingdoms[1] = defender
		KingdomAI.process_turns(
			kingdoms, 21, INVALID_CELL, [], TEST_SEED, World.WORLD_GENERATION_VERSION,
			[], relations, [], [], [], "auto", "standard"
		)
		defender = kingdoms[1]
		_check(bool(defender.get("alive", false)) and (defender.get("cities", []) as Array).size() == 1, "the AI realm survives another turn after losing two cities")
		_check((defender.get("army", []) as Array).size() >= 1, "the surviving city completes recruitment and restores a field unit")
	else:
		_check(false, "the remaining city has a recruitment order")
		_check(false, "the surviving realm remains alive after the recovery turn")
		_check(false, "the surviving realm restores a field unit")

	var empty_enemy_kingdoms: Array[Dictionary] = kingdoms.duplicate(true)
	for empty_enemy_id in [0, 2, 3, 4]:
		var empty_enemy: Dictionary = empty_enemy_kingdoms[empty_enemy_id]
		empty_enemy["army"] = []
		empty_enemy_kingdoms[empty_enemy_id] = empty_enemy
	var empty_defender: Dictionary = empty_enemy_kingdoms[1]
	empty_defender["army"] = []
	empty_enemy_kingdoms[1] = empty_defender
	var empty_plan := Planner.evaluate_kingdom(empty_defender, empty_enemy_kingdoms, relations, 22, INVALID_CELL, [])
	_check(bool(empty_plan.get("war_active", false)), "formal wars remain recorded after all nearby field armies are lost")
	_check(not bool(empty_plan.get("threatened", true)), "empty enemy field armies do not create false physical threats")

	_finish()

func _finish() -> void:
	var audio := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio) and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
	print("AI_MULTI_CITY_LOSS_RECOVERY_SUMMARY checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
