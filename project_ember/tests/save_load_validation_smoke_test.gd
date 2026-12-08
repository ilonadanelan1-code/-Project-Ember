extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const LiveWorldSaveWorkerScript = preload("res://scripts/live_world_save_worker.gd")
const SaveDataValidatorScript = preload("res://scripts/save_data_validator.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

const SAVE_PATH := "user://project_ember_campaign.json"
const TEMP_PATH := SAVE_PATH + ".tmp"
const BACKUP_PATH := SAVE_PATH + ".bak"
const LIVE_WORLD_SAVE_PATH := "user://project_ember_live_world_smoke.json"
const LIVE_WORLD_TEMP_PATH := LIVE_WORLD_SAVE_PATH + ".tmp"
const LIVE_WORLD_BACKUP_PATH := LIVE_WORLD_SAVE_PATH + ".bak"

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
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


func _write_text(path: String, value: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(value)
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	return write_error == OK


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	var had_main := FileAccess.file_exists(SAVE_PATH)
	var had_temp := FileAccess.file_exists(TEMP_PATH)
	var had_backup := FileAccess.file_exists(BACKUP_PATH)
	var original_main := _read_bytes(SAVE_PATH)
	var original_temp := _read_bytes(TEMP_PATH)
	var original_backup := _read_bytes(BACKUP_PATH)
	_remove_file(SAVE_PATH)
	_remove_file(TEMP_PATH)
	_remove_file(BACKUP_PATH)

	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false, 712903)
	state._prevent_save_overwrite = false
	state.city_gold = 417
	_check(state.save_campaign(), "campaign save writes a validated temporary file and promotes it to the primary path")
	_check(FileAccess.file_exists(SAVE_PATH), "primary campaign save exists after a successful save")
	_check(not FileAccess.file_exists(TEMP_PATH), "temporary file is not left after a successful save")
	var initial_primary_bytes := _read_bytes(SAVE_PATH)
	_remove_file(SAVE_PATH)
	_check(_write_bytes(BACKUP_PATH, initial_primary_bytes), "known-good backup fixture is written without a primary save")
	state.city_gold = 418
	_check(state.save_campaign(), "campaign can create a new primary while retaining a lone backup")
	_check(_read_bytes(BACKUP_PATH) == initial_primary_bytes, "campaign writer does not delete the only backup when primary is absent")
	_check(FileAccess.file_exists(SAVE_PATH), "new campaign primary is promoted beside the retained backup")

	state.city_gold = 9999
	_check(state.load_campaign(), "campaign save can be loaded after writing")
	_check(state.city_gold == 418, "loaded economy values match the newest primary state")
	_check(state.turn_number == 1 and state.world_seed == 712903, "campaign identity fields survive save and load")
	var ordinary_campaign_turn := state.turn_number
	state.turn_number = SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER
	state.advance_campaign_turn()
	_check(state.turn_number == SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER, "campaign turn advancement stops before exceeding the supported turn range")
	state.turn_number = ordinary_campaign_turn

	var main_file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var saved_data: Variant = JSON.parse_string(main_file.get_as_text()) if main_file != null else null
	if main_file != null:
		main_file.close()
	_check(saved_data is Dictionary, "saved campaign JSON has an object root")
	if saved_data is Dictionary:
		var oversized_campaign_turn: Dictionary = saved_data.duplicate(true)
		oversized_campaign_turn["turn_number"] = SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER + 1
		_check(not state._is_valid_campaign_save_dictionary(oversized_campaign_turn), "campaign rejects turn numbers above the supported range")
		var maximum_campaign_turn: Dictionary = saved_data.duplicate(true)
		maximum_campaign_turn["turn_number"] = SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER
		_check(state._is_valid_campaign_save_dictionary(maximum_campaign_turn), "campaign accepts the inclusive maximum supported turn number")
		var zero_campaign_turn: Dictionary = saved_data.duplicate(true)
		zero_campaign_turn["turn_number"] = 0
		_check(not state._is_valid_campaign_save_dictionary(zero_campaign_turn), "campaign rejects zero as a saved turn number")
		var invalid_campaign_winner_low: Dictionary = saved_data.duplicate(true)
		invalid_campaign_winner_low["campaign_winner_id"] = -3
		_check(not state._is_valid_campaign_save_dictionary(invalid_campaign_winner_low), "campaign rejects winner IDs below the no-winner/player sentinels")
		var invalid_campaign_winner_high: Dictionary = saved_data.duplicate(true)
		invalid_campaign_winner_high["campaign_winner_id"] = WorldGeneratorScript.KINGDOM_COUNT
		_check(not state._is_valid_campaign_save_dictionary(invalid_campaign_winner_high), "campaign rejects winner IDs at the exclusive kingdom-count boundary")
		var malformed_campaign_winner: Dictionary = saved_data.duplicate(true)
		malformed_campaign_winner["campaign_winner_id"] = "0"
		_check(not state._is_valid_campaign_save_dictionary(malformed_campaign_winner), "campaign rejects string winner IDs instead of coercing them")
		var valid_player_winner: Dictionary = saved_data.duplicate(true)
		valid_player_winner["campaign_winner_id"] = DiplomacyCatalogScript.PLAYER_ID
		_check(state._is_valid_campaign_save_dictionary(valid_player_winner), "campaign accepts the explicit player winner sentinel")
		var valid_last_ai_winner: Dictionary = saved_data.duplicate(true)
		valid_last_ai_winner["campaign_winner_id"] = WorldGeneratorScript.KINGDOM_COUNT - 1
		_check(state._is_valid_campaign_save_dictionary(valid_last_ai_winner), "campaign accepts the final valid AI kingdom winner ID")
		var non_finite_campaign: Dictionary = saved_data.duplicate(true)
		var non_finite_hero: Dictionary = non_finite_campaign.get("player_hero", {}).duplicate(true)
		non_finite_hero["smoke_test_non_finite"] = NAN
		non_finite_campaign["player_hero"] = non_finite_hero
		_check(not state._is_valid_campaign_save_dictionary(non_finite_campaign), "Campaign rejects NaN before JSON serialization")
		var legacy_compatible_data: Dictionary = saved_data.duplicate(true)
		legacy_compatible_data.erase("tutorial_completed")
		legacy_compatible_data.erase("world_event_director_state")
		legacy_compatible_data.erase("last_battle_result")
		_check(_write_text(SAVE_PATH, JSON.stringify(legacy_compatible_data)), "test fixture with absent optional fields is written")
		_check(not state._read_save_dictionary(SAVE_PATH).is_empty(), "missing optional fields remain compatible with SAVE_VERSION 1")
		_check(state.load_campaign(), "loader accepts a save with absent optional fields")
		_check(state.tutorial_completed, "missing tutorial flag receives its legacy-safe default")

		var broken_references: Dictionary = legacy_compatible_data.duplicate(true)
		broken_references["trade_routes"] = [{"from_city_id": 9999, "to_city_id": 0}]
		broken_references["pending_diplomacy_offers"] = [{"kingdom_id": 9999, "action": "offer_trade"}]
		var broken_army: Dictionary = {
			"id": "army_primary",
			"name": "Первая армия",
			"cell": broken_references.get("player_cell", [-2, 0]),
			"units": broken_references.get("player_units", []),
			"hero_id": "hero_that_does_not_exist",
			"upgrades": broken_references.get("army_upgrades", {}),
			"moves_left": 1,
		}
		broken_references["player_armies"] = [broken_army]
		var broken_kingdoms: Array = broken_references.get("kingdoms", []).duplicate(true)
		if not broken_kingdoms.is_empty() and broken_kingdoms[0] is Dictionary:
			broken_kingdoms[0]["war_target_kingdom_id"] = 9999
			broken_kingdoms[0]["war_target_kind"] = "city"
		broken_references["kingdoms"] = broken_kingdoms
		_check(_write_text(SAVE_PATH, JSON.stringify(broken_references)), "broken-reference fixture is written")
		_check(state.load_campaign(), "normalizer loads a save with dangling optional references")
		_check(state.trade_routes.is_empty(), "routes to non-existent cities are discarded")
		_check(state.pending_diplomacy_offers.is_empty(), "offers to non-existent kingdoms are discarded")
		var loaded_hero_ids: Dictionary = {}
		for loaded_hero in state.hero_roster:
			loaded_hero_ids[str(loaded_hero.get("id", ""))] = true
		var dangling_hero_found := false
		for loaded_army in state.player_armies:
			var loaded_hero_id := str(loaded_army.get("hero_id", ""))
			if not loaded_hero_id.is_empty() and not loaded_hero_ids.has(loaded_hero_id):
				dangling_hero_found = true
		_check(not dangling_hero_found, "armies are reassigned when their saved hero no longer exists")
		if not state.kingdoms.is_empty():
			_check(int(state.kingdoms[0].get("war_target_kingdom_id", -99)) == -99, "AI war targets outside the known kingdom range are cleared")

		var wrong_root_type: Dictionary = legacy_compatible_data.duplicate(true)
		wrong_root_type["cities"] = "не массив"
		_check(_write_text(TEMP_PATH, JSON.stringify(wrong_root_type)), "wrong-type fixture is written")
		_check(state._read_save_dictionary(TEMP_PATH).is_empty(), "wrong root container types are rejected")
		var invalid_nested_array: Dictionary = legacy_compatible_data.duplicate(true)
		invalid_nested_array["player_units"] = ["не запись отряда"]
		_check(_write_text(TEMP_PATH, JSON.stringify(invalid_nested_array)), "invalid nested-array fixture is written")
		_check(state._read_save_dictionary(TEMP_PATH).is_empty(), "typed record arrays reject non-dictionary entries")
		var invalid_building_id_array: Dictionary = legacy_compatible_data.duplicate(true)
		invalid_building_id_array["city_buildings"] = [17]
		_check(not state._is_valid_campaign_save_dictionary(invalid_building_id_array), "city building identifiers must remain strings")
		var invalid_explored_cells: Dictionary = legacy_compatible_data.duplicate(true)
		invalid_explored_cells["explored_cells"] = ["wrong-cell-id"]
		_check(not state._is_valid_campaign_save_dictionary(invalid_explored_cells), "explored-cell identifiers must remain integers")

		var invalid_cell: Dictionary = legacy_compatible_data.duplicate(true)
		invalid_cell["player_cell"] = ["не координата", 0]
		_check(_write_text(TEMP_PATH, JSON.stringify(invalid_cell)), "invalid-coordinate fixture is written")
		_check(state._read_save_dictionary(TEMP_PATH).is_empty(), "coordinates with non-numeric components are rejected")
		var oversized_cell: Dictionary = legacy_compatible_data.duplicate(true)
		oversized_cell["player_cell"] = [-2, 0, 7]
		_check(_write_text(TEMP_PATH, JSON.stringify(oversized_cell)), "invalid coordinate length fixture is written")
		_check(state._read_save_dictionary(TEMP_PATH).is_empty(), "coordinates must contain exactly two values")

	_check(not SaveDataValidatorScript.is_safe_json_tree({"nested": [NAN]}), "NaN values are rejected recursively")
	_check(not SaveDataValidatorScript.is_safe_json_tree({"nested": {"value": INF}}), "infinite values are rejected recursively")
	_check(SaveDataValidatorScript.is_safe_json_tree({"finite": [0, 1.25, true, "строка"]}), "ordinary JSON scalar values remain accepted")

	var live_world_payload: Dictionary = {
		"version": LiveWorldSimulatorScript.SAVE_VERSION,
		"world_seed": state.world_seed,
		"world_size_id": state.world_size_id,
		"difficulty_id": state.difficulty_id,
		"world_generation_version": state.world_generation_version,
		"turn_number": state.turn_number,
		"kingdoms": state.kingdoms.duplicate(true),
		"observer_kingdom": LiveWorldSimulatorScript.create_observer_kingdom(state),
		"diplomacy_relations": state.diplomacy_relations.duplicate(true),
		"live_world_random_event_state": state.live_world_random_event_state.duplicate(true),
		"neutral_locations": state.neutral_locations.duplicate(true),
		"event_history": [],
		"event_records": [],
		"kingdom_history": [],
		"pending_battles": [],
		"navigation_bookmarks": [],
		"live_world_notification_settings": {},
		"last_save_unix_time": 0,
	}
	_check(
		LiveWorldSimulatorScript.is_valid_save_data(
			live_world_payload,
			LiveWorldSimulatorScript.SAVE_VERSION,
			WorldGeneratorScript.KINGDOM_COUNT,
			LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
		),
		"valid Live World snapshot passes the shared schema validator"
	)
	var empty_route_cache_payload: Dictionary = live_world_payload.duplicate(true)
	var empty_route_cache_kingdoms: Array = empty_route_cache_payload.get("kingdoms", []).duplicate(true)
	if not empty_route_cache_kingdoms.is_empty():
		var empty_route_record: Dictionary = empty_route_cache_kingdoms[0]
		empty_route_record["army_route_target_key"] = ""
		empty_route_record["army_route_detour_active"] = false
		empty_route_record["army_route_path"] = []
		empty_route_record["army_route_path_target_cell"] = []
		empty_route_cache_kingdoms[0] = empty_route_record
		empty_route_cache_payload["kingdoms"] = empty_route_cache_kingdoms
		_check(
			LiveWorldSimulatorScript.is_valid_save_data(empty_route_cache_payload, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
			"Live World accepts an ordinary save with an empty route cache without indexing a missing first step"
		)
	var blocked_route_cache_payload: Dictionary = live_world_payload.duplicate(true)
	var blocked_route_cache_kingdoms: Array = blocked_route_cache_payload.get("kingdoms", []).duplicate(true)
	if not blocked_route_cache_kingdoms.is_empty():
		var blocked_route_record: Dictionary = blocked_route_cache_kingdoms[0]
		blocked_route_record["army_route_target_key"] = "0:city:1"
		blocked_route_record["army_route_detour_active"] = true
		blocked_route_record["army_route_path"] = []
		blocked_route_record["army_route_path_target_cell"] = []
		blocked_route_cache_kingdoms[0] = blocked_route_record
		blocked_route_cache_payload["kingdoms"] = blocked_route_cache_kingdoms
		_check(
			LiveWorldSimulatorScript.is_valid_save_data(blocked_route_cache_payload, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
			"Live World accepts a blocked detour state with no currently reachable cached step"
		)
	var oversized_live_world_turn: Dictionary = live_world_payload.duplicate(true)
	oversized_live_world_turn["turn_number"] = SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER + 1
	_check(
		not LiveWorldSimulatorScript.is_valid_save_data(oversized_live_world_turn, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
		"Live World rejects turn numbers above the supported range"
	)
	var maximum_live_world_turn: Dictionary = live_world_payload.duplicate(true)
	maximum_live_world_turn["turn_number"] = SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER
	_check(
		LiveWorldSimulatorScript.is_valid_save_data(maximum_live_world_turn, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
		"Live World accepts the inclusive maximum supported turn number"
	)
	var zero_live_world_turn: Dictionary = live_world_payload.duplicate(true)
	zero_live_world_turn["turn_number"] = 0
	_check(
		not LiveWorldSimulatorScript.is_valid_save_data(zero_live_world_turn, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
		"Live World rejects zero as a saved turn number"
	)
	var saved_live_turn: int = state.turn_number
	state.turn_number = SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER
	var max_turn_result: Dictionary = LiveWorldSimulatorScript.advance_turn(state, LiveWorldSimulatorScript.create_observer_kingdom(state))
	_check(not bool(max_turn_result.get("success", true)) and state.turn_number == SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER, "Live World worker refuses to simulate beyond the supported turn range")
	state.turn_number = saved_live_turn
	var live_world_player_target: Dictionary = live_world_payload.duplicate(true)
	var player_target_kingdoms: Array = live_world_player_target["kingdoms"].duplicate(true)
	if not player_target_kingdoms.is_empty():
		var player_target_record: Dictionary = player_target_kingdoms[0]
		player_target_record["target_kingdom_id"] = DiplomacyCatalogScript.PLAYER_ID
		player_target_record["war_target_kingdom_id"] = DiplomacyCatalogScript.PLAYER_ID
		player_target_kingdoms[0] = player_target_record
		live_world_player_target["kingdoms"] = player_target_kingdoms
		_check(
			LiveWorldSimulatorScript.is_valid_save_data(
				live_world_player_target,
				LiveWorldSimulatorScript.SAVE_VERSION,
				WorldGeneratorScript.KINGDOM_COUNT,
				LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
			),
			"Live World accepts the explicit player kingdom sentinel as a valid war target"
		)
	var legacy_live_world: Dictionary = live_world_payload.duplicate(true)
	for optional_live_field in ["world_size_id", "difficulty_id", "live_world_random_event_state", "event_history", "event_records", "kingdom_history", "pending_battles", "navigation_bookmarks", "live_world_notification_settings"]:
		legacy_live_world.erase(optional_live_field)
	_check(
		LiveWorldSimulatorScript.is_valid_save_data(
			legacy_live_world,
			LiveWorldSimulatorScript.SAVE_VERSION,
			WorldGeneratorScript.KINGDOM_COUNT,
			LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
		),
		"legacy Live World snapshot without optional fields remains compatible with version 1"
	)
	var invalid_live_settings: Dictionary = live_world_payload.duplicate(true)
	invalid_live_settings["live_world_notification_settings"] = "не словарь"
	_check(
		not LiveWorldSimulatorScript.is_valid_save_data(
			invalid_live_settings,
			LiveWorldSimulatorScript.SAVE_VERSION,
			WorldGeneratorScript.KINGDOM_COUNT,
			LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
		),
		"wrong optional Live World settings type is rejected"
	)
	var valid_route_cache_payload: Dictionary = live_world_payload.duplicate(true)
	var valid_route_cache_kingdoms: Array = valid_route_cache_payload.get("kingdoms", []).duplicate(true)
	if not valid_route_cache_kingdoms.is_empty():
		var route_cache_kingdom: Dictionary = valid_route_cache_kingdoms[0]
		var route_cache_origin := WorldGeneratorScript.array_to_cell(route_cache_kingdom.get("army_cell", []), Vector2i(9999, 9999))
		var route_cache_next := Vector2i(9999, 9999)
		for route_offset in WorldGeneratorScript.neighbors():
			var route_candidate := route_cache_origin + route_offset
			if WorldGeneratorScript.is_inside_world(route_candidate):
				route_cache_next = route_candidate
				break
		if WorldGeneratorScript.is_inside_world(route_cache_next):
			route_cache_kingdom["army_route_target_key"] = "0:city:1"
			route_cache_kingdom["army_route_detour_active"] = true
			route_cache_kingdom["army_route_path"] = [WorldGeneratorScript.encode_cell(route_cache_next)]
			route_cache_kingdom["army_route_path_target_cell"] = [0, 0]
			valid_route_cache_kingdoms[0] = route_cache_kingdom
			valid_route_cache_payload["kingdoms"] = valid_route_cache_kingdoms
			_check(
				LiveWorldSimulatorScript.is_valid_save_data(valid_route_cache_payload, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
				"Live World accepts a bounded, typed and contiguous cached army route"
			)
		var invalid_route_cache: Dictionary = valid_route_cache_payload.duplicate(true)
		var invalid_route_cache_kingdoms: Array = invalid_route_cache["kingdoms"].duplicate(true)
		var invalid_route_record: Dictionary = invalid_route_cache_kingdoms[0]
		invalid_route_record["army_route_path"] = [-1]
		invalid_route_cache_kingdoms[0] = invalid_route_record
		invalid_route_cache["kingdoms"] = invalid_route_cache_kingdoms
		_check(
			not LiveWorldSimulatorScript.is_valid_save_data(invalid_route_cache, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
			"Live World rejects encoded route cells outside the generated map"
		)
		var non_adjacent_first_cache: Dictionary = valid_route_cache_payload.duplicate(true)
		var non_adjacent_first_kingdoms: Array = non_adjacent_first_cache["kingdoms"].duplicate(true)
		var non_adjacent_first_record: Dictionary = non_adjacent_first_kingdoms[0]
		non_adjacent_first_record["army_route_path"] = [WorldGeneratorScript.encode_cell(route_cache_origin)]
		non_adjacent_first_kingdoms[0] = non_adjacent_first_record
		non_adjacent_first_cache["kingdoms"] = non_adjacent_first_kingdoms
		_check(
			not LiveWorldSimulatorScript.is_valid_save_data(non_adjacent_first_cache, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
			"Live World rejects a cached first step that is not adjacent to the army"
		)
		var discontinuous_route_cache: Dictionary = valid_route_cache_payload.duplicate(true)
		var discontinuous_route_kingdoms: Array = discontinuous_route_cache["kingdoms"].duplicate(true)
		var discontinuous_route_record: Dictionary = discontinuous_route_kingdoms[0]
		var repeated_route_cell := int(discontinuous_route_record["army_route_path"][0])
		discontinuous_route_record["army_route_path"] = [repeated_route_cell, repeated_route_cell]
		discontinuous_route_kingdoms[0] = discontinuous_route_record
		discontinuous_route_cache["kingdoms"] = discontinuous_route_kingdoms
		_check(
			not LiveWorldSimulatorScript.is_valid_save_data(discontinuous_route_cache, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
			"Live World rejects non-adjacent cells in a cached army route"
		)
		var malformed_route_target: Dictionary = valid_route_cache_payload.duplicate(true)
		var malformed_target_kingdoms: Array = malformed_route_target["kingdoms"].duplicate(true)
		var malformed_target_record: Dictionary = malformed_target_kingdoms[0]
		malformed_target_record["army_route_path_target_cell"] = [0, 0, 9]
		malformed_target_kingdoms[0] = malformed_target_record
		malformed_route_target["kingdoms"] = malformed_target_kingdoms
		_check(
			not LiveWorldSimulatorScript.is_valid_save_data(malformed_route_target, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
			"Live World rejects malformed cached-route target coordinates"
		)
	var invalid_route_cache_type: Dictionary = live_world_payload.duplicate(true)
	var invalid_route_type_kingdoms: Array = invalid_route_cache_type.get("kingdoms", []).duplicate(true)
	if not invalid_route_type_kingdoms.is_empty():
		var invalid_route_type_record: Dictionary = invalid_route_type_kingdoms[0]
		invalid_route_type_record["army_route_path"] = "not an array"
		invalid_route_type_kingdoms[0] = invalid_route_type_record
		invalid_route_cache_type["kingdoms"] = invalid_route_type_kingdoms
		_check(
			not LiveWorldSimulatorScript.is_valid_save_data(invalid_route_cache_type, LiveWorldSimulatorScript.SAVE_VERSION, WorldGeneratorScript.KINGDOM_COUNT, LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID),
			"Live World rejects a cached army route with the wrong container type"
		)
	var invalid_live_history: Dictionary = live_world_payload.duplicate(true)
	invalid_live_history["kingdom_history"] = [{"population": "не массив", "cities": []}]
	_check(
		not LiveWorldSimulatorScript.is_valid_save_data(
			invalid_live_history,
			LiveWorldSimulatorScript.SAVE_VERSION,
			WorldGeneratorScript.KINGDOM_COUNT,
			LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
		),
		"malformed nested Live World history is rejected"
	)
	var invalid_live_kingdom_reference: Dictionary = live_world_payload.duplicate(true)
	var invalid_live_kingdoms: Array = invalid_live_kingdom_reference["kingdoms"].duplicate(true)
	if not invalid_live_kingdoms.is_empty():
		var invalid_first_kingdom: Dictionary = invalid_live_kingdoms[0]
		invalid_first_kingdom["target_kingdom_id"] = 9999
		invalid_live_kingdoms[0] = invalid_first_kingdom
		invalid_live_kingdom_reference["kingdoms"] = invalid_live_kingdoms
		_check(
			not LiveWorldSimulatorScript.is_valid_save_data(
				invalid_live_kingdom_reference,
				LiveWorldSimulatorScript.SAVE_VERSION,
				WorldGeneratorScript.KINGDOM_COUNT,
				LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
			),
			"Live World rejects dangling kingdom target references"
		)
	var invalid_history_number: Dictionary = live_world_payload.duplicate(true)
	invalid_history_number["kingdom_history"] = [{"turn": 1, "population": ["не число"], "cities": [0]}]
	_check(
		not LiveWorldSimulatorScript.is_valid_save_data(
			invalid_history_number,
			LiveWorldSimulatorScript.SAVE_VERSION,
			WorldGeneratorScript.KINGDOM_COUNT,
			LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
		),
		"Live World rejects non-numeric population history values"
	)
	var wrong_live_version: Dictionary = live_world_payload.duplicate(true)
	wrong_live_version["version"] = 999
	_check(
		not LiveWorldSimulatorScript.is_valid_save_data(
			wrong_live_version,
			LiveWorldSimulatorScript.SAVE_VERSION,
			WorldGeneratorScript.KINGDOM_COUNT,
			LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
		),
		"Live World writer and reader reject unknown save versions"
	)


	var live_world_worker := LiveWorldSaveWorkerScript.new()
	_remove_file(LIVE_WORLD_SAVE_PATH)
	_remove_file(LIVE_WORLD_TEMP_PATH)
	_check(_write_text(LIVE_WORLD_BACKUP_PATH, "known-good-live-world-backup"), "Live World lone backup fixture is created")
	live_world_worker.write_save_snapshot(
		live_world_payload,
		ProjectSettings.globalize_path(LIVE_WORLD_TEMP_PATH),
		ProjectSettings.globalize_path(LIVE_WORLD_SAVE_PATH),
		ProjectSettings.globalize_path(LIVE_WORLD_BACKUP_PATH),
		123456,
		false
	)
	var live_world_write_result: Dictionary = live_world_worker.take_result()
	_check(bool(live_world_write_result.get("success", false)), "Live World worker writes an atomically validated snapshot")
	_check(FileAccess.file_exists(LIVE_WORLD_SAVE_PATH), "Live World primary save appears after worker write")
	var retained_live_backup := ""
	var retained_backup_file := FileAccess.open(LIVE_WORLD_BACKUP_PATH, FileAccess.READ)
	if retained_backup_file != null:
		retained_live_backup = retained_backup_file.get_as_text()
		retained_backup_file.close()
	_check(retained_live_backup == "known-good-live-world-backup", "Live World writer preserves a lone backup when primary is absent")
	live_world_worker.read_save_snapshot(
		ProjectSettings.globalize_path(LIVE_WORLD_SAVE_PATH),
		ProjectSettings.globalize_path(LIVE_WORLD_BACKUP_PATH),
		LiveWorldSimulatorScript.SAVE_VERSION,
		WorldGeneratorScript.KINGDOM_COUNT,
		LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	)
	var live_world_read_result: Dictionary = live_world_worker.take_result()
	var restored_live_world: Variant = live_world_read_result.get("payload", {})
	_check(bool(live_world_read_result.get("success", false)), "Live World worker reads back a validated primary snapshot")
	_check(restored_live_world is Dictionary and restored_live_world.get("turn_number", -1) == state.turn_number, "Live World round-trip preserves turn state")
	_check(_write_text(LIVE_WORLD_BACKUP_PATH, JSON.stringify(live_world_payload)), "valid Live World backup fixture is written")
	_check(_write_text(LIVE_WORLD_SAVE_PATH, "{ interrupted json"), "corrupt Live World primary fixture is written")
	live_world_worker.read_save_snapshot(
		ProjectSettings.globalize_path(LIVE_WORLD_SAVE_PATH),
		ProjectSettings.globalize_path(LIVE_WORLD_BACKUP_PATH),
		LiveWorldSimulatorScript.SAVE_VERSION,
		WorldGeneratorScript.KINGDOM_COUNT,
		LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	)
	var recovered_live_world_result: Dictionary = live_world_worker.take_result()
	_check(bool(recovered_live_world_result.get("success", false)), "Live World worker falls back to a valid backup after primary corruption")
	_check(bool(recovered_live_world_result.get("loaded_from_backup", false)), "Live World recovery identifies the backup source")
	_remove_file(LIVE_WORLD_SAVE_PATH)
	_remove_file(LIVE_WORLD_TEMP_PATH)
	_remove_file(LIVE_WORLD_BACKUP_PATH)
	live_world_worker = null

	_check(state.cities.is_empty() or (state.active_city_id >= 0 and state.active_city_id < state.cities.size()), "active city reference remains valid after load")
	var route_references_valid := true
	for route in state.trade_routes:
		var from_city := int(route.get("from_city_id", -1))
		var to_city := int(route.get("to_city_id", -1))
		if from_city < 0 or to_city < 0 or from_city >= state.cities.size() or to_city >= state.cities.size():
			route_references_valid = false
	_check(route_references_valid, "loaded trade routes do not reference missing cities")
	var hero_ids: Dictionary = {}
	for hero in state.hero_roster:
		hero_ids[str(hero.get("id", ""))] = true
	var army_hero_references_valid := true
	for army in state.player_armies:
		var hero_id := str(army.get("hero_id", ""))
		if not hero_id.is_empty() and not hero_ids.has(hero_id):
			army_hero_references_valid = false
	_check(army_hero_references_valid, "loaded armies do not reference missing heroes")

	state.queue_free()
	await process_frame
	_remove_file(SAVE_PATH)
	_remove_file(TEMP_PATH)
	_remove_file(BACKUP_PATH)
	if had_main:
		_check(_write_bytes(SAVE_PATH, original_main), "original primary save is restored")
	if had_temp:
		_check(_write_bytes(TEMP_PATH, original_temp), "original temporary save is restored")
	if had_backup:
		_check(_write_bytes(BACKUP_PATH, original_backup), "original backup save is restored")

	if _failures > 0:
		printerr("Save/load validation smoke tests failed: %d" % _failures)
		quit(1)
	else:
		print("All save/load validation smoke tests passed.")
		quit(0)
