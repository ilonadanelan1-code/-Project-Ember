extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")
const ConquestCatalogScript = preload("res://scripts/conquest_catalog.gd")

const TEST_SEED := 560056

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

func _make_force(count: int, experience_start: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in range(count):
		result.append({
			"role": UnitCatalogScript.ROLE_MELEE,
			"health": UnitCatalogScript.get_max_health(UnitCatalogScript.ROLE_MELEE),
			"experience": experience_start + index,
		})
	return result

func _run() -> void:
	var state := CampaignStateScript.new()
	state.new_campaign(true, TEST_SEED)

	var target_cell := Vector2i(9999, 9999)
	for offset in WorldGeneratorScript.neighbors():
		var candidate: Vector2i = state.city_cell + offset
		if not WorldGeneratorScript.is_inside_world(candidate):
			continue
		if WorldGeneratorScript.terrain_at(candidate, state.world_seed, state.world_generation_version) == "water":
			continue
		var occupied := false
		for existing in state.cities:
			if WorldGeneratorScript.array_to_cell(existing.get("cell", [])) == candidate:
				occupied = true
				break
		if not occupied:
			target_cell = candidate
			break
	_check(WorldGeneratorScript.is_inside_world(target_cell), "fixture finds a valid secondary player settlement cell")
	if not WorldGeneratorScript.is_inside_world(target_cell):
		state.free()
		quit(1)
		return

	var target_city: Dictionary = state._make_city_record(1, "Рубеж под ручной обороной", target_cell, 9, 35, 80, 14, ["market"], [], "", {}, [], [])
	target_city["loyalty"] = 31
	target_city["event_growth_progress"] = 0.45
	target_city["event_loyalty_progress"] = -0.25
	target_city["active_random_events"] = [{"id": "harvest_blessing", "remaining_turns": 3, "strength": 0.35}]
	target_city["siege_state"] = {
		"attacker_id": 1,
		"attacker_army_id": "kingdom_1_main",
		"started_turn": maxi(1, state.turn_number - 2),
		"last_progress_turn": maxi(1, state.turn_number - 1),
		"progress": 92.0,
		"ticks": 3,
	}
	state.cities.append(target_city)
	state._save_active_city()

	var attacker: Dictionary = state.kingdoms[1].duplicate(true)
	var attacker_city: Dictionary = attacker["cities"][0].duplicate(true)
	attacker_city["garrison"] = []
	attacker["cities"] = [attacker_city]
	attacker["capital_cell"] = attacker_city.get("cell", [])
	var survivors := _make_force(ConquestCatalogScript.GARRISON_CAPACITY + 3, 700)
	attacker["army"] = _make_force(survivors.size(), 600)
	attacker["army_cell"] = WorldGeneratorScript.cell_to_array(target_cell + Vector2i(1, 0))
	attacker["pending_player_siege"] = {"city_index": 1, "turn": state.turn_number, "cell": WorldGeneratorScript.cell_to_array(target_cell)}
	state.kingdoms[1] = attacker

	state.battle_in_progress = true
	state.battle_target_type = "player_city_defense"
	state.battle_kingdom_id = 1
	state.battle_city_index = 1
	state.battle_defender_units = _make_force(5, 0)
	state.enemy_units = _make_force(survivors.size(), 600)
	state.enemy_hero = state._make_hero_record("Тестовый воевода", "Правитель державы")
	state.battle_enemy_cell = target_cell + Vector2i(1, 0)
	state.battle_origin_cell = target_cell

	state.complete_battle([], survivors, false, {})

	var updated_attacker: Dictionary = state.kingdoms[1]
	var captured_cities: Array = updated_attacker.get("cities", [])
	_check(captured_cities.size() == 2, "defeated manual city defense transfers the settlement to the attacker")
	if captured_cities.size() < 2:
		state.free()
		quit(1)
		return
	var transferred: Dictionary = captured_cities[1]
	_check((transferred.get("siege_state", {}) as Dictionary).is_empty(), "transferred city clears the obsolete siege state")
	_check(int(transferred.get("loyalty", -1)) == 31, "manual-defense capture preserves settlement loyalty")
	_check(is_equal_approx(float(transferred.get("event_growth_progress", -9.0)), 0.45), "manual-defense capture preserves pending event growth")
	_check(is_equal_approx(float(transferred.get("event_loyalty_progress", -9.0)), -0.25), "manual-defense capture preserves pending event loyalty")
	_check(transferred.get("active_random_events", []) == target_city.get("active_random_events", []), "manual-defense capture preserves active settlement events")
	_check((transferred.get("garrison", []) as Array).size() == ConquestCatalogScript.GARRISON_CAPACITY, "manual-defense survivors fill only the normal capped occupation garrison")
	_check((updated_attacker.get("army", []) as Array).size() == 3, "manual-defense survivors beyond the garrison cap remain in the field army")
	_check(int(transferred.get("id", -1)) == 1, "transferred settlement receives the next contiguous owner-local ID")
	_check(not updated_attacker.has("pending_player_siege"), "attacker's stale pending player-siege handoff is removed")
	_check(state.cities.size() == 1, "captured player settlement is removed and remaining cities are retained")
	_check(CampaignStateScript.SAVE_VERSION == 1, "manual-defense transfer keeps the existing campaign save version")

	state.free()
	if _failures > 0:
		printerr("Pass56 manual-defense city capture failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("Pass56 manual-defense city capture passed: %d checks." % _checks)
		quit(0)
