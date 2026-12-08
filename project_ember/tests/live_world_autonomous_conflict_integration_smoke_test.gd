extends Node

const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const StrategicAIScript = preload("res://scripts/strategic_ai_planner.gd")

const TEST_SEED := 470046
const MAX_TURNS := 120

var _checks: int = 0
var _failures: int = 0
var _first_war_turn: int = -1
var _maximum_active_wars: int = 0
var _war_target_checks: int = 0
var _battle_reports_seen: int = 0
var _city_captures_seen: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _is_city_capture_event(value: Variant) -> bool:
	var event_text := str(value).to_lower()
	return event_text.contains("захватил") and event_text.contains("город")


func _run() -> void:
	CampaignState.world_size_id = "standard"
	CampaignState.difficulty_id = "standard"
	CampaignState.new_campaign(false, TEST_SEED)
	CampaignState.live_world_observer_mode = true
	var observer := LiveWorldSimulatorScript.create_observer_kingdom(CampaignState)
	LiveWorldSimulatorScript.initialize_diplomacy(CampaignState, observer)
	_check(LiveWorldSimulatorScript.build_combined_kingdoms(CampaignState, observer).size() == 10, "integration starts with all nine AI kingdoms and the autonomous observer realm")

	var last_result: Dictionary = {}
	for _step in range(MAX_TURNS):
		last_result = LiveWorldSimulatorScript.advance_turn(CampaignState, observer)
		if not bool(last_result.get("success", false)):
			_check(false, "Live World completes every autonomous turn")
			break
		observer = last_result.get("observer_kingdom", {}).duplicate(true)
		var battles_value: Variant = last_result.get("battles", [])
		if battles_value is Array:
			_battle_reports_seen += battles_value.size()
		var events_value: Variant = last_result.get("events", [])
		if events_value is Array:
			for event_value in events_value:
				if _is_city_capture_event(event_value):
					_city_captures_seen += 1
		var kingdoms := LiveWorldSimulatorScript.build_combined_kingdoms(CampaignState, observer)
		var relations_value: Variant = CampaignState.get("diplomacy_relations")
		var relations: Dictionary = relations_value if relations_value is Dictionary else {}
		var wars_per_kingdom: Dictionary = {}
		var active_wars := 0
		for first_id in range(kingdoms.size()):
			for second_id in range(first_id + 1, kingdoms.size()):
				var record := DiplomacyCatalogScript.get_record(relations, first_id, second_id)
				if str(record.get("treaty", "peace")) != "war":
					continue
				active_wars += 1
				wars_per_kingdom[first_id] = int(wars_per_kingdom.get(first_id, 0)) + 1
				wars_per_kingdom[second_id] = int(wars_per_kingdom.get(second_id, 0)) + 1
				var first_plan := StrategicAIScript.select_war_target(kingdoms[first_id], kingdoms, relations, Vector2i(9999, 9999), [])
				var second_plan := StrategicAIScript.select_war_target(kingdoms[second_id], kingdoms, relations, Vector2i(9999, 9999), [])
				if bool(first_plan.get("war_active", false)) and int(first_plan.get("kingdom_id", -99)) == second_id:
					_war_target_checks += 1
				if bool(second_plan.get("war_active", false)) and int(second_plan.get("kingdom_id", -99)) == first_id:
					_war_target_checks += 1
				if _first_war_turn < 0:
					_first_war_turn = int(record.get("war_started_turn", CampaignState.turn_number))
		_maximum_active_wars = maxi(_maximum_active_wars, active_wars)
		for kingdom_id in wars_per_kingdom:
			_check(int(wars_per_kingdom[kingdom_id]) <= 1, "kingdom %d never opens more than one simultaneous war front" % kingdom_id)

	_check(_first_war_turn > 0 and _first_war_turn <= 120, "actual ten-realm Live World starts an AI war by turn 120 (actual %d)" % _first_war_turn)
	_check(_war_target_checks >= 2, "both sides of an actual Live World war receive the correct enemy target")
	_check(_maximum_active_wars <= 4, "actual Live World keeps total simultaneous wars bounded (maximum %d)" % _maximum_active_wars)
	_check(CampaignState.turn_number == MAX_TURNS + 1, "the full observer simulation reaches the requested 120-turn test horizon without losing a realm record")
	_check(last_result.get("battles", []) is Array, "Live World continues returning structured tactical-viewer battle data")
	print("LIVE_WORLD_STAGE_A seed=%d turns=%d first_war=%d max_wars=%d target_checks=%d battle_reports=%d city_captures=%d" % [TEST_SEED, MAX_TURNS, _first_war_turn, _maximum_active_wars, _war_target_checks, _battle_reports_seen, _city_captures_seen])

	CampaignState.live_world_observer_mode = false
	if _failures > 0:
		printerr("Live World autonomous conflict integration failed: %d / %d" % [_failures, _checks])
		get_tree().quit(1)
	else:
		print("All Live World autonomous conflict integration smoke tests passed. Checks: %d." % _checks)
		get_tree().quit(0)
