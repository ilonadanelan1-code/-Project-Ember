extends SceneTree

const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const CampaignStateScript = preload("res://scripts/campaign_state.gd")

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


func _make_war_fixture(world_seed: int, start_turn: int, exhaustion: int) -> Dictionary:
	var kingdoms := KingdomAI.create_initial_kingdoms(world_seed)
	var relations := Diplomacy.create_initial_relations(kingdoms.size(), world_seed, kingdoms)
	Diplomacy.set_treaty(relations, 0, 1, "war", start_turn)
	var record := Diplomacy.get_record(relations, 0, 1)
	record["war_started_turn"] = start_turn
	record["war_exhaustion"] = exhaustion
	Diplomacy.set_record(relations, 0, 1, record)
	var first: Dictionary = kingdoms[0]
	first["war_target_kingdom_id"] = 1
	first["war_target_kind"] = "city"
	first["war_target_city_index"] = 0
	first["war_target_cell"] = [10, 0]
	first["war_target_key"] = "1:city:0"
	first["war_target_lock_until_turn"] = 99
	first["target_kingdom_id"] = 1
	first["war_movement_status"] = "marching"
	kingdoms[0] = first
	var second: Dictionary = kingdoms[1]
	var second_cities: Array = second.get("cities", [])
	var city: Dictionary = second_cities[0]
	city["siege_state"] = {"attacker_id": 0, "progress": 2, "started_turn": start_turn}
	second_cities[0] = city
	second["cities"] = second_cities
	kingdoms[1] = second
	return {"kingdoms": kingdoms, "relations": relations}


func _process_fixture(fixture: Dictionary, turn_number: int, world_seed: int, autonomous_world: bool = false) -> Dictionary:
	var pending_offers: Array[Dictionary] = []
	var no_cells: Array[Vector2i] = []
	return Diplomacy.process_turn(
		fixture["relations"],
		fixture["kingdoms"],
		turn_number,
		world_seed,
		0.0,
		pending_offers,
		no_cells,
		{},
		no_cells,
		autonomous_world
	)


func _run() -> void:
	var exhaustion_fixture := _make_war_fixture(90210, 1, 99)
	var exhaustion_result := _process_fixture(exhaustion_fixture, 2, 90210)
	var exhaustion_record := Diplomacy.get_record(exhaustion_fixture["relations"], 0, 1)
	_check(str(exhaustion_record.get("treaty", "war")) == "peace", "war is forcibly ended on the turn exhaustion reaches 100")
	_check(int(exhaustion_record.get("truce_until", 0)) == 2 + Diplomacy.TRUCE_DURATION, "forced peace creates the standard four-turn truce")
	_check(int(exhaustion_record.get("war_exhaustion", -1)) == 0 and int(exhaustion_record.get("war_started_turn", -1)) == 0, "peace resets exhaustion and war-start fields through set_treaty")
	_check(exhaustion_result.get("forced_truces", []).size() == 1, "forced truce is returned to the caller for campaign notifications")
	_check(exhaustion_result.get("events", []).any(func(value: String) -> bool: return value.contains("принудительное перемирие")), "forced truce creates a Russian event-feed entry")
	var relationship_history: Array = exhaustion_record.get("relationship_history", [])
	_check(relationship_history.any(func(value: Dictionary) -> bool: return str(value.get("action", "")) == "peace_made"), "forced truce is recorded in diplomatic relationship history")
	var attacker: Dictionary = exhaustion_fixture["kingdoms"][0]
	_check(int(attacker.get("war_target_kingdom_id", -1)) == -99 and str(attacker.get("war_target_kind", "x")).is_empty(), "attacker's army target is cleared")
	var defender: Dictionary = exhaustion_fixture["kingdoms"][1]
	var defender_city: Dictionary = defender.get("cities", [])[0]
	_check((defender_city.get("siege_state", {}) as Dictionary).is_empty(), "siege state is cleared on the defender city")

	var duration_record := {"treaty": "war", "war_exhaustion": 0, "war_started_turn": 10}
	_check(not Diplomacy._should_force_truce(duration_record, 250), "war may continue through exactly 240 elapsed turns")
	_check(Diplomacy._should_force_truce(duration_record, 251), "war is forcibly ended after more than 240 elapsed turns")
	var autonomous_minimum_record := {"treaty": "war", "war_exhaustion": 100, "war_started_turn": 1, "war_initial_distance": 58}
	_check(not Diplomacy._should_force_truce(autonomous_minimum_record, 100, true), "autonomous war preserves its existing distance-based minimum duration")
	_check(Diplomacy._should_force_truce(autonomous_minimum_record, 187, true), "autonomous war is forced into truce once its minimum duration has passed")
	var autonomous_fixture := _make_war_fixture(90213, 1, 99)
	var autonomous_initial_record := Diplomacy.get_record(autonomous_fixture["relations"], 0, 1)
	autonomous_initial_record["war_initial_distance"] = 0
	Diplomacy.set_record(autonomous_fixture["relations"], 0, 1, autonomous_initial_record)
	var autonomous_result := _process_fixture(autonomous_fixture, 49, 90213, true)
	_check(str(Diplomacy.get_record(autonomous_fixture["relations"], 0, 1).get("treaty", "war")) == "peace", "autonomous war ends at exhaustion after its existing minimum duration")
	_check(autonomous_result.get("forced_truces", []).size() == 1, "autonomous forced truce is returned to the worker result")

	var player_kingdoms := KingdomAI.create_initial_kingdoms(90214)
	var player_relations := Diplomacy.create_initial_relations(player_kingdoms.size(), 90214, player_kingdoms)
	Diplomacy.set_treaty(player_relations, Diplomacy.PLAYER_ID, 0, "war", 1)
	var player_war_record := Diplomacy.get_record(player_relations, Diplomacy.PLAYER_ID, 0)
	player_war_record["war_started_turn"] = 1
	player_war_record["war_exhaustion"] = 95
	Diplomacy.set_record(player_relations, Diplomacy.PLAYER_ID, 0, player_war_record)
	var player_enemy: Dictionary = player_kingdoms[0]
	player_enemy["war_target_kingdom_id"] = Diplomacy.PLAYER_ID
	player_enemy["target_kingdom_id"] = Diplomacy.PLAYER_ID
	player_kingdoms[0] = player_enemy
	var player_offers: Array[Dictionary] = []
	var no_cells: Array[Vector2i] = []
	var player_result := Diplomacy.process_turn(player_relations, player_kingdoms, 2, 90214, 0.0, player_offers, no_cells, {}, no_cells, false)
	_check(str(Diplomacy.get_record(player_relations, Diplomacy.PLAYER_ID, 0).get("treaty", "war")) == "peace", "player-versus-AI war is also forcibly ended at exhaustion 100")
	_check(int(player_kingdoms[0].get("war_target_kingdom_id", 0)) == -99, "AI army stops targeting the player after forced peace")
	var campaign_state = CampaignStateScript.new()
	var player_cities: Array[Dictionary] = [{"id": 0, "siege_state": {"attacker_id": 0, "progress": 3}}]
	campaign_state.cities = player_cities
	campaign_state.active_city_id = -1
	campaign_state._apply_forced_truces_to_player_sieges(player_result.get("forced_truces", []))
	_check((campaign_state.cities[0].get("siege_state", {}) as Dictionary).is_empty(), "player city siege is cleared after the forced truce result is applied")
	campaign_state.free()

	var legacy_kingdoms := KingdomAI.create_initial_kingdoms(90211)
	var legacy_relations := Diplomacy.normalize_relations({
		"0:1": {"relation": -12, "treaty": "war", "war_exhaustion": 0, "last_change_turn": 4},
	}, legacy_kingdoms.size(), 90211, legacy_kingdoms)
	var normalized_before_tick := Diplomacy.get_record(legacy_relations, 0, 1)
	_check(int(normalized_before_tick.get("war_started_turn", -1)) == 0, "legacy war without a start field receives the safe sentinel")
	var legacy_fixture := {"kingdoms": legacy_kingdoms, "relations": legacy_relations}
	_process_fixture(legacy_fixture, 500, 90211)
	var legacy_after_tick := Diplomacy.get_record(legacy_relations, 0, 1)
	_check(str(legacy_after_tick.get("treaty", "peace")) == "war", "legacy war does not instantly expire from an old last-change date")
	_check(int(legacy_after_tick.get("war_started_turn", 0)) == 500, "legacy war duration begins at the first processing turn after load")

	var deterministic_a := _make_war_fixture(90212, 3, 98)
	var deterministic_b := _make_war_fixture(90212, 3, 98)
	var deterministic_result_a := _process_fixture(deterministic_a, 4, 90212)
	var deterministic_result_b := _process_fixture(deterministic_b, 4, 90212)
	_check(deterministic_a["relations"] == deterministic_b["relations"], "same seed and turn produce identical diplomatic records")
	_check(deterministic_result_a.get("events", []) == deterministic_result_b.get("events", []), "same seed and turn produce identical event feed")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures == 0:
		print("All %d forced truce checks passed." % _checks)
		quit(0)
	else:
		push_error("Forced truce tests failed: %d/%d checks." % [_failures, _checks])
		quit(1)
