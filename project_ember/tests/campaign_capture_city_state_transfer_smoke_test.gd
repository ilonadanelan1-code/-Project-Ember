extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

const TEST_SEED := 550055
const INVALID_CELL := Vector2i(9999, 9999)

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
		if not WorldGeneratorScript.is_inside_world(candidate):
			continue
		if WorldGeneratorScript.terrain_at(candidate, state.world_seed, state.world_generation_version) == "water":
			continue
		if candidate == state.city_cell:
			continue
		return candidate
	return INVALID_CELL


func _run() -> void:
	var state := CampaignStateScript.new()
	state.new_campaign(false, TEST_SEED)
	state.battle_in_progress = true
	var target_cell := _find_adjacent_land_cell(state)
	_check(WorldGeneratorScript.is_inside_world(target_cell), "fixture finds a valid adjacent AI city cell")
	if not WorldGeneratorScript.is_inside_world(target_cell):
		state.free()
		quit(1)
		return

	var defender: Dictionary = state.kingdoms[1].duplicate(true)
	var defender_cities: Array = defender.get("cities", []).duplicate(true)
	var captured_city: Dictionary = defender_cities[0].duplicate(true)
	captured_city["cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	captured_city["garrison"] = []
	captured_city["loyalty"] = 27
	captured_city["event_growth_progress"] = 0.65
	captured_city["event_loyalty_progress"] = -0.55
	captured_city["active_random_events"] = [{
		"id": "harvest_blessing",
		"remaining_turns": 2,
		"strength": 0.4,
	}]
	captured_city["siege_state"] = {"attacker_id": 0, "progress": 50.0}
	defender_cities[0] = captured_city
	defender["cities"] = defender_cities
	defender["army"] = []
	state.kingdoms[1] = defender

	var captured := state.capture_kingdom_city(1, 0)
	_check(captured, "player captures an unguarded adjacent AI city")
	if not captured or state.cities.is_empty():
		state.free()
		quit(1)
		return

	var transferred: Dictionary = state.cities.back()
	_check(int(transferred.get("loyalty", -1)) == 27, "captured city preserves its loyalty value")
	_check(is_equal_approx(float(transferred.get("event_growth_progress", -9.0)), 0.65), "captured city preserves pending random-event growth progress")
	_check(is_equal_approx(float(transferred.get("event_loyalty_progress", -9.0)), -0.55), "captured city preserves pending random-event loyalty progress")
	_check(transferred.get("active_random_events", []) == captured_city.get("active_random_events", []), "captured city preserves active random events and their remaining state")
	_check((transferred.get("siege_state", {}) as Dictionary).is_empty(), "captured city does not inherit the former owner's siege state")
	_check((transferred.get("garrison", []) as Array).is_empty(), "captured city does not restore a defeated garrison")
	_check(int(transferred.get("id", -1)) == state.cities.size() - 1, "transferred city receives the new owner's contiguous city ID")
	_check(CampaignStateScript.SAVE_VERSION == 1, "city state transfer does not change campaign save format")

	state.free()
	if _failures > 0:
		printerr("Campaign city capture state transfer failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("Campaign city capture state transfer passed: %d checks." % _checks)
		quit(0)
