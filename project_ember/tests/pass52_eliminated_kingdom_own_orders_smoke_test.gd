extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const CampaignState = preload("res://scripts/campaign_state.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")

const TEST_SEED := 520052
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("TEST FAILED: " + label)

func _arm_order(record: Dictionary) -> Dictionary:
	record["war_target_kingdom_id"] = 2
	record["war_target_kind"] = "city"
	record["war_target_city_index"] = 0
	record["war_target_cell"] = [3, 0]
	record["war_target_key"] = "2:city:0"
	record["war_target_lock_until_turn"] = 99
	record["target_kingdom_id"] = 3
	record["war_movement_status"] = "marching"
	record["war_stall_count"] = 4
	record["war_movement_reason"] = "test"
	record["war_last_move_turn"] = 77
	record["army_route_target_key"] = "2:city:0"
	record["army_route_detour_active"] = true
	record["army_route_path"] = [101, 102]
	record["army_route_path_target_cell"] = [3, 0]
	record["siege_retry_target_key"] = "2:0"
	record["siege_retry_after_turn"] = 100
	record["neutral_target_id"] = "loc_test"
	record["pending_player_siege"] = {"city_index": 0, "turn": 8, "cell": [3, 0]}
	return record

func _check_orders_cleared(record: Dictionary, prefix: String) -> void:
	_check(int(record.get("war_target_kingdom_id", -1)) == -99, prefix + ": war target kingdom cleared")
	_check(str(record.get("war_target_kind", "x")).is_empty(), prefix + ": war target kind cleared")
	_check(int(record.get("war_target_city_index", -2)) == -1, prefix + ": war target city index cleared")
	_check((record.get("war_target_cell", []) as Array).is_empty(), prefix + ": war target cell cleared")
	_check(str(record.get("war_target_key", "x")).is_empty(), prefix + ": war target key cleared")
	_check(int(record.get("target_kingdom_id", 0)) == -99, prefix + ": independent strategic target cleared")
	_check(str(record.get("neutral_target_id", "x")).is_empty(), prefix + ": neutral target cleared")
	_check(str(record.get("army_route_target_key", "x")).is_empty(), prefix + ": route target cleared")
	_check(not bool(record.get("army_route_detour_active", true)), prefix + ": route detour flag cleared")
	_check((record.get("army_route_path", []) as Array).is_empty(), prefix + ": cached route cleared")
	_check((record.get("army_route_path_target_cell", []) as Array).is_empty(), prefix + ": cached route endpoint cleared")
	_check(int(record.get("war_target_lock_until_turn", -1)) == 0, prefix + ": war target lock cleared")
	_check(str(record.get("war_movement_status", "x")) == "idle", prefix + ": movement status reset")
	_check(int(record.get("war_stall_count", -1)) == 0, prefix + ": movement stall counter reset")
	_check(str(record.get("war_movement_reason", "x")).is_empty(), prefix + ": movement reason cleared")
	_check(int(record.get("war_last_move_turn", -1)) == 0, prefix + ": last army move turn cleared")
	_check(str(record.get("siege_retry_target_key", "x")).is_empty(), prefix + ": siege retry target cleared")
	_check(int(record.get("siege_retry_after_turn", -1)) == 0, prefix + ": siege retry cooldown cleared")
	_check(not record.has("pending_player_siege"), prefix + ": pending player siege cleared")

func _make_last_city(cell: Vector2i) -> Dictionary:
	return {
		"id": 0, "name": "Последний город", "cell": World.cell_to_array(cell),
		"population": 3, "food": 6, "gold": 10, "production_bank": 0,
		"buildings": [], "build_queue": [], "building_levels": {},
		"province_improvements": [], "garrison": [], "siege_state": {},
	}

func _find_land_cell() -> Vector2i:
	for q in range(-10, 11):
		for r in range(-10, 11):
			var cell := Vector2i(q, r)
			if World.is_inside_world(cell) and World.terrain_at(cell, TEST_SEED, World.WORLD_GENERATION_VERSION) != "water":
				return cell
	return Vector2i(9999, 9999)

func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED, "standard")
	var doomed: Dictionary = kingdoms[1]
	doomed["cities"] = [_make_last_city(_find_land_cell())]
	doomed["army"] = []
	doomed = _arm_order(doomed)
	kingdoms[1] = doomed
	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	var survivors: Array[Dictionary] = [{"role": "melee", "health": 100.0, "experience": 0}]
	KingdomAI._capture_city_for_kingdom(kingdoms, 0, 1, 0, [], survivors, 10, relations)
	_check(not bool(kingdoms[1].get("alive", true)), "AI city capture eliminates target realm")
	_check_orders_cleared(kingdoms[1], "AI capture path")

	var state = CampaignState.new()
	state.new_campaign(false, TEST_SEED + 1)
	state.battle_in_progress = true
	var campaign_cell := Vector2i(9999, 9999)
	for offset in World.neighbors():
		var candidate: Vector2i = state.player_cell + offset
		if World.is_inside_world(candidate) and World.terrain_at(candidate, state.world_seed, state.world_generation_version) != "water":
			campaign_cell = candidate
			break
	var campaign_doomed: Dictionary = state.kingdoms[1]
	campaign_doomed["cities"] = [_make_last_city(campaign_cell)]
	campaign_doomed["army"] = []
	campaign_doomed = _arm_order(campaign_doomed)
	state.kingdoms[1] = campaign_doomed
	var captured: bool = state.capture_kingdom_city(1, 0)
	_check(captured and not bool(state.kingdoms[1].get("alive", true)), "CampaignState capture eliminates target realm")
	_check_orders_cleared(state.kingdoms[1], "CampaignState capture path")
	state.free()

	var cityless_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED + 2, "standard")
	var cityless: Dictionary = cityless_kingdoms[1]
	cityless["cities"] = []
	cityless["army"] = []
	cityless = _arm_order(cityless)
	cityless_kingdoms[1] = cityless
	var empty_relations := Diplomacy.create_initial_relations(cityless_kingdoms.size(), TEST_SEED + 2, cityless_kingdoms, {})
	KingdomAI.process_turns(cityless_kingdoms, 2, Vector2i(9999, 9999), [], TEST_SEED + 2, World.WORLD_GENERATION_VERSION, [], empty_relations, [])
	_check(not bool(cityless_kingdoms[1].get("alive", true)), "cityless realm is eliminated during turn processing")
	_check_orders_cleared(cityless_kingdoms[1], "cityless turn cleanup path")

	var saved_dead_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED + 3, "standard")
	var saved_dead: Dictionary = saved_dead_kingdoms[1]
	saved_dead["alive"] = false
	saved_dead = _arm_order(saved_dead)
	saved_dead_kingdoms[1] = saved_dead
	var saved_relations := Diplomacy.create_initial_relations(saved_dead_kingdoms.size(), TEST_SEED + 3, saved_dead_kingdoms, {})
	var empty_city_remaps: Array[Dictionary] = []
	for index in range(saved_dead_kingdoms.size()):
		empty_city_remaps.append({})
	var empty_player_cities: Array[Dictionary] = []
	KingdomAI.normalize_loaded_kingdom_references(saved_dead_kingdoms, Vector2i(9999, 9999), empty_player_cities, {}, empty_city_remaps, saved_relations, [])
	_check_orders_cleared(saved_dead_kingdoms[1], "legacy dead-save normalization path")

	print("Pass52 eliminated realm own war-order checks: %d PASS / %d FAIL" % [checks - failures, failures])
	quit(0 if failures == 0 else 1)
