extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const StrategicAIPlannerScript = preload("res://scripts/strategic_ai_planner.gd")
const CitySiegeCatalogScript = preload("res://scripts/city_siege_catalog.gd")

const TEST_SEED := 480058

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


func _find_adjacent_land_cell(state: Node) -> Vector2i:
	for offset in WorldGeneratorScript.neighbors():
		var candidate: Vector2i = state.player_cell + offset
		if candidate == state.city_cell or not WorldGeneratorScript.is_inside_world(candidate):
			continue
		if WorldGeneratorScript.terrain_at(candidate, state.world_seed, state.world_generation_version) == "water":
			continue
		return candidate
	return Vector2i(9999, 9999)


func _make_unit(role: String = "melee") -> Dictionary:
	return {"role": role, "health": 100.0, "experience": 0}


func _find_free_land_cell(state: Node, excluded_cells: Array[Vector2i]) -> Vector2i:
	for q in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
		for r in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
			var candidate := Vector2i(q, r)
			if not WorldGeneratorScript.is_inside_world(candidate) or excluded_cells.has(candidate):
				continue
			if WorldGeneratorScript.terrain_at(candidate, state.world_seed, state.world_generation_version) == "water":
				continue
			return candidate
	return Vector2i(9999, 9999)


func _run() -> void:
	await _test_peace_truce_and_repeat_attack()
	_test_cooldown_does_not_follow_captured_city_to_new_owner()
	var audio := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio) and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	print("CAMPAIGN_REPEATED_CITY_ATTACK_AFTER_PEACE_SUMMARY checks=%d failures=%d" % [_checks, _failures])
	if _failures == 0:
		print("SMOKE TEST: %d checks passed" % _checks)
	quit(0 if _failures == 0 else 1)


func _test_peace_truce_and_repeat_attack() -> void:
	var state := CampaignStateScript.new()
	state.new_campaign(false, TEST_SEED)
	var valid_player_cell: Vector2i = state.player_cell
	var target_cell := _find_adjacent_land_cell(state)
	_check(WorldGeneratorScript.is_inside_world(target_cell), "test finds adjacent land for a repeat city assault")
	if not WorldGeneratorScript.is_inside_world(target_cell):
		state.free()
		return

	var defender: Dictionary = state.kingdoms[0].duplicate(true)
	var defender_cities: Array = defender.get("cities", [])
	_check(not defender_cities.is_empty(), "target AI realm has a city to attack")
	if defender_cities.is_empty():
		state.free()
		return
	var target_city: Dictionary = defender_cities[0].duplicate(true)
	target_city["cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	target_city["garrison"] = []
	target_city["siege_state"] = {}
	defender_cities[0] = target_city
	defender["cities"] = defender_cities
	defender["army"] = []
	state.kingdoms[0] = defender

	DiplomacyCatalogScript.set_treaty(
		state.diplomacy_relations,
		DiplomacyCatalogScript.PLAYER_ID,
		0,
		"war",
		state.turn_number
	)
	var stale_order: Dictionary = state.kingdoms[0].duplicate(true)
	stale_order["war_target_kingdom_id"] = DiplomacyCatalogScript.PLAYER_ID
	stale_order["war_target_kind"] = "city"
	stale_order["war_target_city_index"] = 0
	stale_order["war_target_key"] = "-1:city:0"
	stale_order["target_kingdom_id"] = DiplomacyCatalogScript.PLAYER_ID
	stale_order["siege_retry_target_key"] = "-1:0"
	stale_order["siege_retry_after_turn"] = state.turn_number + 7
	state.kingdoms[0] = stale_order

	var player_city: Dictionary = state.cities[0].duplicate(true)
	player_city["siege_state"] = {
		"attacker_id": 0,
		"started_turn": maxi(1, state.turn_number - 2),
		"last_progress_turn": maxi(1, state.turn_number - 1),
		"progress": 48.0,
		"ticks": 3,
		"wall_level": 1,
	}
	state.cities[0] = player_city
	var offer_id := "pass41-repeat-peace-offer"
	state.pending_diplomacy_offers = [{
		"offer_id": offer_id,
		"kingdom_id": 0,
		"action": "offer_peace",
		"created_turn": state.turn_number,
		"expires_turn": state.turn_number + 3,
	}]
	var peace_response: Dictionary = state.respond_to_diplomacy_offer(offer_id, true)
	_check(bool(peace_response.get("ok", false)), "peace offer is accepted through CampaignState")
	var peace_record := DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0)
	var truce_until := int(peace_record.get("truce_until", 0))
	_check(str(peace_record.get("treaty", "")) == "peace", "peace treaty replaces the previous war")
	_check(truce_until > state.turn_number, "accepted peace creates a future truce")
	_check(str(state.kingdoms[0].get("siege_retry_target_key", "")) == "", "old siege retry key is cleared by peace")
	_check(int(state.kingdoms[0].get("siege_retry_after_turn", 0)) == 0, "old siege retry timer is cleared by peace")
	_check((state.cities[0].get("siege_state", {}) as Dictionary).is_empty(), "AI siege marker is removed from player city")

	var blocked_during_truce := state.begin_city_battle(0, 0)
	_check(not blocked_during_truce, "city assault is blocked while truce remains active")	
	peace_record = DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0)
	_check(str(peace_record.get("treaty", "")) == "peace", "blocked assault during truce does not restart war")
	_check((state.kingdoms[0].get("cities", [])[0].get("siege_state", {}) as Dictionary).is_empty(), "blocked assault during truce does not create siege progress")

	state.turn_number = truce_until
	state.player_cell = state.player_cell + Vector2i(5, 0)
	var far_attack_started := state.begin_city_battle(0, 0)
	_check(not far_attack_started, "attack from outside city assault range is rejected")	
	peace_record = DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0)
	_check(str(peace_record.get("treaty", "")) == "peace", "rejected distant attack does not declare a new war")

	state.player_cell = valid_player_cell
	_check(WorldGeneratorScript.hex_distance(state.player_cell, target_cell) == 1, "restored player army position is a valid adjacent assault cell")
	state._sync_selected_player_army_from_legacy()
	var blocked_by_other_siege: Dictionary = target_city.duplicate(true)
	blocked_by_other_siege["siege_state"] = {
		"attacker_id": 1,
		"started_turn": maxi(1, state.turn_number - 1),
		"last_progress_turn": state.turn_number,
		"progress": 20.0,
		"ticks": 1,
		"wall_level": 0,
	}
	defender = state.kingdoms[0].duplicate(true)
	defender_cities = defender.get("cities", [])
	defender_cities[0] = blocked_by_other_siege
	defender["cities"] = defender_cities
	state.kingdoms[0] = defender
	var siege_conflict_started_war := state.begin_city_battle(0, 0)
	_check(not siege_conflict_started_war, "player cannot replace an existing foreign siege")
	peace_record = DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0)
	_check(str(peace_record.get("treaty", "")) == "peace", "foreign siege rejection does not declare a new war")

	defender = state.kingdoms[0].duplicate(true)
	defender_cities = defender.get("cities", [])
	target_city = defender_cities[0].duplicate(true)
	target_city["siege_state"] = {}
	defender_cities[0] = target_city
	defender["cities"] = defender_cities
	state.kingdoms[0] = defender
	var repeat_attack_started := state.begin_city_battle(0, 0)
	_check(repeat_attack_started, "valid repeat city assault starts after truce has expired")
	peace_record = DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0)
	_check(str(peace_record.get("treaty", "")) == "war", "valid repeat assault starts a new war")
	_check(
		int(state.kingdoms[0].get("siege_retry_after_turn", 0)) == 0 and str(state.kingdoms[0].get("siege_retry_target_key", "")) == "",
		"new war does not inherit the previous siege cooldown"
	)
	var final_siege: Dictionary = state.kingdoms[0].get("cities", [])[0].get("siege_state", {})
	_check(int(final_siege.get("attacker_id", -99)) == CitySiegeCatalogScript.PLAYER_ATTACKER_ID, "new owner city is marked with the fresh player siege")
	state.free()


func _test_cooldown_does_not_follow_captured_city_to_new_owner() -> void:
	var state := CampaignStateScript.new()
	state.new_campaign(false, TEST_SEED + 1)
	var defender: Dictionary = state.kingdoms[0].duplicate(true)
	var defender_cities: Array = defender.get("cities", [])
	var used_cells: Array[Vector2i] = []
	for city_value in defender_cities:
		if city_value is Dictionary:
			used_cells.append(WorldGeneratorScript.array_to_cell(city_value.get("cell", [])))
	var extra_cell := _find_free_land_cell(state, used_cells)
	_check(WorldGeneratorScript.is_inside_world(extra_cell), "ownership transfer fixture finds a second city cell")
	if not WorldGeneratorScript.is_inside_world(extra_cell) or defender_cities.is_empty():
		state.free()
		return
	defender_cities.append({
		"id": defender_cities.size(),
		"name": "Оставшийся город после передачи",
		"cell": WorldGeneratorScript.cell_to_array(extra_cell),
		"population": 3,
		"garrison": [],
		"buildings": [],
		"build_queue": [],
		"building_levels": {},
		"province_improvements": [],
		"siege_state": {},
	})
	defender["cities"] = defender_cities
	state.kingdoms[0] = defender
	var captured_city: Dictionary = defender_cities[0].duplicate(true)
	var captured_cell := WorldGeneratorScript.array_to_cell(captured_city.get("cell", []))
	var defender_survivor_cell := WorldGeneratorScript.array_to_cell(defender_cities[1].get("cell", []))
	var retry_holder: Dictionary = state.kingdoms[2].duplicate(true)
	retry_holder["siege_retry_target_key"] = "0:0"
	retry_holder["siege_retry_after_turn"] = state.turn_number + 8
	state.kingdoms[2] = retry_holder
	var attacker_survivors: Array[Dictionary] = [_make_unit()]
	KingdomAIScript._capture_city_for_kingdom(
		state.kingdoms,
		1,
		0,
		0,
		state.cities,
		attacker_survivors,
		state.turn_number,
		state.diplomacy_relations
	)
	_check(state.kingdoms[1].get("cities", []).size() >= 2, "captured settlement is transferred to its new owner")
	_check(WorldGeneratorScript.array_to_cell(state.kingdoms[1].get("cities", []).back().get("cell", [])) == captured_cell, "transferred city retains its map cell")
	_check(str(state.kingdoms[2].get("siege_retry_target_key", "")) == "", "retry cooldown for former owner is removed when city changes owner")
	_check(int(state.kingdoms[2].get("siege_retry_after_turn", 0)) == 0, "removed owner's cooldown turn is cleared")
	_check(state.kingdoms[0].get("cities", []).size() >= 1, "former owner remains alive with its other city")
	_check(WorldGeneratorScript.array_to_cell(state.kingdoms[0].get("cities", [])[0].get("cell", [])) == defender_survivor_cell, "former owner's surviving city remains unchanged")

	var relations := state.diplomacy_relations
	for first_id in range(state.kingdoms.size()):
		for second_id in range(first_id + 1, state.kingdoms.size()):
			DiplomacyCatalogScript.set_treaty(relations, first_id, second_id, "peace", state.turn_number)
	DiplomacyCatalogScript.set_treaty(relations, 2, 1, "war", state.turn_number)
	var holder_after_capture: Dictionary = state.kingdoms[2].duplicate(true)
	holder_after_capture["army_cell"] = WorldGeneratorScript.cell_to_array(captured_cell)
	state.kingdoms[2] = holder_after_capture
	var player_city_cells: Array[Vector2i] = []
	for city_value in state.cities:
		if city_value is Dictionary:
			player_city_cells.append(WorldGeneratorScript.array_to_cell(city_value.get("cell", [])))
	var new_owner_plan: Dictionary = StrategicAIPlannerScript.select_war_target(
		state.kingdoms[2],
		state.kingdoms,
		relations,
		state.player_cell,
		player_city_cells
	)
	_check(bool(new_owner_plan.get("war_active", false)), "third-party attacker recognizes war with the new city owner")
	_check(int(new_owner_plan.get("kingdom_id", -99)) == 1, "third-party attacker targets the new owner, not the former owner")
	_check(str(new_owner_plan.get("target_kind", "")) == "city", "captured settlement is a valid target under its new owner")
	_check(WorldGeneratorScript.array_to_cell(WorldGeneratorScript.cell_to_array(new_owner_plan.get("cell", Vector2i(9999, 9999)))) == captured_cell, "new-owner target resolves to the transferred city's original cell")
	state.free()
