extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const SiegeCatalog = preload("res://scripts/city_siege_catalog.gd")

const TEST_SEED := 620054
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

func _make_force(count: int, experience: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in range(count):
		result.append({
			"role": UnitCatalog.ROLE_MELEE,
			"health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE),
			"experience": experience + index,
		})
	return result

func _is_land(cell: Vector2i) -> bool:
	return World.is_inside_world(cell) and World.terrain_at(cell, TEST_SEED, World.WORLD_GENERATION_VERSION) not in ["water", "void"]

func _find_fixture() -> Dictionary:
	for q in range(-22, 23):
		for r in range(-22, 23):
			var last_city := Vector2i(q, r)
			var historic_capital := last_city + Vector2i(0, -6)
			var attacker_cell := last_city + Vector2i(6, 0)
			if not _is_land(last_city) or not _is_land(historic_capital) or not _is_land(attacker_cell):
				continue
			var rear_candidates: Array[Vector2i] = []
			for rear_q in range(last_city.x - 2, last_city.x + 3):
				for rear_r in range(last_city.y - 2, last_city.y + 3):
					var candidate := Vector2i(rear_q, rear_r)
					if candidate == last_city or World.hex_distance(candidate, last_city) > 2:
						continue
					if World.hex_distance(candidate, historic_capital) <= SiegeCatalog.SIEGE_REAR_THREAT_RANGE:
						continue
					if _is_land(candidate):
						rear_candidates.append(candidate)
			if rear_candidates.size() < 2:
				continue
			var rear_pair: Array[Vector2i] = []
			for first_index in range(rear_candidates.size()):
				for second_index in range(first_index + 1, rear_candidates.size()):
					if World.hex_distance(rear_candidates[first_index], rear_candidates[second_index]) >= 2:
						rear_pair = [rear_candidates[first_index], rear_candidates[second_index]]
						break
				if not rear_pair.is_empty():
					break
			if rear_pair.size() != 2:
				continue
			var siege_city_cell := INVALID_CELL
			for offset in World.neighbors():
				var candidate := attacker_cell + offset
				if _is_land(candidate) and World.hex_distance(candidate, last_city) >= 5:
					siege_city_cell = candidate
					break
			if siege_city_cell == INVALID_CELL:
				continue
			var retreat_available := false
			for offset in World.neighbors():
				var candidate := attacker_cell + offset
				if _is_land(candidate) and World.hex_distance(candidate, last_city) < World.hex_distance(attacker_cell, last_city):
					retreat_available = true
					break
			if not retreat_available:
				continue
			return {
				"last_city": last_city,
				"historic_capital": historic_capital,
				"attacker_cell": attacker_cell,
				"siege_city": siege_city_cell,
				"rear_a": rear_pair[0],
				"rear_b": rear_pair[1],
			}
	return {}

func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var fixture := _find_fixture()
	_check(not fixture.is_empty(), "fixture finds land for the lost capital, last city, two rear threats and an active siege")
	if fixture.is_empty():
		_finish()
		return
	var last_city_cell: Vector2i = fixture["last_city"]
	var historic_capital: Vector2i = fixture["historic_capital"]
	var attacker_cell: Vector2i = fixture["attacker_cell"]
	var siege_city_cell: Vector2i = fixture["siege_city"]
	var rear_a: Vector2i = fixture["rear_a"]
	var rear_b: Vector2i = fixture["rear_b"]
	_check(World.hex_distance(rear_a, last_city_cell) <= SiegeCatalog.SIEGE_REAR_THREAT_RANGE, "first enemy is inside the last-city rear-threat radius")
	_check(World.hex_distance(rear_b, last_city_cell) <= SiegeCatalog.SIEGE_REAR_THREAT_RANGE, "second enemy is inside the last-city rear-threat radius")
	_check(World.hex_distance(rear_a, historic_capital) > SiegeCatalog.SIEGE_REAR_THREAT_RANGE and World.hex_distance(rear_b, historic_capital) > SiegeCatalog.SIEGE_REAR_THREAT_RANGE, "both enemy fronts are outside the lost historic-capital radius")
	_check(World.hex_distance(attacker_cell, siege_city_cell) == 1, "besieging army is adjacent to its siege target")

	var attacker := {
		"id": 0,
		"alive": true,
		"name": "Обороняющаяся держава",
		"capital_cell": World.cell_to_array(historic_capital),
		"cities": [{"id": 0, "name": "Последний город", "cell": World.cell_to_array(last_city_cell), "is_capital": false, "garrison": _make_force(3, 100)}],
		"outposts": [],
		"army": _make_force(5, 200),
		"army_cell": World.cell_to_array(attacker_cell),
		"war_target_kingdom_id": 1,
		"war_target_kind": "city",
		"war_target_city_index": 0,
		"war_target_cell": World.cell_to_array(siege_city_cell),
		"war_target_key": "1:city:0",
		"war_target_lock_until_turn": 30,
	}
	var besieged_city := {
		"id": 0,
		"name": "Осаждённый город",
		"cell": World.cell_to_array(siege_city_cell),
		"population": 8,
		"gold": 100,
		"food": 30,
		"buildings": [],
		"garrison": _make_force(3, 50),
		"siege_state": {
			"attacker_id": 0,
			"started_turn": 8,
			"last_progress_turn": 9,
			"progress": 40.0,
			"ticks": 2,
			"wall_level": 0,
		},
	}
	var defender := {
		"id": 1,
		"alive": true,
		"name": "Держава-цель",
		"cities": [besieged_city],
		"army": [],
		"army_cell": World.cell_to_array(siege_city_cell + Vector2i(4, 0)),
	}
	var rear_enemy_a := {
		"id": 2,
		"alive": true,
		"name": "Первый противник в тылу",
		"cities": [],
		"army": _make_force(3, 300),
		"army_cell": World.cell_to_array(rear_a),
	}
	var rear_enemy_b := {
		"id": 3,
		"alive": true,
		"name": "Второй противник в тылу",
		"cities": [],
		"army": _make_force(3, 400),
		"army_cell": World.cell_to_array(rear_b),
	}
	var kingdoms: Array[Dictionary] = [attacker, defender, rear_enemy_a, rear_enemy_b]
	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms)
	Diplomacy.set_treaty(relations, 0, 1, "war", 8)
	Diplomacy.set_treaty(relations, 0, 2, "war", 8)
	Diplomacy.set_treaty(relations, 0, 3, "war", 8)
	var force_strength := SiegeCatalog.get_force_strength(attacker["army"])
	var rear_a_strength := SiegeCatalog.get_force_strength(rear_enemy_a["army"])
	var rear_b_strength := SiegeCatalog.get_force_strength(rear_enemy_b["army"])
	var rear_recall_threshold := force_strength * SiegeCatalog.SIEGE_REAR_THREAT_RATIO
	_check(rear_a_strength < rear_recall_threshold, "first rear army is individually below the siege-recall strength ratio")
	_check(rear_b_strength < rear_recall_threshold, "second rear army is individually below the siege-recall strength ratio")
	_check(rear_a_strength + rear_b_strength >= rear_recall_threshold, "the two rear armies together exceed the existing siege-recall strength ratio")
	_check(KingdomAI._should_recall_siege_for_rear_threat(attacker, kingdoms, relations, 10), "combined forces from two directions around the sole surviving non-capital city trigger defensive recall")
	var single_strong_enemy: Dictionary = rear_enemy_a.duplicate(true)
	single_strong_enemy["army"] = _make_force(5, 600)
	var single_strong_kingdoms: Array[Dictionary] = [attacker, defender, single_strong_enemy, rear_enemy_b]
	_check(KingdomAI._should_recall_siege_for_rear_threat(attacker, single_strong_kingdoms, relations, 10), "a single strong rear army still triggers recall after the capital has been lost")

	var garrison_before: Array = (kingdoms[1]["cities"] as Array)[0].get("garrison", []).duplicate(true)
	var last_city_garrison_before: Array = (kingdoms[0]["cities"] as Array)[0].get("garrison", []).duplicate(true)
	var original_distance_to_last_city := World.hex_distance(attacker_cell, last_city_cell)
	var action := KingdomAI._advance_city_siege(
		kingdoms[0], kingdoms, 1, 0, attacker_cell, 10, TEST_SEED,
		World.WORLD_GENERATION_VERSION, relations, [], "auto", []
	)
	var updated_attacker: Dictionary = kingdoms[0]
	var updated_defender: Dictionary = kingdoms[1]
	var updated_city: Dictionary = (updated_defender.get("cities", []) as Array)[0]
	var updated_cell := World.array_to_cell(updated_attacker.get("army_cell", []), INVALID_CELL)
	_check(action.contains("Снял осаду"), "real siege advancement recalls the army when the only surviving city is threatened from the rear")
	_check(updated_city.get("siege_state", {}).is_empty(), "recall clears siege progress on the besieged target")
	_check(int(updated_attacker.get("war_target_kingdom_id", -1)) == -99 and str(updated_attacker.get("war_target_kind", "")) == "", "recall clears stale war target fields")
	_check(updated_city.get("garrison", []) == garrison_before, "recalling the field army does not consume or rewrite the besieged city's garrison")
	_check(((updated_attacker.get("cities", []) as Array)[0] as Dictionary).get("garrison", []) == last_city_garrison_before, "the defender preserves its last-city garrison while recalling its field army")
	_check(World.hex_distance(updated_cell, last_city_cell) < original_distance_to_last_city, "retreat destination moves toward the sole surviving city rather than the lost historic capital")
	_check(World.is_inside_world(updated_cell) and _is_land(updated_cell), "retreat destination remains a valid land cell")
	# Verify the full recovery cycle: after recalling a siege, the army handles
	# the remaining rear fronts before returning to the original city objective.
	var cycle_kingdoms: Array[Dictionary] = kingdoms.duplicate(true)
	var first_recovery_move := KingdomAI._move_army(cycle_kingdoms[0], cycle_kingdoms, INVALID_CELL, [], TEST_SEED, World.WORLD_GENERATION_VERSION, [], relations, [], 11, [], "auto", [])
	var first_recovery_target_id := int(cycle_kingdoms[0].get("war_target_kingdom_id", -99))
	_check(str(cycle_kingdoms[0].get("war_target_kind", "")) == "army" and first_recovery_target_id in [2, 3], "after defensive recall the AI switches to a live rear-threat army instead of immediately restarting the same siege")
	_check(not first_recovery_move.is_empty(), "the first rear-front reassignment produces a concrete movement action")
	cycle_kingdoms[2]["army"] = []
	var second_recovery_move := KingdomAI._move_army(cycle_kingdoms[0], cycle_kingdoms, INVALID_CELL, [], TEST_SEED, World.WORLD_GENERATION_VERSION, [], relations, [], 12, [], "auto", [])
	_check(int(cycle_kingdoms[0].get("war_target_kingdom_id", -99)) == 3 and str(cycle_kingdoms[0].get("war_target_kind", "")) == "army", "after the first rear army is removed the AI switches to the second surviving front")
	_check(not second_recovery_move.is_empty(), "the second rear-front reassignment produces a concrete movement action")
	cycle_kingdoms[3]["army"] = []
	var resumed_siege_move := KingdomAI._move_army(cycle_kingdoms[0], cycle_kingdoms, INVALID_CELL, [], TEST_SEED, World.WORLD_GENERATION_VERSION, [], relations, [], 13, [], "auto", [])
	_check(int(cycle_kingdoms[0].get("war_target_kingdom_id", -99)) == 1 and str(cycle_kingdoms[0].get("war_target_kind", "")) == "city" and int(cycle_kingdoms[0].get("war_target_city_index", -1)) == 0, "after both rear threats are gone the AI resumes the original siege objective")
	_check(World.array_to_cell(cycle_kingdoms[0].get("war_target_cell", []), INVALID_CELL) == siege_city_cell, "resumed siege uses the original surviving city cell rather than a stale target")

	var no_rear_force: Array[Dictionary] = kingdoms.duplicate(true)
	no_rear_force[2]["army"] = []
	no_rear_force[3]["army"] = []
	_check(not KingdomAI._should_recall_siege_for_rear_threat(no_rear_force[0], no_rear_force, relations, 10), "empty enemy field armies do not trigger a false rear-threat recall")
	var below_combined_threshold: Array[Dictionary] = kingdoms.duplicate(true)
	below_combined_threshold[2]["army"] = _make_force(1, 800)
	below_combined_threshold[3]["army"] = _make_force(1, 900)
	_check(not KingdomAI._should_recall_siege_for_rear_threat(below_combined_threshold[0], below_combined_threshold, relations, 10), "combined rear forces below the existing threshold do not recall the siege")
	var eliminated_enemy_kingdoms: Array[Dictionary] = kingdoms.duplicate(true)
	eliminated_enemy_kingdoms[2]["alive"] = false
	eliminated_enemy_kingdoms[2]["army"] = _make_force(8, 1000)
	eliminated_enemy_kingdoms[3]["army"] = []
	_check(not KingdomAI._should_recall_siege_for_rear_threat(eliminated_enemy_kingdoms[0], eliminated_enemy_kingdoms, relations, 10), "an eliminated enemy does not contribute stale army strength to the rear-threat total")
	var peace_relations: Dictionary = relations.duplicate(true)
	Diplomacy.set_treaty(peace_relations, 0, 2, "peace", 10)
	Diplomacy.set_treaty(peace_relations, 0, 3, "peace", 10)
	_check(not KingdomAI._should_recall_siege_for_rear_threat(attacker, kingdoms, peace_relations, 10), "nearby armies outside a formal war do not trigger the rear-threat recall")

	var multi_city_attacker: Dictionary = attacker.duplicate(true)
	multi_city_attacker["cities"] = [
		{"id": 0, "cell": World.cell_to_array(historic_capital), "is_capital": true, "garrison": []},
		{"id": 1, "cell": World.cell_to_array(last_city_cell), "is_capital": false, "garrison": _make_force(3, 100)},
	]
	var multi_city_kingdoms: Array[Dictionary] = [multi_city_attacker, defender, rear_enemy_a, rear_enemy_b]
	_check(not KingdomAI._should_recall_siege_for_rear_threat(multi_city_attacker, multi_city_kingdoms, relations, 10), "multiple cities with an owned capital retain the original capital-focused recall rule")
	
	var capital_only_enemy: Dictionary = rear_enemy_a.duplicate(true)
	capital_only_enemy["army_cell"] = World.cell_to_array(historic_capital + Vector2i(1, 0))
	capital_only_enemy["army"] = _make_force(5, 700)
	var capital_threat_kingdoms: Array[Dictionary] = [multi_city_attacker, defender, capital_only_enemy, rear_enemy_b]
	_check(KingdomAI._should_recall_siege_for_rear_threat(multi_city_attacker, capital_threat_kingdoms, relations, 10), "an owned historic capital remains protected by the existing rear-threat rule")

	_finish()

func _finish() -> void:
	var audio := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio) and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	print("AI_LAST_CITY_REAR_THREAT_SIEGE_RECALL_SUMMARY checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
