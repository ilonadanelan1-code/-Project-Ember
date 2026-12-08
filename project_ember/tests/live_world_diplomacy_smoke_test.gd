extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

const TEST_SEEDS := [470046, 841207, 123456, 991827, 42]
const MAX_TEST_TURNS := 700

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


func _run() -> void:
	for world_seed in TEST_SEEDS:
		var result := _simulate_autonomous_world(world_seed, 401)
		_check(int(result.get("first_war_turn", -1)) > 0 and int(result.get("first_war_turn", 9999)) <= 120, "seed %d starts its first AI war by turn 120 (actual %d)" % [world_seed, int(result.get("first_war_turn", -1))])
		_check(not bool(result.get("multi_front_violation", true)), "seed %d keeps one active front per kingdom" % world_seed)
		_check(int(result.get("max_active_wars", 999)) <= 4, "seed %d prevents uncontrolled multi-front wars (max %d)" % [world_seed, int(result.get("max_active_wars", 999))])
		print("LIVE_DIPLOMACY seed=%d first_war=%d max_active_wars=%d" % [world_seed, int(result.get("first_war_turn", -1)), int(result.get("max_active_wars", 0))])

	# A longer validation checks that a real conflict eventually resolves and
	# cannot end before its distance-based minimum duration.
	var peace_result := _simulate_autonomous_world(TEST_SEEDS[0], 700)
	_check(int(peace_result.get("resolved_wars", 0)) > 0, "an autonomous war eventually resolves through diplomacy")
	_check(int(peace_result.get("war_order_cleanup_checks", 0)) > 0, "resolved autonomous wars exercised saved army-order cleanup")
	_check(not bool(peace_result.get("war_order_cleanup_violation", true)), "automatic AI-AI peace clears both sides' saved army orders and route caches")
	_check(not bool(peace_result.get("early_peace_violation", true)), "no autonomous war settles before its distance-based minimum duration")
	_check(not bool(peace_result.get("early_rewar_violation", true)), "autonomous rivals respect the post-peace truce before declaring again")
	_check(_test_truce_gate(), "an active casus belli cannot bypass an AI-AI truce, then war can resume after expiry")

	# The new broad rivalry rules are explicitly opt-in. The normal campaign
	# must preserve its existing local-border rules.
	var normal_kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(TEST_SEEDS[0])
	var normal_relations: Dictionary = DiplomacyCatalogScript.create_initial_relations(normal_kingdoms.size(), TEST_SEEDS[0], normal_kingdoms, {})
	var empty_cells: Array[Vector2i] = []
	var empty_offers: Array[Dictionary] = []
	for turn in range(1, 121):
		DiplomacyCatalogScript.process_turn(normal_relations, normal_kingdoms, turn, TEST_SEEDS[0], 0.0, empty_offers, empty_cells, {}, empty_cells, false)
	var legacy_wars := 0
	for first_id in range(normal_kingdoms.size()):
		for second_id in range(first_id + 1, normal_kingdoms.size()):
			if str(DiplomacyCatalogScript.get_record(normal_relations, first_id, second_id).get("treaty", "peace")) == "war":
				legacy_wars += 1
	_check(legacy_wars == 0, "regular campaign diplomacy does not inherit Live World global rivalry rules")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("Live World diplomacy tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All Live World diplomacy smoke tests passed. Checks: %d." % _checks)
		quit(0)


func _simulate_autonomous_world(world_seed: int, max_turns: int) -> Dictionary:
	var kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(world_seed)
	var relations: Dictionary = DiplomacyCatalogScript.create_initial_relations(kingdoms.size(), world_seed, kingdoms, {})
	var no_player_cells: Array[Vector2i] = []
	var no_offers: Array[Dictionary] = []
	var active_wars: Dictionary = {}
	var first_war_turn := -1
	var resolved_wars := 0
	var max_active_wars := 0
	var multi_front_violation := false
	var early_peace_violation := false
	var early_rewar_violation := false
	var war_order_cleanup_violation := false
	var war_order_cleanup_checks := 0
	var truce_until_by_pair: Dictionary = {}

	for turn in range(1, max_turns + 1):
		# Keep a representative saved army order on each side while the war is
		# active. The real diplomacy turn must clear it when peace is declared.
		for first_id in range(kingdoms.size()):
			for second_id in range(first_id + 1, kingdoms.size()):
				var existing_record: Dictionary = DiplomacyCatalogScript.get_record(relations, first_id, second_id)
				if str(existing_record.get("treaty", "peace")) != "war":
					continue
				_set_test_war_order(kingdoms, first_id, second_id)
				_set_test_war_order(kingdoms, second_id, first_id)
		DiplomacyCatalogScript.process_turn(
			relations, kingdoms, turn, world_seed, 0.0, no_offers,
			no_player_cells, {}, no_player_cells, true
		)
		var wars_per_kingdom: Dictionary = {}
		var current_war_count := 0
		for first_id in range(kingdoms.size()):
			for second_id in range(first_id + 1, kingdoms.size()):
				var pair_key := "%d:%d" % [first_id, second_id]
				var record: Dictionary = DiplomacyCatalogScript.get_record(relations, first_id, second_id)
				if str(record.get("treaty", "peace")) == "war":
					if truce_until_by_pair.has(pair_key) and turn < int(truce_until_by_pair[pair_key]):
						early_rewar_violation = true
					current_war_count += 1
					wars_per_kingdom[first_id] = int(wars_per_kingdom.get(first_id, 0)) + 1
					wars_per_kingdom[second_id] = int(wars_per_kingdom.get(second_id, 0)) + 1
					if not active_wars.has(pair_key):
						var started := int(record.get("war_started_turn", turn))
						active_wars[pair_key] = {"started": started, "distance": int(record.get("war_initial_distance", 0))}
						if first_war_turn < 0:
							first_war_turn = started
				else:
					if active_wars.has(pair_key):
						war_order_cleanup_checks += 1
						if not _test_war_order_is_cleared(kingdoms[first_id]) or not _test_war_order_is_cleared(kingdoms[second_id]):
							war_order_cleanup_violation = true
						var previous: Dictionary = active_wars[pair_key]
						var age := turn - int(previous.get("started", turn))
						var required_age := _minimum_war_duration(int(previous.get("distance", 0)))
						if age < required_age:
							early_peace_violation = true
						resolved_wars += 1
						truce_until_by_pair[pair_key] = int(record.get("truce_until", 0))
						active_wars.erase(pair_key)
				if truce_until_by_pair.has(pair_key) and turn >= int(truce_until_by_pair[pair_key]):
					truce_until_by_pair.erase(pair_key)
		max_active_wars = maxi(max_active_wars, current_war_count)
		for kingdom_id in wars_per_kingdom:
			if int(wars_per_kingdom[kingdom_id]) > 1:
				multi_front_violation = true
	return {
		"first_war_turn": first_war_turn,
		"resolved_wars": resolved_wars,
		"max_active_wars": max_active_wars,
		"multi_front_violation": multi_front_violation,
		"early_peace_violation": early_peace_violation,
		"early_rewar_violation": early_rewar_violation,
		"war_order_cleanup_violation": war_order_cleanup_violation,
		"war_order_cleanup_checks": war_order_cleanup_checks,
	}


func _set_test_war_order(kingdoms: Array[Dictionary], attacker_id: int, target_id: int) -> void:
	var kingdom: Dictionary = kingdoms[attacker_id]
	kingdom["war_target_kingdom_id"] = target_id
	kingdom["war_target_kind"] = "army"
	kingdom["war_target_city_index"] = -1
	kingdom["war_target_key"] = "%d:army" % target_id
	kingdom["war_movement_status"] = "marching"
	kingdom["army_route_target_key"] = "%d:army" % target_id
	kingdom["army_route_detour_active"] = true
	kingdom["army_route_path"] = ["stale-route"]
	kingdom["army_route_path_target_cell"] = [7, 9]
	kingdom["target_kingdom_id"] = target_id
	kingdoms[attacker_id] = kingdom


func _test_war_order_is_cleared(kingdom: Dictionary) -> bool:
	return (
		int(kingdom.get("war_target_kingdom_id", -99)) == -99
		and str(kingdom.get("war_target_kind", "")).is_empty()
		and str(kingdom.get("war_target_key", "")).is_empty()
		and str(kingdom.get("army_route_target_key", "")).is_empty()
		and not bool(kingdom.get("army_route_detour_active", false))
		and (kingdom.get("army_route_path", []) as Array).is_empty()
		and (kingdom.get("army_route_path_target_cell", []) as Array).is_empty()
		and int(kingdom.get("target_kingdom_id", -99)) == -99
	)


func _test_truce_gate() -> bool:
	var kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(TEST_SEEDS[0])
	var relations: Dictionary = DiplomacyCatalogScript.create_initial_relations(kingdoms.size(), TEST_SEEDS[0], kingdoms, {})
	var record := DiplomacyCatalogScript.get_record(relations, 0, 1)
	record["relation"] = -100
	record["truce_until"] = 20
	DiplomacyCatalogScript.set_record(relations, 0, 1, record)
	var empty_cells: Array[Vector2i] = []
	var empty_offers: Array[Dictionary] = []
	for turn in range(1, 22):
		DiplomacyCatalogScript.process_turn(relations, kingdoms, turn, TEST_SEEDS[0], 0.0, empty_offers, empty_cells, {}, empty_cells, true)
		var current := DiplomacyCatalogScript.get_record(relations, 0, 1)
		if turn < 20 and str(current.get("treaty", "peace")) == "war":
			return false
	return str(DiplomacyCatalogScript.get_record(relations, 0, 1).get("treaty", "peace")) == "war"


func _minimum_war_duration(initial_distance: int) -> int:
	return clampi(
		initial_distance * DiplomacyCatalogScript.AUTONOMOUS_WAR_MIN_DISTANCE_MULTIPLIER + 12,
		DiplomacyCatalogScript.AUTONOMOUS_WAR_MIN_DURATION_MIN,
		DiplomacyCatalogScript.AUTONOMOUS_WAR_MIN_DURATION_MAX
	)
