extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const WorldEventScript = preload("res://scripts/world_event_catalog.gd")
const WorldEventDirectorScript = preload("res://scripts/world_event_director.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _failures: int = 0
var _checks: int = 0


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
	_check(WorldEventScript.EVENTS.size() >= 6, "world event catalog contains at least six authored events")
	var crisis_snapshot := {
		"gold": 5, "food": 4, "production": 0, "population": 5,
		"army_count": 3, "war_count": 1, "city_count": 1,
		"explored_cells": 220, "turn_number": 18,
	}
	var prosperous_snapshot := {
		"gold": 320, "food": 110, "production": 45, "population": 15,
		"army_count": 12, "war_count": 0, "city_count": 3,
		"explored_cells": 720, "turn_number": 42,
	}
	_check(WorldEventDirectorScript.get_pressure(crisis_snapshot) > WorldEventDirectorScript.get_pressure(prosperous_snapshot), "director detects economic and military pressure")
	_check(WorldEventDirectorScript.get_min_interval(crisis_snapshot) < WorldEventDirectorScript.get_min_interval(prosperous_snapshot), "director shortens its cooldown when the realm is under pressure")
	_check(WorldEventDirectorScript.get_trigger_chance(crisis_snapshot) > WorldEventDirectorScript.get_trigger_chance(prosperous_snapshot), "director increases event probability during a crisis")
	var deterministic_a := WorldEventDirectorScript.evaluate(crisis_snapshot, WorldEventDirectorScript.create_state(), 38291, 5)
	var deterministic_b := WorldEventDirectorScript.evaluate(crisis_snapshot, WorldEventDirectorScript.create_state(), 38291, 5)
	_check(deterministic_a == deterministic_b, "director decisions are deterministic for the same campaign state and seed")
	var simulated_director_state := WorldEventDirectorScript.create_state()
	var directed_event_ids: Array[String] = []
	for simulated_turn in range(5, 81):
		var decision := WorldEventDirectorScript.evaluate(crisis_snapshot, simulated_director_state, 38291, simulated_turn)
		if bool(decision.get("trigger", false)):
			directed_event_ids.append(str(decision.get("event_id", "")))
			simulated_director_state = decision.get("state", simulated_director_state)
	_check(directed_event_ids.size() >= 3, "adaptive director schedules multiple events during a sustained crisis")
	for event_index in range(1, directed_event_ids.size()):
		_check(directed_event_ids[event_index] != directed_event_ids[event_index - 1], "director avoids repeating the immediately previous event")
	var legacy_director_state := WorldEventDirectorScript.normalize_state({}, 60)
	_check(int(legacy_director_state.get("last_trigger_turn", -1)) == 60, "legacy saves start a fresh director cooldown at the loaded turn")
	for event in WorldEventScript.EVENTS:
		_check(event.get("choices", []).size() == 2, "each world event offers two concise choices")
		for choice in event.get("choices", []):
			var effect: Dictionary = choice.get("effect", {})
			_check(not effect.has("mana") and not effect.has("wood") and not effect.has("stone"), "world events do not introduce unimplemented resources")

	var state: Variant = CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false)
	state._prevent_save_overwrite = true
	state.city_gold = 5
	state.city_food = 4
	state.city_production_bank = 0
	state.world_event_director_state = WorldEventDirectorScript.create_state()
	var director_queued_event := false
	for simulated_turn in range(5, 81):
		state.turn_number = simulated_turn
		state._queue_world_event_if_due()
		if not state.pending_world_event.is_empty():
			director_queued_event = true
			break
	_check(director_queued_event, "CampaignState queues a world event through the adaptive director")
	state.pending_world_event.clear()
	state.turn_number = 1
	state.world_event_director_state = WorldEventDirectorScript.create_state()
	state.city_gold = 120
	state.city_food = 8
	state.city_production_bank = 0
	var initial_gold: int = state.city_gold
	state.pending_world_event = WorldEventScript.get_event_by_id("merchant_caravan")
	_check(state.can_resolve_world_event("trade"), "merchant offer validates its gold cost")
	_check(state.resolve_world_event("trade"), "merchant caravan choice resolves")
	_check(state.city_gold == initial_gold + 20, "merchant exchange applies the net gold gain correctly")
	_check(state.pending_world_event.is_empty() and state.world_events_resolved == 1, "resolved event is removed and counted once")

	state.pending_world_event = WorldEventScript.get_event_by_id("refugees")
	state.city_food = 20
	var population_before: int = state.city_population
	_check(state.resolve_world_event("shelter"), "refugee shelter choice resolves when food is available")
	_check(state.city_food == 10 and state.city_population == population_before + 1, "refugee choice spends food and increases population")
	state.pending_world_event = WorldEventScript.get_event_by_id("refugees")
	state.city_food = 30
	state.city_population = 20
	_check(not state.can_resolve_world_event("shelter"), "refugee event is disabled when the active city is at its population cap")

	state.pending_world_event = WorldEventScript.get_event_by_id("scout_report")
	state.city_gold = 100
	var explored_before_scouts: int = state.get_explored_cell_count()
	_check(not state.is_cell_explored(state.player_cell + Vector2i(12, 0)), "scout target area begins outside current exploration")
	_check(state.resolve_world_event("hire_scouts"), "scout report choice resolves")
	var newly_scouted_outer_cells := 0
	for q in range(-18, 19):
		for r in range(-18, 19):
			var sample: Vector2i = state.player_cell + Vector2i(q, r)
			if WorldGeneratorScript.hex_distance(state.player_cell, sample) <= CampaignStateScript.ARMY_VISION_RADIUS:
				continue
			if WorldGeneratorScript.is_inside_world(sample) and state.is_cell_explored(sample):
				newly_scouted_outer_cells += 1
	_check(state.get_explored_cell_count() > explored_before_scouts, "scout choice increases persistent explored territory")
	_check(newly_scouted_outer_cells >= 15, "scout choice reveals a distant radius-four region beyond normal army vision")

	state.pending_world_event = WorldEventScript.get_event_by_id("veteran_instructor")
	state.city_gold = 100
	var old_xp := int(state.player_units[0].get("experience", 0))
	_check(state.resolve_world_event("hire_instructor"), "veteran instructor choice resolves")
	_check(int(state.player_units[0].get("experience", 0)) == old_xp + 12, "instructor applies experience to existing troops")

	state.pending_world_event = WorldEventScript.get_event_by_id("workshop_wagon")
	state.city_gold = 100
	var production_before: int = state.city_production_bank
	_check(state.resolve_world_event("hire_masters"), "workshop wagon choice resolves")
	_check(state.city_production_bank == production_before + 15, "workshop wagon adds stored production")

	state.pending_world_event = WorldEventScript.get_event_by_id("abandoned_wagon")
	var wagon_food_before: int = state.city_food
	_check(state.resolve_world_event("keep_food"), "abandoned wagon food choice resolves")
	_check(state.city_food == wagon_food_before + 12, "abandoned wagon adds the selected food reward")
	state.pending_world_event = WorldEventScript.get_event_by_id("abandoned_wagon")
	var wagon_gold_before: int = state.city_gold
	_check(state.resolve_world_event("sell_goods"), "abandoned wagon trade choice resolves")
	_check(state.city_gold == wagon_gold_before + 18, "abandoned wagon adds the selected gold reward")

	state.pending_world_event = WorldEventScript.get_event_by_id("merchant_caravan")
	_check(not state.can_resolve_world_event("not_a_real_choice"), "unknown event choices are rejected")
	_check(WorldEventScript.normalize_event({}).is_empty(), "old saves without a pending event normalize to an empty event")
	_check(CampaignStateScript.SAVE_VERSION == 1, "campaign events do not change the save schema version")
	state.turn_number = 80
	state.world_event_director_state = simulated_director_state.duplicate(true)

	state._prevent_save_overwrite = false
	_check(state.save_campaign(), "pending world event can be saved in the existing campaign format")
	state.pending_world_event.clear()
	_check(state.load_campaign(), "campaign with a pending world event reloads")
	_check(str(state.pending_world_event.get("id", "")) == "merchant_caravan", "pending event survives save and load")
	_check(state.world_events_resolved == 7, "resolved event count survives save and load")
	_check(
		int(state.world_event_director_state.get("last_trigger_turn", -1)) == int(simulated_director_state.get("last_trigger_turn", -2)),
		"adaptive director cooldown survives save and load"
	)
	_check(
		state.world_event_director_state.get("recent_event_ids", []) == simulated_director_state.get("recent_event_ids", []),
		"recent director event history survives save and load"
	)

	if _failures == 0:
		print("All %d world event checks passed." % _checks)
	else:
		push_error("%d of %d world event checks failed." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
