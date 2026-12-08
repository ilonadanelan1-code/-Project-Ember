extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")

const TEST_SEED := 480047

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
	var offsets: Array[Vector2i] = [
		Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, -1),
		Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1),
	]
	for offset in offsets:
		var candidate: Vector2i = state.player_cell + offset
		if not WorldGeneratorScript.is_inside_world(candidate):
			continue
		if WorldGeneratorScript.terrain_at(candidate, state.world_seed, state.world_generation_version) == "water":
			continue
		if candidate == state.city_cell:
			continue
		return candidate
	return Vector2i(9999, 9999)


func _find_other_land_cell(state: Node, excluded_cell: Vector2i) -> Vector2i:
	for radius in range(2, 20):
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var candidate := Vector2i(q, r)
				if WorldGeneratorScript.hex_distance(Vector2i.ZERO, candidate) != radius:
					continue
				if candidate == excluded_cell or candidate == state.city_cell or candidate == state.player_cell:
					continue
				if not WorldGeneratorScript.is_inside_world(candidate):
					continue
				if WorldGeneratorScript.terrain_at(candidate, state.world_seed, state.world_generation_version) == "water":
					continue
				return candidate
	return Vector2i(9999, 9999)


func _set_test_city_order(kingdoms: Array[Dictionary], attacker_id: int, target_city_index: int, target_cell: Vector2i) -> void:
	var attacker: Dictionary = kingdoms[attacker_id]
	var target_key := "1:city:%d" % target_city_index
	attacker["war_target_kingdom_id"] = 1
	attacker["war_target_kind"] = "city"
	attacker["war_target_city_index"] = target_city_index
	attacker["war_target_cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	attacker["war_target_key"] = target_key
	attacker["army_route_target_key"] = target_key
	attacker["army_route_detour_active"] = true
	attacker["army_route_path"] = ["old-route"]
	attacker["army_route_path_target_cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	attacker["target_kingdom_id"] = 1
	kingdoms[attacker_id] = attacker


func _run() -> void:
	var state := CampaignStateScript.new()
	state.new_campaign(false, TEST_SEED)
	state.battle_in_progress = true
	var first_cell := _find_adjacent_land_cell(state)
	var second_cell := _find_other_land_cell(state, first_cell)
	_check(WorldGeneratorScript.is_inside_world(first_cell), "integration fixture finds an adjacent land city")
	_check(WorldGeneratorScript.is_inside_world(second_cell), "integration fixture finds a second surviving land city")
	if not WorldGeneratorScript.is_inside_world(first_cell) or not WorldGeneratorScript.is_inside_world(second_cell):
		state.free()
		quit(1)
		return

	var defender: Dictionary = state.kingdoms[1]
	defender["army"] = []
	defender["cities"] = [
		{
			"id": 0, "name": "Тестовый захваченный город",
			"cell": WorldGeneratorScript.cell_to_array(first_cell),
			"population": 4, "food": 8, "gold": 20, "production_bank": 0,
			"buildings": [], "build_queue": [], "building_levels": {},
			"province_improvements": [], "garrison": [], "siege_state": {},
		},
		{
			"id": 1, "name": "Тестовый оставшийся город",
			"cell": WorldGeneratorScript.cell_to_array(second_cell),
			"population": 3, "food": 7, "gold": 15, "production_bank": 0,
			"buildings": [], "build_queue": [], "building_levels": {},
			"province_improvements": [], "garrison": [], "siege_state": {},
		},
	]
	state.kingdoms[1] = defender
	_set_test_city_order(state.kingdoms, 0, 0, first_cell)
	_set_test_city_order(state.kingdoms, 2, 1, second_cell)
	var shifted_retry_kingdom: Dictionary = state.kingdoms[2]
	shifted_retry_kingdom["siege_retry_target_key"] = "1:1"
	shifted_retry_kingdom["siege_retry_after_turn"] = 18
	state.kingdoms[2] = shifted_retry_kingdom
	var removed_retry_kingdom: Dictionary = state.kingdoms[3]
	removed_retry_kingdom["siege_retry_target_key"] = "1:0"
	removed_retry_kingdom["siege_retry_after_turn"] = 21
	state.kingdoms[3] = removed_retry_kingdom
	var captured := state.capture_kingdom_city(1, 0)

	_check(captured, "CampaignState.capture_kingdom_city accepts the adjacent unguarded AI city")
	_check(state.cities.size() == 2, "captured city is added to the player's settlement list")
	_check(state.kingdoms[1].get("cities", []).size() == 1, "captured city is removed from the former AI owner")
	_check(int(state.kingdoms[1]["cities"][0].get("id", -1)) == 0, "surviving AI city ID is compacted")
	_check(int(state.kingdoms[0].get("war_target_kingdom_id", -99)) == -99, "AI order targeting the captured city is cleared")
	_check(int(state.kingdoms[2].get("war_target_city_index", -1)) == 0, "another AI's order follows the surviving city after compaction")
	_check(WorldGeneratorScript.array_to_cell(state.kingdoms[2].get("war_target_cell", [])) == second_cell, "remapped AI order retains the surviving city's cell")
	_check((state.kingdoms[2].get("army_route_path", []) as Array).is_empty(), "remapped AI route cache is discarded")
	_check(str(state.kingdoms[2].get("war_target_key", "")) == "1:city:0", "remapped AI order receives the canonical key")
	_check(str(state.kingdoms[2].get("siege_retry_target_key", "")) == "1:0", "retry cooldown follows the same surviving city after its index shifts")
	_check(int(state.kingdoms[2].get("siege_retry_after_turn", 0)) == 18, "retry cooldown duration is preserved after city index remapping")
	_check(str(state.kingdoms[3].get("siege_retry_target_key", "")) == "", "retry cooldown for the captured city is discarded")
	_check(int(state.kingdoms[3].get("siege_retry_after_turn", -1)) == 0, "removed retry target also clears its stale cooldown turn")
	_check(CampaignStateScript.SAVE_VERSION == 1, "capture integration does not change campaign save version")
	state.free()

	# Capturing the last city eliminates the realm and must clear both detailed
	# war orders and any leftover strategic-only target pointers.
	var elimination_state := CampaignStateScript.new()
	elimination_state.new_campaign(false, TEST_SEED + 1)
	elimination_state.battle_in_progress = true
	var eliminated_city_cell := _find_adjacent_land_cell(elimination_state)
	var eliminated_kingdom: Dictionary = elimination_state.kingdoms[1]
	eliminated_kingdom["army"] = []
	eliminated_kingdom["cities"] = [{
		"id": 0, "name": "Последний город", "cell": WorldGeneratorScript.cell_to_array(eliminated_city_cell),
		"population": 3, "food": 6, "gold": 10, "production_bank": 0,
		"buildings": [], "build_queue": [], "building_levels": {},
		"province_improvements": [], "garrison": [], "siege_state": {},
	}]
	elimination_state.kingdoms[1] = eliminated_kingdom
	_set_test_city_order(elimination_state.kingdoms, 0, 0, eliminated_city_cell)
	_set_test_city_order(elimination_state.kingdoms, 2, 0, eliminated_city_cell)
	var stale_pointer_kingdom: Dictionary = elimination_state.kingdoms[3]
	stale_pointer_kingdom["target_kingdom_id"] = 1
	elimination_state.kingdoms[3] = stale_pointer_kingdom
	var eliminated := elimination_state.capture_kingdom_city(1, 0)
	_check(eliminated, "capturing the final AI city succeeds through CampaignState")
	_check(not bool(elimination_state.kingdoms[1].get("alive", true)), "capturing the final city marks its former realm eliminated")
	_check(int(elimination_state.kingdoms[0].get("war_target_kingdom_id", -99)) == -99, "elimination clears city orders targeting the former realm")
	_check(int(elimination_state.kingdoms[2].get("war_target_kingdom_id", -99)) == -99, "elimination clears army orders targeting the former realm")
	_check(int(elimination_state.kingdoms[3].get("target_kingdom_id", -99)) == -99, "elimination clears strategic-only references to the former realm")
	elimination_state.free()

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("Campaign city capture war-order remap failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All Campaign city capture war-order remap checks passed: %d checks." % _checks)
		quit(0)
