extends RefCounted

const SaveDataValidatorScript = preload("res://scripts/save_data_validator.gd")

var _mutex := Mutex.new()
var _result: Dictionary = {}
var _has_result: bool = false


func read_campaign_save(
	primary_path: String,
	backup_path: String,
	expected_version: int,
	array_fields: Array[String],
	dictionary_fields: Array[String],
	boolean_fields: Array[String],
	string_fields: Array[String],
	integer_fields: Array[String],
	dictionary_array_fields: Array[String],
	string_array_fields: Array[String],
	integer_array_fields: Array[String]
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
		if not _is_valid_campaign_save_dictionary(
			data,
			expected_version,
			array_fields,
			dictionary_fields,
			boolean_fields,
			string_fields,
			integer_fields,
			dictionary_array_fields,
			string_array_fields,
			integer_array_fields
		):
			continue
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


func _is_valid_campaign_save_dictionary(
	data: Dictionary,
	expected_version: int,
	array_fields: Array[String],
	dictionary_fields: Array[String],
	boolean_fields: Array[String],
	string_fields: Array[String],
	integer_fields: Array[String],
	dictionary_array_fields: Array[String],
	string_array_fields: Array[String],
	integer_array_fields: Array[String]
) -> bool:
	if not SaveDataValidatorScript.is_safe_json_tree(data):
		return false
	if not SaveDataValidatorScript.has_expected_optional_field_types(
		data,
		array_fields,
		dictionary_fields,
		boolean_fields,
		string_fields,
		integer_fields
	):
		return false
	for field_name in dictionary_array_fields:
		if data.has(field_name) and not SaveDataValidatorScript.is_dictionary_array(data[field_name]):
			return false
	for field_name in string_array_fields:
		if data.has(field_name) and not SaveDataValidatorScript.is_string_array(data[field_name]):
			return false
	for field_name in integer_array_fields:
		if data.has(field_name) and not SaveDataValidatorScript.is_integer_number_array(data[field_name]):
			return false
	if not SaveDataValidatorScript.is_integer_number(data.get("version", -1)) or int(data.get("version", -1)) != expected_version:
		return false
	if not SaveDataValidatorScript.is_valid_cell_array(data.get("player_cell", [])):
		return false
	if not SaveDataValidatorScript.is_valid_cell_array(data.get("enemy_cell", [])):
		return false
	for optional_cell_key in ["city_cell", "player_capital_cell", "settler_cell"]:
		if data.has(optional_cell_key) and not SaveDataValidatorScript.is_valid_cell_array(data[optional_cell_key]):
			return false
	return true
