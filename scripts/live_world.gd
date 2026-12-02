extends Node2D

const LiveWorldTaskResultScript = preload("res://scripts/live_world_task_result.gd")

const StrategyMapScene = preload("res://scenes/strategy_map.tscn")
const CombatTestScene = preload("res://scenes/combat_test.tscn")
const UnitCatalogScriptForLiveWorld = preload("res://scripts/unit_catalog.gd")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const CampaignSetupCatalogScript = preload("res://scripts/campaign_setup_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const UiThemeScript = preload("res://scripts/ui_theme.gd")
const UiMetricsScript = preload("res://scripts/ui_metrics.gd")
const DiplomacyCatalogScriptForLiveWorld = preload("res://scripts/diplomacy_catalog.gd")
const FactionCatalogScriptForLiveWorld = preload("res://scripts/faction_catalog.gd")
const CityDevelopmentCatalogScriptForLiveWorld = preload("res://scripts/city_development_catalog.gd")
const StrategicMapDetailsScriptForLiveWorld = preload("res://scripts/strategic_map_details.gd")
const LiveWorldSaveWorkerScript = preload("res://scripts/live_world_save_worker.gd")
const LiveWorldHistoryChartScript = preload("res://scripts/live_world_history_chart.gd")

const SAVE_PATH := "user://live_world_save.json"
const SAVE_TEMP_PATH := "user://live_world_save.json.tmp"
const SAVE_BACKUP_PATH := "user://live_world_save.backup.json"
const SAVE_VERSION := 1
const BASE_TURN_INTERVAL := 1.15
const MAX_EVENT_LINES := 42
const MAX_KINGDOM_HISTORY_POINTS := 100
const AUTOSAVE_TURN_INTERVAL := 10
const UI_REFRESH_INTERVAL_MSEC := 250

static var _event_food_word_regex: RegEx

var _campaign_snapshot: Dictionary = {}
var _campaign_snapshot_worker: RefCounted
var _observer_kingdom: Dictionary = {}
var _map: Node2D
var _turn_accumulator: float = 0.0
var _turn_interval: float = BASE_TURN_INTERVAL
var _simulation_running: bool = true
var _speed_multiplier: float = 1.0
var _event_history: Array[String] = []
var _event_records: Array[Dictionary] = []
var _kingdom_history: Array[Dictionary] = []
var _kingdom_rank_mode: String = "population"
var _event_filter_category: String = ""
var _event_feed_expanded: bool = true
var _event_unread_count: int = 0
var _turns_since_save: int = 0
var _world_save_pending: bool = false
var _world_save_not_before_msec: int = 0
var _save_worker: RefCounted
var _save_snapshot_task_id: int = -1
var _save_snapshot_saved_at: int = 0
var _save_task_id: int = -1
var _save_pending_after_current: bool = false
var _last_save_unix_time: int = 0
var _save_status_error: String = ""
var _loaded_from_backup: bool = false
var _manual_save_requested: bool = false
var _load_worker: RefCounted
var _battle_queue: Array[Dictionary] = []
var _active_battle: Dictionary = {}
var _resume_after_battle: bool = true
var _last_turn_duration_ms: float = 0.0
var _world_state_bootstrap_ms: float = 0.0
var _simulation_task_id: int = -1
var _simulation_task_started_usec: int = 0
var _simulation_worker: RefCounted
var _simulation_worker_campaign: Node
var _simulation_task_result_slot: RefCounted
var _performance_tracker: RefCounted
var _turn_duration_sample_times_ms: Array[int] = []
var _turn_duration_samples_ms: Array[float] = []
var _ui_refresh_pending: bool = true
var _event_log_dirty: bool = true
var _last_ui_refresh_msec: int = 0
var _last_ui_speed_multiplier: float = -1.0

var _status_label: Label
var _event_label: RichTextLabel
var _event_panel: PanelContainer
var _event_filter_row: HBoxContainer
var _event_scroll: ScrollContainer
var _event_feed_toggle_button: Button
var _event_filter_buttons: Dictionary = {}
var _event_panel_top_anchor: float = 0.0
var _event_panel_expanded_bottom_anchor: float = 0.0
var _event_panel_collapsed_bottom_anchor: float = 0.0
var _save_button: Button
var _save_status_label: Label
var _pause_button: Button
var _speed_buttons: Dictionary = {}
var _battle_overlay: ColorRect
var _battle_title_label: Label
var _battle_result_label: Label
var _battle_summary_label: Label
var _battle_continue_button: Button
var _battle_watch_button: Button
var _live_world_canvas: CanvasLayer
var _live_world_ui_root: Control
var _battle_visual_scene: Node3D
var _last_visual_battle_result: Dictionary = {}
var _kingdoms_button: Button
var _layers_button: Button
var _info_overlay: ColorRect
var _info_panel: PanelContainer
var _info_title_label: Label
var _info_summary_label: Label
var _info_content: VBoxContainer
var _info_back_button: Button
var _info_center_button: Button
var _info_close_button: Button
var _info_view: String = ""
var _info_selected_kingdom_id: int = -1
var _info_selected_cell: Vector2i = Vector2i(9999, 9999)


func _ready() -> void:
	add_to_group("live_world_controller")
	var bootstrap_started_usec := Time.get_ticks_usec()
	var campaign_snapshot_source := _capture_campaign_state()
	_campaign_snapshot_worker = LiveWorldSaveWorkerScript.new()
	var snapshot_task_id := WorkerThreadPool.add_task(
		Callable(_campaign_snapshot_worker, "capture_save_snapshot").bind(campaign_snapshot_source),
		false,
		"Project Ember campaign restore snapshot"
	)
	if snapshot_task_id >= 0:
		while not WorkerThreadPool.is_task_completed(snapshot_task_id):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(snapshot_task_id)
		var snapshot_result: Dictionary = _campaign_snapshot_worker.call("take_result")
		var detached_snapshot: Variant = snapshot_result.get("payload", {})
		_campaign_snapshot = detached_snapshot if bool(snapshot_result.get("success", false)) and detached_snapshot is Dictionary else campaign_snapshot_source.duplicate(true)
	else:
		_campaign_snapshot = campaign_snapshot_source.duplicate(true)
	_campaign_snapshot_worker = null
	AppSession.live_world_mode = true
	var resume_requested := AppSession.live_world_resume_requested
	AppSession.live_world_resume_requested = false
	var loaded := false
	if resume_requested:
		loaded = await _load_live_world_async()
	if not loaded:
		var unreadable_existing_save := resume_requested and has_saved_world()
		_start_new_live_world()
		if unreadable_existing_save:
			_append_event("ОШИБКА: основное и резервное сохранения не прошли проверку. Старые файлы оставлены без изменений; создан новый мир.")
	if _kingdom_history.is_empty():
		_record_kingdom_history_point()
	_world_state_bootstrap_ms = float(Time.get_ticks_usec() - bootstrap_started_usec) / 1000.0
	_map = StrategyMapScene.instantiate() as Node2D
	_map.name = "StrategyMap"
	add_child(_map)
	_simulation_worker = LiveWorldSimulatorScript.new()
	if _map.has_method("get_performance_cost_tracker"):
		_performance_tracker = _map.call("get_performance_cost_tracker")
	_create_ui()
	if is_instance_valid(_map) and is_instance_valid(_live_world_ui_root) and _map.has_method("set_touch_ui_root"):
		_map.call("set_touch_ui_root", _live_world_ui_root)
	var gesture_router := _map.get_node_or_null("TouchGestureRouter")
	if is_instance_valid(gesture_router) and gesture_router.has_signal("tap"):
		var tap_callback := Callable(self, "_on_live_world_map_tap")
		if not gesture_router.is_connected("tap", tap_callback):
			gesture_router.connect("tap", tap_callback)
	if not _battle_queue.is_empty():
		# Pending battle reports are notifications, not a pause condition. The
		# observer world resumes automatically after loading and keeps advancing
		# while the player reads or dismisses the report.
		_show_next_battle()
	_refresh_ui()
	set_process(true)


func _process(delta: float) -> void:
	var process_started_usec := Time.get_ticks_usec()
	_process_live_world_save_task()
	_process_deferred_ui_refresh()
	var interval := _get_simulation_turn_interval()
	# A mobile device must have breathing room between expensive observer turns.
	# The selected x1/x2/x4 clock runs only while no worker turn is active; worker
	# execution time is not accumulated as a backlog. This prevents an overdue
	# turn from launching immediately on the same frame the previous one commits.
	if _simulation_running and _simulation_task_id < 0 and _save_snapshot_task_id < 0:
		_turn_accumulator = minf(_turn_accumulator + minf(delta, 0.25), interval)
	if _simulation_task_id >= 0:
		if not WorkerThreadPool.is_task_completed(_simulation_task_id):
			_record_simulation_process_usec(process_started_usec)
			return
		# A completed worker result is committed regardless of whether the player
		# paused while it was running. A pause prevents scheduling the next turn.
		_complete_simulation_task()
	# Disk IO and JSON encoding are handled by a worker task. Save scheduling
	# never pauses camera gestures or changes the simulation clock.
	_process_deferred_world_save()
	if not _simulation_running:
		_record_simulation_process_usec(process_started_usec)
		return
	# Heavy AI/diplomacy work runs on a worker and never touches live SceneTree
	# state. Processing time does not modify the player's selected game speed.
	if _turn_accumulator >= interval and _simulation_task_id < 0 and _save_snapshot_task_id < 0:
		# Start a fresh interval after the worker finishes, instead of carrying
		# elapsed worker time forward as an immediate next-turn backlog.
		_turn_accumulator = 0.0
		_advance_one_turn()
	_record_simulation_process_usec(process_started_usec)


func _get_simulation_turn_interval() -> float:
	return maxf(0.20, _turn_interval / clampf(_speed_multiplier, 1.0, 4.0))


func _is_live_world_map_in_motion() -> bool:
	return is_instance_valid(_map) and _map.has_method("is_live_world_map_in_motion") and bool(_map.call("is_live_world_map_in_motion"))


func _request_deferred_world_save(delay_msec: int = 900) -> void:
	_world_save_pending = true
	_world_save_not_before_msec = maxi(_world_save_not_before_msec, Time.get_ticks_msec() + maxi(250, delay_msec))


func _process_deferred_world_save() -> void:
	if not _world_save_pending or _simulation_task_id >= 0:
		return
	if Time.get_ticks_msec() < _world_save_not_before_msec:
		return
	_world_save_pending = false
	_world_save_not_before_msec = 0
	_save_live_world()


func _record_simulation_process_usec(started_usec: int) -> void:
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "Симуляция · _process", Time.get_ticks_usec() - started_usec)

func _complete_simulation_task(refresh_ui: bool = true) -> void:
	if _simulation_task_id < 0:
		return
	var task_id := _simulation_task_id
	_simulation_task_id = -1
	var wait_error: Error = WorkerThreadPool.wait_for_task_completion(task_id)
	var apply_started_usec := Time.get_ticks_usec()
	var task_result: Variant = {}
	var result_slot_ready := is_instance_valid(_simulation_task_result_slot) and bool(_simulation_task_result_slot.call("has_result"))
	if wait_error == OK and result_slot_ready:
		task_result = _simulation_task_result_slot.call("take_result")
	_simulation_task_result_slot = null
	if wait_error != OK or not task_result is Dictionary or not task_result.has("campaign_state") or not task_result.has("simulation_result"):
		if is_instance_valid(_simulation_worker_campaign):
			_simulation_worker_campaign.free()
			_simulation_worker_campaign = null
		_simulation_task_started_usec = 0
		_simulation_running = false
		_append_event("Симуляция остановлена: рабочий поток не вернул результат.")
		if refresh_ui:
			_refresh_ui()
		return
	var worker_bundle: Dictionary = task_result
	var state_value: Variant = worker_bundle.get("campaign_state", {})
	var result_value: Variant = worker_bundle.get("simulation_result", {})
	if not state_value is Dictionary or not result_value is Dictionary or not state_value.has("turn_number") or not result_value.has("success"):
		if is_instance_valid(_simulation_worker_campaign):
			_simulation_worker_campaign.free()
			_simulation_worker_campaign = null
		_simulation_task_started_usec = 0
		_simulation_running = false
		_append_event("Симуляция остановлена: рабочий поток вернул неполный результат.")
		if refresh_ui:
			_refresh_ui()
		return
	var previous_army_positions := _capture_live_world_army_positions()
	var previous_city_levels := _capture_live_world_settlement_levels()
	LiveWorldSimulatorScript.apply_turn_state(CampaignState, state_value)
	var next_army_positions := _capture_live_world_army_positions()
	if is_instance_valid(_map) and _map.has_method("set_live_world_army_motion_transitions"):
		_map.call("set_live_world_army_motion_transitions", previous_army_positions, next_army_positions, _get_simulation_turn_interval())
	if is_instance_valid(_simulation_worker_campaign):
		_simulation_worker_campaign.free()
		_simulation_worker_campaign = null
	var apply_usec := Time.get_ticks_usec() - apply_started_usec
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "Симуляция · WorkerThreadPool", int(worker_bundle.get("worker_usec", 0)))
		_performance_tracker.call("record_usec", "Симуляция · применение результата", apply_usec)
		var phase_metrics_value: Variant = result_value.get("phase_usec", {})
		if phase_metrics_value is Dictionary:
			_performance_tracker.call("record_usec", "Симуляция · дипломатия", int(phase_metrics_value.get("diplomacy", 0)))
			_performance_tracker.call("record_usec", "Симуляция · ИИ держав", int(phase_metrics_value.get("kingdom_ai", 0)))
			_performance_tracker.call("record_usec", "Симуляция · магия и синхронизация", int(phase_metrics_value.get("finalization", 0)))
	_last_turn_duration_ms = float(Time.get_ticks_usec() - _simulation_task_started_usec) / 1000.0
	_record_turn_duration_sample(_last_turn_duration_ms)
	_simulation_task_started_usec = 0
	_apply_turn_result(result_value)
	if bool(result_value.get("success", false)):
		_append_city_level_events(previous_city_levels)
	if refresh_ui:
		_refresh_ui()


func _capture_live_world_army_positions() -> Dictionary:
	var positions: Dictionary = {}
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		var army_value: Variant = kingdom.get("army", [])
		if not bool(kingdom.get("alive", true)) or not army_value is Array or (army_value as Array).is_empty():
			continue
		positions["kingdom:%d" % kingdom_index] = WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
	for army_index in range(CampaignState.player_armies.size()):
		var army_record: Dictionary = CampaignState.player_armies[army_index]
		var units_value: Variant = army_record.get("units", [])
		if not units_value is Array or (units_value as Array).is_empty():
			continue
		var army_id := str(army_record.get("id", "player_%d" % army_index))
		positions["player:%s" % army_id] = WorldGeneratorScript.array_to_cell(army_record.get("cell", []), Vector2i(9999, 9999))
	return positions


func _record_turn_duration_sample(duration_ms: float) -> void:
	var now := Time.get_ticks_msec()
	_turn_duration_sample_times_ms.append(now)
	_turn_duration_samples_ms.append(maxf(0.0, duration_ms))
	_trim_turn_duration_samples(now)


func _trim_turn_duration_samples(now: int = -1) -> void:
	var current_time := Time.get_ticks_msec() if now < 0 else now
	while not _turn_duration_sample_times_ms.is_empty() and current_time - _turn_duration_sample_times_ms[0] > 5000:
		_turn_duration_sample_times_ms.pop_front()
		_turn_duration_samples_ms.pop_front()


func get_live_world_performance_snapshot() -> Dictionary:
	_trim_turn_duration_samples()
	var maximum_ms := 0.0
	for sample in _turn_duration_samples_ms:
		maximum_ms = maxf(maximum_ms, sample)
	return {
		"world_state_bootstrap_ms": _world_state_bootstrap_ms,
		"last_turn_ms": _last_turn_duration_ms,
		"turn_max_5s_ms": maximum_ms,
		"turn_sample_count": _turn_duration_samples_ms.size(),
		"performance_top5": _performance_tracker.call("get_top_slowest", 5) if _performance_tracker != null else [],
		"simulation_task_pending": _simulation_task_id >= 0,
	}


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if AppSession.live_world_mode and is_inside_tree():
			# Finalize the detached simulation snapshot before persisting the world.
			# This runs at an application lifecycle boundary, not during a rendered frame.
			if _simulation_task_id >= 0:
				_complete_simulation_task(false)
			_world_save_pending = false
			_save_live_world()
			_flush_live_world_save_tasks()


func _exit_tree() -> void:
	# Commit the final completed simulation result before the shutdown snapshot.
	if _simulation_task_id >= 0:
		_complete_simulation_task(false)
	if is_instance_valid(_simulation_worker_campaign):
		_simulation_worker_campaign.free()
		_simulation_worker_campaign = null
	_world_save_pending = false
	_world_save_not_before_msec = 0
	_save_live_world()
	# Shutdown is not a rendered frame: join the IO task so Android cannot
	# suspend the process between writing the temporary file and atomic rename.
	_flush_live_world_save_tasks()
	AppSession.live_world_mode = false
	AppSession.live_world_resume_requested = false
	AppSession.live_world_battle_preview.clear()
	_restore_campaign_state()


func _capture_campaign_state() -> Dictionary:
	var snapshot: Dictionary = {}
	for property in CampaignState.get_property_list():
		var usage := int(property.get("usage", 0))
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var property_name := str(property.get("name", ""))
		if property_name.is_empty():
			continue
		# Return a shallow reference map. _ready() deep-copies it on a worker
		# before the Live World replaces CampaignState, avoiding a long frame.
		snapshot[property_name] = CampaignState.get(property_name)
	return snapshot


func _restore_campaign_state() -> void:
	if _campaign_snapshot.is_empty():
		return
	for property_name in _campaign_snapshot.keys():
		# The snapshot is already detached and is consumed exactly once here.
		CampaignState.set(str(property_name), _campaign_snapshot[property_name])
	var world_size := str(CampaignState.world_size_id)
	WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius(world_size))
	_campaign_snapshot.clear()


func _start_new_live_world() -> void:
	_battle_queue.clear()
	_active_battle.clear()
	var selected_world_size := CampaignSetupCatalogScript.normalize_world_size_id(str(CampaignState.world_size_id))
	var selected_difficulty := CampaignSetupCatalogScript.normalize_difficulty_id(str(CampaignState.difficulty_id))
	var world_seed := int(abs(Time.get_unix_time_from_system())) % 2147483000
	CampaignState.world_size_id = selected_world_size
	CampaignState.difficulty_id = selected_difficulty
	CampaignState.new_campaign(false, world_seed)
	CampaignState.live_world_observer_mode = true
	_observer_kingdom = LiveWorldSimulatorScript.create_observer_kingdom(CampaignState)
	LiveWorldSimulatorScript.initialize_diplomacy(CampaignState, _observer_kingdom)
	_event_history.clear()
	_event_records.clear()
	_kingdom_history.clear()
	_turns_since_save = 0
	_last_save_unix_time = 0
	_loaded_from_backup = false
	_append_event("Ход 1 · В мире появились десять независимых держав.")
	_simulation_running = true
	_speed_multiplier = 1.0
	_turn_accumulator = 0.0


func _load_live_world_async() -> bool:
	_load_worker = LiveWorldSaveWorkerScript.new()
	var worker := _load_worker
	var task_id := WorkerThreadPool.add_task(
		Callable(worker, "read_save_snapshot").bind(
			ProjectSettings.globalize_path(SAVE_PATH),
			ProjectSettings.globalize_path(SAVE_BACKUP_PATH),
			SAVE_VERSION,
			WorldGeneratorScript.KINGDOM_COUNT,
			LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
		),
		false,
		"Project Ember Live World load"
	)
	if task_id < 0:
		_load_worker = null
		return _load_live_world()
	while not WorkerThreadPool.is_task_completed(task_id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task_id)
	var result: Dictionary = worker.call("take_result")
	_load_worker = null
	if not bool(result.get("success", false)):
		return false
	_loaded_from_backup = bool(result.get("loaded_from_backup", false))
	return _apply_live_world_save_data(result.get("payload", {}), true)


func _load_live_world() -> bool:
	# Synchronous compatibility path retained for callers and regression tests.
	var data := _read_live_world_save_file(SAVE_PATH)
	_loaded_from_backup = false
	if data.is_empty():
		data = _read_live_world_save_file(SAVE_BACKUP_PATH)
		_loaded_from_backup = not data.is_empty()
	if data.is_empty():
		return false
	return _apply_live_world_save_data(data)


func _read_live_world_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK or not parser.data is Dictionary:
		return {}
	var data: Dictionary = parser.data
	return data if _is_valid_live_world_save_data(data) else {}


func _is_valid_live_world_save_data(data: Dictionary) -> bool:
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	var kingdoms_value: Variant = data.get("kingdoms", [])
	var observer_value: Variant = data.get("observer_kingdom", {})
	var relations_value: Variant = data.get("diplomacy_relations", {})
	if not kingdoms_value is Array or (kingdoms_value as Array).size() != WorldGeneratorScript.KINGDOM_COUNT:
		return false
	for kingdom_value in kingdoms_value:
		if not kingdom_value is Dictionary:
			return false
	if not observer_value is Dictionary or int(observer_value.get("id", -1)) != LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID:
		return false
	return relations_value is Dictionary


func _apply_live_world_save_data(data_value: Variant, detached_worker_data: bool = false) -> bool:
	if not data_value is Dictionary:
		return false
	var data: Dictionary = data_value
	if not _is_valid_live_world_save_data(data):
		return false
	var seed := clampi(int(data.get("world_seed", WorldGeneratorScript.DEFAULT_SEED)), 1, 2147483000)
	CampaignState.world_size_id = CampaignSetupCatalogScript.normalize_world_size_id(str(data.get("world_size_id", CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID)))
	CampaignState.difficulty_id = CampaignSetupCatalogScript.normalize_difficulty_id(str(data.get("difficulty_id", "standard")))
	CampaignState.new_campaign(false, seed)
	CampaignState.world_generation_version = clampi(int(data.get("world_generation_version", WorldGeneratorScript.WORLD_GENERATION_VERSION)), 1, WorldGeneratorScript.WORLD_GENERATION_VERSION)
	CampaignState.live_world_observer_mode = true
	if detached_worker_data:
		# The worker parsed and normalized these containers. Transfer ownership
		# directly instead of duplicating the full world again on the main thread.
		# Dictionary.get() exposes a Variant as an untyped Array, so only the
		# outer typed containers are rebuilt here; nested records are not copied.
		var loaded_kingdoms: Array[Dictionary] = []
		for kingdom_value in data.get("kingdoms", []):
			if kingdom_value is Dictionary:
				loaded_kingdoms.append(kingdom_value)
		if loaded_kingdoms.size() != WorldGeneratorScript.KINGDOM_COUNT:
			return false
		CampaignState.kingdoms = loaded_kingdoms
		var loaded_neutral_locations: Array[Dictionary] = []
		for neutral_value_item in data.get("neutral_locations", []):
			if neutral_value_item is Dictionary:
				loaded_neutral_locations.append(neutral_value_item)
		CampaignState.neutral_locations = loaded_neutral_locations
	else:
		CampaignState.kingdoms = LiveWorldSimulatorScript._copy_dictionary_array(data.get("kingdoms", []))
		var neutral_value: Variant = data.get("neutral_locations", [])
		CampaignState.neutral_locations = LiveWorldSimulatorScript._copy_dictionary_array(neutral_value) if neutral_value is Array else []
	var observer_value: Variant = data.get("observer_kingdom", {})
	_observer_kingdom = observer_value if detached_worker_data else observer_value.duplicate(true)
	var relations_value: Variant = data.get("diplomacy_relations", {})
	CampaignState.diplomacy_relations = relations_value if detached_worker_data else relations_value.duplicate(true)
	CampaignState.turn_number = clampi(int(data.get("turn_number", 1)), 1, 100000000)
	CampaignState.live_world_observer_mode = true
	if detached_worker_data:
		_event_history.clear()
		for event_text in data.get("event_history", []):
			if event_text is String:
				_event_history.append(event_text)
	else:
		_event_history = LiveWorldSimulatorScript._copy_string_array(data.get("event_history", []))
	_trim_event_history()
	_event_records.clear()
	var saved_event_records_value: Variant = data.get("event_records", [])
	if saved_event_records_value is Array:
		for record_value in saved_event_records_value:
			if not record_value is Dictionary:
				continue
			var record: Dictionary = record_value.duplicate(true)
			var message := str(record.get("message", "")).strip_edges()
			if message.is_empty():
				continue
			var category := str(record.get("category", _classify_event_category(message)))
			var cell_value: Variant = record.get("cell", [])
			var safe_cell: Array = []
			if cell_value is Array and (cell_value as Array).size() >= 2:
				safe_cell = [int(cell_value[0]), int(cell_value[1])]
			var ids_value: Variant = record.get("kingdom_ids", [])
			var ids: Array[int] = []
			if ids_value is Array:
				for id_value in ids_value:
					var kingdom_id := int(id_value)
					if kingdom_id >= 0 and kingdom_id <= WorldGeneratorScript.KINGDOM_COUNT and not ids.has(kingdom_id):
						ids.append(kingdom_id)
			_event_records.append({
				"turn": int(record.get("turn", CampaignState.turn_number)),
				"message": message,
				"category": category,
				"cell": safe_cell,
				"kingdom_ids": ids,
			})
	_trim_event_history()
	if _event_records.is_empty() and not _event_history.is_empty():
		for message in _event_history:
			_event_records.append({
				"turn": _get_legacy_event_turn(message, CampaignState.turn_number),
				"message": message,
				"category": _classify_event_category(message),
				"cell": [],
				"kingdom_ids": _infer_event_kingdom_ids(message),
			})
	_kingdom_history.clear()
	var history_value: Variant = data.get("kingdom_history", [])
	if history_value is Array:
		for point_value in history_value:
			if not point_value is Dictionary:
				continue
			var point: Dictionary = point_value
			var populations_value: Variant = point.get("population", [])
			var cities_value: Variant = point.get("cities", [])
			if not populations_value is Array or not cities_value is Array:
				continue
			_kingdom_history.append(point.duplicate(true))
	while _kingdom_history.size() > MAX_KINGDOM_HISTORY_POINTS:
		_kingdom_history.pop_front()
	_last_save_unix_time = maxi(0, int(data.get("last_save_unix_time", 0)))
	_turns_since_save = 0
	_battle_queue.clear()
	_active_battle.clear()
	var pending_battles_value: Variant = data.get("pending_battles", [])
	if pending_battles_value is Array:
		for pending_battle in pending_battles_value:
			if pending_battle is Dictionary:
				_battle_queue.append(pending_battle if detached_worker_data else pending_battle.duplicate(true))
	LiveWorldSimulatorScript.sync_observer_to_campaign(CampaignState, _observer_kingdom)
	_simulation_running = true
	_speed_multiplier = 1.0
	_turn_accumulator = 0.0
	_event_log_dirty = true
	_ui_refresh_pending = true
	return true


func _get_legacy_event_turn(message: String, fallback_turn: int) -> int:
	if not message.begins_with("Ход "):
		return fallback_turn
	var separator := message.find(" · ")
	if separator <= 4:
		return fallback_turn
	var turn_text := message.substr(4, separator - 4)
	return clampi(int(turn_text), 1, fallback_turn) if turn_text.is_valid_int() else fallback_turn


func _advance_one_turn() -> void:
	if _simulation_task_id >= 0 or _save_snapshot_task_id >= 0:
		return
	var snapshot_started_usec := Time.get_ticks_usec()
	var state_snapshot := LiveWorldSimulatorScript.capture_turn_state(CampaignState, _observer_kingdom)
	var observer_snapshot_value: Variant = state_snapshot.get("__observer_kingdom", {})
	var observer_snapshot: Dictionary = observer_snapshot_value if observer_snapshot_value is Dictionary else {}
	state_snapshot.erase("__observer_kingdom")
	_simulation_worker_campaign = LiveWorldSimulatorScript.create_isolated_turn_campaign(state_snapshot)
	var snapshot_usec := Time.get_ticks_usec() - snapshot_started_usec
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "Симуляция · снимок состояния", snapshot_usec)
	_simulation_task_result_slot = LiveWorldTaskResultScript.new()
	var worker_callable := Callable(_simulation_worker, "advance_turn_on_snapshot")
	_simulation_task_started_usec = Time.get_ticks_usec()
	_simulation_task_id = WorkerThreadPool.add_task(
		worker_callable.bind(
			_simulation_worker_campaign,
			observer_snapshot,
			_simulation_task_result_slot
		),
		false,
		"Project Ember Live World turn"
	)
	if _simulation_task_id < 0:
		_simulation_task_result_slot = null
		_simulation_task_started_usec = 0
		if is_instance_valid(_simulation_worker_campaign):
			_simulation_worker_campaign.free()
			_simulation_worker_campaign = null
		_simulation_running = false
		_append_event("Симуляция остановлена: не удалось запустить рабочий поток.")
		_refresh_ui()


func _advance_one_turn_impl() -> void:
	# Synchronous compatibility path retained for callers/tests. Runtime turns
	# are scheduled through WorkerThreadPool by _advance_one_turn().
	var previous_city_levels := _capture_live_world_settlement_levels()
	var result := LiveWorldSimulatorScript.advance_turn(CampaignState, _observer_kingdom)
	_apply_turn_result(result)
	if bool(result.get("success", false)):
		_append_city_level_events(previous_city_levels)


func _apply_turn_result(result: Dictionary) -> void:
	if not bool(result.get("success", false)):
		_simulation_running = false
		_append_event("Симуляция остановлена: " + str(result.get("message", "неизвестная ошибка")))
		return
	var observer_result_value: Variant = result.get("observer_kingdom", _observer_kingdom)
	if observer_result_value is Dictionary:
		# The worker has finished; take ownership of its detached observer record
		# instead of making another deep copy on the main thread.
		_observer_kingdom = observer_result_value
	var messages: Array = result.get("events", [])
	var added := 0
	for value in messages:
		var message := str(value).strip_edges()
		if message.is_empty():
			continue
		_append_event("Ход %d · %s" % [CampaignState.turn_number, message])
		added += 1
		if added >= 8:
			break
	_record_kingdom_history_point()
	_turns_since_save += 1
	if _turns_since_save >= AUTOSAVE_TURN_INTERVAL:
		_request_deferred_world_save(250)
		_turns_since_save = 0
	var battle_values: Variant = result.get("battles", [])
	if battle_values is Array:
		for battle_value in battle_values:
			if not battle_value is Dictionary:
				continue
			var battle: Dictionary = battle_value
			_battle_queue.append(battle)
			var battle_cell := _get_battle_event_cell(battle)
			var battle_kingdom_ids := _get_battle_participant_ids(battle)
			_append_event_with_metadata(_battle_report_to_event(battle), "war", battle_cell, battle_kingdom_ids)
	if not _battle_queue.is_empty() and is_instance_valid(_battle_overlay) and not _battle_overlay.visible:
		# Battle reports are non-blocking notifications. Keep the world clock
		# running while the result is visible; only the explicit pause control may
		# stop simulation time.
		_show_next_battle()
		_request_deferred_world_save(500)
	if is_instance_valid(_map):
		if _map.has_method("notify_live_world_state_changed"):
			_map.call("notify_live_world_state_changed")
		elif _map.has_method("notify_live_world_ownership_changed"):
			_map.call("notify_live_world_ownership_changed")
		else:
			_map.queue_redraw()


func _append_event(message: String) -> void:
	_append_event_with_metadata(message, _classify_event_category(message), Vector2i(9999, 9999), _infer_event_kingdom_ids(message))


func _append_event_with_metadata(message: String, category: String, cell: Vector2i, kingdom_ids: Array) -> void:
	var log_started_usec := Time.get_ticks_usec()
	_event_history.append(message)
	var safe_cell: Array = []
	if WorldGeneratorScript.is_inside_world(cell):
		safe_cell = [cell.x, cell.y]
	var safe_kingdom_ids: Array[int] = []
	for kingdom_id_value in kingdom_ids:
		var kingdom_id := int(kingdom_id_value)
		if kingdom_id >= 0 and not safe_kingdom_ids.has(kingdom_id):
			safe_kingdom_ids.append(kingdom_id)
	_event_records.append({
		"turn": CampaignState.turn_number,
		"message": message,
		"category": category,
		"cell": safe_cell,
		"kingdom_ids": safe_kingdom_ids,
	})
	_trim_event_history()
	if not _event_feed_expanded:
		_event_unread_count = mini(999, _event_unread_count + 1)
	_event_log_dirty = true
	_ui_refresh_pending = true
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "UI · журнал событий", Time.get_ticks_usec() - log_started_usec)


func _trim_event_history() -> void:
	while _event_history.size() > MAX_EVENT_LINES:
		_event_history.pop_front()
	while _event_records.size() > MAX_EVENT_LINES:
		_event_records.pop_front()


func _classify_event_category(message: String) -> String:
	var text_value := message.to_lower()
	if text_value.contains("сраж") or text_value.contains("войн") or text_value.contains("атак") or text_value.contains("осад"):
		return "war"
	if text_value.contains("город") or text_value.contains("метропол") or text_value.contains("поселен") or text_value.contains("насел") or text_value.contains("рост"):
		return "growth"
	if text_value.contains("договор") or text_value.contains("союз") or text_value.contains("диплом") or text_value.contains("торгов") or text_value.contains("перемир") or text_value.contains("мирн"):
		return "diplomacy"
	if text_value.contains("золот") or text_value.contains("казн") or text_value.contains("пищ") or text_value.contains("доход") or text_value.contains("производ") or text_value.contains("ресурс"):
		return "economy"
	if _event_food_word_regex == null:
		_event_food_word_regex = RegEx.new()
		_event_food_word_regex.compile("(^|[\\s,.;:!?·])(?:еда|еды|еду|едой)(?=$|[\\s,.;:!?·])")
	if _event_food_word_regex.search(text_value) != null:
		return "economy"
	return "other"


func _infer_event_kingdom_ids(message: String) -> Array[int]:
	var result: Array[int] = []
	var text_value := message.to_lower()
	var kingdoms := _get_live_world_kingdoms()
	for kingdom_id in range(kingdoms.size()):
		var kingdom_name := str(kingdoms[kingdom_id].get("name", "")).strip_edges().to_lower()
		if not kingdom_name.is_empty() and text_value.contains(kingdom_name):
			result.append(kingdom_id)
	return result


func _capture_live_world_settlement_levels() -> Dictionary:
	var result: Dictionary = {}
	var kingdoms := _get_live_world_kingdoms()
	for kingdom_id in range(kingdoms.size()):
		var cities_value: Variant = kingdoms[kingdom_id].get("cities", [])
		if not cities_value is Array:
			continue
		var cities: Array = cities_value
		for city_index in range(cities.size()):
			if not cities[city_index] is Dictionary:
				continue
			var city: Dictionary = cities[city_index]
			var population := int(city.get("population", 1))
			var cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
			result["%d:%d:%d" % [kingdom_id, cell.x, cell.y]] = {
				"kingdom_id": kingdom_id,
				"name": str(city.get("name", "Поселение")),
				"population": population,
				"level": CityDevelopmentCatalogScriptForLiveWorld.get_city_level(population),
				"cell": cell,
			}
	return result


func _append_city_level_events(previous_levels: Dictionary) -> void:
	var current_levels := _capture_live_world_settlement_levels()
	for key in current_levels:
		if not previous_levels.has(key):
			continue
		var previous: Dictionary = previous_levels[key]
		var current: Dictionary = current_levels[key]
		var old_level := int(previous.get("level", 1))
		var new_level := int(current.get("level", 1))
		if new_level <= old_level:
			continue
		var level_name := "Город" if new_level == 2 else "Метрополия"
		var kingdom_id := int(current.get("kingdom_id", -1))
		var cell: Vector2i = current.get("cell", Vector2i(9999, 9999))
		var message := "%s «%s» выросло до уровня %d — %s. Население: %d." % [
			level_name, str(current.get("name", "Поселение")), new_level, level_name.to_lower(), int(current.get("population", 0)),
		]
		_append_event_with_metadata(message, "growth", cell, [kingdom_id])


func _record_kingdom_history_point() -> void:
	var kingdoms := _get_live_world_kingdoms()
	var populations: Array[int] = []
	var city_counts: Array[int] = []
	for kingdom in kingdoms:
		var stats := _get_live_world_kingdom_stats(kingdom)
		populations.append(int(stats.get("population", 0)))
		city_counts.append(int(stats.get("cities", 0)))
	var point := {"turn": CampaignState.turn_number, "population": populations, "cities": city_counts}
	if not _kingdom_history.is_empty() and int(_kingdom_history[_kingdom_history.size() - 1].get("turn", -1)) == CampaignState.turn_number:
		_kingdom_history[_kingdom_history.size() - 1] = point
	else:
		_kingdom_history.append(point)
	while _kingdom_history.size() > MAX_KINGDOM_HISTORY_POINTS:
		_kingdom_history.pop_front()


func _get_battle_participant_ids(battle: Dictionary) -> Array[int]:
	var result: Array[int] = []
	var kingdoms := _get_live_world_kingdoms()
	var observer_id := CampaignState.kingdoms.size()
	for field_name in ["attacker_kingdom_id", "attacker_id", "defender_kingdom_id", "defender_id"]:
		if not battle.has(field_name):
			continue
		var kingdom_id := int(battle.get(field_name, -99))
		if kingdom_id == -1:
			kingdom_id = observer_id
		if kingdom_id >= 0 and kingdom_id < kingdoms.size() and not result.has(kingdom_id):
			result.append(kingdom_id)
	for name_field in ["attacker_name", "defender_name"]:
		var wanted_name := str(battle.get(name_field, "")).strip_edges().to_lower()
		if wanted_name.is_empty():
			continue
		for kingdom_id in range(kingdoms.size()):
			if str(kingdoms[kingdom_id].get("name", "")).strip_edges().to_lower() == wanted_name and not result.has(kingdom_id):
				result.append(kingdom_id)
	return result


func _get_kingdom_anchor_cell(kingdom_id: int) -> Vector2i:
	var kingdom := _get_live_world_kingdom(kingdom_id)
	if kingdom.is_empty():
		return Vector2i(9999, 9999)
	var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
	if WorldGeneratorScript.is_inside_world(army_cell):
		return army_cell
	return WorldGeneratorScript.array_to_cell(kingdom.get("capital_cell", []), Vector2i(9999, 9999))


func _get_battle_event_cell(battle: Dictionary) -> Vector2i:
	for field_name in ["battle_cell", "location_cell", "cell", "target_cell", "attacker_cell"]:
		var cell_value: Variant = battle.get(field_name, [])
		if cell_value is Vector2i and WorldGeneratorScript.is_inside_world(cell_value):
			return cell_value
		if cell_value is Array and (cell_value as Array).size() >= 2:
			var parsed := WorldGeneratorScript.array_to_cell(cell_value, Vector2i(9999, 9999))
			if WorldGeneratorScript.is_inside_world(parsed):
				return parsed
	var participants := _get_battle_participant_ids(battle)
	var first_cell := _get_kingdom_anchor_cell(participants[0]) if not participants.is_empty() else Vector2i(9999, 9999)
	if participants.size() > 1:
		var second_cell := _get_kingdom_anchor_cell(participants[1])
		if WorldGeneratorScript.is_inside_world(first_cell) and WorldGeneratorScript.is_inside_world(second_cell):
			var midpoint := Vector2i(roundi((float(first_cell.x) + float(second_cell.x)) * 0.5), roundi((float(first_cell.y) + float(second_cell.y)) * 0.5))
			if WorldGeneratorScript.is_inside_world(midpoint):
				return midpoint
	return first_cell


func _toggle_event_feed() -> void:
	_event_feed_expanded = not _event_feed_expanded
	if is_instance_valid(_event_filter_row):
		_event_filter_row.visible = _event_feed_expanded
	if is_instance_valid(_event_scroll):
		_event_scroll.visible = _event_feed_expanded
	if is_instance_valid(_event_panel):
		_event_panel.anchor_bottom = _event_panel_expanded_bottom_anchor if _event_feed_expanded else _event_panel_collapsed_bottom_anchor
	if _event_feed_expanded:
		_event_unread_count = 0
	if is_instance_valid(_event_feed_toggle_button):
		_event_feed_toggle_button.text = "СВЕРНУТЬ" if _event_feed_expanded else "РАЗВЕРНУТЬ"
	_event_log_dirty = true
	_refresh_event_feed_ui()


func _set_event_filter(category: String) -> void:
	_event_filter_category = "" if _event_filter_category == category else category
	for category_id in _event_filter_buttons:
		var button: Button = _event_filter_buttons[category_id]
		button.button_pressed = str(category_id) == _event_filter_category
		button.modulate = Color("#f1cb82") if button.button_pressed else Color.WHITE
	_event_log_dirty = true
	_refresh_event_feed_ui()


func _refresh_event_feed_ui() -> void:
	if not is_instance_valid(_event_label):
		return
	if not _event_feed_expanded:
		if is_instance_valid(_event_feed_toggle_button):
			_event_feed_toggle_button.text = "ЛЕНТА +%d" % _event_unread_count if _event_unread_count > 0 else "РАЗВЕРНУТЬ"
		return
	var feed_text := ""
	var shown_count := 0
	for record_index in range(_event_records.size() - 1, -1, -1):
		var record: Dictionary = _event_records[record_index]
		var category := str(record.get("category", "other"))
		if not _event_filter_category.is_empty() and category != _event_filter_category:
			continue
		var message := str(record.get("message", "Событие мира"))
		var display_message := message
		if display_message.begins_with("Ход "):
			var turn_separator := display_message.find(" · ")
			if turn_separator >= 0:
				display_message = display_message.substr(turn_separator + 3)
		var turn := int(record.get("turn", 0))
		var category_color := Color("#d9d4c7")
		match category:
			"war": category_color = Color("#f08a7b")
			"diplomacy": category_color = Color("#8fb8df")
			"economy": category_color = Color("#b7d18b")
			"growth": category_color = Color("#e7c47b")
		var row_text := "ХОД %d · %s" % [turn, display_message]
		feed_text += "[url=event:%d][color=%s]%s[/color][/url]\n" % [record_index, category_color.to_html(false), row_text]
		shown_count += 1
		if shown_count >= MAX_EVENT_LINES:
			break
	if shown_count == 0:
		feed_text = "[color=#b9b2a5]Нет записей в выбранной категории.[/color]"
	_event_label.text = feed_text
	_event_scroll.scroll_vertical = 0
	_event_unread_count = 0
	if is_instance_valid(_event_feed_toggle_button):
		_event_feed_toggle_button.text = "СВЕРНУТЬ"


func _on_event_feed_meta_clicked(meta: Variant) -> void:
	var meta_text := str(meta)
	if not meta_text.begins_with("event:"):
		return
	var index_text := meta_text.substr(6)
	if index_text.is_valid_int():
		_focus_event_record(int(index_text))


func _focus_event_record(record_index: int) -> void:
	if record_index < 0 or record_index >= _event_records.size() or not is_instance_valid(_map):
		return
	var record: Dictionary = _event_records[record_index]
	var cell := Vector2i(9999, 9999)
	var cell_value: Variant = record.get("cell", [])
	if cell_value is Array and (cell_value as Array).size() >= 2:
		cell = WorldGeneratorScript.array_to_cell(cell_value, Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(cell):
		var ids_value: Variant = record.get("kingdom_ids", [])
		if ids_value is Array and not (ids_value as Array).is_empty():
			cell = _get_kingdom_anchor_cell(int((ids_value as Array)[0]))
	if WorldGeneratorScript.is_inside_world(cell):
		_map.call("center_live_world_on_cell", cell, 0.30)
		_map.call("set_live_world_selected_cell", cell)


func _create_ui() -> void:
	var viewport_size := get_viewport_rect().size
	var portrait := viewport_size.x < viewport_size.y
	var canvas := CanvasLayer.new()
	canvas.name = "LiveWorldOverlay"
	canvas.layer = 20
	_live_world_canvas = canvas
	add_child(canvas)
	var root := Control.new()
	root.name = "LiveWorldControls"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	_live_world_ui_root = root
	canvas.add_child(root)
	var top_panel := _make_panel("LiveWorldStatusPanel")
	top_panel.anchor_left = 0.02
	top_panel.anchor_top = 0.02
	top_panel.anchor_right = 0.98
	top_panel.anchor_bottom = 0.13
	root.add_child(top_panel)
	var top_margin := _make_margin(top_panel, 7.0 if portrait else 9.0)
	var title := Label.new()
	title.text = "ЖИВОЙ МИР"
	title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16 if portrait else 18))
	title.add_theme_color_override("font_color", Color("#e8c98a"))
	_kingdoms_button = _make_button("ДЕРЖАВЫ", _open_kingdoms_overview)
	_kingdoms_button.name = "LiveWorldKingdomsButton"
	_kingdoms_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_SHRINK_CENTER
	_kingdoms_button.custom_minimum_size = Vector2(UiMetrics.dp(78.0), UiThemeScript.touch_target(38.0))
	_kingdoms_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(10))
	_layers_button = _make_button("СЛОИ", _open_layers_panel)
	_layers_button.name = "LiveWorldLayersButton"
	_layers_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_SHRINK_CENTER
	_layers_button.custom_minimum_size = Vector2(UiMetrics.dp(58.0), UiThemeScript.touch_target(38.0))
	_layers_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(10))
	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(10 if portrait else 12))
	_status_label.add_theme_color_override("font_color", Color("#f0e5d1"))
	if portrait:
		var top_stack := VBoxContainer.new()
		top_stack.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
		top_margin.add_child(top_stack)
		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
		top_stack.add_child(title_row)
		title_row.add_child(title)
		title_row.add_child(_status_label)
		var action_row := HBoxContainer.new()
		action_row.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
		top_stack.add_child(action_row)
		action_row.add_child(_kingdoms_button)
		action_row.add_child(_layers_button)
	else:
		var top_row := HBoxContainer.new()
		top_row.alignment = BoxContainer.ALIGNMENT_CENTER
		top_row.add_theme_constant_override("separation", int(UiMetrics.dp(12.0)))
		top_margin.add_child(top_row)
		top_row.add_child(title)
		top_row.add_child(_kingdoms_button)
		top_row.add_child(_layers_button)
		top_row.add_child(_status_label)

	_event_panel = _make_panel("LiveWorldEventPanel")
	if portrait:
		_event_panel.anchor_left = 0.025
		_event_panel.anchor_top = 0.54
		_event_panel.anchor_right = 0.975
		_event_panel.anchor_bottom = 0.80
	else:
		_event_panel.anchor_left = 0.02
		_event_panel.anchor_top = 0.16
		_event_panel.anchor_right = 0.30
		_event_panel.anchor_bottom = 0.48
	root.add_child(_event_panel)
	_event_panel_top_anchor = _event_panel.anchor_top
	_event_panel_expanded_bottom_anchor = _event_panel.anchor_bottom
	_event_panel_collapsed_bottom_anchor = _event_panel.anchor_top + (0.075 if portrait else 0.085)
	var event_margin := _make_margin(_event_panel, 6.0)
	var event_layout := VBoxContainer.new()
	event_layout.add_theme_constant_override("separation", int(UiMetrics.dp(3.0)))
	event_margin.add_child(event_layout)
	var event_title_row := HBoxContainer.new()
	event_title_row.add_theme_constant_override("separation", int(UiMetrics.dp(5.0)))
	event_layout.add_child(event_title_row)
	var event_title := Label.new()
	event_title.text = "ЛЕНТА СОБЫТИЙ"
	event_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(11))
	event_title.add_theme_color_override("font_color", Color("#e2bd78"))
	event_title_row.add_child(event_title)
	_save_status_label = Label.new()
	_save_status_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(9))
	_save_status_label.add_theme_color_override("font_color", Color("#b9c9b0"))
	event_title_row.add_child(_save_status_label)
	_event_feed_toggle_button = _make_button("СВЕРНУТЬ", _toggle_event_feed)
	_event_feed_toggle_button.custom_minimum_size = Vector2(UiMetrics.dp(84.0), UiThemeScript.touch_target(30.0))
	_event_feed_toggle_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
	event_title_row.add_child(_event_feed_toggle_button)
	_event_filter_row = HBoxContainer.new()
	_event_filter_row.add_theme_constant_override("separation", int(UiMetrics.dp(3.0)))
	event_layout.add_child(_event_filter_row)
	var filter_definitions := [
		{"id": "war", "title": "ВОЙНА"},
		{"id": "diplomacy", "title": "ДИПЛ."},
		{"id": "economy", "title": "ЭКОНОМ."},
		{"id": "growth", "title": "РОСТ"},
	]
	for filter_definition in filter_definitions:
		var category := str(filter_definition.get("id", ""))
		var filter_button := _make_button(str(filter_definition.get("title", category)), Callable(self, "_set_event_filter").bind(category))
		filter_button.custom_minimum_size.y = UiThemeScript.touch_target(30.0)
		filter_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
		filter_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_event_filter_row.add_child(filter_button)
		_event_filter_buttons[category] = filter_button
	_event_scroll = ScrollContainer.new()
	_event_scroll.name = "LiveWorldEventScroll"
	_event_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_event_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_event_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	event_layout.add_child(_event_scroll)
	_event_label = RichTextLabel.new()
	_event_label.name = "LiveWorldEventRichText"
	_event_label.bbcode_enabled = true
	_event_label.scroll_active = false
	_event_label.fit_content = true
	_event_label.selection_enabled = false
	_event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_event_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_event_label.add_theme_font_size_override("normal_font_size", UiThemeScript.font_size(10))
	_event_label.add_theme_color_override("default_color", Color("#e3d8c6"))
	_event_label.meta_clicked.connect(_on_event_feed_meta_clicked)
	_event_scroll.add_child(_event_label)

	var control_panel := _make_panel("LiveWorldTransportPanel")
	control_panel.anchor_left = 0.02
	control_panel.anchor_top = 0.88 if not portrait else 0.82
	control_panel.anchor_right = 0.98
	control_panel.anchor_bottom = 0.985
	root.add_child(control_panel)
	var control_margin := _make_margin(control_panel, 5.0)
	if portrait:
		var control_columns := VBoxContainer.new()
		control_columns.add_theme_constant_override("separation", int(UiMetrics.dp(3.0)))
		control_margin.add_child(control_columns)
		var top_controls := HBoxContainer.new()
		top_controls.alignment = BoxContainer.ALIGNMENT_CENTER
		top_controls.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
		control_columns.add_child(top_controls)
		var bottom_controls := HBoxContainer.new()
		bottom_controls.alignment = BoxContainer.ALIGNMENT_CENTER
		bottom_controls.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
		control_columns.add_child(bottom_controls)
		_pause_button = _make_button("ПАУЗА", _toggle_pause)
		top_controls.add_child(_pause_button)
		_add_speed_button(top_controls, 1.0, "×1")
		_add_speed_button(top_controls, 2.0, "×2")
		_add_speed_button(top_controls, 4.0, "×4")
		var portrait_zoom_out := _make_button("−", _zoom_out)
		portrait_zoom_out.custom_minimum_size.x = UiMetrics.dp(60.0)
		bottom_controls.add_child(portrait_zoom_out)
		var portrait_zoom_in := _make_button("+", _zoom_in)
		portrait_zoom_in.custom_minimum_size.x = UiMetrics.dp(60.0)
		bottom_controls.add_child(portrait_zoom_in)
		bottom_controls.add_child(_make_button("ОБЗОР", _overview_map))
		bottom_controls.add_child(_make_button("НАЗАД", _exit_to_campaign))
		_save_button = _make_button("СОХРАНИТЬ", _save_now)
		_save_button.custom_minimum_size.x = UiMetrics.dp(82.0)
		_save_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
		bottom_controls.add_child(_save_button)
	else:
		var controls := HBoxContainer.new()
		controls.alignment = BoxContainer.ALIGNMENT_CENTER
		controls.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
		control_margin.add_child(controls)
		_pause_button = _make_button("ПАУЗА", _toggle_pause)
		controls.add_child(_pause_button)
		_add_speed_button(controls, 1.0, "×1")
		_add_speed_button(controls, 2.0, "×2")
		_add_speed_button(controls, 4.0, "×4")
		var zoom_out := _make_button("−", _zoom_out)
		zoom_out.custom_minimum_size.x = UiMetrics.dp(42.0)
		controls.add_child(zoom_out)
		var zoom_in := _make_button("+", _zoom_in)
		zoom_in.custom_minimum_size.x = UiMetrics.dp(42.0)
		controls.add_child(zoom_in)
		controls.add_child(_make_button("ОБЗОР", _overview_map))
		controls.add_child(_make_button("НАЗАД", _exit_to_campaign))
		_save_button = _make_button("СОХРАНИТЬ", _save_now)
		_save_button.custom_minimum_size.x = UiMetrics.dp(90.0)
		controls.add_child(_save_button)

	_create_battle_overlay(root, portrait)
	_create_live_world_info_overlay(root, portrait)
	_update_save_status_label()
	_refresh_event_feed_ui()


func _create_live_world_info_overlay(root: Control, portrait: bool) -> void:
	_info_overlay = ColorRect.new()
	_info_overlay.name = "LiveWorldInfoOverlay"
	_info_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_info_overlay.color = Color(0.012, 0.010, 0.008, 0.78)
	_info_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_info_overlay.visible = false
	_info_overlay.z_index = 30
	root.add_child(_info_overlay)

	_info_panel = _make_panel("LiveWorldInfoPanel")
	_info_panel.anchor_left = 0.035 if portrait else 0.12
	_info_panel.anchor_top = 0.11 if portrait else 0.10
	_info_panel.anchor_right = 0.965 if portrait else 0.88
	_info_panel.anchor_bottom = 0.89 if portrait else 0.90
	_info_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_info_overlay.add_child(_info_panel)
	var margin := _make_margin(_info_panel, 9.0)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(7.0)))
	margin.add_child(layout)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
	layout.add_child(header)
	_info_title_label = Label.new()
	_info_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(17 if not portrait else 15))
	_info_title_label.add_theme_color_override("font_color", Color("#e8c98a"))
	_info_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_info_title_label)
	_info_close_button = _make_button("ЗАКРЫТЬ", _close_info_panel)
	_info_close_button.custom_minimum_size = Vector2(UiMetrics.dp(104.0), UiThemeScript.touch_target(52.0))
	header.add_child(_info_close_button)

	_info_summary_label = Label.new()
	_info_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_summary_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	_info_summary_label.add_theme_color_override("font_color", Color("#e3d8c6"))
	layout.add_child(_info_summary_label)
	var separator := HSeparator.new()
	layout.add_child(separator)
	var scroll := ScrollContainer.new()
	scroll.name = "LiveWorldInfoScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	_info_content = VBoxContainer.new()
	_info_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_content.add_theme_constant_override("separation", int(UiMetrics.dp(5.0)))
	scroll.add_child(_info_content)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
	layout.add_child(footer)
	_info_back_button = _make_button("К ДЕРЖАВАМ", _return_to_kingdom_list)
	_info_back_button.custom_minimum_size = Vector2(UiMetrics.dp(122.0), UiThemeScript.touch_target(52.0))
	_info_back_button.visible = false
	footer.add_child(_info_back_button)
	_info_center_button = _make_button("ЦЕНТР НА КАРТЕ", _center_selected_info_entity)
	_info_center_button.custom_minimum_size = Vector2(UiMetrics.dp(150.0), UiThemeScript.touch_target(52.0))
	_info_center_button.visible = false
	footer.add_child(_info_center_button)


func _create_battle_overlay(root: Control, portrait: bool) -> void:
	_battle_overlay = ColorRect.new()
	_battle_overlay.name = "LiveWorldBattleOverlay"
	_battle_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Keep the world visible and interactive behind the result card. The card
	# itself consumes its own touches; the full-screen tint does not block the map.
	_battle_overlay.color = Color(0.015, 0.012, 0.009, 0.20)
	_battle_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_overlay.visible = false
	root.add_child(_battle_overlay)

	var panel := _make_panel("LiveWorldBattlePanel")
	panel.anchor_left = 0.07 if portrait else 0.20
	panel.anchor_top = 0.25 if portrait else 0.23
	panel.anchor_right = 0.93 if portrait else 0.80
	panel.anchor_bottom = 0.76 if portrait else 0.77
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_battle_overlay.add_child(panel)
	var margin := _make_margin(panel, 12.0)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(10.0)))
	margin.add_child(layout)

	_battle_title_label = Label.new()
	_battle_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_battle_title_label.add_theme_color_override("font_color", Color("#e8c98a"))
	_battle_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(15 if portrait else 18))
	layout.add_child(_battle_title_label)

	_battle_result_label = Label.new()
	_battle_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_battle_result_label.add_theme_color_override("font_color", Color("#f0e5d1"))
	_battle_result_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(17 if portrait else 20))
	layout.add_child(_battle_result_label)

	var separator := HSeparator.new()
	layout.add_child(separator)
	_battle_summary_label = Label.new()
	_battle_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_battle_summary_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_battle_summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_battle_summary_label.add_theme_color_override("font_color", Color("#e3d8c6"))
	_battle_summary_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13 if portrait else 15))
	layout.add_child(_battle_summary_label)

	var battle_actions := GridContainer.new()
	battle_actions.columns = 1 if portrait else 2
	battle_actions.add_theme_constant_override("h_separation", int(UiMetrics.dp(8.0)))
	battle_actions.add_theme_constant_override("v_separation", int(UiMetrics.dp(6.0)))
	battle_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(battle_actions)
	_battle_watch_button = _make_button("ПОСМОТРЕТЬ БОЙ", _watch_active_battle)
	_battle_watch_button.custom_minimum_size.y = UiThemeScript.touch_target(52.0)
	battle_actions.add_child(_battle_watch_button)
	_battle_continue_button = _make_button("ПРОПУСТИТЬ", _acknowledge_battle)
	_battle_continue_button.custom_minimum_size.y = UiThemeScript.touch_target(52.0)
	battle_actions.add_child(_battle_continue_button)


func _show_next_battle() -> void:
	if _battle_queue.is_empty() or not is_instance_valid(_battle_overlay):
		return
	_active_battle = _battle_queue.pop_front()
	var battle: Dictionary = _active_battle
	var battle_type := str(battle.get("battle_type", "field"))
	var type_title := "ПОЛЕВОЕ СРАЖЕНИЕ"
	if battle_type == "siege":
		type_title = "ШТУРМ ГОРОДА"
	elif battle_type == "neutral":
		type_title = "СРАЖЕНИЕ ЗА ОБЪЕКТ"
	_battle_title_label.text = "%s · ХОД %d" % [type_title, int(battle.get("turn", CampaignState.turn_number))]
	var attacker_won := bool(battle.get("attacker_won", false))
	_battle_result_label.text = "ПОБЕДА АТАКУЮЩИХ" if attacker_won else "ЗАЩИТНИКИ УДЕРЖАЛИ ПОЗИЦИИ"
	var attacker_before := int(battle.get("attacker_before", 0))
	var attacker_after := int(battle.get("attacker_after", 0))
	var defender_before := int(battle.get("defender_before", 0))
	var defender_after := int(battle.get("defender_after", 0))
	_battle_summary_label.text = "АТАКУЮЩИЕ: %s\nПотери: %d · Осталось отрядов: %d из %d\n\nЗАЩИТНИКИ: %s\nПотери: %d · Осталось отрядов: %d из %d" % [
		str(battle.get("attacker_name", "Держава")),
		int(battle.get("attacker_losses", maxi(0, attacker_before - attacker_after))), attacker_after, attacker_before,
		str(battle.get("defender_name", "Противник")),
		int(battle.get("defender_losses", maxi(0, defender_before - defender_after))), defender_after, defender_before
	]
	var preview := _build_tactical_preview_context(battle)
	if bool(preview.get("preview_is_approximate", false)):
		_battle_summary_label.text += "\n\nСостав для просмотра восстановлен приблизительно: исходный отчёт не содержит точных записей отрядов."
	var preview_defender_force: Array = preview.get("defender_force", []) as Array
	var has_forces: bool = not (preview.get("attacker_force", []) as Array).is_empty() and (not preview_defender_force.is_empty() or float(preview.get("guardian_health", 0.0)) > 0.0)
	_battle_watch_button.disabled = not has_forces
	_battle_watch_button.text = "ПОСМОТРЕТЬ БОЙ" if has_forces else "ПРОСМОТР НЕДОСТУПЕН"
	_battle_continue_button.text = "СЛЕДУЮЩЕЕ (%d)" % _battle_queue.size() if not _battle_queue.is_empty() else "ПРОПУСТИТЬ БОЙ"
	_battle_overlay.visible = true


func _build_tactical_preview_context(battle: Dictionary) -> Dictionary:
	var raw_attacker: Variant = battle.get("attacker_force", [])
	var raw_defender: Variant = battle.get("defender_force", [])
	var exact_composition: bool = battle.has("attacker_force") and battle.has("defender_force") and raw_attacker is Array and raw_defender is Array
	var attacker_force := _normalize_preview_force(raw_attacker, int(battle.get("attacker_before", 0)))
	var defender_force := _normalize_preview_force(raw_defender, int(battle.get("defender_before", 0)))
	var attacker_leader_value: Variant = battle.get("attacker_leader", {})
	var defender_leader_value: Variant = battle.get("defender_leader", {})
	var attacker_upgrades_value: Variant = battle.get("attacker_upgrades", {})
	var defender_upgrades_value: Variant = battle.get("defender_upgrades", {})
	return {
		"active": true,
		"attacker_name": str(battle.get("attacker_name", "Атакующие")),
		"defender_name": str(battle.get("defender_name", "Защитники")),
		"attacker_force": attacker_force,
		"defender_force": defender_force,
		"attacker_leader": attacker_leader_value.duplicate(true) if attacker_leader_value is Dictionary else {},
		"defender_leader": defender_leader_value.duplicate(true) if defender_leader_value is Dictionary else {},
		"attacker_upgrades": attacker_upgrades_value.duplicate(true) if attacker_upgrades_value is Dictionary else {},
		"defender_upgrades": defender_upgrades_value.duplicate(true) if defender_upgrades_value is Dictionary else {},
		"battle_type": str(battle.get("battle_type", "field")),
		"location_type": str(battle.get("location_type", "ancient_ruins")),
		"guardian_health": maxf(0.0, float(battle.get("guardian_health", 0.0))),
		"battle_seed": int(battle.get("battle_seed", CampaignState.world_seed + CampaignState.turn_number)),
		"expected_attacker_won": bool(battle.get("attacker_won", false)),
		"expected_attacker_after": int(battle.get("attacker_after", 0)),
		"expected_defender_after": int(battle.get("defender_after", 0)),
		"preview_is_approximate": not exact_composition,
	}


func _normalize_preview_force(value: Variant, fallback_count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for record_value in value:
			if not record_value is Dictionary:
				continue
			var role := str(record_value.get("role", UnitCatalogScriptForLiveWorld.ROLE_MELEE))
			if not UnitCatalogScriptForLiveWorld.is_valid_role(role):
				continue
			var maximum := UnitCatalogScriptForLiveWorld.get_max_health(role)
			var health := clampf(float(record_value.get("health", maximum)), 1.0, maximum)
			result.append({
				"role": role,
				"health": health,
				"experience": clampi(int(record_value.get("experience", 0)), 0, 999999),
			})
			if result.size() >= 24:
				break
	if result.is_empty():
		var role_cycle := [UnitCatalogScriptForLiveWorld.ROLE_MELEE, UnitCatalogScriptForLiveWorld.ROLE_RANGED, UnitCatalogScriptForLiveWorld.ROLE_SPEAR, UnitCatalogScriptForLiveWorld.ROLE_CAVALRY]
		for index in range(mini(24, maxi(0, fallback_count))):
			var role := str(role_cycle[index % role_cycle.size()])
			result.append({
				"role": role,
				"health": UnitCatalogScriptForLiveWorld.get_max_health(role),
				"experience": 0,
			})
	return result


func _watch_active_battle() -> void:
	if _active_battle.is_empty() or is_instance_valid(_battle_visual_scene):
		return
	var preview := _build_tactical_preview_context(_active_battle)
	var preview_defender_force: Array = preview.get("defender_force", []) as Array
	if (preview.get("attacker_force", []) as Array).is_empty() or (preview_defender_force.is_empty() and float(preview.get("guardian_health", 0.0)) <= 0.0):
		return
	AppSession.live_world_battle_preview = preview.duplicate(true)
	# Opening a tactical replay is an explicit view change. Preserve the user's
	# existing pause choice rather than forcing a pause or an automatic resume.
	_resume_after_battle = _simulation_running
	if is_instance_valid(_map):
		_map.visible = false
	if is_instance_valid(_live_world_canvas):
		_live_world_canvas.visible = false
	_battle_visual_scene = CombatTestScene.instantiate() as Node3D
	if not is_instance_valid(_battle_visual_scene):
		AppSession.live_world_battle_preview.clear()
		_simulation_running = _resume_after_battle
		if is_instance_valid(_map):
			_map.visible = true
		if is_instance_valid(_live_world_canvas):
			_live_world_canvas.visible = true
		return
	_battle_visual_scene.name = "LiveWorldTacticalBattle"
	add_child(_battle_visual_scene)


func on_live_world_tactical_battle_finished(result: Dictionary) -> void:
	_last_visual_battle_result = result.duplicate(true)
	if is_instance_valid(_battle_visual_scene):
		_battle_visual_scene.queue_free()
	_battle_visual_scene = null
	AppSession.live_world_battle_preview.clear()
	_simulation_running = _resume_after_battle
	if is_instance_valid(_map):
		_map.visible = true
	if is_instance_valid(_live_world_canvas):
		_live_world_canvas.visible = true
	if is_instance_valid(_battle_summary_label):
		if bool(result.get("aborted", false)):
			_battle_summary_label.text += "\n\nТАКТИЧЕСКИЙ ПРОСМОТР ОСТАНОВЛЕН. Стратегический исход и потери Live World не изменены."
		else:
			var watched_winner := "атакующие" if bool(result.get("victory", false)) else "защитники"
			var strategic_winner := "атакующие" if bool(_active_battle.get("attacker_won", false)) else "защитники"
			var consistency_note := "Тактический просмотр совпал с итогом стратегического AI." if watched_winner == strategic_winner else "Тактический просмотр завершился иначе; итог Live World сохранён по расчёту стратегического AI."
			_battle_summary_label.text += "\n\nТАКТИЧЕСКИЙ ПРОСМОТР: победили %s.\n%s" % [watched_winner, consistency_note]
	if is_instance_valid(_battle_watch_button):
		_battle_watch_button.disabled = false
		_battle_watch_button.text = "ПОВТОРИТЬ ПРОСМОТР"
	if is_instance_valid(_battle_overlay):
		_battle_overlay.visible = true
	_refresh_ui()


func _acknowledge_battle() -> void:
	_active_battle.clear()
	if not _battle_queue.is_empty():
		_show_next_battle()
		_request_deferred_world_save(500)
		return
	_battle_overlay.visible = false
	# Dismissing a report never starts, stops or resets the world clock.
	_request_deferred_world_save(500)
	_refresh_ui()


func _battle_report_to_event(battle: Dictionary) -> String:
	var attacker := str(battle.get("attacker_name", "Держава"))
	var defender := str(battle.get("defender_name", "противника"))
	var outcome := "победил" if bool(battle.get("attacker_won", false)) else "не смог победить"
	var losses := int(battle.get("attacker_losses", 0))
	return "СРАЖЕНИЕ: %s %s %s · потери атакующих: %d" % [attacker, outcome, defender, losses]


func _get_live_world_kingdoms() -> Array[Dictionary]:
	return LiveWorldSimulatorScript.build_combined_kingdoms(CampaignState, _observer_kingdom)


func _get_live_world_kingdom(kingdom_id: int) -> Dictionary:
	var kingdoms := _get_live_world_kingdoms()
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return {}
	return kingdoms[kingdom_id]


func _get_live_world_kingdom_name(kingdom_id: int) -> String:
	var kingdom := _get_live_world_kingdom(kingdom_id)
	return str(kingdom.get("name", "Неизвестная держава")) if not kingdom.is_empty() else "Неизвестная держава"


func _get_live_world_owner_name(owner_id: int) -> String:
	if owner_id < 0:
		return "Нейтральная территория"
	return _get_live_world_kingdom_name(owner_id)


func _get_live_world_kingdom_stats(kingdom: Dictionary) -> Dictionary:
	var cities_value: Variant = kingdom.get("cities", [])
	var cities: Array = cities_value if cities_value is Array else []
	var outposts_value: Variant = kingdom.get("outposts", [])
	var outposts: Array = outposts_value if outposts_value is Array else []
	var army_value: Variant = kingdom.get("army", [])
	var army: Array = army_value if army_value is Array else []
	var population := 0
	var gold := 0
	var food := 0
	var production := 0
	var garrison_count := 0
	var town_count := 0
	for city_value in cities:
		if not city_value is Dictionary:
			continue
		var city_population := int(city_value.get("population", 0))
		population += city_population
		if CityDevelopmentCatalogScriptForLiveWorld.get_city_level(city_population) >= 2:
			town_count += 1
		gold += int(city_value.get("gold", 0))
		food += int(city_value.get("food", 0))
		production += int(city_value.get("production_bank", 0))
		var garrison_value: Variant = city_value.get("garrison", [])
		if garrison_value is Array:
			garrison_count += garrison_value.size()
	for outpost_value in outposts:
		if not outpost_value is Dictionary:
			continue
		gold += int(outpost_value.get("gold", 0))
		food += int(outpost_value.get("food", 0))
	return {
		"cities": cities.size(),
		"towns": town_count,
		"outposts": outposts.size(),
		"army": army.size() + garrison_count,
		"field_army": army.size(),
		"population": population,
		"gold": gold,
		"food": food,
		"production": production,
		"garrison": garrison_count,
	}


func _count_kingdom_wars(kingdom_id: int) -> int:
	var kingdoms := _get_live_world_kingdoms()
	var wars := 0
	for other_id in range(kingdoms.size()):
		if other_id == kingdom_id:
			continue
		var record := DiplomacyCatalogScriptForLiveWorld.get_record(CampaignState.diplomacy_relations, kingdom_id, other_id)
		if str(record.get("treaty", "peace")) == "war":
			wars += 1
	return wars


func _get_diplomacy_line(first_id: int, second_id: int) -> String:
	var record := DiplomacyCatalogScriptForLiveWorld.get_record(CampaignState.diplomacy_relations, first_id, second_id)
	var relation := int(record.get("relation", 0))
	var treaty := str(record.get("treaty", "peace"))
	var treaty_text := DiplomacyCatalogScriptForLiveWorld.treaty_label(treaty)
	var relation_text := DiplomacyCatalogScriptForLiveWorld.relation_label(relation)
	var until_turn := int(record.get("treaty_until", 0))
	var duration := ""
	if until_turn > CampaignState.turn_number:
		duration = " · ещё %d х." % (until_turn - CampaignState.turn_number)
	var war_fatigue := " · усталость %d/100" % int(record.get("war_exhaustion", 0)) if treaty == "war" else ""
	return "%s — %s · %d (%s)%s%s" % [_get_live_world_kingdom_name(second_id), treaty_text, relation, relation_text, duration, war_fatigue]


func _clear_info_content() -> void:
	if not is_instance_valid(_info_content):
		return
	for child in _info_content.get_children():
		child.queue_free()


func _add_info_label(text_value: String, is_heading: bool = false) -> Label:
	var label := Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", UiThemeScript.font_size(14 if is_heading else 12))
	label.add_theme_color_override("font_color", Color("#e8c98a") if is_heading else Color("#e3d8c6"))
	_info_content.add_child(label)
	return label


func _get_live_world_kingdom_color(kingdom_id: int) -> Color:
	if is_instance_valid(_map) and _map.has_method("_get_live_world_faction_color"):
		var color_value: Variant = _map.call("_get_live_world_faction_color", kingdom_id)
		if color_value is Color:
			return color_value
	if kingdom_id == CampaignState.kingdoms.size():
		return Color("#3e91d1")
	return Color.from_hsv(float(posmod(kingdom_id, WorldGeneratorScript.KINGDOM_COUNT)) / float(WorldGeneratorScript.KINGDOM_COUNT), 0.68, 0.92)


func _get_relation_to_observer_label(kingdom_id: int) -> String:
	var observer_id := CampaignState.kingdoms.size()
	if kingdom_id == observer_id:
		return "ДЕРЖАВА НАБЛЮДАТЕЛЯ"
	var relation := DiplomacyCatalogScriptForLiveWorld.get_record(CampaignState.diplomacy_relations, kingdom_id, observer_id)
	var treaty := str(relation.get("treaty", "peace"))
	if treaty == "war":
		return "ВОЙНА"
	if treaty == "trade":
		return "ТОРГОВЛЯ"
	if treaty == "alliance":
		return "МИР · СОЮЗ"
	if treaty == "peace":
		return "МИР"
	return DiplomacyCatalogScriptForLiveWorld.treaty_label(treaty).to_upper()


func _get_kingdom_rank_value(stats: Dictionary, mode: String) -> int:
	match mode:
		"cities": return int(stats.get("cities", 0))
		"army": return int(stats.get("army", 0))
		"treasury": return int(stats.get("gold", 0))
		_: return int(stats.get("population", 0))


func _set_kingdom_rank_mode(mode: String) -> void:
	if mode not in ["population", "cities", "army", "treasury"]:
		return
	_kingdom_rank_mode = mode
	_open_kingdoms_overview()


func _get_recent_events_for_kingdom(kingdom_id: int, limit: int = 3) -> Array[String]:
	var result: Array[String] = []
	for record_index in range(_event_records.size() - 1, -1, -1):
		var record: Dictionary = _event_records[record_index]
		var ids_value: Variant = record.get("kingdom_ids", [])
		if ids_value is Array and (ids_value as Array).has(kingdom_id):
			result.append("Ход %d · %s" % [int(record.get("turn", 0)), str(record.get("message", "Событие"))])
			if result.size() >= limit:
				break
	return result


func _select_kingdom_from_overview(kingdom_id: int) -> void:
	var kingdom := _get_live_world_kingdom(kingdom_id)
	var capital_cell := WorldGeneratorScript.array_to_cell(kingdom.get("capital_cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(capital_cell):
		var cities_value: Variant = kingdom.get("cities", [])
		if cities_value is Array and not (cities_value as Array).is_empty() and (cities_value as Array)[0] is Dictionary:
			capital_cell = WorldGeneratorScript.array_to_cell((cities_value as Array)[0].get("cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(capital_cell):
		capital_cell = WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
	if WorldGeneratorScript.is_inside_world(capital_cell) and is_instance_valid(_map):
		_map.call("center_live_world_on_cell", capital_cell, 0.30)
	_show_kingdom_detail(kingdom_id)


func _open_kingdoms_overview() -> void:
	if not is_instance_valid(_info_overlay):
		return
	_info_view = "kingdom_list"
	_info_selected_kingdom_id = -1
	_info_selected_cell = Vector2i(9999, 9999)
	_info_title_label.text = "ДЕРЖАВЫ МИРА"
	var kingdoms := _get_live_world_kingdoms()
	var active_count := 0
	for kingdom in kingdoms:
		if bool(kingdom.get("alive", true)):
			active_count += 1
	_info_summary_label.text = "Ход %d · Существует держав: %d из %d · Активных войн: %d. Рейтинг можно переключать по четырём показателям. Нажатие на державу центрирует карту на её столице." % [CampaignState.turn_number, active_count, kingdoms.size(), _count_all_live_world_wars()]
	_info_back_button.visible = false
	_info_center_button.visible = false
	_clear_info_content()
	var ranking_row := HBoxContainer.new()
	ranking_row.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
	_info_content.add_child(ranking_row)
	var ranking_options := [
		{"id": "population", "title": "НАСЕЛЕНИЕ"},
		{"id": "cities", "title": "ГОРОДА"},
		{"id": "army", "title": "АРМИЯ"},
		{"id": "treasury", "title": "КАЗНА"},
	]
	for option in ranking_options:
		var mode := str(option.get("id", "population"))
		var sort_button := _make_button(str(option.get("title", mode)), Callable(self, "_set_kingdom_rank_mode").bind(mode))
		sort_button.custom_minimum_size.y = UiThemeScript.touch_target(36.0)
		sort_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
		sort_button.button_pressed = _kingdom_rank_mode == mode
		sort_button.modulate = Color("#f1cb82") if sort_button.button_pressed else Color.WHITE
		ranking_row.add_child(sort_button)

	var ranking_entries: Array[Dictionary] = []
	for kingdom_id in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_id]
		var stats := _get_live_world_kingdom_stats(kingdom)
		ranking_entries.append({
			"id": kingdom_id,
			"value": _get_kingdom_rank_value(stats, _kingdom_rank_mode),
			"stats": stats,
		})
	ranking_entries.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		var first_value := int(first.get("value", 0))
		var second_value := int(second.get("value", 0))
		if first_value == second_value:
			return int(first.get("id", 0)) < int(second.get("id", 0))
		return first_value > second_value
	)
	for rank_index in range(ranking_entries.size()):
		var entry: Dictionary = ranking_entries[rank_index]
		var kingdom_id := int(entry.get("id", -1))
		var kingdom: Dictionary = kingdoms[kingdom_id]
		var stats: Dictionary = entry.get("stats", {})
		var alive := bool(kingdom.get("alive", true))
		var capital := str(kingdom.get("capital_name", "Столица неизвестна"))
		var status_text := "существует" if alive else "уничтожена"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
		_info_content.add_child(row)
		var color_strip := ColorRect.new()
		color_strip.custom_minimum_size.x = UiMetrics.dp(6.0)
		color_strip.color = _get_live_world_kingdom_color(kingdom_id)
		row.add_child(color_strip)
		var relation_text := _get_relation_to_observer_label(kingdom_id)
		var row_text := "%02d · %s\n%s · %s\nНаселение %d · городов %d · армия %d · казна %d" % [
			rank_index + 1,
			str(kingdom.get("name", "Держава")),
			status_text + " · " + capital,
			relation_text,
			int(stats.get("population", 0)), int(stats.get("cities", 0)), int(stats.get("army", 0)), int(stats.get("gold", 0)),
		]
		var row_button := _make_button(row_text, Callable(self, "_select_kingdom_from_overview").bind(kingdom_id))
		row_button.name = "LiveWorldKingdomRow_%d" % kingdom_id
		row_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_button.custom_minimum_size.y = UiThemeScript.touch_target(70.0)
		row_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(10))
		if not alive:
			row_button.modulate = Color(0.70, 0.70, 0.70, 0.85)
		row.add_child(row_button)
		var divider := HSeparator.new()
		_info_content.add_child(divider)
	_info_overlay.visible = true


func _count_all_live_world_wars() -> int:
	var kingdoms := _get_live_world_kingdoms()
	var count := 0
	for first_id in range(kingdoms.size()):
		for second_id in range(first_id + 1, kingdoms.size()):
			var record := DiplomacyCatalogScriptForLiveWorld.get_record(CampaignState.diplomacy_relations, first_id, second_id)
			if str(record.get("treaty", "peace")) == "war":
				count += 1
	return count


func _show_kingdom_detail(kingdom_id: int) -> void:
	var kingdoms := _get_live_world_kingdoms()
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return
	var kingdom: Dictionary = kingdoms[kingdom_id]
	_info_view = "kingdom_detail"
	_info_selected_kingdom_id = kingdom_id
	_info_title_label.text = str(kingdom.get("name", "Держава"))
	var stats := _get_live_world_kingdom_stats(kingdom)
	var faction_value: Variant = kingdom.get("faction", {})
	var faction: Dictionary = faction_value if faction_value is Dictionary else {}
	var people := FactionCatalogScriptForLiveWorld.get_people(str(faction.get("people_id", "")))
	var culture := FactionCatalogScriptForLiveWorld.get_culture(str(faction.get("culture_id", "")))
	var alive_text := "Существует" if bool(kingdom.get("alive", true)) else "Уничтожена"
	var army: Array = kingdom.get("army", [])
	var force_summary: Dictionary = {}
	for unit_value in army:
		if unit_value is Dictionary:
			var role := str(unit_value.get("role", UnitCatalogScriptForLiveWorld.ROLE_MELEE))
			var role_data := UnitCatalogScriptForLiveWorld.get_data(role)
			var role_name := str(role_data.get("name", role))
			force_summary[role_name] = int(force_summary.get(role_name, 0)) + 1
	var force_lines: Array[String] = []
	for role_name in force_summary.keys():
		force_lines.append("%s: %d" % [str(role_name), int(force_summary[role_name])])
	var force_text := "\n".join(force_lines) if not force_lines.is_empty() else "Полевой армии нет."
	_info_summary_label.text = "%s · Правитель: %s\n%s · %s\nСтолица: %s · Ход: %d · Активных войн: %d" % [
		alive_text,
		str(kingdom.get("ruler", "Неизвестен")),
		str(people.get("name", "Народ не определён")), str(culture.get("name", "Культура не определена")),
		str(kingdom.get("capital_name", "Неизвестна")), CampaignState.turn_number, _count_kingdom_wars(kingdom_id),
	]
	_info_selected_cell = WorldGeneratorScript.array_to_cell(kingdom.get("capital_cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(_info_selected_cell):
		var capital_cities_value: Variant = kingdom.get("cities", [])
		if capital_cities_value is Array and not (capital_cities_value as Array).is_empty() and (capital_cities_value as Array)[0] is Dictionary:
			_info_selected_cell = WorldGeneratorScript.array_to_cell((capital_cities_value as Array)[0].get("cell", []), Vector2i(9999, 9999))
	_info_back_button.visible = true
	_info_center_button.visible = WorldGeneratorScript.is_inside_world(_info_selected_cell)
	_clear_info_content()
	_add_info_label("МОЩЬ ДЕРЖАВЫ", true)
	_add_info_label("Поселения: %d · Аванпосты: %d\nНаселение: %d · Полевые бойцы: %d · Гарнизоны: %d\nЗолото: %d · Еда: %d · Производство: %d" % [
		int(stats.get("cities", 0)), int(stats.get("outposts", 0)), int(stats.get("population", 0)), int(stats.get("field_army", 0)), int(stats.get("garrison", 0)),
		int(stats.get("gold", 0)), int(stats.get("food", 0)), int(stats.get("production", 0)),
	])
	_add_info_label("ПОЛЕВАЯ АРМИЯ", true)
	_add_info_label(force_text)
	_add_info_label("ПОСЕЛЕНИЯ", true)
	var cities: Array = kingdom.get("cities", [])
	if cities.is_empty():
		_add_info_label("У державы не осталось поселений.")
	for city_index in range(cities.size()):
		var city_value: Variant = cities[city_index]
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		var garrison_value: Variant = city.get("garrison", [])
		var garrison_count: int = garrison_value.size() if garrison_value is Array else 0
		_add_info_label("%s%s · население %d · гарнизон %d\nЗолото %d · еда %d · производство %d" % [
			str(city.get("name", "Поселение")), " (столица)" if city_index == 0 else "",
			int(city.get("population", 0)), garrison_count,
			int(city.get("gold", 0)), int(city.get("food", 0)), int(city.get("production_bank", 0)),
		])
	_add_info_label("ДИПЛОМАТИЧЕСКИЕ ОТНОШЕНИЯ", true)
	for other_id in range(kingdoms.size()):
		if other_id == kingdom_id:
			continue
		_add_info_label(_get_diplomacy_line(kingdom_id, other_id))
	_add_info_label("ПОСЛЕДНИЕ 3 СОБЫТИЯ", true)
	var recent_events := _get_recent_events_for_kingdom(kingdom_id, 3)
	_add_info_label("\n".join(recent_events) if not recent_events.is_empty() else "Пока нет записей, связанных с этой державой.")
	_add_info_label("ДИНАМИКА ЗА ПОСЛЕДНИЕ 100 ХОДОВ", true)
	_add_info_label("Голубая линия — население · золотая — число городов.")
	var history_chart := Control.new()
	history_chart.name = "LiveWorldKingdomHistoryChart"
	history_chart.set_script(LiveWorldHistoryChartScript)
	history_chart.custom_minimum_size = Vector2(0.0, UiMetrics.dp(126.0))
	history_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_content.add_child(history_chart)
	history_chart.call("set_history", _kingdom_history, kingdom_id)
	_info_overlay.visible = true


func _show_settlement_detail(city: Dictionary, owner_id: int, cell: Vector2i) -> void:
	_info_view = "entity"
	_info_selected_kingdom_id = owner_id
	_info_selected_cell = cell
	_info_title_label.text = str(city.get("name", "Поселение"))
	var garrison_value: Variant = city.get("garrison", [])
	var garrison: Array = garrison_value if garrison_value is Array else []
	var improvements_value: Variant = city.get("province_improvements", [])
	var improvements: Array = improvements_value if improvements_value is Array else []
	var buildings_value: Variant = city.get("buildings", [])
	var buildings: Array = buildings_value if buildings_value is Array else []
	var population := int(city.get("population", 1))
	var visual_profile := StrategicMapDetailsScriptForLiveWorld.get_settlement_visual_profile(population)
	var city_level := int(visual_profile.get("level", 1))
	var level_name := str(visual_profile.get("name", "Поселение"))
	var population_to_next := int(visual_profile.get("population_to_next", 0))
	var progress_text := "Максимальный уровень развития" if int(visual_profile.get("next_population", 0)) <= 0 else "До следующего уровня: %d жителей" % population_to_next
	_info_summary_label.text = "Владелец: %s\n%s · %s · население %d · гарнизон %d отрядов" % [
		_get_live_world_owner_name(owner_id), "Столица" if bool(city.get("is_capital", false)) else "Поселение", level_name,
		population, garrison.size(),
	]
	_info_back_button.visible = true
	_info_center_button.visible = true
	_clear_info_content()
	_add_info_label("РАЗВИТИЕ ПОСЕЛЕНИЯ", true)
	var level_heading := _add_info_label("%s · уровень %d из 3" % [level_name.to_upper(), city_level], true)
	level_heading.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	var progress_label := _add_info_label("Население: %d из 20\n%s\nПристроек на карте: %d" % [population, progress_text, improvements.size()])
	progress_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	_add_info_label("ЭКОНОМИКА", true)
	_add_info_label("Золото: %d\nЕда: %d\nПроизводство: %d" % [int(city.get("gold", 0)), int(city.get("food", 0)), int(city.get("production_bank", 0))])
	_add_info_label("РАЗВИТИЕ", true)
	var specialization_id := str(city.get("specialization", ""))
	var specialization_data: Dictionary = CityDevelopmentCatalogScriptForLiveWorld.SPECIALIZATIONS.get(specialization_id, {})
	_add_info_label("Специализация: %s" % str(specialization_data.get("name", "Не выбрана")))
	var building_levels_value: Variant = city.get("building_levels", {})
	var building_levels: Dictionary = building_levels_value if building_levels_value is Dictionary else {}
	var building_lines: Array[String] = []
	for building_value in buildings:
		var building_id := str(building_value)
		var building_data := CityDevelopmentCatalogScriptForLiveWorld.get_building_upgrade_data(building_id, 2)
		var building_name := str(building_data.get("building_name", building_id))
		building_lines.append("%s · ур. %d" % [building_name, int(building_levels.get(building_id, 1))])
	_add_info_label("Постройки: %d · Улучшения провинции: %d" % [buildings.size(), improvements.size()])
	_add_info_label("\n".join(building_lines) if not building_lines.is_empty() else "Построек пока нет.")
	var improvement_lines: Array[String] = []
	for improvement_value in improvements:
		if not improvement_value is Dictionary:
			continue
		var improvement_data := CityDevelopmentCatalogScriptForLiveWorld.get_improvement_data(str(improvement_value.get("id", "")))
		if not improvement_data.is_empty():
			improvement_lines.append(str(improvement_data.get("name", "Улучшение")))
	_add_info_label("Улучшения: " + (", ".join(improvement_lines) if not improvement_lines.is_empty() else "нет"))
	var queue_value: Variant = city.get("build_queue", [])
	var build_queue: Array = queue_value if queue_value is Array else []
	if not build_queue.is_empty():
		_add_info_label("Очередь строительства: %s" % str(build_queue[0]))
	_add_info_label("СОСТОЯНИЕ", true)
	_add_info_label(str(city.get("last_event", "Нет недавних событий.")))
	_info_overlay.visible = true


func _show_army_detail(units: Array, owner_id: int, cell: Vector2i) -> void:
	_info_view = "entity"
	_info_selected_kingdom_id = owner_id
	_info_selected_cell = cell
	_info_title_label.text = "ПОЛЕВАЯ АРМИЯ"
	var role_counts: Dictionary = {}
	var total_health := 0.0
	for unit_value in units:
		if not unit_value is Dictionary:
			continue
		var role := str(unit_value.get("role", UnitCatalogScriptForLiveWorld.ROLE_MELEE))
		var role_name := str(UnitCatalogScriptForLiveWorld.get_data(role).get("name", role))
		role_counts[role_name] = int(role_counts.get(role_name, 0)) + 1
		total_health += float(unit_value.get("health", UnitCatalogScriptForLiveWorld.get_max_health(role)))
	var kingdom := _get_live_world_kingdom(owner_id)
	var hero_value: Variant = kingdom.get("hero", {})
	var hero: Dictionary = hero_value if hero_value is Dictionary else {}
	var leader_name := str(hero.get("name", kingdom.get("ruler", "Неизвестен")))
	var target_id := int(kingdom.get("war_target_kingdom_id", kingdom.get("target_kingdom_id", -99)))
	var target_kind := str(kingdom.get("war_target_kind", ""))
	var target_city_index := int(kingdom.get("war_target_city_index", -1))
	var movement_status := str(kingdom.get("war_movement_status", "idle"))
	var target_line := ""
	if target_id >= -1 and target_id != owner_id and target_kind in ["army", "city", "player"]:
		var relation := DiplomacyCatalogScriptForLiveWorld.get_record(CampaignState.diplomacy_relations, owner_id, target_id)
		var target_name := "Держава игрока" if target_id == -1 else _get_live_world_kingdom_name(target_id)
		if target_kind == "player":
			target_name += " · армия игрока"
		elif target_kind == "army":
			target_name += " · полевая армия"
		elif target_kind == "city":
			var target_cities_value: Variant = CampaignState.cities if target_id == -1 else _get_live_world_kingdom(target_id).get("cities", [])
			var target_cities: Array = target_cities_value if target_cities_value is Array else []
			if target_city_index >= 0 and target_city_index < target_cities.size() and target_cities[target_city_index] is Dictionary:
				target_name += " · %s" % str(target_cities[target_city_index].get("name", "город"))
		var movement_labels := {"marching": "движется", "engaging": "вступает в бой", "blocked": "маршрут заблокирован", "no_target": "цель не найдена", "idle": "ожидает"}
		target_line = "\nЦель: %s · %s\nМарш: %s" % [target_name, DiplomacyCatalogScriptForLiveWorld.treaty_label(str(relation.get("treaty", "peace"))), str(movement_labels.get(movement_status, "неизвестно"))]
		if movement_status == "blocked":
			target_line += "\nПричина: %s" % str(kingdom.get("war_movement_reason", "маршрут не найден"))
	elif movement_status == "no_target":
		target_line = "\nЦель: не найдена\nМарш: остановлен\nПричина: %s" % str(kingdom.get("war_movement_reason", "военная цель недоступна"))
	_info_summary_label.text = "Владелец: %s · командир: %s\nОтрядов: %d · суммарное здоровье: %.0f%s" % [_get_live_world_owner_name(owner_id), leader_name, units.size(), total_health, target_line]
	_info_back_button.visible = true
	_info_center_button.visible = true
	_clear_info_content()
	_add_info_label("СОСТАВ", true)
	for role_name in role_counts.keys():
		_add_info_label("%s: %d" % [str(role_name), int(role_counts[role_name])])
	_add_info_label("КООРДИНАТЫ", true)
	_add_info_label("Гекс %d, %d" % [cell.x, cell.y])
	_info_overlay.visible = true


func _show_territory_detail(owner_id: int, cell: Vector2i) -> void:
	_info_view = "entity"
	_info_selected_kingdom_id = owner_id
	_info_selected_cell = cell
	_info_title_label.text = "ТЕРРИТОРИЯ"
	var terrain := str(CampaignState.get_world_terrain(cell))
	var terrain_names := {"plain": "Равнина", "forest": "Лес", "hills": "Холмы", "water": "Вода", "marsh": "Болото", "farmland": "Пашня"}
	_info_summary_label.text = "Владелец: %s\nМестность: %s · гекс %d, %d" % [_get_live_world_owner_name(owner_id), str(terrain_names.get(terrain, terrain)), cell.x, cell.y]
	_info_back_button.visible = true
	_info_center_button.visible = true
	_clear_info_content()
	if owner_id >= 0:
		var kingdom := _get_live_world_kingdom(owner_id)
		_add_info_label("Последнее действие державы", true)
		_add_info_label(str(kingdom.get("last_action", "Нет сведений.")))
		var record_to_observer := DiplomacyCatalogScriptForLiveWorld.get_record(CampaignState.diplomacy_relations, CampaignState.kingdoms.size(), owner_id)
		_add_info_label("Отношение к наблюдателю: %s · %d" % [DiplomacyCatalogScriptForLiveWorld.treaty_label(str(record_to_observer.get("treaty", "peace"))), int(record_to_observer.get("relation", 0))])
	_info_overlay.visible = true


func _show_location_detail(location: Dictionary, owner_id: int, cell: Vector2i) -> void:
	_info_view = "entity"
	_info_selected_kingdom_id = owner_id
	_info_selected_cell = cell
	_info_title_label.text = "ОСОБАЯ ЛОКАЦИЯ"
	_info_summary_label.text = "%s\nВладелец: %s · гекс %d, %d" % [str(location.get("type", "Объект")), _get_live_world_owner_name(owner_id), cell.x, cell.y]
	_info_back_button.visible = true
	_info_center_button.visible = true
	_clear_info_content()
	_add_info_label("Состояние объекта", true)
	_add_info_label("Освобождён: %s" % ("да" if bool(location.get("cleared", false)) else "нет"))
	_info_overlay.visible = true


func _on_live_world_map_tap(screen_position: Vector2) -> void:
	if not is_instance_valid(_map) or (is_instance_valid(_info_overlay) and _info_overlay.visible):
		return
	if not _map.has_method("get_live_world_entity_at_screen_position"):
		return
	var entity_value: Variant = _map.call("get_live_world_entity_at_screen_position", screen_position)
	if not entity_value is Dictionary or entity_value.is_empty():
		return
	var entity: Dictionary = entity_value
	var cell: Vector2i = entity.get("cell", Vector2i(9999, 9999))
	if _map.has_method("set_live_world_selected_cell"):
		_map.call("set_live_world_selected_cell", cell)
	match str(entity.get("kind", "")):
		"settlement":
			var selected_city: Dictionary = entity.get("city", {}).duplicate(true)
			selected_city["is_capital"] = int(entity.get("city_index", -1)) == 0
			_show_settlement_detail(selected_city, int(entity.get("owner_id", -1)), cell)
		"army":
			_show_army_detail(entity.get("units", []), int(entity.get("owner_id", -1)), cell)
		"territory":
			_show_territory_detail(int(entity.get("owner_id", -1)), cell)
		"location":
			_show_location_detail(entity.get("location", {}), int(entity.get("owner_id", -1)), cell)
		_:
			_show_territory_detail(-1, cell)


func _return_to_kingdom_list() -> void:
	if _info_view == "kingdom_detail" or _info_view == "entity":
		_open_kingdoms_overview()
	else:
		_close_info_panel()


func _center_selected_info_entity() -> void:
	if is_instance_valid(_map) and WorldGeneratorScript.is_inside_world(_info_selected_cell):
		_map.call("center_live_world_on_cell", _info_selected_cell, 0.30)
	_close_info_panel()


func _close_info_panel() -> void:
	if is_instance_valid(_info_overlay):
		_info_overlay.visible = false
	_info_view = ""
	_info_selected_kingdom_id = -1
	_info_selected_cell = Vector2i(9999, 9999)
	if is_instance_valid(_map):
		_map.call("set_live_world_selected_cell", Vector2i(9999, 9999))


func _open_layers_panel() -> void:
	if not is_instance_valid(_info_overlay):
		return
	_info_view = "layers"
	_info_selected_kingdom_id = -1
	_info_selected_cell = Vector2i(9999, 9999)
	_info_title_label.text = "СЛОИ СТРАТЕГИЧЕСКОЙ КАРТЫ"
	_info_summary_label.text = "Выбери режим отображения. Дипломатический слой показывает отношения держав к державе наблюдателя; экономический — относительный индекс запасов, производства и населения."
	_info_back_button.visible = false
	_info_center_button.visible = false
	_clear_info_content()
	var current_layer := str(_map.call("get_live_world_map_layer")) if is_instance_valid(_map) else "political"
	var layer_options := [
		{"id": "political", "title": "ПОЛИТИЧЕСКИЙ", "body": "Цветные территории и границы владений держав."},
		{"id": "military", "title": "ВОЕННЫЙ", "body": "Полевые армии и линии направления к целям в активных войнах. Линия — стратегическое направление, не точная дорога. Оранжевая — маршрут заблокирован."},
		{"id": "diplomatic", "title": "ДИПЛОМАТИЧЕСКИЙ", "body": "Война — красный, союз — зелёный, торговля — синий, нейтральные отношения — золотистый."},
		{"id": "economic", "title": "ЭКОНОМИЧЕСКИЙ", "body": "Относительная обеспеченность: золото, еда, производство, население и гарнизоны. Красный — ниже, зелёный — выше."},
	]
	for option in layer_options:
		var layer_id := str(option.get("id", "political"))
		var layer_button := _make_button(str(option.get("title", layer_id)), Callable(self, "_set_live_world_layer").bind(layer_id))
		layer_button.name = "LiveWorldLayer_%s" % layer_id
		layer_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		layer_button.custom_minimum_size.y = UiThemeScript.touch_target(48.0)
		if layer_id == current_layer:
			layer_button.modulate = Color("#f1cb82")
		_info_content.add_child(layer_button)
		_add_info_label(str(option.get("body", "")))
	_info_overlay.visible = true


func _set_live_world_layer(layer_id: String) -> void:
	if not is_instance_valid(_map) or not _map.has_method("set_live_world_map_layer"):
		return
	if not bool(_map.call("set_live_world_map_layer", layer_id)):
		return
	if is_instance_valid(_layers_button):
		_layers_button.text = "СЛОИ"
	_open_layers_panel()


func _make_panel(panel_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = panel_name
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.058, 0.043, 0.93)
	style.border_color = Color("#80613d")
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.set_content_margin_all(UiMetrics.dp(5.0))
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _make_margin(parent: Control, margin_dp: float) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var value := int(UiMetrics.dp(margin_dp))
	margin.add_theme_constant_override("margin_left", value)
	margin.add_theme_constant_override("margin_top", value)
	margin.add_theme_constant_override("margin_right", value)
	margin.add_theme_constant_override("margin_bottom", value)
	parent.add_child(margin)
	return margin


func _make_button(button_text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = button_text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(UiMetrics.dp(50.0), UiThemeScript.touch_target(46.0))
	button.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#38291c")
	normal.border_color = Color("#8d6942")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.set_content_margin_all(UiMetrics.dp(5.0))
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#4b3825")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#20170f")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.pressed.connect(callback)
	return button


func _add_speed_button(parent: HBoxContainer, multiplier: float, title: String) -> void:
	var button := _make_button(title, func(): _set_speed(multiplier))
	parent.add_child(button)
	_speed_buttons[multiplier] = button


func _toggle_pause() -> void:
	_simulation_running = not _simulation_running
	_turn_accumulator = 0.0
	_refresh_ui()


func _set_speed(multiplier: float) -> void:
	_speed_multiplier = clampf(multiplier, 1.0, 4.0)
	_refresh_ui()


func _zoom_in() -> void:
	if is_instance_valid(_map):
		_map.call("set_live_world_zoom", float(_map.call("get_live_world_zoom")) * 1.16)


func _zoom_out() -> void:
	if is_instance_valid(_map):
		_map.call("set_live_world_zoom", float(_map.call("get_live_world_zoom")) / 1.16)


func _overview_map() -> void:
	if is_instance_valid(_map):
		_map.call("set_live_world_overview")


func _exit_to_campaign() -> void:
	_save_live_world()
	get_tree().change_scene_to_file("res://scenes/strategy_map.tscn")


func _refresh_ui() -> void:
	# Callers only mark data dirty. Labels and RichTextLabel are updated by the
	# 250 ms UI clock, never once per simulation event or turn.
	_ui_refresh_pending = true


func _process_deferred_ui_refresh() -> void:
	if not _ui_refresh_pending and not _event_log_dirty:
		return
	var now := Time.get_ticks_msec()
	if now - _last_ui_refresh_msec < UI_REFRESH_INTERVAL_MSEC:
		return
	_flush_ui_refresh()


func _flush_ui_refresh() -> void:
	var ui_started_usec := Time.get_ticks_usec()
	_last_ui_refresh_msec = Time.get_ticks_msec()
	if not is_instance_valid(_status_label):
		_ui_refresh_pending = false
		_event_log_dirty = false
		if _performance_tracker != null:
			_performance_tracker.call("record_usec", "UI · обновление", Time.get_ticks_usec() - ui_started_usec)
		return

	if _ui_refresh_pending:
		var alive_count := 0
		var wars := 0
		var kingdom_count := CampaignState.kingdoms.size() + 1
		for kingdom_index in range(CampaignState.kingdoms.size()):
			if bool(CampaignState.kingdoms[kingdom_index].get("alive", true)):
				alive_count += 1
		if bool(_observer_kingdom.get("alive", true)):
			alive_count += 1
		for first_id in range(kingdom_count):
			for second_id in range(first_id + 1, kingdom_count):
				var relation := DiplomacyCatalogScriptForLiveWorld.get_record(CampaignState.diplomacy_relations, first_id, second_id)
				if str(relation.get("treaty", "peace")) == "war":
					wars += 1
		var running_text := "ИДЁТ" if _simulation_running else "ПАУЗА"
		var is_portrait := get_viewport_rect().size.x < get_viewport_rect().size.y
		var next_status_text := ""
		if is_portrait:
			next_status_text = "ХОД %d · %d/10 · ВОЙНЫ %d · ×%.0f · %s" % [
				CampaignState.turn_number, alive_count, wars, _speed_multiplier, running_text
			]
		else:
			next_status_text = "ХОД %d  ·  ДЕРЖАВЫ %d/10  ·  ВОЙНЫ %d  ·  ×%.0f  ·  %s" % [
				CampaignState.turn_number, alive_count, wars, _speed_multiplier, running_text
			]
		if _status_label.text != next_status_text:
			_status_label.text = next_status_text
		if is_instance_valid(_pause_button):
			var next_pause_text := "ПАУЗА" if _simulation_running else "ПРОДОЛЖИТЬ"
			if _pause_button.text != next_pause_text:
				_pause_button.text = next_pause_text
		if not is_equal_approx(_last_ui_speed_multiplier, _speed_multiplier):
			for multiplier in _speed_buttons.keys():
				var button: Button = _speed_buttons[multiplier]
				var next_modulate := Color("#e4c487") if is_equal_approx(float(multiplier), _speed_multiplier) else Color.WHITE
				if button.modulate != next_modulate:
					button.modulate = next_modulate
			_last_ui_speed_multiplier = _speed_multiplier

	if _event_log_dirty and is_instance_valid(_event_label):
		_refresh_event_feed_ui()

	_ui_refresh_pending = false
	_event_log_dirty = false
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "UI · обновление", Time.get_ticks_usec() - ui_started_usec)


func _get_pending_battle_save_data() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _active_battle.is_empty():
		result.append(_active_battle.duplicate(true))
	for battle in _battle_queue:
		result.append(battle.duplicate(true))
	return result


func _save_live_world() -> bool:
	if _save_snapshot_task_id >= 0:
		# A snapshot worker is already copying a stable state. Simulation turns
		# are gated until that copy is detached, so no second snapshot is needed.
		return true
	if _save_task_id >= 0:
		# The previous snapshot is already detached and the world may have
		# advanced while it was written. Queue one fresh snapshot after it.
		_save_pending_after_current = true
		return true
	var saved_at := int(Time.get_unix_time_from_system())
	var payload := {
		"version": SAVE_VERSION,
		"world_seed": CampaignState.world_seed,
		"world_size_id": CampaignState.world_size_id,
		"difficulty_id": CampaignState.difficulty_id,
		"world_generation_version": CampaignState.world_generation_version,
		"turn_number": CampaignState.turn_number,
		# These are read-only source references during the snapshot task. The
		# deep copy itself is performed on WorkerThreadPool, not in _process.
		"kingdoms": CampaignState.kingdoms,
		"observer_kingdom": _observer_kingdom,
		"diplomacy_relations": CampaignState.diplomacy_relations,
		"neutral_locations": CampaignState.neutral_locations,
		"event_history": _event_history,
		"event_records": _event_records,
		"kingdom_history": _kingdom_history,
		"pending_battles": _get_pending_battle_save_data(),
		"last_save_unix_time": saved_at,
	}
	_save_worker = LiveWorldSaveWorkerScript.new()
	var task_id := WorkerThreadPool.add_task(
		Callable(_save_worker, "capture_save_snapshot").bind(payload),
		false,
		"Project Ember Live World snapshot"
	)
	if task_id < 0:
		_save_worker = null
		_save_status_error = "Не удалось запустить фоновый снимок сохранения."
		_turns_since_save = AUTOSAVE_TURN_INTERVAL
		_world_save_pending = true
		_world_save_not_before_msec = Time.get_ticks_msec() + 10000
		_update_save_status_label()
		return false
	_save_snapshot_task_id = task_id
	_save_snapshot_saved_at = saved_at
	_save_status_error = ""
	if is_instance_valid(_save_button):
		_save_button.disabled = true
		_save_button.text = "СНИМОК…"
	_update_save_status_label()
	return true


func _process_live_world_save_task() -> void:
	if _save_snapshot_task_id >= 0 and WorkerThreadPool.is_task_completed(_save_snapshot_task_id):
		_complete_live_world_snapshot_task()
	if _save_task_id >= 0 and WorkerThreadPool.is_task_completed(_save_task_id):
		_complete_live_world_save_task()


func _complete_live_world_snapshot_task() -> void:
	if _save_snapshot_task_id < 0:
		return
	var task_id := _save_snapshot_task_id
	_save_snapshot_task_id = -1
	WorkerThreadPool.wait_for_task_completion(task_id)
	var result: Dictionary = _save_worker.call("take_result") if is_instance_valid(_save_worker) else {}
	if not bool(result.get("success", false)) or not result.get("payload", {}) is Dictionary:
		_save_status_error = str(result.get("error", "Не удалось подготовить снимок сохранения."))
		_save_worker = null
		_turns_since_save = AUTOSAVE_TURN_INTERVAL
		_world_save_pending = true
		_world_save_not_before_msec = Time.get_ticks_msec() + 10000
		if is_instance_valid(_save_button):
			_save_button.disabled = false
			_save_button.text = "СОХРАНИТЬ"
		_update_save_status_label()
		return
	_start_live_world_save_io(result.get("payload", {}), _save_snapshot_saved_at)


func _start_live_world_save_io(payload: Dictionary, saved_at: int) -> void:
	if not is_instance_valid(_save_worker):
		_save_worker = LiveWorldSaveWorkerScript.new()
	var task_id := WorkerThreadPool.add_task(
		Callable(_save_worker, "write_save_snapshot").bind(
			payload,
			ProjectSettings.globalize_path(SAVE_TEMP_PATH),
			ProjectSettings.globalize_path(SAVE_PATH),
			ProjectSettings.globalize_path(SAVE_BACKUP_PATH),
			saved_at,
			_loaded_from_backup
		),
		false,
		"Project Ember Live World save"
	)
	if task_id < 0:
		_save_worker = null
		_save_status_error = "Не удалось запустить фоновую запись сохранения."
		_turns_since_save = AUTOSAVE_TURN_INTERVAL
		_world_save_pending = true
		_world_save_not_before_msec = Time.get_ticks_msec() + 10000
		if is_instance_valid(_save_button):
			_save_button.disabled = false
			_save_button.text = "СОХРАНИТЬ"
		_update_save_status_label()
		return
	_save_task_id = task_id
	_save_status_error = ""
	if is_instance_valid(_save_button):
		_save_button.disabled = true
		_save_button.text = "СОХРАНЕНИЕ…"
	_update_save_status_label()


func _complete_live_world_save_task() -> void:
	if _save_task_id < 0:
		return
	var task_id := _save_task_id
	_save_task_id = -1
	WorkerThreadPool.wait_for_task_completion(task_id)
	var result: Dictionary = _save_worker.call("take_result") if is_instance_valid(_save_worker) else {}
	_save_worker = null
	var succeeded := bool(result.get("success", false))
	if succeeded:
		_last_save_unix_time = int(result.get("saved_at", Time.get_unix_time_from_system()))
		_turns_since_save = 0
		_loaded_from_backup = false
		_save_status_error = ""
	else:
		_save_status_error = str(result.get("error", "Ошибка сохранения."))
		_turns_since_save = AUTOSAVE_TURN_INTERVAL
		_world_save_pending = true
		_world_save_not_before_msec = Time.get_ticks_msec() + 10000
	if is_instance_valid(_save_button):
		_save_button.disabled = false
		_save_button.text = "СОХРАНИТЬ"
	_manual_save_requested = false
	_update_save_status_label()
	if _save_pending_after_current:
		_save_pending_after_current = false
		_world_save_pending = true
		_world_save_not_before_msec = 0


func _flush_live_world_save_tasks() -> void:
	var attempts := 0
	while attempts < 6:
		if _save_snapshot_task_id >= 0:
			_complete_live_world_snapshot_task()
			attempts += 1
			continue
		if _save_task_id >= 0:
			_complete_live_world_save_task()
			attempts += 1
			continue
		if _world_save_pending:
			_world_save_pending = false
			_world_save_not_before_msec = 0
			if not _save_live_world():
				break
			attempts += 1
			continue
		break


func _save_now() -> void:
	_world_save_pending = false
	_world_save_not_before_msec = 0
	_manual_save_requested = true
	_save_live_world()


func _update_save_status_label() -> void:
	if not is_instance_valid(_save_status_label):
		return
	if not _save_status_error.is_empty():
		_save_status_label.text = "ОШИБКА СОХРАНЕНИЯ"
		_save_status_label.tooltip_text = _save_status_error
		return
	if _last_save_unix_time <= 0:
		_save_status_label.text = "ЕЩЁ НЕ СОХРАНЕНО"
		_save_status_label.tooltip_text = "Автосохранение выполняется каждые 10 ходов."
		return
	var saved_time := Time.get_datetime_dict_from_unix_time(_last_save_unix_time)
	var time_text := "%02d:%02d" % [int(saved_time.get("hour", 0)), int(saved_time.get("minute", 0))]
	_save_status_label.text = ("ВОССТАНОВЛЕНО " if _loaded_from_backup else "СОХРАНЕНО ") + time_text
	_save_status_label.tooltip_text = "Мир загружен из резервной копии; основное сохранение будет восстановлено при следующей записи." if _loaded_from_backup else "Последнее успешное сохранение мира."


static func has_saved_world() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_BACKUP_PATH)