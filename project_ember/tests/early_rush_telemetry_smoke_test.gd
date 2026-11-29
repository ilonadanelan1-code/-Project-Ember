extends SceneTree

const EarlyRushTelemetry = preload("res://scripts/early_rush_telemetry.gd")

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


func _run() -> void:
	var test_log := "user://early_rush_telemetry_smoke.log"
	var test_state := "user://early_rush_telemetry_smoke_state.json"
	EarlyRushTelemetry.set_test_paths(test_log, test_state)
	ProjectSettings.set_setting("ember_debug/early_rush_logging", false)
	_check(not EarlyRushTelemetry.record_event("disabled_probe", {"world_seed": 1}), "early-rush logging is disabled by default")
	ProjectSettings.set_setting("ember_debug/early_rush_logging", true)
	var campaign := {
		"world_seed": 314159,
		"world_size_id": "standard",
		"difficulty_id": "standard",
		"turn": 1,
		"player_field_army_units": 6,
		"player_gold_total": 120,
		"player_capital_gold": 80,
	}
	_check(EarlyRushTelemetry.start_campaign(campaign), "debug flag starts an EARLY_RUSH campaign log")
	var field_start := campaign.duplicate(true)
	field_start["turn"] = 5
	field_start["target_type"] = "kingdom"
	field_start["enemy_field_army_units"] = 7
	field_start["hex_distance"] = 1
	_check(EarlyRushTelemetry.record_event("field_battle_started", field_start), "real field-battle encounter is appended")
	var field_result := field_start.duplicate(true)
	field_result["victory"] = false
	field_result["player_losses_this_battle"] = 2
	_check(EarlyRushTelemetry.record_event("battle_resolved", field_result), "field-battle result is appended")
	var siege_start := campaign.duplicate(true)
	siege_start["turn"] = 8
	siege_start["target_type"] = "city"
	siege_start["enemy_garrison_units"] = 3
	_check(EarlyRushTelemetry.record_event("siege_started", siege_start), "siege start is appended")
	var siege_result := siege_start.duplicate(true)
	siege_result["turn"] = 9
	siege_result["player_losses_this_battle"] = 1
	siege_result["victory"] = true
	_check(EarlyRushTelemetry.record_event("battle_resolved", siege_result), "siege casualties are appended")
	var capture := siege_start.duplicate(true)
	capture["turn"] = 9
	capture["player_cumulative_unit_losses"] = 3
	capture["city_name"] = "Test City"
	capture["city_is_capital"] = false
	_check(EarlyRushTelemetry.record_event("city_captured", capture), "first city capture is appended")
	var file := FileAccess.open(test_log, FileAccess.READ)
	var lines: PackedStringArray = file.get_as_text().strip_edges().split("\n", false)
	file.close()
	var final_event: Dictionary = {}
	var event_count := 0
	for line in lines:
		if not line.begins_with("EARLY_RUSH|"):
			continue
		var parsed: Variant = JSON.parse_string(line.substr("EARLY_RUSH|".length()))
		if parsed is Dictionary:
			event_count += 1
			if str(parsed.get("event", "")) == "city_captured":
				final_event = parsed
	_check(event_count == 6, "log contains campaign start, field battle, battle result, siege and capture events")
	_check(int(final_event.get("first_field_battle_turn", -1)) == 5, "log retains the first field-battle turn")
	_check(int(final_event.get("first_field_army_defeat_turn", -1)) == 5, "log retains the first field-army defeat turn")
	_check(int(final_event.get("first_siege_turn", -1)) == 8, "log retains the first siege turn")
	_check(int(final_event.get("first_city_capture_turn", -1)) == 9, "log retains the first city-capture turn")
	_check(int(final_event.get("siege_player_losses_total", -1)) == 1, "log accumulates separate siege losses")
	_check(final_event.has("player_cumulative_unit_losses") and final_event.has("player_gold_total"), "events retain cumulative losses and treasury snapshots")
	for path in [test_log, test_state]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	EarlyRushTelemetry.clear_test_paths()
	ProjectSettings.set_setting("ember_debug/early_rush_logging", false)
	if _failures == 0:
		print("All %d early-rush telemetry checks passed." % _checks)
	else:
		push_error("Early-rush telemetry smoke test failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
