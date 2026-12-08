extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const Planner = preload("res://scripts/strategic_ai_planner.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const World = preload("res://scripts/world_generator.gd")
const CitySiegeCatalog = preload("res://scripts/city_siege_catalog.gd")
const CityDevelopmentCatalog = preload("res://scripts/city_development_catalog.gd")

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


func _force(count: int, role: String = UnitCatalog.ROLE_MELEE) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for _index in range(count):
		result.append({
			"role": role,
			"health": UnitCatalog.get_max_health(role),
			"experience": 0,
		})
	return result


func _run() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(true)

	_check(state.city_defense_mode == "auto", "new campaigns default to automatic city defense")
	_check(CampaignStateScript.SAVE_VERSION == 1, "conquest Stage 1b keeps campaign save version one")
	_check(state.set_city_defense_mode("manual") and state.city_defense_mode == "manual", "city defense mode can be switched to manual")
	_check(state.set_city_defense_mode("auto") and state.city_defense_mode == "auto", "city defense mode can be switched back to automatic")
	_check(not state.set_city_defense_mode("invalid"), "unknown city defense modes are rejected")
	state.set_city_defense_mode("manual")
	var loaded := CampaignStateScript.new()
	root.add_child(loaded)
	_check(loaded.load_campaign() and loaded.city_defense_mode == "manual", "city defense mode survives a campaign save and load")

	# A kingdom at war with the player should select a city, not the player
	# marker or an unrelated enemy field army, as its strategic target.
	var player_cell: Vector2i = state.city_cell
	var player_city_cells: Array[Vector2i] = [player_cell]
	var player_city_records: Array[Dictionary] = [state.cities[0].duplicate(true)]
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(86123)
	var attacker: Dictionary = kingdoms[0]
	attacker["army"] = _force(10)
	attacker["army_cell"] = World.cell_to_array(player_cell + Vector2i(1, 0))
	kingdoms[0] = attacker
	var relations: Dictionary = {}
	Diplomacy.set_treaty(relations, Diplomacy.PLAYER_ID, 0, "war", 12)
	var plan := Planner.select_war_target(attacker, kingdoms, relations, player_cell, player_city_cells)
	_check(bool(plan.get("war_active", false)) and str(plan.get("target_kind", "")) == "city", "war planner selects a player settlement for an AI siege")
	_check(int(plan.get("city_index", -1)) == 0 and plan.get("cell", Vector2i(9999, 9999)) == player_cell, "war planner retains the exact player city target index and cell")

	# Manual mode stores a pending siege instead of resolving it silently.
	var manual_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(86124)
	var manual_attacker: Dictionary = manual_kingdoms[0]
	manual_attacker["army"] = _force(10)
	manual_attacker["army_cell"] = World.cell_to_array(player_cell + Vector2i(1, 0))
	manual_kingdoms[0] = manual_attacker
	var manual_relations: Dictionary = {}
	Diplomacy.set_treaty(manual_relations, Diplomacy.PLAYER_ID, 0, "war", 12)
	var manual_city_record: Dictionary = player_city_records[0].duplicate(true)
	manual_city_record["garrison"] = _force(2)
	manual_city_record["gold"] = 0 # Prevent the separate tribute outcome in this siege-only fixture.
	var manual_player_cities: Array[Dictionary] = [manual_city_record]
	var manual_move := ""
	for siege_turn in range(12, 12 + CitySiegeCatalog.SIEGE_MAX_TICKS + 1):
		manual_attacker = manual_kingdoms[0]
		manual_move = KingdomAI._move_army(
			manual_attacker, manual_kingdoms, player_cell, player_city_cells,
			86124, World.WORLD_GENERATION_VERSION, [], manual_relations, [], siege_turn,
			manual_player_cities, "manual"
		)
		var pending_value: Variant = manual_kingdoms[0].get("pending_player_siege", {})
		if pending_value is Dictionary and not pending_value.is_empty():
			break
	_check(manual_move.contains("ожидается ручной штурм"), "manual mode pauses an AI siege after full multi-turn progress and reports the pending player defense")
	_check(manual_kingdoms[0].get("pending_player_siege", {}) is Dictionary and not manual_kingdoms[0].get("pending_player_siege", {}).is_empty(), "manual siege target is persisted in the attacking kingdom record")

	# Automatic mode deterministically resolves the same siege without requiring
	# the player to enter a tactical battle after every AI movement.
	var auto_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(86125)
	var auto_attacker: Dictionary = auto_kingdoms[0]
	auto_attacker["army"] = _force(10)
	auto_attacker["army_cell"] = World.cell_to_array(player_cell + Vector2i(1, 0))
	auto_kingdoms[0] = auto_attacker
	var auto_relations: Dictionary = {}
	Diplomacy.set_treaty(auto_relations, Diplomacy.PLAYER_ID, 0, "war", 12)
	var auto_city: Dictionary = player_city_records[0].duplicate(true)
	auto_city["garrison"] = _force(1)
	auto_city["gold"] = 0 # Keep tribute from masking the automatic assault path.
	var auto_player_cities: Array[Dictionary] = [auto_city]
	var auto_move := ""
	for siege_turn in range(12, 12 + CitySiegeCatalog.SIEGE_MAX_TICKS + 1):
		auto_attacker = auto_kingdoms[0]
		auto_move = KingdomAI._move_army(
			auto_attacker, auto_kingdoms, player_cell, player_city_cells,
			86125, World.WORLD_GENERATION_VERSION, [], auto_relations, [], siege_turn,
			auto_player_cities, "auto"
		)
		if auto_player_cities.is_empty():
			break
	_check(auto_player_cities.is_empty() and auto_kingdoms[0].get("cities", []).size() > 1, "automatic siege captures the defeated player city after multi-turn progress without a tactical battle")
	_check(KingdomAI._is_city_capture_action(auto_move) or KingdomAI._is_city_capture_action(str(auto_kingdoms[0].get("last_action", ""))), "automatic siege records the city capture result")

	# A fully occupied ring must report a blocked route instead of silently
	# leaving the army marker stationary with no explanation.
	var blocked_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(86126)
	var blocked_attacker: Dictionary = blocked_kingdoms[0]
	var blocked_defender: Dictionary = blocked_kingdoms[1]
	var blocked_target_cell := World.array_to_cell(blocked_defender["cities"][0].get("cell", []))
	var blocked_start := Vector2i(9999, 9999)
	var blocked_offsets: Array[Vector2i] = [Vector2i(-8, 0), Vector2i(8, 0), Vector2i(0, -8), Vector2i(0, 8), Vector2i(-6, 6), Vector2i(6, -6)]
	for blocked_offset in blocked_offsets:
		var candidate := blocked_target_cell + blocked_offset
		if not World.is_inside_world(candidate) or World.hex_distance(candidate, blocked_target_cell) < 3:
			continue
		if World.terrain_at(candidate, 86126, World.WORLD_GENERATION_VERSION) == "water":
			continue
		if KingdomAI._cell_occupied(candidate, blocked_kingdoms, Vector2i(9999, 9999), [], []):
			continue
		blocked_start = candidate
		break
	_check(blocked_start != Vector2i(9999, 9999), "blocked-route fixture finds a free land starting hex")
	if blocked_start != Vector2i(9999, 9999):
		blocked_attacker["army"] = _force(10)
		blocked_attacker["army_cell"] = World.cell_to_array(blocked_start)
		blocked_attacker["next_move_turn"] = 1
		blocked_defender["army"] = []
		blocked_kingdoms[0] = blocked_attacker
		blocked_kingdoms[1] = blocked_defender
		var blocked_relations: Dictionary = {}
		Diplomacy.set_treaty(blocked_relations, 0, 1, "war", 1)
		var occupied_ring: Array[Vector2i] = []
		for neighbor_offset in World.neighbors():
			occupied_ring.append(blocked_start + neighbor_offset)
		var blocked_result := KingdomAI._move_army(
			blocked_attacker, blocked_kingdoms, Vector2i(9999, 9999), occupied_ring,
			86126, World.WORLD_GENERATION_VERSION, [], blocked_relations, [], 12
		)
		var blocked_record: Dictionary = blocked_kingdoms[0]
		_check(str(blocked_record.get("war_movement_status", "")) == "blocked", "a fully occupied movement ring records a blocked navigation status")
		_check(int(blocked_record.get("war_stall_count", 0)) == 1 and not str(blocked_record.get("war_movement_reason", "")).is_empty(), "a blocked route increments diagnostics and stores a readable reason")
		_check(blocked_result.contains("маршрут"), "the first blocked movement emits one readable event to the Live World log")

	# Manual defense uses the city's garrison as the player side and does not
	# overwrite the selected field army.
	var defense_state := CampaignStateScript.new()
	root.add_child(defense_state)
	defense_state.new_campaign(true)
	defense_state.player_cell = defense_state.city_cell
	defense_state.city_garrison = _force(2)
	defense_state._save_active_city()
	var field_army_before: Array[Dictionary] = defense_state._copy_unit_records(defense_state.player_units)
	defense_state.set_city_defense_mode("manual")
	var defense_kingdom: Dictionary = defense_state.kingdoms[0]
	defense_kingdom["army"] = _force(4)
	defense_kingdom["army_cell"] = World.cell_to_array(defense_state.city_cell + Vector2i(1, 0))
	defense_kingdom["pending_player_siege"] = {"city_index": 0, "turn": defense_state.turn_number}
	defense_state.kingdoms[0] = defense_kingdom
	Diplomacy.set_treaty(defense_state.diplomacy_relations, Diplomacy.PLAYER_ID, 0, "war", defense_state.turn_number)
	_check(defense_state.resume_pending_player_city_defense_battle(), "manual defense opens the existing tactical battle scene for a besieged city during war")
	_check(defense_state.battle_target_type == "player_city_defense" and defense_state.get_battle_player_units().size() == 2, "manual city defense spawns the city's garrison rather than the field army")
	_check(defense_state.player_units.size() == field_army_before.size(), "starting a city defense battle leaves the field army untouched")
	_check(defense_state.kingdoms[0].has("pending_player_siege"), "an unfinished manual siege remains saved while its tactical battle is active")
	var no_attackers: Array[Dictionary] = []
	var defending_survivors := defense_state.get_battle_player_units()
	defense_state.complete_battle(defending_survivors, no_attackers, true, {"player_kills": 4, "player_damage": 50.0})
	_check(defense_state.cities.size() == 1 and defense_state.city_garrison.size() == 2, "successful manual defense preserves the city and surviving garrison")
	_check(defense_state.player_units.size() == field_army_before.size(), "winning a manual defense battle does not replace the field army with garrison survivors")
	_check(bool(defense_state.last_battle_result.get("city_defended", false)), "manual defense result is recorded in the battle report")
	_check(not defense_state.kingdoms[0].has("pending_player_siege"), "completed manual defense removes its pending siege marker")

	# If the city falls, survivors of the attacking army occupy it. The original
	# player field army remains separate; losing the capital is recorded for 1c.
	var lost_state := CampaignStateScript.new()
	root.add_child(lost_state)
	lost_state.new_campaign(true)
	var legacy_player_capital_record: Dictionary = lost_state.cities[0].duplicate(true)
	legacy_player_capital_record["is_capital"] = true
	lost_state.cities[0] = legacy_player_capital_record
	lost_state.city_garrison = _force(1)
	lost_state._save_active_city()
	var expected_lost_city_level := CityDevelopmentCatalog.get_city_level(int(lost_state.cities[0].get("population", 2)))
	var field_units_before: Array[Dictionary] = lost_state._copy_unit_records(lost_state.player_units)
	var siege_kingdom: Dictionary = lost_state.kingdoms[0]
	siege_kingdom["army"] = _force(3)
	siege_kingdom["army_cell"] = World.cell_to_array(lost_state.city_cell + Vector2i(1, 0))
	lost_state.kingdoms[0] = siege_kingdom
	Diplomacy.set_treaty(lost_state.diplomacy_relations, Diplomacy.PLAYER_ID, 0, "war", lost_state.turn_number)
	_check(lost_state.begin_player_city_defense_battle(0, 0), "a player city with defenders can begin a manual siege battle during war")
	var no_player_defenders: Array[Dictionary] = []
	var enemy_survivors := _force(2)
	lost_state.complete_battle(no_player_defenders, enemy_survivors, false, {"enemy_kills": 1, "enemy_damage": 20.0})
	_check(lost_state.cities.is_empty() and lost_state.player_capital_lost, "losing the capital removes the city and records capital loss for the next stage")
	_check(lost_state.kingdoms[0].get("cities", []).size() > 0, "victorious AI attackers receive the captured city and its surviving garrison")
	var manual_capture_cities: Array = lost_state.kingdoms[0].get("cities", [])
	_check(
		not manual_capture_cities.is_empty() and not bool(manual_capture_cities.back().get("is_capital", true)),
		"manual AI city capture does not inherit the player's capital flag when the city is not the attacker's own capital coordinate"
	)
	_check(bool(lost_state.last_battle_result.get("captured_city_is_capital", false)), "player city-defense loss records the captured capital in the battle report")
	_check(int(lost_state.last_battle_result.get("captured_city_level", 0)) == expected_lost_city_level, "player city-defense loss records the captured city development level")
	_check(lost_state.player_units.size() == field_units_before.size(), "losing a city defense does not destroy or overwrite the separate field army")
	_check(lost_state.campaign_lost, "losing the original capital ends the campaign even when field forces survive")

	# A cityless AI realm is eliminated and all bilateral war state is cleared.
	var elimination_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(86126)
	var eliminated: Dictionary = elimination_kingdoms[1]
	var only_city: Dictionary = eliminated["cities"][0].duplicate(true)
	eliminated["cities"] = [only_city]
	eliminated["army"] = _force(1)
	elimination_kingdoms[1] = eliminated
	var elimination_relations: Dictionary = {}
	Diplomacy.set_treaty(elimination_relations, 1, 2, "war", 14)
	var conquering_force := _force(8)
	var no_player_cities: Array[Dictionary] = []
	KingdomAI._capture_city_for_kingdom(
		elimination_kingdoms, 0, 1, 0, no_player_cities,
		conquering_force, 14, elimination_relations
	)
	_check(not bool(elimination_kingdoms[1].get("alive", true)), "an AI kingdom is eliminated after losing its final city")
	_check(elimination_kingdoms[0].get("cities", []).size() > 0, "captured AI city transfers to the conquering kingdom")
	_check(str(Diplomacy.get_record(elimination_relations, 1, 2).get("treaty", "")) == "peace", "elimination clears formal wars and diplomatic ties")
	var cityless: Dictionary = elimination_kingdoms[1]
	cityless["alive"] = true
	cityless["cities"] = []
	elimination_kingdoms[1] = cityless
	KingdomAI.process_turns(elimination_kingdoms, 15, Vector2i.ZERO, [], 86126, World.WORLD_GENERATION_VERSION, [], elimination_relations, [])
	_check(not bool(elimination_kingdoms[1].get("alive", true)), "legacy or malformed cityless realms are eliminated safely during turn processing")

	state.queue_free()
	loaded.queue_free()
	defense_state.queue_free()
	lost_state.queue_free()
	await process_frame
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("Conquest Stage 1b smoke tests failed: %d/%d" % [_failures, _checks])
		quit(1)
	else:
		print("All conquest Stage 1b tests passed. Checks: %d." % _checks)
		quit(0)
