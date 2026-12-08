extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")

const TEST_SEED := 8675309
const TEST_TURNS := 100
const SNAPSHOT_PROPERTIES: Array[String] = [
	"world_seed", "world_generation_version", "turn_number", "kingdoms",
	"diplomacy_relations", "neutral_locations", "cities", "outposts", "trade_routes",
	"player_armies", "selected_player_army_id", "player_units", "hero_roster", "active_hero_id",
	"player_hero", "city_food", "city_gold", "city_production_bank", "campaign_statistics",
	"pending_diplomacy_offers", "world_event_director_state", "world_events_resolved",
	"last_world_event_text", "last_diplomacy_events", "last_kingdom_events",
	"campaign_winner_id", "campaign_lost", "arcane_victory_progress", "explored_cells",
]

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _simulate_and_capture(seed_value: int) -> Dictionary:
	var state := CampaignStateScript.new()
	state.world_size_id = "large"
	state.difficulty_id = "standard"
	state.new_campaign(false, seed_value)
	# new_campaign(false) already protects user:// saves; keep the test explicit.
	state._prevent_save_overwrite = true
	for turn_index in range(TEST_TURNS):
		if state.is_campaign_finished():
			break
		state.advance_campaign_turn()
	var snapshot: Dictionary = {}
	for property_name in SNAPSHOT_PROPERTIES:
		var property_value: Variant = state.get(property_name)
		if property_value is Array or property_value is Dictionary:
			snapshot[property_name] = property_value.duplicate(true)
		else:
			snapshot[property_name] = property_value
	snapshot["completed_turns"] = int(state.turn_number) - 1
	state.free()
	return snapshot


func _run() -> void:
	var first_run := _simulate_and_capture(TEST_SEED)
	var second_run := _simulate_and_capture(TEST_SEED)
	_check(int(first_run.get("completed_turns", -1)) == TEST_TURNS, "first simulation advances exactly 100 turns")
	_check(int(second_run.get("completed_turns", -1)) == TEST_TURNS, "second simulation advances exactly 100 turns")
	_check(first_run == second_run, "same seed and initial state produce identical 100-turn campaign results")
	if _failures > 0:
		printerr("Campaign determinism smoke tests failed: %d" % _failures)
		quit(1)
	else:
		print("All campaign determinism smoke tests passed.")
		quit(0)
