extends RefCounted

const LOG_PATH := "user://project_ember_early_rush.log"
const STATE_PATH := "user://project_ember_early_rush_state.json"
const SETTING_PATH := "ember_debug/early_rush_logging"

static var _test_log_path: String = ""
static var _test_state_path: String = ""


static func is_enabled() -> bool:
	return bool(ProjectSettings.get_setting(SETTING_PATH, false))


static func set_test_paths(log_path: String, state_path: String) -> void:
	_test_log_path = log_path
	_test_state_path = state_path


static func clear_test_paths() -> void:
	_test_log_path = ""
	_test_state_path = ""


static func start_campaign(context: Dictionary) -> bool:
	if not is_enabled():
		return false
	var state := _new_state(context)
	_save_state(state)
	return _append_event("campaign_start", context, state)


static func record_event(event_name: String, context: Dictionary) -> bool:
	if not is_enabled():
		return false
	var state := _load_state()
	var campaign_key := _campaign_key(context)
	if state.is_empty() or str(state.get("campaign_key", "")) != campaign_key:
		state = _new_state(context)

	var turn := int(context.get("turn", -1))
	match event_name:
		"field_battle_started":
			if int(state.get("first_field_battle_turn", -1)) < 0:
				state["first_field_battle_turn"] = turn
		"siege_started":
			if int(state.get("first_siege_turn", -1)) < 0:
				state["first_siege_turn"] = turn
		"battle_resolved":
			if str(context.get("target_type", "")) == "kingdom" and not bool(context.get("victory", false)):
				if int(state.get("first_field_army_defeat_turn", -1)) < 0:
					state["first_field_army_defeat_turn"] = turn
			if str(context.get("target_type", "")) == "city":
				state["siege_player_losses_total"] = int(state.get("siege_player_losses_total", 0)) + int(context.get("player_losses_this_battle", 0))
		"city_captured":
			if int(state.get("first_city_capture_turn", -1)) < 0:
				state["first_city_capture_turn"] = turn

	state["last_turn"] = turn
	return _append_event(event_name, context, state)


static func _campaign_key(context: Dictionary) -> String:
	return "%s|%s|%s" % [
		str(context.get("world_seed", "unknown")),
		str(context.get("world_size_id", "unknown")),
		str(context.get("difficulty_id", "unknown")),
	]


static func _new_state(context: Dictionary) -> Dictionary:
	var key := _campaign_key(context)
	return {
		"campaign_key": key,
		"campaign_id": "%s-%d-%d" % [key, int(Time.get_unix_time_from_system()), randi()],
		"first_field_battle_turn": -1,
		"first_siege_turn": -1,
		"first_field_army_defeat_turn": -1,
		"first_city_capture_turn": -1,
		"siege_player_losses_total": 0,
		"last_turn": int(context.get("turn", -1)),
	}


static func _append_event(event_name: String, context: Dictionary, state: Dictionary) -> bool:
	var payload := context.duplicate(true)
	payload["event"] = event_name
	payload["timestamp"] = Time.get_datetime_string_from_system()
	payload["campaign_id"] = str(state.get("campaign_id", "unknown"))
	payload["first_field_battle_turn"] = int(state.get("first_field_battle_turn", -1))
	payload["first_siege_turn"] = int(state.get("first_siege_turn", -1))
	payload["first_field_army_defeat_turn"] = int(state.get("first_field_army_defeat_turn", -1))
	payload["first_city_capture_turn"] = int(state.get("first_city_capture_turn", -1))
	payload["siege_player_losses_total"] = int(state.get("siege_player_losses_total", 0))
	_save_state(state)
	return _append_log_line("EARLY_RUSH|" + JSON.stringify(payload))


static func _append_log_line(line: String) -> bool:
	var path := _log_path()
	if not FileAccess.file_exists(path):
		var initializer := FileAccess.open(path, FileAccess.WRITE)
		if initializer == null:
			push_warning("Early-rush telemetry: cannot create log file at " + path)
			return false
		initializer.close()
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null:
		push_warning("Early-rush telemetry: cannot append log file at " + path)
		return false
	file.seek_end()
	file.store_line(line)
	file.flush()
	var write_error := file.get_error()
	file.close()
	return write_error == OK


static func _load_state() -> Dictionary:
	var path := _state_file_path()
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed.duplicate(true) if parsed is Dictionary else {}


static func _save_state(state: Dictionary) -> void:
	var file := FileAccess.open(_state_file_path(), FileAccess.WRITE)
	if file == null:
		push_warning("Early-rush telemetry: cannot write campaign tracking state.")
		return
	file.store_string(JSON.stringify(state))
	file.flush()
	file.close()


static func _log_path() -> String:
	return _test_log_path if not _test_log_path.is_empty() else LOG_PATH


static func _state_file_path() -> String:
	return _test_state_path if not _test_state_path.is_empty() else STATE_PATH
