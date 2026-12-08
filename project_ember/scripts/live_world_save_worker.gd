extends RefCounted

const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const SaveDataValidatorScript = preload("res://scripts/save_data_validator.gd")

var _mutex := Mutex.new()
var _result: Dictionary = {}
var _has_result: bool = false


func capture_save_snapshot(source_payload: Dictionary) -> void:
	# The Live World clock does not schedule another simulation turn while this
	# worker runs. Deep-copying the nested campaign state here keeps the main
	# thread free for rendering and input. The returned dictionary is detached
	# before the simulation clock is allowed to continue.
	var detached_payload := source_payload.duplicate(true)
	_publish_result({"success": true, "payload": detached_payload})


func write_save_snapshot(
	payload: Dictionary,
	temp_path: String,
	destination_path: String,
	backup_path: String,
	saved_at: int,
	preserve_backup: bool
) -> void:
	var payload_version: Variant = payload.get("version", -1)
	if not SaveDataValidatorScript.is_integer_number(payload_version) or int(payload_version) != LiveWorldSimulatorScript.SAVE_VERSION or not LiveWorldSimulatorScript.is_valid_save_data(
		payload,
		LiveWorldSimulatorScript.SAVE_VERSION,
		LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID,
		LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	):
		_publish_result({"success": false, "error": "Данные Live World не прошли проверку перед записью."})
		return
	var json_text := JSON.stringify(payload)
	if json_text.is_empty():
		_publish_result({"success": false, "error": "Не удалось сериализовать сохранение."})
		return

	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		_publish_result({"success": false, "error": "Не удалось открыть временный файл сохранения."})
		return
	file.store_string(json_text)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temp_path)
		_publish_result({"success": false, "error": "Ошибка записи временного файла: %s" % error_string(write_error)})
		return

	var check_file := FileAccess.open(temp_path, FileAccess.READ)
	if check_file == null:
		DirAccess.remove_absolute(temp_path)
		_publish_result({"success": false, "error": "Не удалось проверить временное сохранение."})
		return
	var parser := JSON.new()
	var parse_error: Error = parser.parse(check_file.get_as_text())
	check_file.close()
	var parsed_value: Variant = parser.data
	if parse_error != OK or not parsed_value is Dictionary:
		DirAccess.remove_absolute(temp_path)
		_publish_result({"success": false, "error": "Проверка временного сохранения не пройдена."})
		return
	var parsed_data: Dictionary = parsed_value
	if not LiveWorldSimulatorScript.is_valid_save_data(
		parsed_data,
		LiveWorldSimulatorScript.SAVE_VERSION,
		LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID,
		LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	):
		DirAccess.remove_absolute(temp_path)
		_publish_result({"success": false, "error": "Проверка временного сохранения не пройдена."})
		return

	if preserve_backup:
		# Recovery mode: never replace the known-good backup with a corrupt primary file.
		if FileAccess.file_exists(destination_path):
			var remove_destination_error := DirAccess.remove_absolute(destination_path)
			if remove_destination_error != OK:
				DirAccess.remove_absolute(temp_path)
				_publish_result({"success": false, "error": "Не удалось убрать повреждённое основное сохранение."})
				return
	else:
		if FileAccess.file_exists(destination_path):
			# Do not discard a lone known-good backup while there is no primary
			# save to rotate into its place.
			if FileAccess.file_exists(backup_path):
				var remove_backup_error := DirAccess.remove_absolute(backup_path)
				if remove_backup_error != OK:
					DirAccess.remove_absolute(temp_path)
					_publish_result({"success": false, "error": "Не удалось обновить резервное сохранение."})
					return
			var rotate_error := DirAccess.rename_absolute(destination_path, backup_path)
			if rotate_error != OK:
				DirAccess.remove_absolute(temp_path)
				_publish_result({"success": false, "error": "Не удалось создать резервную копию: %s" % error_string(rotate_error)})
				return

	var rename_error := DirAccess.rename_absolute(temp_path, destination_path)
	if rename_error != OK:
		if not preserve_backup and FileAccess.file_exists(backup_path) and not FileAccess.file_exists(destination_path):
			DirAccess.rename_absolute(backup_path, destination_path)
		_publish_result({"success": false, "error": "Не удалось завершить сохранение: %s" % error_string(rename_error)})
		return

	_publish_result({"success": true, "saved_at": saved_at, "bytes": json_text.to_utf8_buffer().size()})


func read_save_snapshot(
	primary_path: String,
	backup_path: String,
	expected_version: int,
	kingdom_count: int,
	observer_id: int
) -> void:
	var candidates := [primary_path, backup_path]
	for candidate_index in range(candidates.size()):
		var candidate_path := str(candidates[candidate_index])
		if not FileAccess.file_exists(candidate_path):
			continue
		var file := FileAccess.open(candidate_path, FileAccess.READ)
		if file == null:
			continue
		var parser := JSON.new()
		var parse_error := parser.parse(file.get_as_text())
		file.close()
		if parse_error != OK or not parser.data is Dictionary:
			continue
		var data: Dictionary = parser.data
		if not LiveWorldSimulatorScript.is_valid_save_data(data, expected_version, kingdom_count, observer_id):
			continue
		var kingdoms_value: Array = data.get("kingdoms", [])
		var normalized_kingdoms := _dictionary_array(kingdoms_value)
		if normalized_kingdoms.size() != kingdom_count:
			continue
		# JSON parsing and typed-container normalization stay on the worker.
		# The main thread receives detached, typed containers and can transfer
		# ownership without a second deep copy of the complete world.
		data["kingdoms"] = normalized_kingdoms
		data["neutral_locations"] = _dictionary_array(data.get("neutral_locations", []))
		data["event_history"] = _string_array(data.get("event_history", []))
		data["event_records"] = _dictionary_array(data.get("event_records", []))
		data["kingdom_history"] = _dictionary_array(data.get("kingdom_history", []))
		data["pending_battles"] = _dictionary_array(data.get("pending_battles", []))
		_publish_result({
			"success": true,
			"payload": data,
			"loaded_from_backup": candidate_index > 0,
			"source_path": candidate_path,
		})
		return
	_publish_result({"success": false, "error": "Основное и резервное сохранения не прошли проверку."})


func has_result() -> bool:
	_mutex.lock()
	var ready := _has_result
	_mutex.unlock()
	return ready


func take_result() -> Dictionary:
	_mutex.lock()
	var result := _result
	_result = {}
	_has_result = false
	_mutex.unlock()
	return result


func _publish_result(result: Dictionary) -> void:
	_mutex.lock()
	_result = result
	_has_result = true
	_mutex.unlock()


func _dictionary_array(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for item in value:
			if item is Dictionary:
				result.append(item)
	return result


func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item in value:
			if item is String:
				result.append(item)
	return result
