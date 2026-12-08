extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const LiveWorldTaskResultScript = preload("res://scripts/live_world_task_result.gd")
const LiveWorldSaveWorkerScript = preload("res://scripts/live_world_save_worker.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const CityDevelopmentScript = preload("res://scripts/city_development_catalog.gd")

const DETERMINISM_SEED := 104729
const DETERMINISM_TURNS := 50
const SAVE_SEED := 314159
const SAVE_SPLIT_TURN := 5
const SAVE_TOTAL_TURNS := 10
const THREAD_SEED := 589823
const THREAD_TIMEOUT_MSEC := 30000
const HASH_ALGORITHM := HashingContext.HASH_SHA256

const CAMPAIGN_DIGEST_FIELDS: Array[String] = [
	"world_seed", "world_generation_version", "difficulty_id", "turn_number",
	"kingdoms", "diplomacy_relations", "neutral_locations", "pending_diplomacy_offers",
	"player_units", "player_armies", "selected_player_army_id", "enemy_units",
	"player_hero", "hero_roster", "active_hero_id", "player_faction",
	"player_cell", "enemy_cell", "enemy_present", "cities", "trade_routes", "outposts",
	"active_city_id", "city_founded", "city_name", "city_cell", "city_population",
	"city_food", "city_gold", "city_production_bank", "city_buildings", "city_build_queue",
	"campaign_statistics", "world_event_director_state", "world_events_resolved",
	"pending_world_event", "last_world_event_text", "campaign_winner_id", "campaign_lost",
	"arcane_victory_progress", "last_diplomacy_events",
]

var _results: Array[Dictionary] = []
var _pass_count := 0
var _fail_count := 0
var _skip_count := 0
var _report_path := ""


func _initialize() -> void:
	call_deferred("_run_suite")


func _run_suite() -> void:
	_report_path = _get_argument_value(OS.get_cmdline_user_args(), "--report-path=", "")
	if _report_path.is_empty():
		_report_path = ProjectSettings.globalize_path("res://reports/HEADLESS_SIMULATION_REGRESSION_REPORT_RU.md")
	print("Project Ember · headless simulation regression suite")
	print("Godot: %s" % Engine.get_version_info().get("string", "unknown"))
	print("Режим: --headless --script; сцена не загружается")

	var suite_part := _get_argument_value(OS.get_cmdline_user_args(), "--suite-part=", "all")
	match suite_part:
		"determinism":
			_run_determinism_test()
		"save_load":
			await _run_save_load_test()
		"legacy":
			_run_legacy_save_test()
		"edges":
			_run_boundary_tests()
		"threads":
			await _run_thread_parity_test()
		"all":
			_run_determinism_test()
			await _run_save_load_test()
			_run_legacy_save_test()
			_run_boundary_tests()
			await _run_thread_parity_test()
		_:
			_record("Запуск тестов", "FAIL", "Неизвестная часть набора: %s" % suite_part, "Указать --suite-part=all|determinism|save_load|legacy|edges|threads.")

	_write_report()
	print("\nИТОГ: PASS %d · FAIL %d · SKIP %d" % [_pass_count, _fail_count, _skip_count])
	print("Отчёт: %s" % _report_path)
	if _fail_count > 0:
		quit(1)
	else:
		quit(0)


func _run_determinism_test() -> void:
	print("\n[1/5] Детерминизм: %d ходов, seed %d" % [DETERMINISM_TURNS, DETERMINISM_SEED])
	var first_run := _simulate_live_world(DETERMINISM_SEED, DETERMINISM_TURNS)
	var second_run := _simulate_live_world(DETERMINISM_SEED, DETERMINISM_TURNS)
	if not bool(first_run.get("ok", false)):
		_record("Детерминизм / первый прогон", "FAIL", str(first_run.get("error", "симуляция не выполнена")), "Запустить LiveWorldSimulator.advance_turn() 50 раз с seed %d." % DETERMINISM_SEED)
		return
	if not bool(second_run.get("ok", false)):
		_record("Детерминизм / повторный прогон", "FAIL", str(second_run.get("error", "симуляция не выполнена")), "Повторить прогон с тем же seed %d." % DETERMINISM_SEED)
		return
	var first_hashes: Dictionary = first_run.get("hashes", {})
	var second_hashes: Dictionary = second_run.get("hashes", {})
	var categories := ["kingdoms", "cities", "armies"]
	var all_equal := true
	for category in categories:
		var equal := str(first_hashes.get(category, "")) == str(second_hashes.get(category, ""))
		_record(
			"Детерминизм / %s SHA-256" % category,
			"PASS" if equal else "FAIL",
			"SHA-256 совпадает: %s" % str(first_hashes.get(category, "")) if equal else "Первый: %s; второй: %s" % [str(first_hashes.get(category, "")), str(second_hashes.get(category, ""))],
			"Два независимых мира с seed %d; каждый продвинут на %d ходов." % [DETERMINISM_SEED, DETERMINISM_TURNS]
		)
		all_equal = all_equal and equal
	_record(
		"Детерминизм / общий результат",
		"PASS" if all_equal else "FAIL",
		"Оба прогона достигли turn=%d." % int(first_run.get("turn", -1)) if all_equal else "Состояние мира отличается между двумя одинаковыми seed.",
		"Достаточно сравнить три хеша: державы, города, армии."
	)


func _simulate_live_world(seed_value: int, turn_count: int) -> Dictionary:
	var campaign: Node = CampaignStateScript.new()
	campaign.set("world_size_id", "large")
	campaign.set("difficulty_id", "standard")
	campaign.call("new_campaign", false, seed_value)
	campaign.set("_prevent_save_overwrite", true)
	var observer: Dictionary = LiveWorldSimulatorScript.create_observer_kingdom(campaign)
	LiveWorldSimulatorScript.initialize_diplomacy(campaign, observer)
	for turn_index in range(turn_count):
		var turn_result: Dictionary = LiveWorldSimulatorScript.advance_turn(campaign, observer)
		if not bool(turn_result.get("success", false)):
			var error_text := "ход %d/%d: %s" % [turn_index + 1, turn_count, str(turn_result.get("message", "success=false"))]
			campaign.free()
			return {"ok": false, "error": error_text}
		var next_observer: Variant = turn_result.get("observer_kingdom", {})
		if not next_observer is Dictionary:
			campaign.free()
			return {"ok": false, "error": "ход %d: отсутствует observer_kingdom" % (turn_index + 1)}
		observer = next_observer
	var hashes := _hash_world_categories(campaign, observer)
	var world_turn := int(campaign.get("turn_number"))
	campaign.free()
	return {"ok": true, "hashes": hashes, "turn": world_turn}


func _hash_world_categories(campaign: Node, observer: Dictionary) -> Dictionary:
	var combined: Array[Dictionary] = LiveWorldSimulatorScript.build_combined_kingdoms(campaign, observer)
	var kingdom_records: Array[Dictionary] = []
	var city_records: Array[Dictionary] = []
	var army_records: Array[Dictionary] = []
	for kingdom_value in combined:
		var kingdom: Dictionary = kingdom_value
		var kingdom_id := int(kingdom.get("id", -1))
		var kingdom_core := kingdom.duplicate(true)
		kingdom_core.erase("cities")
		kingdom_core.erase("army")
		kingdom_records.append(kingdom_core)
		var cities_value: Variant = kingdom.get("cities", [])
		if cities_value is Array:
			for city_value in cities_value:
				if city_value is Dictionary:
					city_records.append({"kingdom_id": kingdom_id, "city": city_value})
		army_records.append({
			"kingdom_id": kingdom_id,
			"army_cell": kingdom.get("army_cell", []),
			"army": kingdom.get("army", []),
		})
	return {
		"kingdoms": _sha256(kingdom_records),
		"cities": _sha256(city_records),
		"armies": _sha256(army_records),
	}


func _run_save_load_test() -> void:
	print("\n[2/5] Сохранение/загрузка и продолжение симуляции")
	var save_path: String = CampaignStateScript.SAVE_PATH
	var backup_path: String = CampaignStateScript.SAVE_BACKUP_PATH
	var temp_path: String = CampaignStateScript.SAVE_TEMP_PATH
	_remove_path(save_path)
	_remove_path(backup_path)
	_remove_path(temp_path)

	var reference: Node = _new_campaign(SAVE_SEED)
	var saved_branch: Node = _new_campaign(SAVE_SEED)
	if reference == null or saved_branch == null:
		_record("Сохранение/загрузка", "FAIL", "Не удалось создать две исходные кампании.", "CampaignState.new_campaign(false, %d)." % SAVE_SEED)
		return
	for turn_index in range(SAVE_SPLIT_TURN):
		reference.call("advance_campaign_turn")
		saved_branch.call("advance_campaign_turn")
	var same_before_save := _campaign_digest(reference) == _campaign_digest(saved_branch)
	_record(
		"Сохранение/загрузка / одинаковое исходное состояние",
		"PASS" if same_before_save else "FAIL",
		"Обе кампании достигли turn=%d." % int(reference.get("turn_number")) if same_before_save else "Одинаковый seed дал разные исходные состояния до сохранения.",
		"Две кампании с seed %d; выполнить %d вызовов advance_campaign_turn()." % [SAVE_SEED, SAVE_SPLIT_TURN]
	)
	if not same_before_save:
		reference.queue_free()
		saved_branch.queue_free()
		return

	var save_ok := bool(saved_branch.call("save_campaign"))
	_record(
		"Сохранение/загрузка / запись файла",
		"PASS" if save_ok else "FAIL",
		"save_campaign() вернул %s." % str(save_ok),
		"Создать кампанию seed=%d, продвинуть на %d ходов и вызвать save_campaign()." % [SAVE_SEED, SAVE_SPLIT_TURN]
	)
	if not save_ok:
		reference.queue_free()
		saved_branch.queue_free()
		return

	var loaded_branch: Node = CampaignStateScript.new()
	root.add_child(loaded_branch)
	var load_ok := bool(loaded_branch.call("load_campaign"))
	_record(
		"Сохранение/загрузка / чтение файла",
		"PASS" if load_ok else "FAIL",
		"load_campaign() вернул %s." % str(load_ok),
		"Вызвать load_campaign() на новом экземпляре CampaignState после сохранения.")
	if load_ok:
		var saved_digest := _campaign_digest(saved_branch)
		var loaded_digest := _campaign_digest(loaded_branch)
		var load_differences := _campaign_differences(saved_branch, loaded_branch)
		var load_deep_differences := _campaign_deep_differences(saved_branch, loaded_branch, 32)
		_record(
			"Сохранение/загрузка / состояние после загрузки",
			"PASS" if saved_digest == loaded_digest else "FAIL",
			"SHA-256 состояния совпадает." if saved_digest == loaded_digest else "До загрузки: %s; после загрузки: %s; отличающиеся поля: %s; первые различия: %s" % [saved_digest, loaded_digest, ", ".join(load_differences), " | ".join(load_deep_differences)],
			"Seed %d; advance_campaign_turn() %d раз; save_campaign(); загрузить новый CampaignState через load_campaign(); сравнить CAMPAIGN_DIGEST_FIELDS." % [SAVE_SEED, SAVE_SPLIT_TURN]
		)
		for turn_index in range(SAVE_TOTAL_TURNS - SAVE_SPLIT_TURN):
			reference.call("advance_campaign_turn")
			loaded_branch.call("advance_campaign_turn")
		var reference_digest := _campaign_simulation_digest(reference)
		var resumed_digest := _campaign_simulation_digest(loaded_branch)
		var continuation_differences := _campaign_simulation_differences(reference, loaded_branch)
		_record(
			"Сохранение/загрузка / идентичное продолжение",
			"PASS" if reference_digest == resumed_digest else "FAIL",
			"Обе ветки достигли turn=%d; SHA-256 игрового состояния совпадает. При сравнении учтено, что отсутствующий random_event_army_speed_modifier эквивалентен его нейтральному значению 0.0." % int(reference.get("turn_number")) if reference_digest == resumed_digest else "Без загрузки: %s; после загрузки: %s; отличающиеся игровые поля: %s" % [reference_digest, resumed_digest, ", ".join(continuation_differences)],
			"Две ветки seed=%d: одна непрерывно проходит %d ходов, вторая сохраняется после %d ходов, загружается и проходит остаток." % [SAVE_SEED, SAVE_TOTAL_TURNS, SAVE_SPLIT_TURN]
		)
	else:
		_record("Сохранение/загрузка / идентичное продолжение", "SKIP", "Нельзя продолжить ветку: загрузка не удалась.", "Сначала устранить причину отказа load_campaign().")
	
	reference.queue_free()
	saved_branch.queue_free()
	loaded_branch.queue_free()
	await process_frame
	_remove_path(save_path)
	_remove_path(backup_path)
	_remove_path(temp_path)


func _new_campaign(seed_value: int) -> Node:
	var state: Node = CampaignStateScript.new()
	root.add_child(state)
	state.set("world_size_id", "large")
	state.set("difficulty_id", "standard")
	state.call("new_campaign", false, seed_value)
	# new_campaign(false) protects the real save by design. This test runs in
	# an isolated XDG home and explicitly enables writes to its temporary save.
	state.set("_prevent_save_overwrite", false)
	return state


func _campaign_digest(state: Node) -> String:
	var snapshot: Dictionary = {}
	for property_name in CAMPAIGN_DIGEST_FIELDS:
		snapshot[property_name] = _canonicalize_variant(state.get(property_name))
	return _sha256(snapshot)


func _campaign_simulation_snapshot(state: Node) -> Dictionary:
	var snapshot: Dictionary = {}
	for property_name in CAMPAIGN_DIGEST_FIELDS:
		var value: Variant = state.get(property_name)
		if property_name == "kingdoms" and value is Array:
			var kingdoms: Array = []
			for kingdom_value in value:
				if not kingdom_value is Dictionary:
					continue
				var kingdom: Dictionary = kingdom_value.duplicate(true)
				if is_zero_approx(float(kingdom.get("random_event_army_speed_modifier", 0.0))):
					kingdom.erase("random_event_army_speed_modifier")
				kingdoms.append(_canonicalize_variant(kingdom))
			snapshot[property_name] = kingdoms
		else:
			snapshot[property_name] = _canonicalize_variant(value)
	return snapshot


func _campaign_simulation_digest(state: Node) -> String:
	return _sha256(_campaign_simulation_snapshot(state))


func _campaign_simulation_differences(first: Node, second: Node) -> Array[String]:
	var differences: Array[String] = []
	var first_snapshot := _campaign_simulation_snapshot(first)
	var second_snapshot := _campaign_simulation_snapshot(second)
	for property_name in CAMPAIGN_DIGEST_FIELDS:
		if not _variants_equal(first_snapshot.get(property_name), second_snapshot.get(property_name)):
			differences.append(property_name)
	return differences


func _campaign_differences(first: Node, second: Node) -> Array[String]:
	var differences: Array[String] = []
	for property_name in CAMPAIGN_DIGEST_FIELDS:
		var first_value: Variant = first.get(property_name)
		var second_value: Variant = second.get(property_name)
		if not _variants_equal(first_value, second_value):
			differences.append(property_name)
	return differences


func _campaign_deep_differences(first: Node, second: Node, limit: int) -> Array[String]:
	var output: Array[String] = []
	for property_name in CAMPAIGN_DIGEST_FIELDS:
		_collect_variant_differences(first.get(property_name), second.get(property_name), property_name, output, limit)
		if output.size() >= limit:
			break
	return output


func _collect_variant_differences(first_value: Variant, second_value: Variant, path: String, output: Array[String], limit: int) -> void:
	if output.size() >= limit:
		return
	if first_value is Dictionary and second_value is Dictionary:
		for key in first_value.keys():
			if output.size() >= limit:
				return
			var key_text := str(key)
			if not second_value.has(key):
				output.append("%s: после загрузки отсутствует" % path.path_join(key_text))
			else:
				_collect_variant_differences(first_value[key], second_value[key], path.path_join(key_text), output, limit)
		for key in second_value.keys():
			if output.size() >= limit:
				return
			if not first_value.has(key):
				output.append("%s: появилось после загрузки" % path.path_join(str(key)))
		return
	if first_value is Array and second_value is Array:
		if first_value.size() != second_value.size():
			output.append("%s: размер %d -> %d" % [path, first_value.size(), second_value.size()])
		for index in range(mini(first_value.size(), second_value.size())):
			if output.size() >= limit:
				return
			_collect_variant_differences(first_value[index], second_value[index], "%s[%d]" % [path, index], output, limit)
		return
	if not _variants_equal(first_value, second_value):
		output.append("%s: %s -> %s" % [path, _short_value(first_value), _short_value(second_value)])


func _canonicalize_variant(value: Variant) -> Variant:
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return float(value)
	if value is Dictionary:
		var result: Dictionary = {}
		for key in value:
			result[key] = _canonicalize_variant(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item in value:
			result.append(_canonicalize_variant(item))
		return result
	return value


func _variants_equal(first_value: Variant, second_value: Variant) -> bool:
	if (typeof(first_value) == TYPE_INT or typeof(first_value) == TYPE_FLOAT) and (typeof(second_value) == TYPE_INT or typeof(second_value) == TYPE_FLOAT):
		return float(first_value) == float(second_value)
	return JSON.stringify(_canonicalize_variant(first_value), "", true, true) == JSON.stringify(_canonicalize_variant(second_value), "", true, true)


func _short_value(value: Variant) -> String:
	var text_value := JSON.stringify(value, "", true, true)
	if text_value.length() > 90:
		return text_value.substr(0, 87) + "..."
	return text_value


func _run_legacy_save_test() -> void:
	print("\n[3/5] Поиск и загрузка старых тестовых сохранений")
	var candidates: Array[String] = []
	_collect_test_save_files("res://tests", candidates)
	candidates.sort()
	if candidates.is_empty():
		_record(
			"Старые тестовые сохранения",
			"SKIP",
			"В проекте не найдено файлов тестовых сохранений. Проверять нечего; сканирование tests/fixtures и tests/ завершено.",
			"Положить старые файлы сохранений в tests/fixtures/ или tests/saves/ и повторить запуск."
		)
		return
	for path in candidates:
		var data_bytes := FileAccess.get_file_as_bytes(path)
		var text_value := data_bytes.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(text_value)
		if not parsed is Dictionary:
			_record("Старое сохранение / %s" % path, "FAIL", "Файл не является корректным JSON-объектом.", "JSON.parse_string(FileAccess.get_file_as_string(\"%s\"))" % path)
			continue
		var data: Dictionary = parsed
		if data.has("observer_kingdom"):
			var worker := LiveWorldSaveWorkerScript.new()
			worker.read_save_snapshot(path, "", LiveWorldSimulatorScript.SAVE_VERSION, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID)
			var result: Dictionary = worker.take_result()
			var ok := bool(result.get("success", false))
			_record("Старое сохранение / %s" % path, "PASS" if ok else "FAIL", "Live World snapshot загружен." if ok else str(result.get("error", "Live World loader отказал.")), "LiveWorldSaveWorker.read_save_snapshot(\"%s\", \"\", 1, 9, 9)." % path)
		elif data.has("player_cell") and data.has("player_units"):
			var state: Node = CampaignStateScript.new()
			root.add_child(state)
			var save_path: String = CampaignStateScript.SAVE_PATH
			_remove_path(save_path)
			var write_ok := _write_bytes(save_path, data_bytes)
			var load_ok := write_ok and bool(state.call("load_campaign"))
			_record("Старое сохранение / %s" % path, "PASS" if load_ok else "FAIL", "CampaignState загрузил сохранение." if load_ok else "Не удалось загрузить сохранение через штатный CampaignState.load_campaign().", "Записать найденный JSON как %s и вызвать load_campaign()." % save_path)
			state.queue_free()
			await process_frame
			_remove_path(save_path)
			_remove_path(CampaignStateScript.SAVE_BACKUP_PATH)
			_remove_path(CampaignStateScript.SAVE_TEMP_PATH)
		else:
			_record("Старое сохранение / %s" % path, "SKIP", "Файл найден, но не распознан как сохранение CampaignState или Live World.", "Проверить структуру файла; ожидаются player_cell/player_units либо observer_kingdom.")


func _collect_test_save_files(directory_path: String, output: Array[String]) -> void:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		return
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var full_path := directory_path.path_join(entry)
			if directory.current_is_dir():
				_collect_test_save_files(full_path, output)
			else:
				var extension := entry.get_extension().to_lower()
				var lower_path := full_path.to_lower()
				var save_named := lower_path.contains("save")
				var in_fixture_folder := lower_path.contains("/fixtures/") or lower_path.contains("/saves/")
				if extension in ["json", "sav", "save", "dat", "cfg"] and (save_named or in_fixture_folder):
					output.append(full_path)
		entry = directory.get_next()
	directory.list_dir_end()


func _run_boundary_tests() -> void:
	print("\n[4/5] Граничные случаи")
	var empty_campaign: Node = CampaignStateScript.new()
	empty_campaign.call("new_campaign", false, 120034)
	var empty_kingdoms_state: Array = empty_campaign.get("kingdoms")
	empty_kingdoms_state.clear()
	var empty_result: Dictionary = LiveWorldSimulatorScript.advance_turn(empty_campaign, {})
	var empty_world_ok := not bool(empty_result.get("success", true))
	_record(
		"Граница / пустой мир",
		"PASS" if empty_world_ok else "FAIL",
		str(empty_result.get("message", "Live World неожиданно принял пустой мир.")),
		"CampaignState.new_campaign(false, 120034); kingdoms.clear(); LiveWorldSimulator.advance_turn(campaign, {})."
	)
	empty_campaign.free()

	var empty_kingdoms: Array[Dictionary] = []
	var empty_ai_events: Array[String] = KingdomAIScript.process_turns(empty_kingdoms, 1, Vector2i.ZERO, [], 120034)
	_record(
		"Граница / пустой список ИИ",
		"PASS" if empty_ai_events.is_empty() else "FAIL",
		"ИИ вернул пустой список событий." if empty_ai_events.is_empty() else "ИИ создал события для пустого списка держав.",
		"KingdomAIScript.process_turns([], 1, Vector2i.ZERO, [], 120034)."
	)

	var boundary_seed := 155921
	var initial_kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(boundary_seed, "standard")
	if initial_kingdoms.is_empty():
		_record("Граница / начальная держава", "FAIL", "Не удалось создать исходную державу для граничных тестов.", "KingdomAIScript.create_initial_kingdoms(%d, \"standard\")." % boundary_seed)
		return
	var one_kingdoms: Array[Dictionary] = [initial_kingdoms[0].duplicate(true)]
	var one_city: Dictionary = one_kingdoms[0].get("cities", [])[0].duplicate(true)
	one_city["buildings"] = []
	one_city["building_levels"] = {}
	one_city["build_queue"] = []
	one_kingdoms[0]["cities"] = [one_city]
	one_kingdoms[0]["target_kingdom_id"] = -99
	one_kingdoms[0]["war_target_kingdom_id"] = -99
	one_kingdoms[0]["war_target_kind"] = ""
	one_kingdoms[0]["war_target_cell"] = []
	one_kingdoms[0]["neutral_target_id"] = ""
	var one_events: Array[String] = KingdomAIScript.process_turns(
		one_kingdoms,
		2,
		Vector2i(9999, 9999),
		[],
		boundary_seed,
		WorldGeneratorScript.WORLD_GENERATION_VERSION,
		[],
		{},
		[],
		[],
		[],
		"auto",
		"standard"
	)
	var one_kingdom_ok := one_kingdoms.size() == 1 and bool(one_kingdoms[0].get("alive", false))
	_record(
		"Граница / одна держава",
		"PASS" if one_kingdom_ok else "FAIL",
		"Одна держава обработана; событий: %d." % one_events.size() if one_kingdom_ok else "Одна держава была потеряна или некорректно обработана.",
		"Создать одну начальную державу, оставить только её, задать target_kingdom_id=-99 и вызвать process_turns()."
	)
	var no_building_city: Dictionary = one_kingdoms[0].get("cities", [])[0]
	var no_building_income: Dictionary = CityDevelopmentScript.get_city_income([], {}, [], "")
	var no_building_ok: bool = no_building_city.get("buildings", []) is Array and no_building_city.get("buildings", []).is_empty() and no_building_income is Dictionary
	_record(
		"Граница / город без построек",
		"PASS" if no_building_ok else "FAIL",
		"Город с пустыми buildings/building_levels/build_queue обработан; базовый доход рассчитан: %s." % str(no_building_income),
		"CityDevelopmentCatalog.get_city_income([], {}, [], \"\")."
	)
	var no_target_army: Variant = one_kingdoms[0].get("army", [])
	var no_target_ok: bool = no_target_army is Array and not no_target_army.is_empty() and int(one_kingdoms[0].get("target_kingdom_id", -1)) == -99 and str(one_kingdoms[0].get("war_target_kind", "")).is_empty()
	_record(
		"Граница / армия без цели",
		"PASS" if no_target_ok else "FAIL",
		"Армия сохранена без действительной военной цели." if no_target_ok else "Армия или sentinel отсутствующей цели были потеряны.",
		"Одна держава; army оставлена непустой; target_kingdom_id=-99; war_target_kind=\"\"; process_turns()."
	)

	for population_value in [0, -5]:
		var raw_kingdom: Dictionary = initial_kingdoms[0].duplicate(true)
		var raw_city: Dictionary = raw_kingdom.get("cities", [])[0].duplicate(true)
		raw_city["population"] = population_value
		raw_kingdom["cities"] = [raw_city]
		var normalized: Dictionary = KingdomAIScript.normalize_kingdom(raw_kingdom, initial_kingdoms[0], boundary_seed)
		var normalized_cities: Array = normalized.get("cities", [])
		var normalized_population := int(normalized_cities[0].get("population", -999)) if not normalized_cities.is_empty() else -999
		var population_ok := normalized_population == 1
		_record(
			"Граница / население %d" % population_value,
			"PASS" if population_ok else "FAIL",
			"После normalize_kingdom население=%d." % normalized_population,
			"raw_city.population=%d; KingdomAIScript.normalize_kingdom(raw, fallback, %d)." % [population_value, boundary_seed]
		)


func _run_thread_parity_test() -> void:
	print("\n[5/5] Синхронная симуляция против WorkerThreadPool")
	var sync_campaign: Node = _new_campaign(THREAD_SEED)
	var worker_source_campaign: Node = _new_campaign(THREAD_SEED)
	var sync_observer: Dictionary = LiveWorldSimulatorScript.create_observer_kingdom(sync_campaign)
	LiveWorldSimulatorScript.initialize_diplomacy(sync_campaign, sync_observer)
	var worker_observer: Dictionary = LiveWorldSimulatorScript.create_observer_kingdom(worker_source_campaign)
	LiveWorldSimulatorScript.initialize_diplomacy(worker_source_campaign, worker_observer)

	var sync_result: Dictionary = LiveWorldSimulatorScript.advance_turn(sync_campaign, sync_observer)
	var sync_ok := bool(sync_result.get("success", false))
	if sync_ok:
		sync_observer = sync_result.get("observer_kingdom", {})
	_record(
		"Потоки / синхронный контрольный ход",
		"PASS" if sync_ok else "FAIL",
		str(sync_result.get("message", "Синхронный ход завершён.")),
		"LiveWorldSimulator.advance_turn(sync_campaign, observer)."
	)
	if not sync_ok:
		sync_campaign.queue_free()
		worker_source_campaign.queue_free()
		return

	var state_snapshot := LiveWorldSimulatorScript.capture_turn_state(worker_source_campaign, worker_observer)
	state_snapshot.erase("__observer_kingdom")
	var detached_campaign: Node = LiveWorldSimulatorScript.create_isolated_turn_campaign(state_snapshot)
	var worker_instance = LiveWorldSimulatorScript.new()
	var result_slot = LiveWorldTaskResultScript.new()
	var task_id := WorkerThreadPool.add_task(
		Callable(worker_instance, "advance_turn_on_snapshot").bind(detached_campaign, worker_observer.duplicate(true), result_slot),
		false,
		"Project Ember headless deterministic simulation parity"
	)
	if task_id < 0:
		_record("Потоки / постановка задачи", "FAIL", "WorkerThreadPool.add_task вернул отрицательный ID.", "WorkerThreadPool.add_task(Callable(LiveWorldSimulator, advance_turn_on_snapshot)).")
		detached_campaign.free()
		sync_campaign.queue_free()
		worker_source_campaign.queue_free()
		return

	var started_msec := Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(task_id) and Time.get_ticks_msec() - started_msec < THREAD_TIMEOUT_MSEC:
		await process_frame
	var completed := WorkerThreadPool.is_task_completed(task_id)
	if not completed:
		WorkerThreadPool.wait_for_task_completion(task_id)
	else:
		WorkerThreadPool.wait_for_task_completion(task_id)
	_record(
		"Потоки / завершение фоновой задачи",
		"PASS" if completed else "FAIL",
		"WorkerThreadPool завершил задачу за %d мс." % (Time.get_ticks_msec() - started_msec) if completed else "Таймаут %d мс; после таймаута выполнено безопасное ожидание завершения." % THREAD_TIMEOUT_MSEC,
		"Поставить advance_turn_on_snapshot() в WorkerThreadPool и ожидать максимум %d мс." % THREAD_TIMEOUT_MSEC
	)
	var worker_bundle: Dictionary = result_slot.take_result() if result_slot.has_result() else {}
	var worker_result_value: Variant = worker_bundle.get("simulation_result", {})
	var worker_state_value: Variant = worker_bundle.get("campaign_state", {})
	var worker_ok := completed and worker_result_value is Dictionary and bool(worker_result_value.get("success", false)) and worker_state_value is Dictionary
	_record(
		"Потоки / результат фоновой симуляции",
		"PASS" if worker_ok else "FAIL",
		"Worker вернул корректный пакет состояния." if worker_ok else str(worker_bundle.get("simulation_result", worker_bundle.get("error", "Worker не опубликовал полный результат."))),
		"Прочитать LiveWorldTaskResult после WorkerThreadPool.wait_for_task_completion()."
	)
	if worker_ok:
		LiveWorldSimulatorScript.apply_turn_state(worker_source_campaign, worker_state_value)
		var next_observer: Variant = worker_result_value.get("observer_kingdom", {})
		if next_observer is Dictionary:
			worker_observer = next_observer
		var sync_snapshot := LiveWorldSimulatorScript.capture_turn_state(sync_campaign, sync_observer)
		var worker_snapshot := LiveWorldSimulatorScript.capture_turn_state(worker_source_campaign, worker_observer)
		var sync_hash := _sha256(sync_snapshot)
		var worker_hash := _sha256(worker_snapshot)
		_record(
			"Потоки / эквивалентность полного состояния",
			"PASS" if sync_hash == worker_hash else "FAIL",
			"SHA-256 синхронного и фонового состояния совпадает: %s." % sync_hash if sync_hash == worker_hash else "Синхронно: %s; WorkerThreadPool: %s" % [sync_hash, worker_hash],
			"Один seed=%d, одинаковый исходный snapshot, один turn; сравнить capture_turn_state() после выполнения." % THREAD_SEED
		)
		var sync_hashes := _hash_world_categories(sync_campaign, sync_observer)
		var worker_hashes := _hash_world_categories(worker_source_campaign, worker_observer)
		for category in ["kingdoms", "cities", "armies"]:
			var equal := str(sync_hashes.get(category, "")) == str(worker_hashes.get(category, ""))
			_record(
				"Потоки / %s" % category,
				"PASS" if equal else "FAIL",
				"Категория идентична." if equal else "SHA-256 различается: %s против %s" % [str(sync_hashes.get(category, "")), str(worker_hashes.get(category, ""))],
				"Сравнить хеш категории после одного синхронного и одного фонового хода с одинаковым seed."
			)
	else:
		_record("Потоки / эквивалентность полного состояния", "SKIP", "Сравнение невозможно без валидного результата фоновой симуляции.", "Сначала устранить причину сбоя WorkerThreadPool.")

	detached_campaign.free()
	sync_campaign.queue_free()
	worker_source_campaign.queue_free()
	await process_frame


func _sha256(value: Variant) -> String:
	var context := HashingContext.new()
	if context.start(HASH_ALGORITHM) != OK:
		return "HASH_INIT_ERROR"
	var canonical_json := JSON.stringify(value, "", true, true)
	if context.update(canonical_json.to_utf8_buffer()) != OK:
		return "HASH_UPDATE_ERROR"
	return context.finish().hex_encode()


func _record(name: String, status: String, detail: String, reproduction: String) -> void:
	_results.append({
		"name": name,
		"status": status,
		"detail": detail,
		"reproduction": reproduction,
	})
	match status:
		"PASS":
			_pass_count += 1
			print("PASS · %s" % name)
		"FAIL":
			_fail_count += 1
			printerr("FAIL · %s — %s" % [name, detail])
		"SKIP":
			_skip_count += 1
			print("SKIP · %s — %s" % [name, detail])


func _write_report() -> void:
	var absolute_path := _report_path
	if absolute_path.begins_with("res://") or absolute_path.begins_with("user://"):
		absolute_path = ProjectSettings.globalize_path(absolute_path)
	var parent := absolute_path.get_base_dir()
	var make_error := DirAccess.make_dir_recursive_absolute(parent)
	var file := FileAccess.open(absolute_path, FileAccess.WRITE)
	if file == null:
		printerr("Не удалось записать QA-отчёт: %s (код %d)" % [absolute_path, int(make_error)])
		return
	file.store_string(_build_report_text())
	file.flush()
	file.close()


func _build_report_text() -> String:
	var lines: Array[String] = []
	lines.append("# Project Ember — отчёт автоматических headless-тестов")
	lines.append("")
	lines.append("- Дата запуска: %s" % Time.get_datetime_string_from_system(false, true))
	lines.append("- Движок: Godot %s" % Engine.get_version_info().get("string", "unknown"))
	lines.append("- Режим: `--headless --script`; сцена не загружалась")
	lines.append("- Игровые скрипты в рамках этой тестовой задачи не изменялись")
	lines.append("")
	lines.append("## Сводка")
	lines.append("")
	lines.append("| Результат | Количество |")
	lines.append("|---|---:|")
	lines.append("| PASS | %d |" % _pass_count)
	lines.append("| FAIL | %d |" % _fail_count)
	lines.append("| SKIP | %d |" % _skip_count)
	lines.append("")
	lines.append("## Результаты проверок")
	lines.append("")
	for item in _results:
		lines.append("### %s — %s" % [str(item.get("name", "Тест")), str(item.get("status", "?"))])
		lines.append("")
		lines.append(str(item.get("detail", "")))
		lines.append("")
		if str(item.get("status", "")) == "FAIL":
			lines.append("**Минимальное воспроизведение:**")
			lines.append("")
			lines.append("```text")
			lines.append(str(item.get("reproduction", "Не указано")))
			lines.append("```")
			lines.append("")
	lines.append("## Интерпретация")
	lines.append("")
	if _fail_count == 0:
		lines.append("Неуспешных проверок в этом запуске нет.")
	else:
		lines.append("Обнаружено %d неуспешных проверок. Игровой код не изменялся; причины и минимальные шаги воспроизведения приведены выше." % _fail_count)
		lines.append("")
		lines.append("### Нормализация целей держав")
		lines.append("")
		lines.append("При нормализации target_kingdom_id допустимы три состояния: -99 — цели нет; PLAYER_ID (-1) — целью является игрок; 0..KINGDOM_COUNT-1 — цель является AI-державой. Недопустимые или устаревшие ссылки очищаются до -99, а не перенаправляются на державу с индексом 0.")
	if _skip_count > 0:
		lines.append("Пропущенные проверки не засчитываются как успешные. Для старых тестовых сохранений это означает, что файлы-кандидаты не обнаружены либо формат не распознан.")
	lines.append("")
	lines.append("## Запуск")
	lines.append("")
	lines.append("```bash")
	lines.append("GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 tools/qa/run_headless_simulation_regression_suite.sh")
	lines.append("```")
	lines.append("")
	return "\n".join(lines)


func _get_argument_value(args: PackedStringArray, prefix: String, fallback: String) -> String:
	for argument in args:
		if str(argument).begins_with(prefix):
			return str(argument).substr(prefix.length())
	return fallback


func _remove_path(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	return error == OK
