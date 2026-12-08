extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")

const SAVE_PATH := "user://project_ember_campaign.json"
const TEMP_PATH := SAVE_PATH + ".tmp"
const BACKUP_PATH := SAVE_PATH + ".bak"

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


func _read_bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	return write_error == OK


func _write_json(path: String, value: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(value))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	return write_error == OK


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _restore_file(path: String, existed: bool, bytes: PackedByteArray) -> void:
	_remove_file(path)
	if existed:
		_write_bytes(path, bytes)


func _run() -> void:
	var paths := [SAVE_PATH, TEMP_PATH, BACKUP_PATH]
	var existed: Array[bool] = []
	var original: Array[PackedByteArray] = []
	for path in paths:
		existed.append(FileAccess.file_exists(path))
		original.append(_read_bytes(path))
		_remove_file(path)

	var state := CampaignStateScript.new()
	state.new_campaign(false, 884201)
	state._prevent_save_overwrite = false
	state.city_name = "Старый Каменный Брод"
	state.city_cell = Vector2i(-5, 2)
	state.city_population = 8
	state.city_food = 19
	state.city_gold = 213
	state.city_production_bank = 7
	_check(state.save_campaign(), "modern fixture campaign is saved before migration checks")

	var source_file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(source_file.get_as_text()) if source_file != null else null
	if source_file != null:
		source_file.close()
	_check(parsed is Dictionary, "saved fixture can be read as a dictionary")

	if parsed is Dictionary:
		var legacy_with_city_fields: Dictionary = parsed.duplicate(true)
		legacy_with_city_fields.erase("cities")
		legacy_with_city_fields.erase("outposts")
		legacy_with_city_fields.erase("trade_routes")
		legacy_with_city_fields.erase("active_city_id")
		legacy_with_city_fields.erase("city_founded")
		_check(_write_json(SAVE_PATH, legacy_with_city_fields), "legacy single-city save fixture omits the multi-city fields")
		_check(state.load_campaign(), "legacy single-city save loads successfully")
		_check(state.cities.size() == 1, "legacy save migrates to one city record")
		_check(str(state.cities[0].get("name", "")) == "Старый Каменный Брод", "legacy city name is preserved")
		_check(state.city_cell == Vector2i(-5, 2), "legacy city coordinates are preserved")
		_check(state.city_population == 8 and state.city_food == 19, "legacy population and food are preserved")
		_check(state.city_gold == 213 and state.city_production_bank == 7, "legacy economy balances are preserved")
		_check(state.active_city_id == 0, "migrated legacy capital becomes the active city")

		var modern_empty_cities: Dictionary = parsed.duplicate(true)
		modern_empty_cities["cities"] = []
		_check(_write_json(SAVE_PATH, modern_empty_cities), "modern empty-city fixture is written")
		_check(state.load_campaign(), "modern explicit empty-city save loads")
		_check(state.cities.is_empty() and state.active_city_id == -1, "modern empty city array is not migrated into a replacement capital")

		var disabled_legacy_city: Dictionary = parsed.duplicate(true)
		disabled_legacy_city.erase("cities")
		disabled_legacy_city["city_founded"] = false
		_check(_write_json(SAVE_PATH, disabled_legacy_city), "legacy fixture with city_founded=false is written")
		_check(state.load_campaign(), "legacy save with no founded city loads")
		_check(state.cities.is_empty(), "city_founded=false prevents legacy city reconstruction")

	state.free()
	for index in range(paths.size()):
		_restore_file(paths[index], existed[index], original[index])

	# The full project autoload starts menu music during headless runs. Stop it
	# explicitly and give the mixer a short idle window before process exit.
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout

	if _failures == 0:
		print("All %d legacy city migration checks passed." % _checks)
	else:
		push_error("Legacy city migration checks failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
