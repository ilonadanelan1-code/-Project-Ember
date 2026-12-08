extends Node

const LiveWorldScript = preload("res://scripts/live_world.gd")

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	var live_world: Node2D = LiveWorldScript.new()
	var pending_items: Array = live_world.get("_pending_turn_result_items")
	pending_items.append({"kind": "message", "message": "Ход 7 · проверка журнала перед сохранением"})
	pending_items.append({
		"kind": "random_event",
		"record": {
			"message": "Благословение урожая переживает закрытие",
			"event_id": "harvest_blessing",
			"event_name": "Благословение урожая",
			"remaining_turns": 2,
			"cell": [0, 0],
			"kingdom_ids": [0],
		}
	})
	pending_items.append({
		"kind": "battle",
		"record": {
			"turn": 7,
			"battle_type": "field",
			"attacker_name": "Северная держава",
			"defender_name": "Южная держава",
			"attacker_won": true,
			"attacker_before": 8,
			"attacker_after": 6,
			"attacker_losses": 2,
			"defender_before": 7,
			"defender_after": 0,
			"defender_losses": 7,
			"attacker_kingdom_id": 0,
			"defender_kingdom_id": 1,
		}
	})
	live_world.set("_pending_turn_result_commit_active", true)
	live_world.set("_pending_turn_result_refresh_ui", false)
	# Keep this detached unit fixture out of the audio singleton path.
	live_world.set("_event_audio_count_this_turn", 3)
	live_world.set("_pending_turn_commit_cpu_usec", 500)
	live_world.set("_army_positions_before_audio_turn", {})
	var serial_before := int(live_world.get("_turn_completion_serial"))

	live_world.call("_flush_pending_turn_result_commit_for_lifecycle")

	_check(not bool(live_world.get("_pending_turn_result_commit_active")), "lifecycle flush closes the deferred commit before saving")
	_check((live_world.get("_pending_turn_result_items") as Array).is_empty(), "lifecycle flush drains every deferred result item")
	_check((live_world.get("_event_history") as Array).has("Ход 7 · проверка журнала перед сохранением"), "deferred event text is committed to persistent event history")
	_check((live_world.get("_event_records") as Array).size() == 3, "message, random-event and battle metadata are all committed")
	var random_event_record_found := false
	for record_value in live_world.get("_event_records") as Array:
		if record_value is Dictionary and str(record_value.get("event_id", "")) == "harvest_blessing":
			random_event_record_found = true
	_check(random_event_record_found, "deferred random-event identity and metadata are committed before saving")
	var random_event_text_found := false
	for history_value in live_world.get("_event_history") as Array:
		if str(history_value).contains("Благословение урожая переживает закрытие"):
			random_event_text_found = true
	_check(random_event_text_found, "deferred random-event text reaches persistent event history")
	_check((live_world.get("_battle_queue") as Array).size() == 1, "battle report reaches the save-backed battle queue before the lifecycle save")
	_check(int(live_world.get("_turn_completion_serial")) == serial_before + 1, "lifecycle flush finalizes the completed turn exactly once")

	var history_count := (live_world.get("_event_history") as Array).size()
	var battle_count := (live_world.get("_battle_queue") as Array).size()
	var serial_after := int(live_world.get("_turn_completion_serial"))
	live_world.call("_flush_pending_turn_result_commit_for_lifecycle")
	_check((live_world.get("_event_history") as Array).size() == history_count, "repeated lifecycle flush does not duplicate event history")
	_check((live_world.get("_battle_queue") as Array).size() == battle_count, "repeated lifecycle flush does not duplicate battle reports")
	_check(int(live_world.get("_turn_completion_serial")) == serial_after, "repeated lifecycle flush does not complete the same turn twice")

	var live_world_source := FileAccess.get_file_as_string("res://scripts/live_world.gd")
	var boundary_start := live_world_source.find("func _save_live_world_at_lifecycle_boundary() -> void:")
	var boundary_end := live_world_source.find("\n\nfunc ", boundary_start + 1)
	var boundary_body := live_world_source.substr(boundary_start, boundary_end - boundary_start) if boundary_start >= 0 and boundary_end > boundary_start else ""
	var exit_start := live_world_source.find("func _exit_tree() -> void:")
	var exit_end := live_world_source.find("\n\nfunc ", exit_start + 1)
	var exit_body := live_world_source.substr(exit_start, exit_end - exit_start) if exit_start >= 0 and exit_end > exit_start else ""
	_check(boundary_body.find("_flush_pending_turn_result_commit_for_lifecycle()") >= 0 and boundary_body.find("_flush_pending_turn_result_commit_for_lifecycle()") < boundary_body.find("_save_live_world()"), "application-background lifecycle boundary flushes deferred results before saving")
	_check(exit_body.find("_flush_pending_turn_result_commit_for_lifecycle()") >= 0 and exit_body.find("_flush_pending_turn_result_commit_for_lifecycle()") < exit_body.find("_save_live_world()"), "scene teardown flushes deferred results before saving")

	var audio_manager := get_tree().root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
	live_world.free()
	if _failures > 0:
		printerr("Live World lifecycle result flush tests failed: %d / %d" % [_failures, _checks])
		get_tree().quit(1)
	else:
		print("Live World lifecycle result flush tests passed: %d checks." % _checks)
		get_tree().quit(0)
