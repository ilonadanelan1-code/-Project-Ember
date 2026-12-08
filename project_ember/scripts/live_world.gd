extends Node2D

const LiveWorldTaskResultScript = preload("res://scripts/live_world_task_result.gd")

const StrategyMapScene = preload("res://scenes/strategy_map.tscn")
const CombatTestScene = preload("res://scenes/combat_test.tscn")
const UnitCatalogScriptForLiveWorld = preload("res://scripts/unit_catalog.gd")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const LiveWorldHeroProgressionCatalogScript = preload("res://scripts/live_world_hero_progression_catalog.gd")
const CampaignSetupCatalogScript = preload("res://scripts/campaign_setup_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")
const UiThemeScript = preload("res://scripts/ui_theme.gd")
const DiplomacyCatalogScriptForLiveWorld = preload("res://scripts/diplomacy_catalog.gd")
const FactionCatalogScriptForLiveWorld = preload("res://scripts/faction_catalog.gd")
const CityDevelopmentCatalogScriptForLiveWorld = preload("res://scripts/city_development_catalog.gd")
const StrategicMapDetailsScriptForLiveWorld = preload("res://scripts/strategic_map_details.gd")
const LiveWorldSaveWorkerScript = preload("res://scripts/live_world_save_worker.gd")
const WorldLocationGenerationWorkerScript = preload("res://scripts/world_location_generation_worker.gd")
const LiveWorldHistoryChartScript = preload("res://scripts/live_world_history_chart.gd")
const RandomEventDirectorScript = preload("res://scripts/world_random_event_director.gd")
const RandomEventCatalogScript = preload("res://scripts/world_random_event_catalog.gd")
const CitySiegeCatalogScriptForLiveWorld = preload("res://scripts/city_siege_catalog.gd")
const LiveWorldNavigationCatalogScript = preload("res://scripts/live_world_navigation_catalog.gd")
const LiveWorldNotificationCatalogScript = preload("res://scripts/live_world_notification_catalog.gd")
const LiveWorldMapVisualCatalogScript = preload("res://scripts/live_world_map_visual_catalog.gd")
const ToastManagerScript = preload("res://scripts/toast_manager.gd")
const SafeAreaContainerScript = preload("res://scripts/safe_area_container.gd")

const SAVE_PATH := "user://live_world_save.json"
const SAVE_TEMP_PATH := "user://live_world_save.json.tmp"
const SAVE_BACKUP_PATH := "user://live_world_save.backup.json"
const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION
const BASE_TURN_INTERVAL := 1.15
const MAX_EVENT_LINES := 42
const MAX_KINGDOM_HISTORY_POINTS := 100
const MAX_PENDING_BATTLE_REPORTS := 24
const AUTOSAVE_TURN_INTERVAL := 10
const UI_REFRESH_INTERVAL_MSEC := 250
const MUSIC_NEARBY_RADIUS_HEXES := 8
const TURN_RESULT_APPLY_BUDGET_USEC := 8000

static var _event_food_word_regex: RegEx

var _campaign_snapshot: Dictionary = {}
var _campaign_snapshot_worker: RefCounted
var _campaign_snapshot_task_id: int = -1
var _observer_kingdom: Dictionary = {}
var _map: Node2D
var _turn_accumulator: float = 0.0
var _turn_interval: float = BASE_TURN_INTERVAL
var _adaptive_turn_interval_seconds: float = 0.0
var _adaptive_last_turn_serial: int = -1
var _simulation_running: bool = true
var _speed_multiplier: float = 1.0
var _event_history: Array[String] = []
var _navigation_bookmarks: Array[Dictionary] = []
var _next_navigation_bookmark_id: int = 1
var _notification_settings: Dictionary = LiveWorldNotificationCatalogScript.default_settings()
var _event_notification_serial: int = 0
var _event_records: Array[Dictionary] = []
var _kingdom_history: Array[Dictionary] = []
var _kingdom_rank_mode: String = "population"
var _event_filter_category: String = ""
var _event_feed_expanded: bool = false
var _expanded_live_world_panel: String = ""
var _event_unread_count: int = 0
var _turns_since_save: int = 0
var _world_save_pending: bool = false
var _world_save_not_before_msec: int = 0
var _save_worker: RefCounted
var _save_snapshot_task_id: int = -1
var _save_snapshot_saved_at: int = 0
var _save_snapshot_turn_number: int = -1
var _save_task_id: int = -1
var _save_pending_after_current: bool = false
var _last_save_unix_time: int = 0
var _save_status_error: String = ""
var _loaded_from_backup: bool = false
var _manual_save_requested: bool = false
var _load_worker: RefCounted
var _load_task_id: int = -1
var _battle_queue: Array[Dictionary] = []
var _active_battle: Dictionary = {}
var _resume_after_battle: bool = true
var _last_turn_duration_ms: float = 0.0
var _last_turn_worker_ms: float = -1.0
var _last_turn_snapshot_ms: float = -1.0
var _last_turn_commit_ms: float = -1.0
var _last_turn_commit_frame_max_ms: float = -1.0
var _last_turn_block_ms: float = -1.0
var _pending_turn_result_items: Array[Dictionary] = []
var _pending_turn_result_commit_active: bool = false
var _pending_turn_result_refresh_ui: bool = true
var _live_world_army_positions_cache: Dictionary = {}
var _pending_turn_commit_cpu_usec: int = 0
var _pending_turn_commit_frame_max_usec: int = 0
var _pending_turn_block_frame_max_usec: int = 0
var _last_turn_completed_msec: int = 0
var _turn_completion_serial: int = 0
var _world_state_bootstrap_ms: float = 0.0
var _live_world_entry_started_usec: int = 0
var _live_world_entry_duration_ms: float = -1.0
var _initial_terrain_preview_ready: bool = false
var _live_world_initialized: bool = false
var _bootstrap_world_seed: int = -1
var _world_location_worker: RefCounted
var _world_location_task_id: int = -1
var _live_world_loading_canvas: CanvasLayer
var _live_world_loading_label: Label
var _live_world_loading_percent: Label
var _live_world_loading_bar: ProgressBar
var _live_world_loading_retry_button: Button
var _live_world_preview_wait_active: bool = false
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
var _event_audio_count_this_turn: int = 0
var _army_positions_before_audio_turn: Dictionary = {}

var _status_label: Label
var _event_label: RichTextLabel
var _event_panel: PanelContainer
var _event_filter_row: HBoxContainer
var _event_scroll: ScrollContainer
var _event_feed_toggle_button: Button
var _event_toolbar_button: Button
var _navigation_toolbar_button: Button
var _legend_toolbar_button: Button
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
var _live_world_safe_area: SafeAreaContainer
var _live_world_ui_root: Control
var _application_backgrounded: bool = false
var _background_pause_latched: bool = false
var _toast_manager: ToastManager
var _navigation_panel: PanelContainer
var _navigation_restore_button: Button
var _navigation_bookmark_toggle_button: Button
var _navigation_bookmark_scroll: ScrollContainer
var _navigation_bookmark_list: VBoxContainer
var _navigation_quick_buttons: Dictionary = {}
var _bookmark_editor_overlay: ColorRect
var _bookmark_editor_panel: PanelContainer
var _bookmark_editor_title: Label
var _bookmark_name_edit: LineEdit
var _bookmark_editor_color_buttons: Array[Button] = []
var _bookmark_editor_delete_button: Button
var _bookmark_editing_id: String = ""
var _bookmark_pending_cell: Vector2i = Vector2i(9999, 9999)
var _bookmark_selected_color: String = LiveWorldNavigationCatalogScript.DEFAULT_BOOKMARK_COLOR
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
	_live_world_entry_started_usec = Time.get_ticks_usec()
	_create_live_world_loading_overlay()
	_set_live_world_loading_progress(4.0, "Подготовка живого мира…")
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	add_to_group("live_world_controller")
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_state", "map_world")
		audio_manager.call("set_live_world_speed", _speed_multiplier)
	var bootstrap_started_usec := Time.get_ticks_usec()
	_set_live_world_loading_progress(12.0, "Снимок состояния кампании…")
	var campaign_snapshot_source := _capture_campaign_state()
	_campaign_snapshot_worker = LiveWorldSaveWorkerScript.new()
	_campaign_snapshot_task_id = WorkerThreadPool.add_task(
		Callable(_campaign_snapshot_worker, "capture_save_snapshot").bind(campaign_snapshot_source),
		false,
		"Project Ember campaign restore snapshot"
	)
	if _campaign_snapshot_task_id >= 0:
		while not WorkerThreadPool.is_task_completed(_campaign_snapshot_task_id):
			await get_tree().process_frame
			if not is_instance_valid(self) or not is_inside_tree():
				return
		WorkerThreadPool.wait_for_task_completion(_campaign_snapshot_task_id)
		_campaign_snapshot_task_id = -1
		var snapshot_result: Dictionary = _campaign_snapshot_worker.call("take_result")
		var detached_snapshot: Variant = snapshot_result.get("payload", {})
		_campaign_snapshot = detached_snapshot if bool(snapshot_result.get("success", false)) and detached_snapshot is Dictionary else campaign_snapshot_source.duplicate(true)
	else:
		_campaign_snapshot = campaign_snapshot_source.duplicate(true)
	_campaign_snapshot_worker = null
	_set_live_world_loading_progress(32.0, "Загрузка состояния мира…")
	AppSession.live_world_mode = true
	var resume_requested := AppSession.live_world_resume_requested
	AppSession.live_world_resume_requested = false
	var loaded := false
	if resume_requested:
		loaded = await _load_live_world_async()
		if not is_instance_valid(self) or not is_inside_tree():
			return
	if not loaded:
		var unreadable_existing_save := resume_requested and has_saved_world()
		await _prepare_new_world_location_cache()
		if not is_instance_valid(self) or not is_inside_tree():
			return
		_set_live_world_loading_progress(58.0, "Формирование держав и начального состояния…")
		_start_new_live_world()
		if unreadable_existing_save:
			EmberDiagnostics.record_warning_once("live-world-corrupt-save", "Основное и резервное сохранения живого мира не прошли проверку. Старые файлы оставлены без изменений; создан новый мир.", "LiveWorld._ready", true)
			_append_event("ОШИБКА: основное и резервное сохранения не прошли проверку. Старые файлы оставлены без изменений; создан новый мир.")
	_live_world_initialized = true
	_set_live_world_loading_progress(68.0, "Подключение карты и слоёв мира…")
	CampaignState.initialize_live_world_revisions()
	if _kingdom_history.is_empty():
		_record_kingdom_history_point()
	_world_state_bootstrap_ms = float(Time.get_ticks_usec() - bootstrap_started_usec) / 1000.0
	_map = StrategyMapScene.instantiate() as Node2D
	_map.name = "StrategyMap"
	add_child(_map)
	if is_instance_valid(_map) and _map.has_method("set_live_world_simulation_speed"):
		_map.call("set_live_world_simulation_speed", _speed_multiplier)
	_simulation_worker = LiveWorldSimulatorScript.new()
	_live_world_army_positions_cache = _capture_live_world_army_positions()
	if _map.has_method("get_performance_cost_tracker"):
		_performance_tracker = _map.call("get_performance_cost_tracker")
	_create_ui()
	if is_instance_valid(_map) and is_instance_valid(_live_world_ui_root) and _map.has_method("set_touch_ui_root"):
		_map.call("set_touch_ui_root", _live_world_ui_root)
	var gesture_router := _map.get_node_or_null("TouchGestureRouter") as TouchGestureRouter
	if is_instance_valid(gesture_router):
		var tap_callback := Callable(self, "_on_live_world_map_tap")
		if not gesture_router.tap.is_connected(tap_callback):
			gesture_router.tap.connect(tap_callback)
		var long_press_callback := Callable(self, "_on_live_world_map_long_press")
		if not gesture_router.long_press.is_connected(long_press_callback):
			gesture_router.long_press.connect(long_press_callback)
	if not _battle_queue.is_empty():
		# Pending battle reports are notifications, not a pause condition. The
		# observer world resumes automatically after loading and keeps advancing
		# while the player reads or dismisses the report.
		_show_next_battle()
	_refresh_ui()
	set_process(true)
	var initial_preview_ready := await _wait_for_initial_terrain_preview()
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if initial_preview_ready:
		await _finish_live_world_loading()
		if not is_instance_valid(self) or not is_inside_tree():
			return


func _create_live_world_loading_overlay() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "LiveWorldLoadingOverlay"
	canvas.layer = 120
	add_child(canvas)
	_live_world_loading_canvas = canvas
	var background := ColorRect.new()
	background.color = Color("#09131c")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(UiMetrics.dp(320.0), UiMetrics.dp(152.0))
	center.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(10.0)))
	panel.add_child(layout)
	var title := Label.new()
	title.text = "PROJECT EMBER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	title.add_theme_color_override("font_color", Color("#e8c98a"))
	layout.add_child(title)
	_live_world_loading_label = Label.new()
	_live_world_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_live_world_loading_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_world_loading_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(11))
	_live_world_loading_label.add_theme_color_override("font_color", Color("#f0e5d1"))
	layout.add_child(_live_world_loading_label)
	_live_world_loading_bar = ProgressBar.new()
	_live_world_loading_bar.min_value = 0.0
	_live_world_loading_bar.max_value = 100.0
	_live_world_loading_bar.show_percentage = false
	_live_world_loading_bar.custom_minimum_size = Vector2(UiMetrics.dp(260.0), UiMetrics.dp(8.0))
	layout.add_child(_live_world_loading_bar)
	_live_world_loading_percent = Label.new()
	_live_world_loading_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_live_world_loading_percent.add_theme_font_size_override("font_size", UiThemeScript.font_size(9))
	_live_world_loading_percent.add_theme_color_override("font_color", Color("#b9c3c9"))
	layout.add_child(_live_world_loading_percent)
	_live_world_loading_retry_button = Button.new()
	_live_world_loading_retry_button.text = "ПОВТОРИТЬ СБОРКУ КАРТЫ"
	_live_world_loading_retry_button.custom_minimum_size = Vector2(UiMetrics.dp(260.0), UiMetrics.dp(48.0))
	_live_world_loading_retry_button.visible = false
	_live_world_loading_retry_button.pressed.connect(Callable(self, "_on_retry_initial_terrain_preview_pressed"))
	layout.add_child(_live_world_loading_retry_button)


func _set_live_world_loading_progress(value: float, message: String) -> void:
	if is_instance_valid(_live_world_loading_label):
		_live_world_loading_label.text = message
	if is_instance_valid(_live_world_loading_bar):
		_live_world_loading_bar.value = clampf(value, 0.0, 100.0)
	if is_instance_valid(_live_world_loading_percent):
		_live_world_loading_percent.text = "%d%%" % roundi(clampf(value, 0.0, 100.0))


func _prepare_new_world_location_cache() -> void:
	CampaignState.world_size_id = CampaignSetupCatalogScript.normalize_world_size_id(str(CampaignState.world_size_id))
	WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius(CampaignState.world_size_id))
	_bootstrap_world_seed = int(abs(Time.get_unix_time_from_system())) % 2147483000
	_world_location_worker = WorldLocationGenerationWorkerScript.new()
	var worker := _world_location_worker
	_world_location_task_id = WorkerThreadPool.add_task(
		Callable(worker, "warm_cache").bind(_bootstrap_world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION),
		false,
		"Project Ember deterministic world location pre-generation"
	)
	if _world_location_task_id < 0:
		_world_location_worker = null
		return
	while not WorkerThreadPool.is_task_completed(_world_location_task_id):
		_set_live_world_loading_progress(44.0, "Расчёт точек интереса мира…")
		await get_tree().process_frame
		if not is_instance_valid(self) or not is_inside_tree():
			return
	WorkerThreadPool.wait_for_task_completion(_world_location_task_id)
	_world_location_task_id = -1
	_world_location_worker = null
	_set_live_world_loading_progress(54.0, "Точки интереса готовы")


func _wait_for_initial_terrain_preview() -> bool:
	if _live_world_preview_wait_active:
		return false
	_live_world_preview_wait_active = true
	_set_live_world_loading_progress(82.0, "Построение глобального обзора карты…")
	var renderer: Node = null
	if is_instance_valid(_map):
		renderer = _map.get_node_or_null("HexTerrainTileMapRenderer")
	if not is_instance_valid(renderer):
		_set_live_world_loading_progress(94.0, "Рендерер карты не создан. Нажмите повтор для проверки.")
		if is_instance_valid(_live_world_loading_retry_button):
			_live_world_loading_retry_button.visible = true
			_live_world_loading_retry_button.disabled = false
		_live_world_preview_wait_active = false
		return false

	var wait_started_usec := Time.get_ticks_usec()
	var last_progress_msec := 0
	var retry_requested := false
	var preview_ready := false
	while is_instance_valid(self) and is_inside_tree() and is_instance_valid(renderer):
		var cache_stats: Dictionary = {}
		if renderer.has_method("get_live_world_terrain_cache_stats"):
			var stats_value: Variant = renderer.call("get_live_world_terrain_cache_stats")
			if stats_value is Dictionary:
				cache_stats = stats_value
		preview_ready = (
			bool(cache_stats.get("world_overview_ready", false))
			and int(cache_stats.get("rendered_tiles", 0)) > 0
			and int(cache_stats.get("visible_ground_layers", 0)) == 1
		)
		if preview_ready:
			_initial_terrain_preview_ready = true
			_live_world_preview_wait_active = false
			if is_instance_valid(_live_world_loading_retry_button):
				_live_world_loading_retry_button.visible = false
			return true

		var elapsed_msec := int((Time.get_ticks_usec() - wait_started_usec) / 1000)
		if Time.get_ticks_msec() - last_progress_msec >= 250:
			var progress_value := 0.0
			var progress_phase := "Ожидание создания TileMapLayer"
			if renderer.has_method("get_terrain_build_progress"):
				var progress_snapshot: Variant = renderer.call("get_terrain_build_progress")
				if progress_snapshot is Dictionary:
					progress_value = clampf(float(progress_snapshot.get("progress", 0.0)), 0.0, 100.0)
					progress_phase = str(progress_snapshot.get("phase", progress_phase))
			var visible_progress := 82.0 + progress_value * 0.16
			_set_live_world_loading_progress(visible_progress, "%s · %d%% · %d с" % [progress_phase, roundi(progress_value), roundi(float(elapsed_msec) / 1000.0)])
			last_progress_msec = Time.get_ticks_msec()
		if elapsed_msec >= 5000 and not retry_requested:
			var build_progress: Dictionary = renderer.call("get_terrain_build_progress") if renderer.has_method("get_terrain_build_progress") else {}
			if not bool(build_progress.get("running", false)) and renderer.has_method("request_initial_terrain_preview_retry"):
				renderer.call("request_initial_terrain_preview_retry")
				retry_requested = true
		if elapsed_msec >= 30000:
			break
		await get_tree().process_frame
		if not is_instance_valid(self) or not is_inside_tree():
			_live_world_preview_wait_active = false
			return false

	_live_world_preview_wait_active = false
	_initial_terrain_preview_ready = false
	_set_live_world_loading_progress(94.0, "Карта ещё строится. Повторите сборку; экран не будет закрыт преждевременно.")
	if is_instance_valid(_live_world_loading_retry_button):
		_live_world_loading_retry_button.visible = true
		_live_world_loading_retry_button.disabled = false
	return false


func _on_retry_initial_terrain_preview_pressed() -> void:
	if _live_world_preview_wait_active:
		return
	if is_instance_valid(_live_world_loading_retry_button):
		_live_world_loading_retry_button.disabled = true
		_live_world_loading_retry_button.visible = false
	_set_live_world_loading_progress(82.0, "Повторная постановка задачи построения карты…")
	var renderer := _map.get_node_or_null("HexTerrainTileMapRenderer") if is_instance_valid(_map) else null
	if is_instance_valid(renderer) and renderer.has_method("request_initial_terrain_preview_retry"):
		renderer.call("request_initial_terrain_preview_retry")
	call_deferred("_resume_live_world_loading_after_retry")


func _resume_live_world_loading_after_retry() -> void:
	var preview_ready := await _wait_for_initial_terrain_preview()
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if preview_ready:
		await _finish_live_world_loading()
		if not is_instance_valid(self) or not is_inside_tree():
			return


func _finish_live_world_loading() -> void:
	_live_world_entry_duration_ms = float(Time.get_ticks_usec() - _live_world_entry_started_usec) / 1000.0
	_set_live_world_loading_progress(100.0, "Мир готов")
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if is_instance_valid(_live_world_loading_canvas):
		_live_world_loading_canvas.queue_free()
	_live_world_loading_canvas = null
	_live_world_loading_label = null
	_live_world_loading_percent = null
	_live_world_loading_bar = null
	_live_world_loading_retry_button = null


func _process(delta: float) -> void:
	var process_started_usec: int = Time.get_ticks_usec()
	_process_live_world_save_task()
	_process_deferred_ui_refresh()
	var interval: float = _get_simulation_turn_interval()
	# A mobile device must have breathing room between expensive observer turns.
	# The selected x1/x2/x4 clock runs only while no worker turn is active; worker
	# execution time is not accumulated as a backlog. This prevents an overdue
	# turn from launching immediately on the same frame the previous one commits.
	if _simulation_running and _simulation_task_id < 0 and _save_snapshot_task_id < 0:
		if not _pending_turn_result_commit_active:
			_turn_accumulator = minf(_turn_accumulator + minf(delta, 0.25), interval)
	if _simulation_task_id >= 0:
		if not WorkerThreadPool.is_task_completed(_simulation_task_id):
			_record_simulation_process_usec(process_started_usec)
			return
		# A completed worker result is committed regardless of whether the player
		# paused while it was running. A pause prevents scheduling the next turn.
		_complete_simulation_task()
	if _pending_turn_result_commit_active:
		_process_pending_turn_result_commit()
		if _pending_turn_result_commit_active:
			_record_simulation_process_usec(process_started_usec)
			return
	_update_adaptive_turn_interval()
	# Disk IO and JSON encoding are handled by a worker task. Save scheduling
	# never pauses camera gestures or changes the simulation clock.
	_process_deferred_world_save()
	if not _simulation_running:
		_record_simulation_process_usec(process_started_usec)
		return
	# Heavy AI/diplomacy work runs on a worker and never touches live SceneTree
	# state. Processing time does not modify the player's selected game speed.
	if _turn_accumulator >= interval and _simulation_task_id < 0 and _save_snapshot_task_id < 0 and not _pending_turn_result_commit_active:
		# Start a fresh interval after the worker finishes, instead of carrying
		# elapsed worker time forward as an immediate next-turn backlog.
		_turn_accumulator = 0.0
		_advance_one_turn()
	_record_simulation_process_usec(process_started_usec)


func _get_simulation_turn_interval() -> float:
	var selected_interval := maxf(0.20, _turn_interval / clampf(_speed_multiplier, 1.0, 4.0))
	return maxf(selected_interval, _adaptive_turn_interval_seconds)


func _update_adaptive_turn_interval() -> void:
	if _adaptive_last_turn_serial == _turn_completion_serial:
		return
	_adaptive_last_turn_serial = _turn_completion_serial
	var cache_work_ms := 0.0
	if is_instance_valid(_map) and _map.has_method("get_live_world_heavy_cache_recent_work_ms"):
		cache_work_ms = maxf(0.0, float(_map.call("get_live_world_heavy_cache_recent_work_ms")))
	var workload_ms := maxf(0.0, _last_turn_worker_ms) + maxf(0.0, _last_turn_commit_ms) + cache_work_ms
	var selected_interval_ms := maxf(0.20, _turn_interval / clampf(_speed_multiplier, 1.0, 4.0)) * 1000.0
	var complete_turn_cycle_ms := selected_interval_ms + workload_ms
	if complete_turn_cycle_ms > 500.0:
		# The selected clock interval is idle time between turns, not total cycle
		# time. Include worker, result application and heavy-cache CPU so x4 does
		# not keep requesting turns faster than the device can finish them.
		_adaptive_turn_interval_seconds = clampf(maxf(500.0, workload_ms * 0.75) / 1000.0, 0.50, 1.75)
	else:
		_adaptive_turn_interval_seconds = move_toward(_adaptive_turn_interval_seconds, 0.0, 0.05)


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
	var commit_started_usec := Time.get_ticks_usec()
	_last_turn_worker_ms = -1.0
	var task_id: int = _simulation_task_id
	_simulation_task_id = -1
	var wait_error: Error = WorkerThreadPool.wait_for_task_completion(task_id)
	var apply_started_usec: int = Time.get_ticks_usec()
	var task_result: Variant = {}
	var result_slot_ready: bool = is_instance_valid(_simulation_task_result_slot) and bool(_simulation_task_result_slot.call("has_result"))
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
		_record_turn_completion(commit_started_usec, apply_started_usec)
		return
	var worker_bundle: Dictionary = task_result
	_last_turn_worker_ms = float(worker_bundle.get("worker_usec", 0)) / 1000.0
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
		_record_turn_completion(commit_started_usec, apply_started_usec)
		return
	var previous_army_positions: Dictionary = _live_world_army_positions_cache
	# City growth and army-position snapshots are calculated by the worker from
	# the same deterministic post-turn state. Do not rescan every settlement or
	# army record on the main thread during the commit.
	if is_instance_valid(_map) and _map.has_method("set_live_world_turn_commit_active"):
		_map.call("set_live_world_turn_commit_active", true)
	LiveWorldSimulatorScript.apply_turn_state(CampaignState, state_value)
	var next_army_positions_value: Variant = result_value.get("army_positions", {})
	var next_army_positions: Dictionary = next_army_positions_value if next_army_positions_value is Dictionary else _capture_live_world_army_positions()
	_live_world_army_positions_cache = next_army_positions
	if is_instance_valid(_map) and _map.has_method("set_live_world_army_motion_transitions"):
		_map.call("set_live_world_army_motion_transitions", previous_army_positions, next_army_positions, _get_simulation_turn_interval())
	if is_instance_valid(_simulation_worker_campaign):
		_simulation_worker_campaign.free()
		_simulation_worker_campaign = null
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "Симуляция · WorkerThreadPool", int(worker_bundle.get("worker_usec", 0)))
		var phase_metrics_value: Variant = result_value.get("phase_usec", {})
		if phase_metrics_value is Dictionary:
			_performance_tracker.call("record_usec", "Симуляция · дипломатия", int(phase_metrics_value.get("diplomacy", 0)))
			_performance_tracker.call("record_usec", "Симуляция · ИИ держав", int(phase_metrics_value.get("kingdom_ai", 0)))
			_performance_tracker.call("record_usec", "Симуляция · магия и синхронизация", int(phase_metrics_value.get("finalization", 0)))
	_last_turn_duration_ms = float(Time.get_ticks_usec() - _simulation_task_started_usec) / 1000.0
	_record_turn_duration_sample(_last_turn_duration_ms)
	_simulation_task_started_usec = 0
	_pending_turn_commit_cpu_usec = 0
	_pending_turn_commit_frame_max_usec = 0
	_pending_turn_block_frame_max_usec = 0
	_pending_turn_result_refresh_ui = refresh_ui
	if not refresh_ui:
		# Lifecycle/shutdown commits have no following rendered frames. Preserve
		# the previous synchronous completion behavior so events and battle
		# records are committed before the autosave/restore boundary.
		_pending_turn_result_commit_active = false
		_apply_turn_result(result_value, false)
		var lifecycle_apply_usec: int = Time.get_ticks_usec() - apply_started_usec
		if _performance_tracker != null:
			_performance_tracker.call("record_usec", "Симуляция · применение результата", lifecycle_apply_usec)
		_record_turn_completion(commit_started_usec, apply_started_usec)
		return
	_pending_turn_result_commit_active = true
	_apply_turn_result(result_value, true)
	var setup_usec: int = Time.get_ticks_usec() - apply_started_usec
	if not _pending_turn_result_commit_active:
		if _performance_tracker != null:
			_performance_tracker.call("record_usec", "Симуляция · применение результата", setup_usec)
		_record_turn_completion(commit_started_usec, apply_started_usec)
		return
	_pending_turn_commit_cpu_usec += setup_usec
	_pending_turn_commit_frame_max_usec = maxi(_pending_turn_commit_frame_max_usec, setup_usec)
	_pending_turn_block_frame_max_usec = maxi(_pending_turn_block_frame_max_usec, Time.get_ticks_usec() - commit_started_usec)
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "Симуляция · применение результата", setup_usec)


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


func _record_turn_completion(block_started_usec: int, apply_started_usec: int = -1) -> void:
	var completed_usec := Time.get_ticks_usec()
	_last_turn_block_ms = float(completed_usec - block_started_usec) / 1000.0
	_last_turn_commit_ms = float(completed_usec - apply_started_usec) / 1000.0 if apply_started_usec >= 0 else -1.0
	_last_turn_commit_frame_max_ms = _last_turn_commit_ms if _last_turn_commit_ms >= 0.0 else _last_turn_block_ms
	_last_turn_completed_msec = Time.get_ticks_msec()
	_turn_completion_serial += 1


func get_performance_benchmark_world_snapshot() -> Dictionary:
	return {
		"world_size_id": str(CampaignState.world_size_id),
		"world_radius": WorldGeneratorScript.get_active_world_radius(),
		"world_hex_count": WorldGeneratorScript.get_active_world_hex_count(),
		"entry_duration_ms": _live_world_entry_duration_ms,
		"initial_terrain_preview_ready": _initial_terrain_preview_ready,
		"world_state_bootstrap_ms": _world_state_bootstrap_ms,
		"campaign_world_prewarm_ms": CampaignState.get_initial_world_prewarm_ms() if CampaignState.has_method("get_initial_world_prewarm_ms") else -1.0,
		"campaign_save_read_ms": CampaignState.get_initial_campaign_read_ms() if CampaignState.has_method("get_initial_campaign_read_ms") else -1.0,
		"campaign_save_apply_ms": CampaignState.get_initial_campaign_apply_ms() if CampaignState.has_method("get_initial_campaign_apply_ms") else -1.0,
	}


func get_performance_benchmark_state() -> Dictionary:
	return {
		"speed_multiplier": _speed_multiplier,
		"simulation_running": _simulation_running,
		"turn_accumulator": _turn_accumulator,
		"adaptive_turn_interval_seconds": _adaptive_turn_interval_seconds,
		"benchmark_safe": _simulation_task_id < 0 and _active_battle.is_empty() and _battle_queue.is_empty(),
	}


func set_performance_benchmark_state(state: Dictionary) -> void:
	_speed_multiplier = clampf(float(state.get("speed_multiplier", _speed_multiplier)), 1.0, 4.0)
	_simulation_running = bool(state.get("simulation_running", _simulation_running))
	_adaptive_turn_interval_seconds = clampf(float(state.get("adaptive_turn_interval_seconds", _adaptive_turn_interval_seconds)), 0.0, 1.75)
	_turn_accumulator = clampf(float(state.get("turn_accumulator", 0.0)), 0.0, _get_simulation_turn_interval())
	if _simulation_running:
		_background_pause_latched = false
		_application_backgrounded = false
	if is_instance_valid(_map) and _map.has_method("set_live_world_simulation_speed"):
		_map.call("set_live_world_simulation_speed", _speed_multiplier)
	_refresh_ui()


func _trim_turn_duration_samples(now: int = -1) -> void:
	var current_time := Time.get_ticks_msec() if now < 0 else now
	while not _turn_duration_sample_times_ms.is_empty() and current_time - _turn_duration_sample_times_ms[0] > 5000:
		_turn_duration_sample_times_ms.pop_front()
		_turn_duration_samples_ms.pop_front()


func get_performance_benchmark_turn_snapshot() -> Dictionary:
	return {
		"turn_completion_serial": _turn_completion_serial,
		"last_turn_ms": _last_turn_duration_ms,
		"last_turn_worker_ms": _last_turn_worker_ms,
		"last_turn_snapshot_ms": _last_turn_snapshot_ms,
		"last_turn_commit_ms": _last_turn_commit_ms,
		"last_turn_commit_frame_max_ms": _last_turn_commit_frame_max_ms,
		"last_turn_block_ms": _last_turn_block_ms,
		"battle_active": not _active_battle.is_empty() or not _battle_queue.is_empty(),
	}


func get_live_world_performance_snapshot() -> Dictionary:
	_trim_turn_duration_samples()
	var maximum_ms := 0.0
	for sample in _turn_duration_samples_ms:
		maximum_ms = maxf(maximum_ms, sample)
	return {
		"world_state_bootstrap_ms": _world_state_bootstrap_ms,
		"campaign_world_prewarm_ms": CampaignState.get_initial_world_prewarm_ms() if CampaignState.has_method("get_initial_world_prewarm_ms") else -1.0,
		"campaign_save_read_ms": CampaignState.get_initial_campaign_read_ms() if CampaignState.has_method("get_initial_campaign_read_ms") else -1.0,
		"campaign_save_apply_ms": CampaignState.get_initial_campaign_apply_ms() if CampaignState.has_method("get_initial_campaign_apply_ms") else -1.0,
		"last_turn_ms": _last_turn_duration_ms,
		"last_turn_worker_ms": _last_turn_worker_ms,
		"last_turn_snapshot_ms": _last_turn_snapshot_ms,
		"last_turn_commit_ms": _last_turn_commit_ms,
		"last_turn_commit_frame_max_ms": _last_turn_commit_frame_max_ms,
		"last_turn_block_ms": _last_turn_block_ms,
		"last_turn_completed_msec": _last_turn_completed_msec,
		"turn_completion_serial": _turn_completion_serial,
		"turn_max_5s_ms": maximum_ms,
		"turn_sample_count": _turn_duration_samples_ms.size(),
		"performance_top5": _performance_tracker.call("get_top_slowest", 5) if _performance_tracker != null else [],
		"simulation_task_pending": _simulation_task_id >= 0,
	}


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_live_world_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not _application_backgrounded:
			EmberDiagnostics.record_info("Приложение потеряло фокус. Живой мир приостановлен и сохранён.", "LiveWorld.lifecycle")
		_pause_for_application_background()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if _application_backgrounded:
			EmberDiagnostics.record_info("Приложение вернулось на передний план. Живой мир остаётся на паузе до подтверждения игрока.", "LiveWorld.lifecycle")
		_application_backgrounded = false
		if _background_pause_latched and is_instance_valid(_toast_manager):
			_toast_manager.show_toast("Живой мир приостановлен. Нажми «Продолжить», чтобы возобновить симуляцию.", 3.5, "Ⅱ")
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_application_backgrounded = false
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_live_world_at_lifecycle_boundary()


func _pause_for_application_background() -> void:
	if _application_backgrounded:
		return
	_application_backgrounded = true
	if _simulation_running:
		_simulation_running = false
		_background_pause_latched = true
		_turn_accumulator = 0.0
		_refresh_ui()
	if is_instance_valid(_map):
		var router := _map.get_node_or_null("TouchGestureRouter") as TouchGestureRouter
		if is_instance_valid(router):
			router.reset_gesture_state()
	_save_live_world_at_lifecycle_boundary()


func _save_live_world_at_lifecycle_boundary() -> void:
	if not _live_world_initialized or not AppSession.live_world_mode or not is_inside_tree():
		return
	# Complete the detached simulation result and its deferred event/battle
	# queue before capturing the lifecycle save. Otherwise a background/close
	# notification can persist the new turn while silently dropping its reports.
	if _simulation_task_id >= 0:
		_complete_simulation_task(false)
	_flush_pending_turn_result_commit_for_lifecycle()
	_world_save_pending = false
	_save_live_world()
	_flush_live_world_save_tasks()


func _handle_live_world_back() -> void:
	if is_instance_valid(_battle_visual_scene) and _battle_visual_scene.is_inside_tree():
		return
	if is_instance_valid(_toast_manager) and _toast_manager._handle_back_request():
		return
	if is_instance_valid(_bookmark_editor_overlay) and _bookmark_editor_overlay.visible:
		_close_bookmark_editor()
		return
	if is_instance_valid(_info_overlay) and _info_overlay.visible:
		_info_overlay.visible = false
		return
	if is_instance_valid(_battle_overlay) and _battle_overlay.visible:
		_acknowledge_battle()
		return
	if is_instance_valid(_navigation_bookmark_scroll) and _navigation_bookmark_scroll.visible:
		_navigation_bookmark_scroll.visible = false
		if is_instance_valid(_navigation_bookmark_toggle_button):
			_navigation_bookmark_toggle_button.text = "ЗАКЛАДКИ"
		return
	_exit_to_campaign()


func _exit_tree() -> void:
	# Bootstrap workers can outlive an interrupted _ready() coroutine. Join
	# them before restoring CampaignState or releasing their worker objects.
	_join_initialization_tasks()
	# Commit the final completed simulation result and its deferred event/battle
	# reports before the shutdown snapshot. The worker task may already be done
	# while the frame-budgeted result queue is still waiting for later frames.
	if _simulation_task_id >= 0:
		_complete_simulation_task(false)
	_flush_pending_turn_result_commit_for_lifecycle()
	if is_instance_valid(_simulation_worker_campaign):
		_simulation_worker_campaign.free()
		_simulation_worker_campaign = null
	_world_save_pending = false
	_world_save_not_before_msec = 0
	if _live_world_initialized:
		_save_live_world()
	# Shutdown is not a rendered frame: join the IO task so Android cannot
	# suspend the process between writing the temporary file and atomic rename.
	_flush_live_world_save_tasks()
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("clear_music_combat_context")
		audio_manager.call("set_music_state", "map_world")
	AppSession.live_world_mode = false
	AppSession.live_world_resume_requested = false
	AppSession.live_world_battle_preview.clear()
	_restore_campaign_state()


func _join_initialization_tasks() -> void:
	if _campaign_snapshot_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_campaign_snapshot_task_id)
		_campaign_snapshot_task_id = -1
	if _world_location_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_world_location_task_id)
		_world_location_task_id = -1
	if _load_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_load_task_id)
		_load_task_id = -1
	_campaign_snapshot_worker = null
	_world_location_worker = null
	_load_worker = null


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


func _recalculate_next_navigation_bookmark_id() -> void:
	_next_navigation_bookmark_id = 1
	for bookmark_value in _navigation_bookmarks:
		if not bookmark_value is Dictionary:
			continue
		var bookmark_id := str(bookmark_value.get("id", ""))
		if not bookmark_id.begins_with("bookmark_"):
			continue
		var suffix := bookmark_id.trim_prefix("bookmark_")
		if suffix.is_valid_int():
			_next_navigation_bookmark_id = maxi(_next_navigation_bookmark_id, int(suffix) + 1)


func _start_new_live_world() -> void:
	_battle_queue.clear()
	_active_battle.clear()
	var selected_world_size := CampaignSetupCatalogScript.normalize_world_size_id(str(CampaignState.world_size_id))
	var selected_difficulty := CampaignSetupCatalogScript.normalize_difficulty_id(str(CampaignState.difficulty_id))
	var world_seed := _bootstrap_world_seed if _bootstrap_world_seed >= 0 else int(abs(Time.get_unix_time_from_system())) % 2147483000
	_bootstrap_world_seed = -1
	CampaignState.world_size_id = selected_world_size
	CampaignState.difficulty_id = selected_difficulty
	CampaignState.new_campaign(false, world_seed)
	CampaignState.live_world_observer_mode = true
	_observer_kingdom = LiveWorldSimulatorScript.create_observer_kingdom(CampaignState)
	LiveWorldSimulatorScript.initialize_diplomacy(CampaignState, _observer_kingdom)
	_event_history.clear()
	_event_records.clear()
	_navigation_bookmarks.clear()
	_next_navigation_bookmark_id = 1
	_notification_settings = LiveWorldNotificationCatalogScript.default_settings()
	_event_notification_serial = 0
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
	_load_task_id = WorkerThreadPool.add_task(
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
	if _load_task_id < 0:
		_load_worker = null
		return _load_live_world()
	while not WorkerThreadPool.is_task_completed(_load_task_id):
		await get_tree().process_frame
		if not is_instance_valid(self) or not is_inside_tree():
			return false
	WorkerThreadPool.wait_for_task_completion(_load_task_id)
	_load_task_id = -1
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
	return LiveWorldSimulatorScript.is_valid_save_data(
		data,
		SAVE_VERSION,
		WorldGeneratorScript.KINGDOM_COUNT,
		LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	)


func _apply_live_world_save_data(data_value: Variant, detached_worker_data: bool = false) -> bool:
	if not data_value is Dictionary:
		return false
	var data: Dictionary = data_value
	if not _is_valid_live_world_save_data(data):
		return false
	var world_seed := clampi(int(data.get("world_seed", WorldGeneratorScript.DEFAULT_SEED)), 1, 2147483000)
	CampaignState.world_size_id = CampaignSetupCatalogScript.normalize_world_size_id(str(data.get("world_size_id", CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID)))
	CampaignState.difficulty_id = CampaignSetupCatalogScript.normalize_difficulty_id(str(data.get("difficulty_id", "standard")))
	var load_radius := CampaignSetupCatalogScript.get_world_radius(CampaignState.world_size_id)
	WorldGeneratorScript.set_active_world_radius(load_radius)
	var saved_generation_version := clampi(int(data.get("world_generation_version", WorldGeneratorScript.WORLD_GENERATION_VERSION)), 1, WorldGeneratorScript.WORLD_GENERATION_VERSION)
	if saved_generation_version == WorldGeneratorScript.WORLD_GENERATION_VERSION:
		var cached_locations: Array[Dictionary] = []
		var saved_locations_value: Variant = data.get("neutral_locations", [])
		if saved_locations_value is Array:
			for location_value in saved_locations_value:
				if location_value is Dictionary:
					cached_locations.append(location_value)
			WorldLocationCatalogScript.prime_generated_cache(world_seed, saved_generation_version, load_radius, cached_locations)
	CampaignState.new_campaign(false, world_seed)
	CampaignState.world_generation_version = saved_generation_version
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
	CampaignState.live_world_random_event_state = RandomEventDirectorScript.normalize_state(
		data.get("live_world_random_event_state", {}),
		world_seed
	)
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
			var normalized_record := {
				"turn": int(record.get("turn", CampaignState.turn_number)),
				"message": message,
				"category": category,
				"cell": safe_cell,
				"kingdom_ids": ids,
			}
			for metadata_key in ["event_id", "event_name", "remaining_turns", "city_id", "source"]:
				if record.has(metadata_key):
					normalized_record[metadata_key] = record[metadata_key]
			_event_records.append(normalized_record)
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
	_navigation_bookmarks = LiveWorldNavigationCatalogScript.normalize_bookmarks(data.get("navigation_bookmarks", []))
	_notification_settings = LiveWorldNotificationCatalogScript.normalize_settings(data.get("live_world_notification_settings", {}))
	_recalculate_next_navigation_bookmark_id()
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
		# A previously active report becomes queued after loading. Keep the
		# newest bounded set so the restored queue never exceeds its runtime cap.
		var first_pending_index := maxi(0, pending_battles_value.size() - MAX_PENDING_BATTLE_REPORTS)
		for pending_index in range(first_pending_index, pending_battles_value.size()):
			var pending_battle: Variant = pending_battles_value[pending_index]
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
	# Positions are copied on the main thread; worker code never calls AudioManager.
	_army_positions_before_audio_turn = _capture_army_positions_for_audio()
	var snapshot_started_usec := Time.get_ticks_usec()
	var state_snapshot := LiveWorldSimulatorScript.capture_turn_state(CampaignState, _observer_kingdom)
	var observer_snapshot_value: Variant = state_snapshot.get("__observer_kingdom", {})
	var observer_snapshot: Dictionary = observer_snapshot_value if observer_snapshot_value is Dictionary else {}
	state_snapshot.erase("__observer_kingdom")
	_simulation_worker_campaign = LiveWorldSimulatorScript.create_isolated_turn_campaign(state_snapshot)
	var snapshot_usec := Time.get_ticks_usec() - snapshot_started_usec
	_last_turn_snapshot_ms = float(snapshot_usec) / 1000.0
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
	var result := LiveWorldSimulatorScript.advance_turn(CampaignState, _observer_kingdom)
	_apply_turn_result(result)


func _apply_turn_result(result: Dictionary, defer_effects: bool = false) -> void:
	_event_audio_count_this_turn = 0
	if not bool(result.get("success", false)):
		_simulation_running = false
		_pending_turn_result_commit_active = false
		if is_instance_valid(_map) and _map.has_method("set_live_world_turn_commit_active"):
			_map.call("set_live_world_turn_commit_active", false)
		_append_event("Симуляция остановлена: " + str(result.get("message", "неизвестная ошибка")))
		return
	var observer_result_value: Variant = result.get("observer_kingdom", _observer_kingdom)
	if observer_result_value is Dictionary:
		# The worker has finished; take ownership of its detached observer record
		# instead of making another deep copy on the main thread.
		_observer_kingdom = observer_result_value
	var history_value: Variant = result.get("kingdom_history_point", {})
	if history_value is Dictionary:
		_append_kingdom_history_point(history_value)
	else:
		# Compatibility for legacy synchronous callers/results without the worker summary.
		_record_kingdom_history_point()
	_turns_since_save += 1
	if _turns_since_save >= AUTOSAVE_TURN_INTERVAL:
		_request_deferred_world_save(250)
		_turns_since_save = 0
	_pending_turn_result_items.clear()
	var turn_number := CampaignState.turn_number
	var hero_messages: Variant = result.get("hero_events", [])
	if hero_messages is Array:
		for hero_message_value in hero_messages:
			var hero_message := str(hero_message_value).strip_edges()
			if not hero_message.is_empty():
				_pending_turn_result_items.append({"kind": "message", "message": "Ход %d · %s" % [turn_number, hero_message]})
	var messages: Variant = result.get("events", [])
	if messages is Array:
		var added := 0
		for value in messages:
			var message := str(value).strip_edges()
			if message.is_empty():
				continue
			_pending_turn_result_items.append({"kind": "message", "message": "Ход %d · %s" % [turn_number, message]})
			added += 1
			if added >= 8:
				break
	var random_events: Variant = result.get("random_events", [])
	if random_events is Array:
		var random_added := 0
		for event_value in random_events:
			if not event_value is Dictionary or random_added >= 4:
				break
			if str(event_value.get("message", "")).strip_edges().is_empty():
				continue
			_pending_turn_result_items.append({"kind": "random_event", "record": event_value})
			random_added += 1
	var battle_values: Variant = result.get("battles", [])
	if battle_values is Array:
		for battle_value in battle_values:
			if battle_value is Dictionary:
				_pending_turn_result_items.append({"kind": "battle", "record": battle_value})
	if defer_effects:
		return
	_pending_turn_result_commit_active = false
	while not _pending_turn_result_items.is_empty():
		_process_turn_result_item(_pending_turn_result_items.pop_front())
	_finish_turn_result_side_effects()


func _process_turn_result_item(item: Dictionary) -> void:
	var kind := str(item.get("kind", ""))
	if kind == "message":
		_append_event(str(item.get("message", "")))
		return
	if kind == "random_event":
		_append_random_event_record(item.get("record", {}))
		return
	if kind == "battle":
		var battle_value: Variant = item.get("record", {})
		if not battle_value is Dictionary:
			return
		var battle: Dictionary = battle_value
		_enqueue_battle_report(battle)
		var battle_cell := _get_battle_event_cell(battle)
		var battle_kingdom_ids := _get_battle_participant_ids(battle)
		_append_event_with_metadata(_battle_report_to_event(battle), "war", battle_cell, battle_kingdom_ids)


func _process_pending_turn_result_commit() -> void:
	if not _pending_turn_result_commit_active:
		return
	var slice_started_usec := Time.get_ticks_usec()
	while not _pending_turn_result_items.is_empty():
		_process_turn_result_item(_pending_turn_result_items.pop_front())
		if Time.get_ticks_usec() - slice_started_usec >= TURN_RESULT_APPLY_BUDGET_USEC:
			break
	if _pending_turn_result_items.is_empty():
		_finish_turn_result_side_effects()
	var slice_usec := Time.get_ticks_usec() - slice_started_usec
	_pending_turn_commit_cpu_usec += slice_usec
	_pending_turn_commit_frame_max_usec = maxi(_pending_turn_commit_frame_max_usec, slice_usec)
	_pending_turn_block_frame_max_usec = maxi(_pending_turn_block_frame_max_usec, slice_usec)
	if _pending_turn_result_items.is_empty():
		_finalize_pending_turn_result_commit(slice_usec)


func _flush_pending_turn_result_commit_for_lifecycle() -> void:
	if not _pending_turn_result_commit_active:
		return
	var flush_started_usec := Time.get_ticks_usec()
	# A lifecycle boundary has no future rendered frames. Drain the full queue
	# synchronously so events and battle reports are included in the save.
	while not _pending_turn_result_items.is_empty():
		_process_turn_result_item(_pending_turn_result_items.pop_front())
	_pending_turn_result_refresh_ui = false
	_army_positions_before_audio_turn.clear()
	_finish_turn_result_side_effects()
	var flush_usec := Time.get_ticks_usec() - flush_started_usec
	_pending_turn_commit_cpu_usec += flush_usec
	_pending_turn_commit_frame_max_usec = maxi(_pending_turn_commit_frame_max_usec, flush_usec)
	_pending_turn_block_frame_max_usec = maxi(_pending_turn_block_frame_max_usec, flush_usec)
	_finalize_pending_turn_result_commit(flush_usec)


func _finalize_pending_turn_result_commit(slice_usec: int) -> void:
	if not _pending_turn_result_items.is_empty() or not _pending_turn_result_commit_active:
		return
	_pending_turn_result_commit_active = false
	_last_turn_commit_ms = float(_pending_turn_commit_cpu_usec) / 1000.0
	_last_turn_commit_frame_max_ms = float(_pending_turn_commit_frame_max_usec) / 1000.0
	_last_turn_block_ms = float(_pending_turn_block_frame_max_usec) / 1000.0
	_last_turn_completed_msec = Time.get_ticks_msec()
	_turn_completion_serial += 1
	if _performance_tracker != null and slice_usec > 0:
		_performance_tracker.call("record_usec", "Симуляция · применение результата", slice_usec)


func _finish_turn_result_side_effects() -> void:
	if not _battle_queue.is_empty() and is_instance_valid(_battle_overlay) and not _battle_overlay.visible:
		# Battle reports are non-blocking notifications. Keep the world clock
		# running while the result is visible; only the explicit pause control may
		# stop simulation time.
		_show_next_battle()
		_request_deferred_world_save(500)
	if is_instance_valid(_map):
		if _map.has_method("set_live_world_turn_commit_active"):
			_map.call("set_live_world_turn_commit_active", false)
		if _map.has_method("notify_live_world_state_changed"):
			_map.call("notify_live_world_state_changed")
		elif _map.has_method("notify_live_world_ownership_changed"):
			_map.call("notify_live_world_ownership_changed")
		else:
			_map.queue_redraw()
	_play_movement_footstep_if_needed()
	if _pending_turn_result_refresh_ui:
		_refresh_ui()


func _try_play_live_world_event_audio(message: String, category: String, cell: Vector2i, kingdom_ids: Array) -> void:
	if _event_audio_count_this_turn >= 3:
		return
	var audio_manager := get_node_or_null("/root/AudioManager")
	if not is_instance_valid(audio_manager):
		return
	var audible_cell := cell
	if not WorldGeneratorScript.is_inside_world(audible_cell):
		for kingdom_id_value in kingdom_ids:
			audible_cell = _get_kingdom_anchor_cell(int(kingdom_id_value))
			if WorldGeneratorScript.is_inside_world(audible_cell):
				break
	if not _is_live_world_audio_cell_audible(audible_cell):
		return
	var text_value := message.to_lower()
	var routed := false
	if text_value.contains("войн") and (text_value.contains("объяв") or text_value.contains("начал") or text_value.contains("началась")):
		audio_manager.call("play", "war_horn", 0.85)
		audio_manager.call("play", "war_unsheathe", 0.75)
		routed = true
	elif text_value.contains("осад") and (text_value.contains("нач") or text_value.contains("начал") or text_value.contains("подош")):
		audio_manager.call("play", "siege_door", 0.8)
		audio_manager.call("play", "siege_creak", 0.55)
		audio_manager.call("play", "siege_clang", 0.8)
		audio_manager.call("play", "siege_wood_impact", 0.72)
		audio_manager.call("play_siege_crowd", 0.35)
		routed = true
	elif text_value.contains("осад"):
		audio_manager.call("play", "siege_wood_impact", 0.62)
		routed = true
	elif text_value.contains("штурм") or text_value.contains("сражение:") or text_value.contains("битва:"):
		audio_manager.call("play_map_battle", 0.85)
		audio_manager.call("play_battle_crowd", 0.45)
		routed = true
	elif text_value.contains("город") and (text_value.contains("захвачен") or text_value.contains("захватил") or text_value.contains("под контроль")):
		audio_manager.call("play", "city_capture_door", 0.95)
		audio_manager.call("play", "city_capture_impact", 1.0)
		audio_manager.call("play", "weapon_clang", 0.9)
		audio_manager.call("play_city_capture_crowd", 1.0)
		routed = true
	elif text_value.contains("заключили мир") or text_value.contains("перемирие") or text_value.contains("наступил мир"):
		audio_manager.call("play", "peace")
		routed = true
	elif text_value.contains("герой") and (text_value.contains("погиб") or text_value.contains("пал ") or text_value.contains("убит") or text_value.contains("умер")):
		audio_manager.call("play", "hero_death_bong")
		audio_manager.call("play", "hero_death_drop")
		routed = true
	elif category == "growth" and text_value.contains("выросло до уровня"):
		audio_manager.call("play", "city_growth")
		audio_manager.call("play", "book_flip")
		routed = true
	elif text_value.contains("завершено строительство") or text_value.contains("строительство завершено") or text_value.contains("здание построено") or text_value.contains("построено новое здание"):
		audio_manager.call("play", "new_building", 0.55)
		routed = true
	elif text_value.contains("герой") and (text_value.contains("достиг уровня") or text_value.contains("повысил уровень")):
		audio_manager.call("play", "hero_level")
		audio_manager.call("play", "ui_pluck", 0.8)
		routed = true
	elif text_value.contains("эпидем") or text_value.contains("чума"):
		audio_manager.call("play", "epidemic", 0.4)
		routed = true
	elif category == "economy":
		if text_value.contains("торгов") or text_value.contains("маршрут"):
			audio_manager.call("play", "economy_coin")
			audio_manager.call("play", "trade_coins", 0.8)
		else:
			audio_manager.call("play", "economy_coin", 0.8)
		routed = true
	elif category == "events" or category == "other":
		if text_value.contains("урож") or text_value.contains("изобил") or text_value.contains("помощ") or text_value.contains("торжеств") or text_value.contains("процвет") or text_value.contains("успеш"):
			audio_manager.call("play", "world_good", 0.7)
			routed = true
		elif text_value.contains("пожар") or text_value.contains("засух") or text_value.contains("болезн") or text_value.contains("набег") or text_value.contains("разруш") or text_value.contains("неурож") or text_value.contains("граб"):
			audio_manager.call("play", "world_bad", 0.7)
			if text_value.contains("разруш"):
				audio_manager.call("play", "siege_wood_impact", 0.7)
			routed = true
	if routed:
		_event_audio_count_this_turn += 1


func _is_live_world_audio_cell_audible(cell: Vector2i) -> bool:
	# Simulation results may be flushed while the Live World scene is exiting.
	# Do not query viewport visibility after this node or its map child left the tree.
	if not is_inside_tree() or not WorldGeneratorScript.is_inside_world(cell):
		return false
	if is_instance_valid(_map) and _map.is_inside_tree() and _map.has_method("is_live_world_audio_location_visible"):
		return bool(_map.call("is_live_world_audio_location_visible", cell))
	return WorldGeneratorScript.hex_distance(CampaignState.player_cell, cell) <= 3


func _capture_army_positions_for_audio() -> Dictionary:
	var positions: Dictionary = {}
	var player_armies_value: Variant = CampaignState.player_armies
	if player_armies_value is Array:
		for army_value in player_armies_value:
			if not army_value is Dictionary:
				continue
			var army: Dictionary = army_value
			var units_value: Variant = army.get("units", [])
			if not units_value is Array or (units_value as Array).is_empty():
				continue
			var cell := WorldGeneratorScript.array_to_cell(army.get("cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.is_inside_world(cell):
				positions["player:%s" % str(army.get("id", ""))] = cell
	var kingdoms := _get_live_world_kingdoms()
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var units_value: Variant = kingdom.get("army", [])
		if not units_value is Array or (units_value as Array).is_empty():
			continue
		var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.is_inside_world(army_cell):
			positions["kingdom:%d" % kingdom_index] = army_cell
	return positions


func _play_movement_footstep_if_needed() -> void:
	if _speed_multiplier > 1.0 or _army_positions_before_audio_turn.is_empty():
		_army_positions_before_audio_turn.clear()
		return
	var audio_manager := get_node_or_null("/root/AudioManager")
	if not is_instance_valid(audio_manager):
		_army_positions_before_audio_turn.clear()
		return
	var current_positions := _capture_army_positions_for_audio()
	for army_id in current_positions:
		if not _army_positions_before_audio_turn.has(army_id):
			continue
		var previous_cell: Vector2i = _army_positions_before_audio_turn[army_id]
		var current_cell: Vector2i = current_positions[army_id]
		if previous_cell == current_cell or not _is_live_world_audio_cell_audible(current_cell):
			continue
		audio_manager.call("play_army_footstep")
		break
	_army_positions_before_audio_turn.clear()


func _append_random_event_records(value: Variant) -> void:
	if not value is Array:
		return
	var added := 0
	for event_value in value:
		if not event_value is Dictionary or added >= 4:
			break
		_append_random_event_record(event_value)
		added += 1


func _append_random_event_record(event_value: Variant) -> void:
	if not event_value is Dictionary:
		return
	var event_record: Dictionary = event_value
	var message := str(event_record.get("message", "")).strip_edges()
	if message.is_empty():
		return
	var event_cell := WorldGeneratorScript.array_to_cell(event_record.get("cell", []), Vector2i(9999, 9999))
	var kingdom_ids_value: Variant = event_record.get("kingdom_ids", [])
	var kingdom_ids: Array = kingdom_ids_value if kingdom_ids_value is Array else []
	_append_event_with_metadata("Ход %d · %s" % [CampaignState.turn_number, message], "events", event_cell, kingdom_ids)
	if not _event_records.is_empty():
		var saved_record: Dictionary = _event_records[_event_records.size() - 1]
		for metadata_key in ["event_id", "event_name", "remaining_turns", "city_id", "source"]:
			if event_record.has(metadata_key):
				saved_record[metadata_key] = event_record[metadata_key]
		_event_records[_event_records.size() - 1] = saved_record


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
	_try_play_live_world_event_audio(message, category, cell, safe_kingdom_ids)
	_notify_live_world_event(message, category, cell, safe_kingdom_ids)
	_trim_event_history()
	if not _event_feed_expanded:
		_event_unread_count = mini(999, _event_unread_count + 1)
		if is_instance_valid(_event_toolbar_button):
			_event_toolbar_button.text = "СОБЫТИЯ %d" % mini(_event_unread_count, 99)
	_event_log_dirty = true
	_ui_refresh_pending = true
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "UI · журнал событий", Time.get_ticks_usec() - log_started_usec)


func _notify_live_world_event(message: String, category: String, cell: Vector2i, kingdom_ids: Array) -> void:
	if not is_instance_valid(_toast_manager):
		return
	var observer_id := LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	var event_kingdom_ids: Array[int] = []
	for kingdom_id_value in kingdom_ids:
		var kingdom_id := int(kingdom_id_value)
		if kingdom_id >= 0 and not event_kingdom_ids.has(kingdom_id):
			event_kingdom_ids.append(kingdom_id)
	var observer_is_defender := _is_live_world_observer_battle_defender(message)
	var observer_is_attack_target := _is_live_world_observer_attack_target(message)
	var context := _resolve_live_world_notification_context(message, event_kingdom_ids, cell)
	var resolved_ids_value: Variant = context.get("kingdom_ids", event_kingdom_ids)
	if resolved_ids_value is Array:
		event_kingdom_ids.clear()
		for kingdom_id_value in resolved_ids_value:
			var kingdom_id := int(kingdom_id_value)
			if kingdom_id >= 0 and not event_kingdom_ids.has(kingdom_id):
				event_kingdom_ids.append(kingdom_id)
	var resolved_cell_value: Variant = context.get("cell", cell)
	var resolved_cell: Vector2i = resolved_cell_value if resolved_cell_value is Vector2i else cell
	var priority := LiveWorldNotificationCatalogScript.resolve_priority(message, category, event_kingdom_ids, observer_id, observer_is_defender, observer_is_attack_target)
	if not LiveWorldNotificationCatalogScript.is_priority_enabled(_notification_settings, priority):
		return
	var target_kind := LiveWorldNotificationCatalogScript.infer_target_kind(message, priority)
	var safe_cell: Array = []
	if WorldGeneratorScript.is_inside_world(resolved_cell):
		safe_cell = [resolved_cell.x, resolved_cell.y]
	_event_notification_serial += 1
	var notification := {
		"event_serial": _event_notification_serial,
		"turn": CampaignState.turn_number,
		"message": message,
		"category": category,
		"priority": priority,
		"target_kind": target_kind,
		"cell": safe_cell,
		"kingdom_ids": event_kingdom_ids.duplicate(),
		"dedupe_key": LiveWorldNotificationCatalogScript.make_dedupe_key(message, category, target_kind),
	}
	_toast_manager.notify_event(notification)


func _is_live_world_observer_battle_defender(message: String) -> bool:
	var lower_message := message.to_lower()
	var battle_start := lower_message.find("сражение:")
	if battle_start < 0:
		return false
	var observer_name := str(_observer_kingdom.get("name", "")).strip_edges().to_lower()
	if observer_name.is_empty():
		return false
	var result_position := lower_message.find("победил", battle_start)
	if result_position < 0:
		result_position = lower_message.find("не смог победить", battle_start)
	var observer_position := lower_message.find(observer_name, battle_start)
	return result_position >= 0 and observer_position > result_position


func _is_live_world_observer_attack_target(message: String) -> bool:
	var lower_message := message.to_lower()
	var observer_name := str(_observer_kingdom.get("name", "")).strip_edges().to_lower()
	if observer_name.is_empty():
		return false
	var observer_position := lower_message.find(observer_name)
	if observer_position < 0:
		return false
	if lower_message.contains("был атакован") or lower_message.contains("подвергся нападению"):
		return true
	var attack_position := -1
	for attack_token in ["атак", "напал", "напад", "вторг", "захватил"]:
		var token_position := lower_message.find(attack_token)
		if token_position >= 0 and (attack_position < 0 or token_position < attack_position):
			attack_position = token_position
	return attack_position >= 0 and observer_position > attack_position


func _resolve_live_world_notification_context(message: String, raw_kingdom_ids: Array, fallback_cell: Vector2i) -> Dictionary:
	var resolved_ids: Array[int] = []
	for kingdom_id_value in raw_kingdom_ids:
		var kingdom_id := int(kingdom_id_value)
		if kingdom_id >= 0 and kingdom_id <= LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID and not resolved_ids.has(kingdom_id):
			resolved_ids.append(kingdom_id)
	var resolved_cell := fallback_cell
	var lower_message := message.to_lower()
	var campaign_kingdoms: Array[Dictionary] = CampaignState.kingdoms
	var needs_named_target := (
		lower_message.contains("герой") or lower_message.contains("город") or
		lower_message.contains("осад") or lower_message.contains("поселен") or
		lower_message.contains("столиц")
	)
	if needs_named_target:
		var total_kingdoms := campaign_kingdoms.size() + 1
		for kingdom_index in range(total_kingdoms):
			var kingdom: Dictionary = {}
			if kingdom_index == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID:
				kingdom = _observer_kingdom
			elif kingdom_index >= 0 and kingdom_index < campaign_kingdoms.size():
				kingdom = campaign_kingdoms[kingdom_index]
			var kingdom_id := int(kingdom.get("id", kingdom_index))
			var cities_value: Variant = kingdom.get("cities", [])
			if cities_value is Array:
				for city_value in cities_value:
					if not city_value is Dictionary:
						continue
					var city: Dictionary = city_value
					var city_name := str(city.get("name", "")).strip_edges().to_lower()
					if city_name.is_empty() or not lower_message.contains(city_name):
						continue
					if not resolved_ids.has(kingdom_id):
						resolved_ids.append(kingdom_id)
					if not WorldGeneratorScript.is_inside_world(resolved_cell):
						resolved_cell = WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
			var hero_value: Variant = kingdom.get("hero", {})
			if hero_value is Dictionary:
				var hero_name := str(hero_value.get("name", "")).strip_edges().to_lower()
				if not hero_name.is_empty() and lower_message.contains("герой") and lower_message.contains(hero_name):
					if not resolved_ids.has(kingdom_id):
						resolved_ids.append(kingdom_id)
					if not WorldGeneratorScript.is_inside_world(resolved_cell):
						resolved_cell = WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
						if not WorldGeneratorScript.is_inside_world(resolved_cell):
							resolved_cell = _get_live_world_kingdom_map_anchor_cell(kingdom_id, kingdom)
	if not WorldGeneratorScript.is_inside_world(resolved_cell):
		for kingdom_id in resolved_ids:
			var kingdom: Dictionary = {}
			if kingdom_id == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID:
				kingdom = _observer_kingdom
			elif kingdom_id >= 0 and kingdom_id < campaign_kingdoms.size():
				kingdom = campaign_kingdoms[kingdom_id]
			if kingdom.is_empty():
				continue
			resolved_cell = _get_live_world_kingdom_map_anchor_cell(kingdom_id, kingdom)
			if WorldGeneratorScript.is_inside_world(resolved_cell):
				break
	return {"cell": resolved_cell, "kingdom_ids": resolved_ids}


func _on_live_world_notification_settings_changed(settings: Dictionary) -> void:
	_notification_settings = LiveWorldNotificationCatalogScript.normalize_settings(settings)
	_request_deferred_world_save(500)


func _on_live_world_notification_activated(notification: Dictionary) -> void:
	if notification.is_empty():
		return
	var cell := Vector2i(9999, 9999)
	var cell_value: Variant = notification.get("cell", [])
	if cell_value is Array and (cell_value as Array).size() >= 2:
		cell = WorldGeneratorScript.array_to_cell(cell_value, Vector2i(9999, 9999))
	var kingdom_id := -1
	var ids_value: Variant = notification.get("kingdom_ids", [])
	if ids_value is Array and not (ids_value as Array).is_empty():
		kingdom_id = int((ids_value as Array)[0])
	var target_kind := str(notification.get("target_kind", "auto"))
	if not WorldGeneratorScript.is_inside_world(cell) and kingdom_id >= 0 and target_kind in ["kingdom", "auto"]:
		cell = _get_kingdom_anchor_cell(kingdom_id)
	if not WorldGeneratorScript.is_inside_world(cell):
		match target_kind:
			"settlement":
				_show_navigation_message("Город из уведомления больше не существует.")
			"army":
				_show_navigation_message("Армия из уведомления больше недоступна.")
			"kingdom":
				if kingdom_id >= 0 and not _get_live_world_kingdom(kingdom_id).is_empty():
					_show_kingdom_detail(kingdom_id)
				else:
					_show_navigation_message("Держава из уведомления больше недоступна.")
			_:
				_show_navigation_message("Место события больше недоступно.")
		return
	if target_kind == "settlement":
		var settlement_entity: Dictionary = _map.call("get_live_world_entity_at_cell", cell) if is_instance_valid(_map) and _map.has_method("get_live_world_entity_at_cell") else {}
		if str(settlement_entity.get("kind", "")) != "settlement":
			_show_navigation_message("Город из уведомления больше не существует.")
			return
	if not is_instance_valid(_map):
		_show_navigation_message("Карта мира больше недоступна.")
		return
	_navigate_to_cell(cell, "Событие мира")
	var open_after_flight := get_tree().create_timer(LiveWorldNavigationCatalogScript.CAMERA_FLIGHT_SECONDS + 0.04)
	open_after_flight.timeout.connect(Callable(self, "_open_live_world_notification_card").bind(notification, cell, kingdom_id, target_kind))


func _open_live_world_notification_card(notification: Dictionary, cell: Vector2i, kingdom_id: int, target_kind: String) -> void:
	if not is_instance_valid(_map) or not _map.has_method("get_live_world_entity_at_cell"):
		_show_navigation_message("Объект события больше недоступен.")
		return
	if target_kind == "kingdom":
		if kingdom_id >= 0 and not _get_live_world_kingdom(kingdom_id).is_empty():
			_show_kingdom_detail(kingdom_id)
		else:
			_show_navigation_message("Держава из уведомления больше недоступна.")
		return
	var entity_value: Variant = _map.call("get_live_world_entity_at_cell", cell)
	if not entity_value is Dictionary or entity_value.is_empty():
		_show_navigation_message("Объект события больше недоступен.")
		return
	var entity: Dictionary = entity_value
	var entity_kind := str(entity.get("kind", ""))
	if target_kind == "settlement" and entity_kind != "settlement":
		_show_navigation_message("Город из уведомления больше не существует.")
		return
	if target_kind == "army" and entity_kind != "army":
		_show_navigation_message("Армия из уведомления больше недоступна.")
		return
	match entity_kind:
		"settlement":
			var city: Dictionary = entity.get("city", {}).duplicate(true)
			city["is_capital"] = LiveWorldMapVisualCatalogScript.is_capital_city(city, int(entity.get("city_index", -1)), int(entity.get("owner_id", -1)) == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID, CampaignState.player_capital_cell)
			_show_settlement_detail(city, int(entity.get("owner_id", -1)), cell)
		"army":
			if target_kind == "kingdom" and kingdom_id >= 0:
				_show_kingdom_detail(kingdom_id)
			else:
				_show_army_detail(entity.get("units", []), int(entity.get("owner_id", -1)), cell)
		"location":
			_show_location_detail(entity.get("location", {}), int(entity.get("owner_id", -1)), cell)
		"territory":
			_show_territory_detail(int(entity.get("owner_id", -1)), cell)
		_:
			if kingdom_id >= 0:
				_show_kingdom_detail(kingdom_id)
			else:
				_show_navigation_message("Подробности события больше недоступны.")


func _trim_event_history() -> void:
	while _event_history.size() > MAX_EVENT_LINES:
		_event_history.pop_front()
	while _event_records.size() > MAX_EVENT_LINES:
		_event_records.pop_front()


func _classify_event_category(message: String) -> String:
	var text_value := message.to_lower()
	if text_value.contains("герой") and text_value.contains("достиг"):
		return "growth"
	if text_value.contains("герой") or text_value.contains("полководец") or text_value.contains("плен") or text_value.contains("выкуп"):
		return "war"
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


func _record_kingdom_history_point() -> void:
	var kingdoms := _get_live_world_kingdoms()
	var populations: Array[int] = []
	var city_counts: Array[int] = []
	for kingdom in kingdoms:
		var stats := _get_live_world_kingdom_stats(kingdom)
		populations.append(int(stats.get("population", 0)))
		city_counts.append(int(stats.get("cities", 0)))
	_append_kingdom_history_point({"turn": CampaignState.turn_number, "population": populations, "cities": city_counts})


func _append_kingdom_history_point(point: Dictionary) -> void:
	var normalized := {
		"turn": int(point.get("turn", CampaignState.turn_number)),
		"population": point.get("population", []),
		"cities": point.get("cities", []),
	}
	if not _kingdom_history.is_empty() and int(_kingdom_history[_kingdom_history.size() - 1].get("turn", -1)) == int(normalized["turn"]):
		_kingdom_history[_kingdom_history.size() - 1] = normalized
	else:
		_kingdom_history.append(normalized)
	while _kingdom_history.size() > MAX_KINGDOM_HISTORY_POINTS:
		_kingdom_history.pop_front()


func _is_battle_near_music_radius(battle: Dictionary) -> bool:
	if battle.has("near_player"):
		return bool(battle.get("near_player", false))
	var observer_id := CampaignState.kingdoms.size()
	var observer_cell := _get_kingdom_anchor_cell(observer_id)
	var battle_cell := _get_battle_event_cell(battle)
	if not WorldGeneratorScript.is_inside_world(observer_cell) or not WorldGeneratorScript.is_inside_world(battle_cell):
		return false
	return WorldGeneratorScript.hex_distance(observer_cell, battle_cell) <= MUSIC_NEARBY_RADIUS_HEXES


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
	return _get_live_world_kingdom_map_anchor_cell(kingdom_id, kingdom)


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
	_toggle_live_world_panel("events")


func _toggle_live_world_panel(panel_name: String) -> void:
	var next_panel := "" if _expanded_live_world_panel == panel_name else panel_name
	_set_live_world_panel_visuals(next_panel)
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("play_ui", "ui_maximize" if not next_panel.is_empty() else "ui_minimize")
	if next_panel == "events":
		_event_unread_count = 0
		_event_log_dirty = true
		_refresh_event_feed_ui()


func _set_live_world_panel_visuals(panel_name: String) -> void:
	_expanded_live_world_panel = panel_name if panel_name in ["events", "navigation", "legend"] else ""
	_event_feed_expanded = _expanded_live_world_panel == "events"
	if is_instance_valid(_event_panel):
		_event_panel.visible = _event_feed_expanded
	if is_instance_valid(_event_filter_row):
		_event_filter_row.visible = _event_feed_expanded
	if is_instance_valid(_event_scroll):
		_event_scroll.visible = _event_feed_expanded
	if is_instance_valid(_event_feed_toggle_button):
		_event_feed_toggle_button.text = "СВЕРНУТЬ"
	if is_instance_valid(_event_toolbar_button):
		_event_toolbar_button.text = "СОБЫТИЯ"
	if is_instance_valid(_navigation_panel):
		_navigation_panel.visible = _expanded_live_world_panel == "navigation"
	if is_instance_valid(_navigation_restore_button):
		_navigation_restore_button.visible = false
	if is_instance_valid(_map) and _map.has_method("set_live_world_legend_visible"):
		_map.call("set_live_world_legend_visible", _expanded_live_world_panel == "legend")
	if is_instance_valid(_event_toolbar_button):
		_event_toolbar_button.button_pressed = _event_feed_expanded
		_event_toolbar_button.modulate = Color("#f1cb82") if _event_feed_expanded else Color.WHITE
	if is_instance_valid(_navigation_toolbar_button):
		_navigation_toolbar_button.button_pressed = _expanded_live_world_panel == "navigation"
		_navigation_toolbar_button.modulate = Color("#f1cb82") if _expanded_live_world_panel == "navigation" else Color.WHITE
	if is_instance_valid(_legend_toolbar_button):
		_legend_toolbar_button.button_pressed = _expanded_live_world_panel == "legend"
		_legend_toolbar_button.modulate = Color("#f1cb82") if _expanded_live_world_panel == "legend" else Color.WHITE
	if not _expanded_live_world_panel.is_empty():
		_collapse_live_world_performance_panel()


func _collapse_live_world_performance_panel() -> void:
	if not is_inside_tree():
		return
	var overlay := get_tree().get_first_node_in_group("live_world_performance_overlay")
	if is_instance_valid(overlay) and overlay.has_method("collapse_for_other_panel"):
		overlay.call("collapse_for_other_panel")


func on_live_world_performance_panel_opened() -> void:
	_set_live_world_panel_visuals("")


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
		if is_instance_valid(_event_toolbar_button):
			_event_toolbar_button.text = "СОБЫТИЯ %d" % mini(_event_unread_count, 99) if _event_unread_count > 0 else "СОБЫТИЯ"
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
			"events": category_color = Color("#d99bd0")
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
	if is_instance_valid(_event_toolbar_button):
		_event_toolbar_button.text = "СОБЫТИЯ"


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
	_live_world_safe_area = SafeAreaContainerScript.new()
	_live_world_safe_area.name = "LiveWorldSafeArea"
	canvas.add_child(_live_world_safe_area)
	var root := _live_world_safe_area.get_content_root()
	root.name = "LiveWorldControls"
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	_live_world_ui_root = root
	_toast_manager = ToastManagerScript.new()
	_toast_manager.name = "LiveWorldToastManager"
	root.add_child(_toast_manager)
	var notification_callback := Callable(self, "_on_live_world_notification_activated")
	if not _toast_manager.notification_activated.is_connected(notification_callback):
		_toast_manager.notification_activated.connect(notification_callback)
	var settings_callback := Callable(self, "_on_live_world_notification_settings_changed")
	if not _toast_manager.notification_settings_changed.is_connected(settings_callback):
		_toast_manager.notification_settings_changed.connect(settings_callback)
	_toast_manager.configure_notifications(_notification_settings)
	var top_panel := _make_panel("LiveWorldStatusPanel")
	top_panel.anchor_left = 0.02
	top_panel.anchor_top = 0.012
	top_panel.anchor_right = 0.98
	top_panel.anchor_bottom = 0.12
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
	_layers_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(9))
	_event_toolbar_button = _make_button("СОБЫТИЯ", Callable(self, "_toggle_live_world_panel").bind("events"))
	_event_toolbar_button.name = "LiveWorldEventFeedToggle"
	_event_toolbar_button.custom_minimum_size = Vector2(UiMetrics.dp(72.0), UiThemeScript.touch_target(38.0))
	_event_toolbar_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
	_event_toolbar_button.tooltip_text = "Лента событий"
	_navigation_toolbar_button = _make_button("НАВИГАЦИЯ", Callable(self, "_toggle_live_world_panel").bind("navigation"))
	_navigation_toolbar_button.name = "LiveWorldNavigationToggle"
	_navigation_toolbar_button.custom_minimum_size = Vector2(UiMetrics.dp(82.0), UiThemeScript.touch_target(38.0))
	_navigation_toolbar_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
	_navigation_toolbar_button.tooltip_text = "Навигация"
	_legend_toolbar_button = _make_button("ЛЕГЕНДА", Callable(self, "_toggle_live_world_panel").bind("legend"))
	_legend_toolbar_button.name = "LiveWorldLegendToggle"
	_legend_toolbar_button.custom_minimum_size = Vector2(UiMetrics.dp(70.0), UiThemeScript.touch_target(38.0))
	_legend_toolbar_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
	_legend_toolbar_button.tooltip_text = "Легенда карты"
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
		action_row.add_child(_event_toolbar_button)
		action_row.add_child(_navigation_toolbar_button)
		action_row.add_child(_legend_toolbar_button)
		action_row.add_child(_kingdoms_button)
		action_row.add_child(_layers_button)
	else:
		var top_row := HBoxContainer.new()
		top_row.alignment = BoxContainer.ALIGNMENT_CENTER
		top_row.add_theme_constant_override("separation", int(UiMetrics.dp(12.0)))
		top_margin.add_child(top_row)
		top_row.add_child(title)
		top_row.add_child(_event_toolbar_button)
		top_row.add_child(_navigation_toolbar_button)
		top_row.add_child(_legend_toolbar_button)
		top_row.add_child(_kingdoms_button)
		top_row.add_child(_layers_button)
		top_row.add_child(_status_label)

	_event_panel = _make_panel("LiveWorldEventPanel")
	_event_panel.add_to_group("ember_live_world_event_panel")
	if portrait:
		_event_panel.anchor_left = 0.04
		_event_panel.anchor_top = 0.16
		_event_panel.anchor_right = 0.96
		_event_panel.anchor_bottom = 0.78
	else:
		_event_panel.anchor_left = 0.02
		_event_panel.anchor_top = 0.16
		_event_panel.anchor_right = 0.40
		_event_panel.anchor_bottom = 0.82
	_event_panel.visible = false
	root.add_child(_event_panel)
	_event_panel_top_anchor = _event_panel.anchor_top
	_event_panel_expanded_bottom_anchor = _event_panel.anchor_bottom
	_event_panel_collapsed_bottom_anchor = _event_panel.anchor_bottom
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
		{"id": "events", "title": "СОБЫТИЯ"},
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
		var portrait_zoom_out := _make_button("ДАЛЬШЕ", _zoom_out)
		portrait_zoom_out.custom_minimum_size.x = UiMetrics.dp(62.0)
		portrait_zoom_out.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
		portrait_zoom_out.tooltip_text = "Отдалить карту"
		bottom_controls.add_child(portrait_zoom_out)
		var portrait_zoom_in := _make_button("БЛИЖЕ", _zoom_in)
		portrait_zoom_in.custom_minimum_size.x = UiMetrics.dp(62.0)
		portrait_zoom_in.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
		portrait_zoom_in.tooltip_text = "Приблизить карту"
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
		var zoom_out := _make_button("ДАЛЬШЕ", _zoom_out)
		zoom_out.custom_minimum_size.x = UiMetrics.dp(62.0)
		zoom_out.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
		zoom_out.tooltip_text = "Отдалить карту"
		controls.add_child(zoom_out)
		var zoom_in := _make_button("БЛИЖЕ", _zoom_in)
		zoom_in.custom_minimum_size.x = UiMetrics.dp(62.0)
		zoom_in.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
		zoom_in.tooltip_text = "Приблизить карту"
		controls.add_child(zoom_in)
		controls.add_child(_make_button("ОБЗОР", _overview_map))
		controls.add_child(_make_button("НАЗАД", _exit_to_campaign))
		_save_button = _make_button("СОХРАНИТЬ", _save_now)
		_save_button.custom_minimum_size.x = UiMetrics.dp(90.0)
		controls.add_child(_save_button)

	_create_battle_overlay(root, portrait)
	_create_live_world_info_overlay(root, portrait)
	_create_navigation_panel(root, portrait)
	_create_bookmark_editor(root, portrait)
	if is_instance_valid(_toast_manager):
		root.move_child(_toast_manager, root.get_child_count() - 1)
	_refresh_navigation_bookmarks()
	_update_save_status_label()
	_set_live_world_panel_visuals("")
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


func _enqueue_battle_report(battle: Dictionary) -> void:
	_battle_queue.append(battle)
	while _battle_queue.size() > MAX_PENDING_BATTLE_REPORTS:
		# The event feed already retains the event text. Drop the oldest queued
		# tactical report so unattended Live World sessions cannot grow forever.
		_battle_queue.pop_front()


func _show_next_battle() -> void:
	if _battle_queue.is_empty() or not is_instance_valid(_battle_overlay):
		return
	_active_battle = _battle_queue.pop_front()
	var battle: Dictionary = _active_battle
	var battle_type := str(battle.get("battle_type", "field"))
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		var total_forces := int(battle.get("attacker_before", 0)) + int(battle.get("defender_before", 0))
		var near_player := _is_battle_near_music_radius(battle)
		audio_manager.call("notify_music_battle_event", battle_type == "siege", total_forces >= 8, near_player)
		audio_manager.call("set_music_siege_active", battle_type == "siege" and near_player)
		if battle_type == "siege" and _is_live_world_audio_cell_audible(_get_battle_event_cell(battle)):
			audio_manager.call("play", "siege_wood_impact", 0.82)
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
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_battle_active", true)
	# Opening a tactical replay is an explicit view change. Preserve the user's
	# existing pause choice rather than forcing a pause or an automatic resume.
	_resume_after_battle = _simulation_running and not _background_pause_latched
	if is_instance_valid(_map):
		_map.visible = false
	if is_instance_valid(_live_world_canvas):
		_live_world_canvas.visible = false
	_battle_visual_scene = CombatTestScene.instantiate() as Node3D
	if not is_instance_valid(_battle_visual_scene):
		AppSession.live_world_battle_preview.clear()
		_simulation_running = _resume_after_battle and not _background_pause_latched
		if is_instance_valid(_map):
			_map.visible = true
		if is_instance_valid(_live_world_canvas):
			_live_world_canvas.visible = true
		return
	_battle_visual_scene.name = "LiveWorldTacticalBattle"
	add_child(_battle_visual_scene)


func on_live_world_tactical_battle_finished(result: Dictionary) -> void:
	_last_visual_battle_result = result.duplicate(true)
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_battle_active", false)
	if is_instance_valid(_battle_visual_scene):
		_battle_visual_scene.queue_free()
	_battle_visual_scene = null
	AppSession.live_world_battle_preview.clear()
	_simulation_running = _resume_after_battle and not _background_pause_latched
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
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_battle_active", false)
		audio_manager.call("set_music_siege_active", false)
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


func _get_live_world_kingdom_owned_capital_cell(kingdom_id: int, kingdom: Dictionary) -> Vector2i:
	var player_owned := kingdom_id == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	var cities_value: Variant = CampaignState.cities if player_owned else kingdom.get("cities", [])
	if not cities_value is Array:
		return Vector2i(9999, 9999)
	var cities: Array = cities_value
	for city_index in range(cities.size()):
		var city_value: Variant = cities[city_index]
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		if not LiveWorldMapVisualCatalogScript.is_capital_city(city, city_index, player_owned, CampaignState.player_capital_cell):
			continue
		var city_cell_value: Variant = city.get("cell", [])
		var city_cell: Vector2i = city_cell_value if city_cell_value is Vector2i else WorldGeneratorScript.array_to_cell(city_cell_value, Vector2i(9999, 9999))
		if WorldGeneratorScript.is_inside_world(city_cell):
			return city_cell
	return Vector2i(9999, 9999)


func _get_live_world_kingdom_map_anchor_cell(kingdom_id: int, kingdom: Dictionary) -> Vector2i:
	var owned_capital_cell := _get_live_world_kingdom_owned_capital_cell(kingdom_id, kingdom)
	if WorldGeneratorScript.is_inside_world(owned_capital_cell):
		return owned_capital_cell
	var player_owned := kingdom_id == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	var cities_value: Variant = CampaignState.cities if player_owned else kingdom.get("cities", [])
	if cities_value is Array:
		for city_value in cities_value:
			if not city_value is Dictionary:
				continue
			var city_cell_value: Variant = city_value.get("cell", [])
			var city_cell: Vector2i = city_cell_value if city_cell_value is Vector2i else WorldGeneratorScript.array_to_cell(city_cell_value, Vector2i(9999, 9999))
			if WorldGeneratorScript.is_inside_world(city_cell):
				return city_cell
	var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
	return army_cell if WorldGeneratorScript.is_inside_world(army_cell) else Vector2i(9999, 9999)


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
	var anchor_cell := _get_live_world_kingdom_map_anchor_cell(kingdom_id, kingdom)
	if WorldGeneratorScript.is_inside_world(anchor_cell) and is_instance_valid(_map):
		_map.call("center_live_world_on_cell", anchor_cell, 0.30)
	_show_kingdom_detail(kingdom_id)


func _open_kingdoms_overview() -> void:
	if not is_instance_valid(_info_overlay):
		return
	_set_live_world_panel_visuals("")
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
		var capital_name := str(kingdom.get("capital_name", "неизвестна"))
		var owns_capital := WorldGeneratorScript.is_inside_world(_get_live_world_kingdom_owned_capital_cell(kingdom_id, kingdom))
		var capital := ("столица: " if owns_capital else "столица утрачена: ") + capital_name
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


func _build_live_world_hero_card(kingdom: Dictionary, kingdoms: Array[Dictionary]) -> String:
	var hero_value: Variant = kingdom.get("hero", {})
	if not hero_value is Dictionary or (hero_value as Dictionary).is_empty():
		return "У державы нет назначенного героя."
	var hero: Dictionary = hero_value
	var progression := LiveWorldHeroProgressionCatalogScript.get_progression(hero)
	var level := clampi(int(progression.get("level", 1)), 1, LiveWorldHeroProgressionCatalogScript.MAX_HERO_LEVEL)
	var experience := maxi(0, int(progression.get("experience", 0)))
	var status := str(progression.get("status", "active"))
	var lines: Array[String] = []
	lines.append("%s · %s" % [str(hero.get("name", "Полководец")), str(hero.get("title", "Герой державы"))])
	if level >= LiveWorldHeroProgressionCatalogScript.MAX_HERO_LEVEL:
		lines.append("Уровень %d/10 · максимальный уровень" % level)
	else:
		var threshold := LiveWorldHeroProgressionCatalogScript.get_next_level_threshold(level)
		var remaining := LiveWorldHeroProgressionCatalogScript.get_experience_remaining(hero)
		lines.append("Уровень %d/10 · опыт %d/%d · до следующего уровня %d" % [level, experience, threshold, remaining])
	var location_type := str(progression.get("location_type", "army"))
	var location_name := str(progression.get("location_name", "Не определено"))
	if status == "captured":
		var captor_id := int(progression.get("captor_kingdom_id", -1))
		var captor_name := "неизвестной державы"
		if captor_id >= 0 and captor_id < kingdoms.size():
			captor_name = str(kingdoms[captor_id].get("name", captor_name))
		lines.append("Состояние: в плену у державы «%s» · выкуп %d золота" % [captor_name, int(progression.get("ransom_cost", 0))])
	elif status == "dead":
		lines.append("Состояние: погиб · запись героя сохранена в летописи")
	else:
		lines.append("Расположение: %s (%s)" % [location_name, "армия" if location_type == "army" else "город"])
	lines.append("НАВЫКИ")
	for skill_id in LiveWorldHeroProgressionCatalogScript.SKILL_IDS:
		var rank := LiveWorldHeroProgressionCatalogScript.get_skill_rank(hero, skill_id)
		lines.append("%s · %d/5 — %s" % [LiveWorldHeroProgressionCatalogScript.get_skill_name(skill_id), rank, LiveWorldHeroProgressionCatalogScript.get_skill_effect(skill_id)])
	lines.append("ПОСЛЕДНИЕ ПОДВИГИ")
	var feats_value: Variant = progression.get("feats", [])
	var feats: Array = feats_value if feats_value is Array else []
	if feats.is_empty():
		lines.append("Подвигов пока нет.")
	else:
		for feat_value in feats:
			lines.append("• " + str(feat_value))
	return "\n".join(lines)


func get_live_world_hero_card_text(kingdom: Dictionary, kingdoms: Array[Dictionary]) -> String:
	return _build_live_world_hero_card(kingdom, kingdoms)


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
	var capital_name := str(kingdom.get("capital_name", "Неизвестна"))
	if not WorldGeneratorScript.is_inside_world(_get_live_world_kingdom_owned_capital_cell(kingdom_id, kingdom)):
		capital_name += " (утрачена)"
	_info_summary_label.text = "%s · Правитель: %s\n%s · %s\nСтолица: %s · Ход: %d · Активных войн: %d" % [
		alive_text,
		str(kingdom.get("ruler", "Неизвестен")),
		str(people.get("name", "Народ не определён")), str(culture.get("name", "Культура не определена")),
		capital_name, CampaignState.turn_number, _count_kingdom_wars(kingdom_id),
	]
	_info_selected_cell = _get_live_world_kingdom_map_anchor_cell(kingdom_id, kingdom)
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
	_add_info_label("ГЕРОЙ ДЕРЖАВЫ", true)
	_add_info_label(_build_live_world_hero_card(kingdom, kingdoms))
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
			str(city.get("name", "Поселение")), " (столица)" if LiveWorldMapVisualCatalogScript.is_capital_city(city, city_index, kingdom_id == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID, CampaignState.player_capital_cell) else "",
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
	_add_info_label("ОБОРОНА И ОСАДА", true)
	var wall_level := CitySiegeCatalogScriptForLiveWorld.get_wall_level(city)
	_add_info_label("%s\nГарнизон: %d отрядов" % [CitySiegeCatalogScriptForLiveWorld.get_wall_description(wall_level), garrison.size()])
	var siege_value: Variant = city.get("siege_state", {})
	if siege_value is Dictionary and not siege_value.is_empty():
		var siege_state: Dictionary = CitySiegeCatalogScriptForLiveWorld.normalize_siege_state(siege_value)
		var siege_attacker_id := int(siege_state.get("attacker_id", -1))
		var siege_attacker_name := "Твоя армия" if siege_attacker_id == CitySiegeCatalogScriptForLiveWorld.PLAYER_ATTACKER_ID else _get_live_world_owner_name(siege_attacker_id)
		_add_info_label("ОСАЖДЁН ГОРОД\nОсаждающая держава: %s\nПрогресс: %d%% · этапов осады: %d\nГород теряет доход и провизию. Союзная армия рядом может снять осаду; при тяжёлом положении возможна дань или капитуляция." % [siege_attacker_name, roundi(float(siege_state.get("progress", 0.0))), int(siege_state.get("ticks", 0))])
	else:
		_add_info_label("Город не находится в осаде.")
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
	_add_info_label("Верность: %d / 100" % clampi(int(city.get("loyalty", RandomEventCatalogScript.DEFAULT_CITY_LOYALTY)), 0, 100))
	_add_info_label(str(city.get("last_event", "Нет недавних событий.")))
	_add_info_label("АКТИВНЫЕ СОБЫТИЯ", true)
	var active_events_value: Variant = city.get("active_random_events", [])
	var active_events: Array = active_events_value if active_events_value is Array else []
	var active_event_lines: Array[String] = []
	for active_event_value in active_events:
		if not active_event_value is Dictionary:
			continue
		var active_event: Dictionary = active_event_value
		var event_data := RandomEventCatalogScript.get_event(str(active_event.get("event_id", "")))
		if event_data.is_empty():
			continue
		active_event_lines.append("%s · осталось %d ход(а/ов)" % [
			str(event_data.get("name", "Событие")),
			clampi(int(active_event.get("remaining_turns", 0)), 0, RandomEventCatalogScript.MAX_EVENT_DURATION),
		])
	_add_info_label("\n".join(active_event_lines) if not active_event_lines.is_empty() else "Нет активных событий.")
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


func _create_navigation_panel(root: Control, portrait: bool) -> void:
	_navigation_panel = _make_panel("LiveWorldQuickNavigationPanel")
	_navigation_panel.name = "LiveWorldQuickNavigationPanel"
	_navigation_panel.add_to_group("ember_live_world_navigation_panel")
	_navigation_panel.anchor_left = 0.04 if portrait else 0.62
	_navigation_panel.anchor_top = 0.16
	_navigation_panel.anchor_right = 0.96 if portrait else 0.98
	_navigation_panel.anchor_bottom = 0.78 if portrait else 0.82
	_navigation_panel.visible = false
	_navigation_panel.offset_left = UiMetrics.dp(0.0)
	_navigation_panel.offset_right = 0.0
	_navigation_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_navigation_panel)
	var margin := _make_margin(_navigation_panel, 5.0)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
	margin.add_child(layout)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
	layout.add_child(header)
	var title := Label.new()
	title.text = "НАВИГАЦИЯ"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", UiThemeScript.font_size(9))
	title.add_theme_color_override("font_color", Color("#e8c98a"))
	header.add_child(title)
	var collapse := _make_button("СВЕРНУТЬ", _collapse_navigation_panel)
	collapse.custom_minimum_size = Vector2(UiMetrics.dp(82.0), UiThemeScript.touch_target(38.0))
	collapse.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
	header.add_child(collapse)
	var quick_grid := GridContainer.new()
	quick_grid.columns = 2
	quick_grid.add_theme_constant_override("h_separation", int(UiMetrics.dp(4.0)))
	quick_grid.add_theme_constant_override("v_separation", int(UiMetrics.dp(4.0)))
	layout.add_child(quick_grid)
	var quick_definitions := [
		{"id": "capital", "title": "СТОЛИЦА"},
		{"id": "front", "title": "ФРОНТ"},
		{"id": "heroes", "title": "ГЕРОИ"},
		{"id": "events", "title": "СОБЫТИЯ"},
	]
	for definition in quick_definitions:
		var action_id := str(definition.get("id", ""))
		var button := _make_button(str(definition.get("title", action_id)), Callable(self, "_navigate_quick_target").bind(action_id))
		button.custom_minimum_size.y = UiThemeScript.touch_target(42.0)
		button.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.name = "Navigate" + action_id.capitalize()
		quick_grid.add_child(button)
		_navigation_quick_buttons[action_id] = button
	_navigation_bookmark_toggle_button = _make_button("ЗАКЛАДКИ 0/8", _toggle_navigation_bookmarks)
	_navigation_bookmark_toggle_button.custom_minimum_size.y = UiThemeScript.touch_target(40.0)
	_navigation_bookmark_toggle_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(9))
	layout.add_child(_navigation_bookmark_toggle_button)
	_navigation_bookmark_scroll = ScrollContainer.new()
	_navigation_bookmark_scroll.name = "LiveWorldBookmarkScroll"
	_navigation_bookmark_scroll.custom_minimum_size.y = UiMetrics.dp(116.0)
	_navigation_bookmark_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_navigation_bookmark_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_navigation_bookmark_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_navigation_bookmark_scroll.visible = false
	layout.add_child(_navigation_bookmark_scroll)
	_navigation_bookmark_list = VBoxContainer.new()
	_navigation_bookmark_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_navigation_bookmark_list.add_theme_constant_override("separation", int(UiMetrics.dp(3.0)))
	_navigation_bookmark_scroll.add_child(_navigation_bookmark_list)
	var hint := Label.new()
	hint.text = "Долгий тап по карте — новая закладка"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", UiThemeScript.font_size(7))
	hint.add_theme_color_override("font_color", Color("#bca98f"))
	layout.add_child(hint)
	_navigation_restore_button = _make_button("НАВ", _restore_navigation_panel)
	_navigation_restore_button.name = "RestoreLiveWorldQuickNavigation"
	_navigation_restore_button.anchor_left = 0.0
	_navigation_restore_button.anchor_top = 0.0
	_navigation_restore_button.anchor_right = 0.0
	_navigation_restore_button.anchor_bottom = 0.0
	_navigation_restore_button.offset_left = 0.0
	_navigation_restore_button.offset_top = 0.0
	_navigation_restore_button.offset_right = 0.0
	_navigation_restore_button.offset_bottom = 0.0
	_navigation_restore_button.custom_minimum_size = Vector2(UiMetrics.dp(1.0), UiMetrics.dp(1.0))
	_navigation_restore_button.visible = false
	_navigation_restore_button.z_index = 5
	root.add_child(_navigation_restore_button)


func _create_bookmark_editor(root: Control, portrait: bool) -> void:
	_bookmark_editor_overlay = ColorRect.new()
	_bookmark_editor_overlay.name = "LiveWorldBookmarkEditorOverlay"
	_bookmark_editor_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bookmark_editor_overlay.color = Color(0.01, 0.009, 0.007, 0.72)
	_bookmark_editor_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_bookmark_editor_overlay.visible = false
	_bookmark_editor_overlay.z_index = 45
	root.add_child(_bookmark_editor_overlay)
	_bookmark_editor_panel = _make_panel("LiveWorldBookmarkEditorPanel")
	_bookmark_editor_panel.anchor_left = 0.06 if portrait else 0.20
	_bookmark_editor_panel.anchor_top = 0.30
	_bookmark_editor_panel.anchor_right = 0.94 if portrait else 0.80
	_bookmark_editor_panel.anchor_bottom = 0.72
	_bookmark_editor_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bookmark_editor_overlay.add_child(_bookmark_editor_panel)
	var margin := _make_margin(_bookmark_editor_panel, 9.0)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	margin.add_child(layout)
	_bookmark_editor_title = Label.new()
	_bookmark_editor_title.text = "НОВАЯ ЗАКЛАДКА"
	_bookmark_editor_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	_bookmark_editor_title.add_theme_color_override("font_color", Color("#e8c98a"))
	layout.add_child(_bookmark_editor_title)
	_bookmark_name_edit = LineEdit.new()
	_bookmark_name_edit.placeholder_text = "Название точки"
	_bookmark_name_edit.max_length = LiveWorldNavigationCatalogScript.BOOKMARK_NAME_MAX_CHARS
	_bookmark_name_edit.custom_minimum_size.y = UiThemeScript.touch_target(44.0)
	_bookmark_name_edit.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	layout.add_child(_bookmark_name_edit)
	var color_title := Label.new()
	color_title.text = "ЦВЕТ ЗАКЛАДКИ"
	color_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(9))
	layout.add_child(color_title)
	var color_row := HBoxContainer.new()
	color_row.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
	layout.add_child(color_row)
	for color_index in range(LiveWorldNavigationCatalogScript.BOOKMARK_COLORS.size()):
		var color_text := LiveWorldNavigationCatalogScript.get_bookmark_color(color_index)
		var color_button := _make_button("●", Callable(self, "_select_bookmark_editor_color").bind(color_index))
		color_button.custom_minimum_size = Vector2(UiMetrics.dp(48.0), UiThemeScript.touch_target(48.0))
		color_button.add_theme_color_override("font_color", Color.from_string(color_text, Color.WHITE))
		color_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(18))
		color_row.add_child(color_button)
		_bookmark_editor_color_buttons.append(color_button)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", int(UiMetrics.dp(5.0)))
	layout.add_child(actions)
	var save_button := _make_button("СОХРАНИТЬ", _save_bookmark_editor)
	save_button.custom_minimum_size.y = UiThemeScript.touch_target(44.0)
	save_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(9))
	actions.add_child(save_button)
	_bookmark_editor_delete_button = _make_button("УДАЛИТЬ", _delete_bookmark_from_editor)
	_bookmark_editor_delete_button.custom_minimum_size.y = UiThemeScript.touch_target(44.0)
	_bookmark_editor_delete_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(9))
	actions.add_child(_bookmark_editor_delete_button)
	var cancel_button := _make_button("ОТМЕНА", _close_bookmark_editor)
	cancel_button.custom_minimum_size.y = UiThemeScript.touch_target(44.0)
	cancel_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(9))
	actions.add_child(cancel_button)


func _collapse_navigation_panel() -> void:
	if _expanded_live_world_panel == "navigation":
		_set_live_world_panel_visuals("")


func _restore_navigation_panel() -> void:
	_set_live_world_panel_visuals("navigation")


func _toggle_navigation_bookmarks() -> void:
	if not is_instance_valid(_navigation_bookmark_scroll):
		return
	_navigation_bookmark_scroll.visible = not _navigation_bookmark_scroll.visible
	if is_instance_valid(_navigation_bookmark_toggle_button):
		_navigation_bookmark_toggle_button.text = "СКРЫТЬ ЗАКЛАДКИ" if _navigation_bookmark_scroll.visible else "ЗАКЛАДКИ %d/8" % _navigation_bookmarks.size()


func _refresh_navigation_bookmarks() -> void:
	if not is_instance_valid(_navigation_bookmark_list):
		return
	for child in _navigation_bookmark_list.get_children():
		child.queue_free()
	for bookmark_value in _navigation_bookmarks:
		if not bookmark_value is Dictionary:
			continue
		var bookmark: Dictionary = bookmark_value
		var bookmark_id := str(bookmark.get("id", ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(UiMetrics.dp(3.0)))
		_navigation_bookmark_list.add_child(row)
		var go_button := _make_button("● " + str(bookmark.get("name", "Закладка")), Callable(self, "_navigate_to_bookmark").bind(bookmark_id))
		go_button.custom_minimum_size.y = UiThemeScript.touch_target(40.0)
		go_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(8))
		go_button.add_theme_color_override("font_color", Color.from_string(str(bookmark.get("color", LiveWorldNavigationCatalogScript.DEFAULT_BOOKMARK_COLOR)), Color.WHITE))
		go_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(go_button)
		var edit_button := _make_button("✎", Callable(self, "_open_bookmark_editor").bind(bookmark_id))
		edit_button.custom_minimum_size = Vector2(UiMetrics.dp(48.0), UiThemeScript.touch_target(40.0))
		edit_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		row.add_child(edit_button)
	if is_instance_valid(_navigation_bookmark_toggle_button):
		_navigation_bookmark_toggle_button.text = ("СКРЫТЬ ЗАКЛАДКИ" if is_instance_valid(_navigation_bookmark_scroll) and _navigation_bookmark_scroll.visible else "ЗАКЛАДКИ %d/8" % _navigation_bookmarks.size())


func _open_bookmark_editor(bookmark_id: String = "") -> void:
	if not is_instance_valid(_bookmark_editor_overlay):
		return
	_bookmark_editing_id = bookmark_id
	_bookmark_pending_cell = Vector2i(9999, 9999)
	_bookmark_selected_color = LiveWorldNavigationCatalogScript.DEFAULT_BOOKMARK_COLOR
	_bookmark_editor_delete_button.visible = not bookmark_id.is_empty()
	if bookmark_id.is_empty():
		_bookmark_editor_title.text = "НОВАЯ ЗАКЛАДКА"
		_bookmark_name_edit.text = ""
	else:
		var bookmark := _find_navigation_bookmark(bookmark_id)
		if bookmark.is_empty():
			_show_navigation_message("Закладка больше не существует.")
			return
		_bookmark_editor_title.text = "ИЗМЕНИТЬ ЗАКЛАДКУ"
		_bookmark_name_edit.text = str(bookmark.get("name", "Закладка"))
		_bookmark_pending_cell = WorldGeneratorScript.array_to_cell(bookmark.get("cell", []), Vector2i(9999, 9999))
		_bookmark_selected_color = str(bookmark.get("color", LiveWorldNavigationCatalogScript.DEFAULT_BOOKMARK_COLOR))
	_refresh_bookmark_editor_color_buttons()
	_bookmark_editor_overlay.visible = true
	_bookmark_name_edit.grab_focus()


func _open_new_bookmark_editor(cell: Vector2i, suggested_name: String = "") -> void:
	if _navigation_bookmarks.size() >= LiveWorldNavigationCatalogScript.MAX_BOOKMARKS:
		_show_navigation_message("Достигнут предел: 8 закладок. Удали одну, чтобы добавить новую.")
		return
	_open_bookmark_editor()
	_bookmark_pending_cell = cell
	if not suggested_name.is_empty():
		_bookmark_name_edit.text = suggested_name.substr(0, 28)
	else:
		_bookmark_name_edit.text = "Точка %d:%d" % [cell.x, cell.y]


func _refresh_bookmark_editor_color_buttons() -> void:
	for index in range(_bookmark_editor_color_buttons.size()):
		var button: Button = _bookmark_editor_color_buttons[index]
		var color_text := LiveWorldNavigationCatalogScript.get_bookmark_color(index)
		button.add_theme_color_override("font_color", Color.from_string(color_text, Color.WHITE))
		button.text = "●" if color_text == _bookmark_selected_color else "○"


func _select_bookmark_editor_color(color_index: int) -> void:
	_bookmark_selected_color = LiveWorldNavigationCatalogScript.get_bookmark_color(color_index)
	_refresh_bookmark_editor_color_buttons()


func _save_bookmark_editor() -> void:
	var bookmark_name := _bookmark_name_edit.text.strip_edges().substr(0, LiveWorldNavigationCatalogScript.BOOKMARK_NAME_MAX_CHARS)
	if bookmark_name.is_empty():
		bookmark_name = "Закладка %d" % (_navigation_bookmarks.size() + 1)
	if _bookmark_editing_id.is_empty():
		if not WorldGeneratorScript.is_inside_world(_bookmark_pending_cell):
			_show_navigation_message("Не удалось определить точку на карте.")
			return
		if _navigation_bookmarks.size() >= LiveWorldNavigationCatalogScript.MAX_BOOKMARKS:
			_show_navigation_message("Достигнут предел: 8 закладок.")
			_close_bookmark_editor()
			return
		var bookmark_id := "bookmark_%d" % _next_navigation_bookmark_id
		_next_navigation_bookmark_id += 1
		_navigation_bookmarks.append({
			"id": bookmark_id,
			"name": bookmark_name,
			"cell": [_bookmark_pending_cell.x, _bookmark_pending_cell.y],
			"color": _bookmark_selected_color,
		})
		var audio_manager := get_node_or_null("/root/AudioManager")
		if is_instance_valid(audio_manager):
			audio_manager.call("play", "map_bookmark_add")
		_show_navigation_message("Закладка «%s» добавлена." % bookmark_name)
	else:
		var found := false
		for index in range(_navigation_bookmarks.size()):
			var bookmark: Dictionary = _navigation_bookmarks[index]
			if str(bookmark.get("id", "")) != _bookmark_editing_id:
				continue
			bookmark["name"] = bookmark_name
			bookmark["color"] = _bookmark_selected_color
			_navigation_bookmarks[index] = bookmark
			found = true
			break
		if not found:
			_show_navigation_message("Закладка больше не существует.")
			_close_bookmark_editor()
			return
		_show_navigation_message("Закладка обновлена.")
	_refresh_navigation_bookmarks()
	_request_deferred_world_save(150)
	_close_bookmark_editor()


func _delete_bookmark_from_editor() -> void:
	if _bookmark_editing_id.is_empty():
		return
	for index in range(_navigation_bookmarks.size()):
		if str(_navigation_bookmarks[index].get("id", "")) == _bookmark_editing_id:
			_navigation_bookmarks.remove_at(index)
			var audio_manager := get_node_or_null("/root/AudioManager")
			if is_instance_valid(audio_manager):
				audio_manager.call("play", "map_bookmark_delete")
			_refresh_navigation_bookmarks()
			_request_deferred_world_save(150)
			_show_navigation_message("Закладка удалена.")
			_close_bookmark_editor()
			return
	_show_navigation_message("Закладка больше не существует.")
	_close_bookmark_editor()


func _close_bookmark_editor() -> void:
	if is_instance_valid(_bookmark_editor_overlay):
		_bookmark_editor_overlay.visible = false
	_bookmark_editing_id = ""
	_bookmark_pending_cell = Vector2i(9999, 9999)


func _find_navigation_bookmark(bookmark_id: String) -> Dictionary:
	for bookmark_value in _navigation_bookmarks:
		if bookmark_value is Dictionary and str(bookmark_value.get("id", "")) == bookmark_id:
			return bookmark_value
	return {}


func _navigate_to_bookmark(bookmark_id: String) -> void:
	var bookmark := _find_navigation_bookmark(bookmark_id)
	if bookmark.is_empty():
		_show_navigation_message("Закладка больше не существует.")
		return
	var cell := WorldGeneratorScript.array_to_cell(bookmark.get("cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(cell):
		_show_navigation_message("Точка закладки больше недоступна.")
		return
	_navigate_to_cell(cell, str(bookmark.get("name", "Закладка")))


func _navigate_quick_target(target_id: String) -> void:
	var target_cell := Vector2i(9999, 9999)
	var target_name := ""
	match target_id:
		"capital":
			target_cell = _get_observer_capital_cell()
			target_name = "Столица"
		"front":
			target_cell = _get_hottest_war_front_cell()
			target_name = "Фронт"
		"heroes":
			var hero_target := _get_observer_hero_location()
			target_cell = hero_target.get("cell", Vector2i(9999, 9999))
			target_name = str(hero_target.get("name", "Герой"))
		"events":
			var event_target := _get_latest_event_cell()
			target_cell = event_target.get("cell", Vector2i(9999, 9999))
			target_name = str(event_target.get("name", "Последнее событие"))
	if not WorldGeneratorScript.is_inside_world(target_cell):
		var fallback_message := "Цель «%s» сейчас недоступна." % str(LiveWorldNavigationCatalogScript.QUICK_NAVIGATION_LABELS.get(target_id, target_id))
		_show_navigation_message(fallback_message)
		return
	_navigate_to_cell(target_cell, target_name)


func _get_observer_capital_cell() -> Vector2i:
	var observer_id := LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID
	var observer := _get_live_world_kingdom(observer_id)
	if observer.is_empty():
		observer = _observer_kingdom
	return _get_live_world_kingdom_owned_capital_cell(observer_id, observer)


func _get_observer_hero_location() -> Dictionary:
	var observer_id := CampaignState.kingdoms.size()
	var observer := _get_live_world_kingdom(observer_id)
	if observer.is_empty():
		observer = _observer_kingdom
	var hero_value: Variant = observer.get("hero", {})
	if hero_value is Dictionary:
		var hero: Dictionary = hero_value
		var progression_value: Variant = hero.get("live_world_progression", {})
		var progression: Dictionary = progression_value if progression_value is Dictionary else {}
		if str(progression.get("status", "active")) == "active":
			if str(progression.get("location_type", "army")) == "city":
				var city_index := int(str(progression.get("location_id", "-1")))
				var cities_value: Variant = observer.get("cities", [])
				if not cities_value is Array or city_index < 0 or city_index >= (cities_value as Array).size():
					return {"cell": Vector2i(9999, 9999), "name": str(hero.get("name", "Герой"))}
				var city_value: Variant = (cities_value as Array)[city_index]
				if city_value is Dictionary:
					var city_cell := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
					if WorldGeneratorScript.is_inside_world(city_cell):
						return {"cell": city_cell, "name": str(hero.get("name", "Герой"))}
				return {"cell": Vector2i(9999, 9999), "name": str(hero.get("name", "Герой"))}
			var army_value: Variant = observer.get("army", [])
			if not army_value is Array or (army_value as Array).is_empty():
				return {"cell": Vector2i(9999, 9999), "name": str(hero.get("name", "Герой"))}
			var army_cell := WorldGeneratorScript.array_to_cell(observer.get("army_cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.is_inside_world(army_cell):
				return {"cell": army_cell, "name": str(hero.get("name", "Герой"))}
	return {"cell": Vector2i(9999, 9999), "name": "Герой"}


func _get_latest_event_cell() -> Dictionary:
	for index in range(_event_records.size() - 1, -1, -1):
		var record: Dictionary = _event_records[index]
		if record.has("city_id") and int(record.get("city_id", -1)) >= 0:
			var kingdom_ids_value: Variant = record.get("kingdom_ids", [])
			var event_kingdom_ids: Array = kingdom_ids_value if kingdom_ids_value is Array else []
			if not _does_live_world_city_id_exist(int(record.get("city_id", -1)), event_kingdom_ids):
				return {"cell": Vector2i(9999, 9999), "name": "Город из последнего события больше не существует"}
		var cell := WorldGeneratorScript.array_to_cell(record.get("cell", []), Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(cell):
			var ids_value: Variant = record.get("kingdom_ids", [])
			if ids_value is Array:
				for kingdom_id_value in ids_value:
					cell = _get_kingdom_anchor_cell(int(kingdom_id_value))
					if WorldGeneratorScript.is_inside_world(cell):
						break
		if WorldGeneratorScript.is_inside_world(cell):
			return {"cell": cell, "name": str(record.get("message", "Последнее событие"))}
	return {"cell": Vector2i(9999, 9999), "name": "Последнее событие"}


func _does_live_world_city_id_exist(city_id: int, kingdom_ids: Array = []) -> bool:
	var kingdoms := _get_live_world_kingdoms()
	if not kingdom_ids.is_empty():
		for kingdom_id_value in kingdom_ids:
			var kingdom_id := int(kingdom_id_value)
			if kingdom_id < 0 or kingdom_id >= kingdoms.size():
				continue
			var scoped_cities_value: Variant = kingdoms[kingdom_id].get("cities", [])
			if not scoped_cities_value is Array:
				continue
			for scoped_city_value in scoped_cities_value:
				if scoped_city_value is Dictionary and int(scoped_city_value.get("id", -1)) == city_id:
					return true
		return false
	for kingdom in kingdoms:
		var cities_value: Variant = kingdom.get("cities", [])
		if not cities_value is Array:
			continue
		for city_value in cities_value:
			if city_value is Dictionary and int(city_value.get("id", -1)) == city_id:
				return true
	return false


func _get_hottest_war_front_cell() -> Vector2i:
	var kingdoms := _get_live_world_kingdoms()
	var observer_id := CampaignState.kingdoms.size()
	var best_cell := Vector2i(9999, 9999)
	var best_score := -1.0
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var target_kind := str(kingdom.get("war_target_kind", ""))
		if target_kind not in ["army", "city", "player"]:
			continue
		var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(army_cell):
			continue
		var target_kingdom_id := int(kingdom.get("war_target_kingdom_id", -99))
		var target_kingdom_index := observer_id if target_kingdom_id == -1 else target_kingdom_id
		if target_kingdom_index < 0 or target_kingdom_index >= kingdoms.size() or target_kingdom_index == kingdom_index:
			continue
		if not bool(kingdoms[target_kingdom_index].get("alive", true)):
			continue
		var target_cell := WorldGeneratorScript.array_to_cell(kingdom.get("war_target_cell", []), Vector2i(9999, 9999))
		var target_city: Dictionary = {}
		if target_kind == "player":
			# In Live World, the legacy player slot (-1) is the observer realm.
			if observer_id < 0 or observer_id >= kingdoms.size():
				continue
			var observer_army_cell := WorldGeneratorScript.array_to_cell(kingdoms[observer_id].get("army_cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.is_inside_world(observer_army_cell):
				target_cell = observer_army_cell
		elif target_kind == "army":
			var target_army_value: Variant = kingdoms[target_kingdom_index].get("army", [])
			if not target_army_value is Array or (target_army_value as Array).is_empty():
				continue
			var target_army_cell := WorldGeneratorScript.array_to_cell(kingdoms[target_kingdom_index].get("army_cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.is_inside_world(target_army_cell):
				target_cell = target_army_cell
		elif target_kind == "city":
			var city_index := int(kingdom.get("war_target_city_index", -1))
			var target_cities_value: Variant = kingdoms[target_kingdom_index].get("cities", [])
			if not target_cities_value is Array or city_index < 0 or city_index >= (target_cities_value as Array).size():
				continue
			var target_city_value: Variant = (target_cities_value as Array)[city_index]
			if not target_city_value is Dictionary:
				continue
			target_city = target_city_value
			var target_city_cell := WorldGeneratorScript.array_to_cell(target_city.get("cell", []), Vector2i(9999, 9999))
			if not WorldGeneratorScript.is_inside_world(target_city_cell):
				continue
			target_cell = target_city_cell
		if not WorldGeneratorScript.is_inside_world(target_cell):
			continue
		var distance := WorldGeneratorScript.hex_distance(army_cell, target_cell)
		var score := LiveWorldNavigationCatalogScript.FRONT_DISTANCE_SCORE / float(1 + distance)
		if target_kind == "city":
			score += LiveWorldNavigationCatalogScript.FRONT_CITY_TARGET_BONUS
			var siege_value: Variant = target_city.get("siege_state", target_city.get("siege", {}))
			if siege_value is Dictionary and bool((siege_value as Dictionary).get("active", false)):
				score += LiveWorldNavigationCatalogScript.FRONT_ACTIVE_SIEGE_BONUS
				score += float((siege_value as Dictionary).get("progress", 0.0)) * LiveWorldNavigationCatalogScript.FRONT_SIEGE_PROGRESS_SCALE
		if str(kingdom.get("war_movement_status", "")) == "engaging":
			score += LiveWorldNavigationCatalogScript.FRONT_SIEGE_STATE_BONUS
		if score > best_score:
			best_score = score
			best_cell = target_cell
	if WorldGeneratorScript.is_inside_world(best_cell):
		return best_cell
	return Vector2i(9999, 9999)


func _navigate_to_cell(cell: Vector2i, destination_name: String) -> void:
	if not WorldGeneratorScript.is_inside_world(cell) or not is_instance_valid(_map):
		_show_navigation_message("Точка на карте больше недоступна.")
		return
	var started := false
	if _map.has_method("animate_live_world_camera_to_cell"):
		started = bool(_map.call("animate_live_world_camera_to_cell", cell, LiveWorldNavigationCatalogScript.CAMERA_FLIGHT_SECONDS, LiveWorldNavigationCatalogScript.CAMERA_TARGET_ZOOM))
	elif _map.has_method("center_live_world_on_cell"):
		_map.call("center_live_world_on_cell", cell, LiveWorldNavigationCatalogScript.CAMERA_TARGET_ZOOM)
		started = true
	if not started:
		_show_navigation_message("Не удалось переместить камеру к цели.")
		return
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("play", "map_bookmark_flight", 0.65)
	if _map.has_method("set_live_world_selected_cell"):
		_map.call("set_live_world_selected_cell", cell)
	if not destination_name.is_empty():
		_show_navigation_message("Перелёт к точке: %s" % destination_name.substr(0, 44))


func _on_live_world_map_long_press(screen_position: Vector2) -> void:
	if not is_instance_valid(_map) or (is_instance_valid(_info_overlay) and _info_overlay.visible):
		return
	if not _map.has_method("get_live_world_entity_at_screen_position"):
		return
	var entity_value: Variant = _map.call("get_live_world_entity_at_screen_position", screen_position)
	if not entity_value is Dictionary or entity_value.is_empty():
		_show_navigation_message("В этой точке нельзя поставить закладку.")
		return
	var cell_value: Variant = entity_value.get("cell", Vector2i(9999, 9999))
	var cell: Vector2i = cell_value if cell_value is Vector2i else Vector2i(9999, 9999)
	if not WorldGeneratorScript.is_inside_world(cell):
		_show_navigation_message("В этой точке нельзя поставить закладку.")
		return
	var suggested_name := ""
	if str(entity_value.get("kind", "")) == "settlement":
		var city_value: Variant = entity_value.get("city", {})
		if city_value is Dictionary:
			suggested_name = str(city_value.get("name", ""))
	_open_new_bookmark_editor(cell, suggested_name)


func _show_navigation_message(message: String) -> void:
	if is_instance_valid(_toast_manager):
		_toast_manager.show_toast(message, LiveWorldNavigationCatalogScript.NAVIGATION_TOAST_SECONDS, "⌖")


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
	if str(entity.get("kind", "")) == "settlement":
		var audio_manager := get_node_or_null("/root/AudioManager")
		if is_instance_valid(audio_manager):
			audio_manager.call("play", "map_select")
	if _map.has_method("set_live_world_selected_cell"):
		_map.call("set_live_world_selected_cell", cell)
	match str(entity.get("kind", "")):
		"settlement":
			var selected_city: Dictionary = entity.get("city", {}).duplicate(true)
			selected_city["is_capital"] = LiveWorldMapVisualCatalogScript.is_capital_city(selected_city, int(entity.get("city_index", -1)), int(entity.get("owner_id", -1)) == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID, CampaignState.player_capital_cell)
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
	_set_live_world_panel_visuals("")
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
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(UiMetrics.dp(50.0), UiThemeScript.touch_target(48.0))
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


func is_audio_simulation_paused() -> bool:
	return not _simulation_running


func _toggle_pause() -> void:
	_simulation_running = not _simulation_running
	if _simulation_running:
		_background_pause_latched = false
		_application_backgrounded = false
	_turn_accumulator = 0.0
	_refresh_ui()


func _set_speed(multiplier: float) -> void:
	_speed_multiplier = clampf(multiplier, 1.0, 4.0)
	if is_instance_valid(_map) and _map.has_method("set_live_world_simulation_speed"):
		_map.call("set_live_world_simulation_speed", _speed_multiplier)
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_live_world_speed", _speed_multiplier)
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


static func _get_turns_since_saved_snapshot(current_turn: int, snapshot_turn: int) -> int:
	if snapshot_turn < 1 or current_turn < snapshot_turn:
		return 0
	return mini(current_turn - snapshot_turn, AUTOSAVE_TURN_INTERVAL)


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
		"live_world_random_event_state": CampaignState.live_world_random_event_state,
		"neutral_locations": CampaignState.neutral_locations,
		"event_history": _event_history,
		"event_records": _event_records,
		"kingdom_history": _kingdom_history,
		"pending_battles": _get_pending_battle_save_data(),
		# This list is tiny (maximum eight records); detach it on the main
		# thread so the save worker never races a rename/add/delete action.
		"navigation_bookmarks": _navigation_bookmarks.duplicate(true),
		"live_world_notification_settings": LiveWorldNotificationCatalogScript.normalize_settings(_notification_settings),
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
		EmberDiagnostics.record_error_once("live-world-save-snapshot-task", _save_status_error, "LiveWorld._save_live_world", true)
		_turns_since_save = AUTOSAVE_TURN_INTERVAL
		_world_save_pending = true
		_world_save_not_before_msec = Time.get_ticks_msec() + 10000
		_update_save_status_label()
		return false
	_save_snapshot_task_id = task_id
	_save_snapshot_saved_at = saved_at
	_save_snapshot_turn_number = CampaignState.turn_number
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
		EmberDiagnostics.record_error_once("live-world-save-snapshot", _save_status_error, "LiveWorld._complete_live_world_snapshot_task", true)
		_save_worker = null
		_save_snapshot_turn_number = -1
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
		_save_snapshot_turn_number = -1
		_save_status_error = "Не удалось запустить фоновую запись сохранения."
		EmberDiagnostics.record_error_once("live-world-save-write-task", _save_status_error, "LiveWorld._start_live_world_save_io", true)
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
	var was_manual_save := _manual_save_requested
	var audio_manager := get_node_or_null("/root/AudioManager")
	if succeeded:
		if was_manual_save and is_instance_valid(audio_manager):
			audio_manager.call("play_ui", "ui_confirmation")
		_last_save_unix_time = int(result.get("saved_at", Time.get_unix_time_from_system()))
		# Turns may continue while the detached snapshot is being written. Keep
		# those post-snapshot turns in the autosave cadence instead of clearing
		# the counter when the older snapshot finally reaches disk.
		_turns_since_save = _get_turns_since_saved_snapshot(
			CampaignState.turn_number,
			_save_snapshot_turn_number
		)
		_save_snapshot_turn_number = -1
		_loaded_from_backup = false
		_save_status_error = ""
	else:
		_save_status_error = str(result.get("error", "Ошибка сохранения."))
		_save_snapshot_turn_number = -1
		EmberDiagnostics.record_error_once("live-world-save-write", _save_status_error, "LiveWorld._complete_live_world_save_task", true)
		if is_instance_valid(audio_manager):
			audio_manager.call("play_ui", "ui_error")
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
