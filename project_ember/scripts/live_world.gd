extends Node2D

const StrategyMapScene = preload("res://scenes/strategy_map.tscn")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const CampaignSetupCatalogScript = preload("res://scripts/campaign_setup_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const UiThemeScript = preload("res://scripts/ui_theme.gd")
const UiMetricsScript = preload("res://scripts/ui_metrics.gd")
const DiplomacyCatalogScriptForLiveWorld = preload("res://scripts/diplomacy_catalog.gd")

const SAVE_PATH := "user://live_world_save.json"
const SAVE_TEMP_PATH := "user://live_world_save.json.tmp"
const SAVE_BACKUP_PATH := "user://live_world_save.backup.json"
const SAVE_VERSION := 1
const BASE_TURN_INTERVAL := 1.15
const MAX_EVENT_LINES := 42

var _campaign_snapshot: Dictionary = {}
var _observer_kingdom: Dictionary = {}
var _map: Node2D
var _turn_accumulator: float = 0.0
var _turn_interval: float = BASE_TURN_INTERVAL
var _simulation_running: bool = true
var _speed_multiplier: float = 1.0
var _event_history: Array[String] = []
var _turns_since_save: int = 0
var _battle_count: int = 0

var _status_label: Label
var _event_label: RichTextLabel
var _battle_panel: PanelContainer
var _battle_title_label: Label
var _battle_details_label: Label
var _battle_notice_timer: Timer
var _pause_button: Button
var _speed_buttons: Dictionary = {}


func _ready() -> void:
	_campaign_snapshot = _capture_campaign_state()
	AppSession.live_world_mode = true
	var resume_requested := AppSession.live_world_resume_requested
	AppSession.live_world_resume_requested = false
	var loaded := _load_live_world() if resume_requested else false
	if not loaded:
		_start_new_live_world()
	_map = StrategyMapScene.instantiate() as Node2D
	_map.name = "StrategyMap"
	add_child(_map)
	_create_ui()
	_refresh_ui()
	set_process(true)


func _process(delta: float) -> void:
	if not _simulation_running:
		return
	_turn_accumulator += minf(delta, 0.25)
	var interval := maxf(0.20, _turn_interval / _speed_multiplier)
	var turns_this_frame := 0
	while _turn_accumulator >= interval and turns_this_frame < 2:
		_turn_accumulator -= interval
		_advance_one_turn()
		turns_this_frame += 1
	if turns_this_frame > 0:
		_refresh_ui()


func _exit_tree() -> void:
	# Preserve the observer world even when Android closes the app from this scene.
	_save_live_world()
	AppSession.live_world_mode = false
	AppSession.live_world_resume_requested = false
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
		var value: Variant = CampaignState.get(property_name)
		if value is Array or value is Dictionary:
			snapshot[property_name] = value.duplicate(true)
		else:
			snapshot[property_name] = value
	return snapshot


func _restore_campaign_state() -> void:
	if _campaign_snapshot.is_empty():
		return
	for property_name in _campaign_snapshot.keys():
		var value: Variant = _campaign_snapshot[property_name]
		if value is Array or value is Dictionary:
			value = value.duplicate(true)
		CampaignState.set(str(property_name), value)
	var world_size := str(CampaignState.world_size_id)
	WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius(world_size))
	_campaign_snapshot.clear()


func _start_new_live_world() -> void:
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
	_battle_count = 0
	_event_history.append("Ход 1 · В мире появились десять независимых держав.")
	_simulation_running = true
	_speed_multiplier = 1.0
	_turn_accumulator = 0.0


func _load_live_world() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK or not parser.data is Dictionary:
		return false
	var data: Dictionary = parser.data
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	var seed := clampi(int(data.get("world_seed", WorldGeneratorScript.DEFAULT_SEED)), 1, 2147483000)
	CampaignState.world_size_id = CampaignSetupCatalogScript.normalize_world_size_id(str(data.get("world_size_id", CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID)))
	CampaignState.difficulty_id = CampaignSetupCatalogScript.normalize_difficulty_id(str(data.get("difficulty_id", "standard")))
	CampaignState.new_campaign(false, seed)
	CampaignState.world_generation_version = clampi(int(data.get("world_generation_version", WorldGeneratorScript.WORLD_GENERATION_VERSION)), 1, WorldGeneratorScript.WORLD_GENERATION_VERSION)
	CampaignState.live_world_observer_mode = true
	var kingdom_records := LiveWorldSimulatorScript._copy_dictionary_array(data.get("kingdoms", []))
	var neutral_records := LiveWorldSimulatorScript._copy_dictionary_array(data.get("neutral_locations", []))
	var observer_value: Variant = data.get("observer_kingdom", {})
	if kingdom_records.size() != WorldGeneratorScript.KINGDOM_COUNT or not observer_value is Dictionary:
		return false
	_observer_kingdom = observer_value.duplicate(true)
	if int(_observer_kingdom.get("id", -1)) != LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID:
		return false
	CampaignState.kingdoms = kingdom_records
	CampaignState.neutral_locations = neutral_records
	var relations_value: Variant = data.get("diplomacy_relations", {})
	if not relations_value is Dictionary:
		return false
	CampaignState.diplomacy_relations = relations_value.duplicate(true)
	CampaignState.turn_number = clampi(int(data.get("turn_number", 1)), 1, 100000000)
	CampaignState.live_world_observer_mode = true
	_event_history = LiveWorldSimulatorScript._copy_string_array(data.get("event_history", []))
	_battle_count = maxi(0, int(data.get("battle_count", 0)))
	LiveWorldSimulatorScript.sync_observer_to_campaign(CampaignState, _observer_kingdom)
	_simulation_running = false
	_speed_multiplier = 1.0
	_turn_accumulator = 0.0
	return true


func _advance_one_turn() -> void:
	var result := LiveWorldSimulatorScript.advance_turn(CampaignState, _observer_kingdom)
	if not bool(result.get("success", false)):
		_simulation_running = false
		_append_event("Симуляция остановлена: " + str(result.get("message", "неизвестная ошибка")))
		return
	_observer_kingdom = result.get("observer_kingdom", _observer_kingdom).duplicate(true)
	var battles: Array = result.get("battles", [])
	if not battles.is_empty():
		_show_battle_notification(battles)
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
	_turns_since_save += 1
	if _turns_since_save >= 5:
		_save_live_world()
		_turns_since_save = 0
	if is_instance_valid(_map):
		_map.queue_redraw()


func _append_event(message: String) -> void:
	_event_history.append(message)
	while _event_history.size() > MAX_EVENT_LINES:
		_event_history.pop_front()


func _create_ui() -> void:
	var viewport_size := get_viewport_rect().size
	var portrait := viewport_size.x < viewport_size.y
	var canvas := CanvasLayer.new()
	canvas.name = "LiveWorldOverlay"
	canvas.layer = 20
	add_child(canvas)
	var root := Control.new()
	root.name = "LiveWorldControls"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.add_child(root)

	var top_panel := _make_panel("LiveWorldStatusPanel")
	top_panel.anchor_left = 0.02
	top_panel.anchor_top = 0.02
	top_panel.anchor_right = 0.98
	top_panel.anchor_bottom = 0.13
	root.add_child(top_panel)
	var top_margin := _make_margin(top_panel, 9.0)
	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", int(UiMetrics.dp(12.0)))
	top_margin.add_child(top_row)
	var title := Label.new()
	title.text = "ЖИВОЙ МИР"
	title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16 if portrait else 18))
	title.add_theme_color_override("font_color", Color("#e8c98a"))
	top_row.add_child(title)
	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(10 if portrait else 12))
	_status_label.add_theme_color_override("font_color", Color("#f0e5d1"))
	top_row.add_child(_status_label)

	var event_panel := _make_panel("LiveWorldEventPanel")
	if portrait:
		event_panel.anchor_left = 0.025
		event_panel.anchor_top = 0.61
		event_panel.anchor_right = 0.975
		event_panel.anchor_bottom = 0.79
	else:
		# Keep the event log compact so it does not cover a third of the world map.
		event_panel.anchor_left = 0.02
		event_panel.anchor_top = 0.54
		event_panel.anchor_right = 0.34
		event_panel.anchor_bottom = 0.85
	root.add_child(event_panel)
	var event_margin := _make_margin(event_panel, 8.0)
	var event_layout := VBoxContainer.new()
	event_layout.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
	event_margin.add_child(event_layout)
	var event_title := Label.new()
	event_title.text = "ЛЕНТА СОБЫТИЙ"
	event_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	event_title.add_theme_color_override("font_color", Color("#e2bd78"))
	event_layout.add_child(event_title)
	_event_label = RichTextLabel.new()
	_event_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_event_label.fit_content = false
	_event_label.scroll_active = true
	_event_label.scroll_following = true
	_event_label.bbcode_enabled = false
	_event_label.add_theme_font_size_override("normal_font_size", UiThemeScript.font_size(11))
	_event_label.add_theme_color_override("default_color", Color("#e3d8c6"))
	event_layout.add_child(_event_label)

	_battle_panel = _make_panel("LiveWorldBattlePanel")
	if portrait:
		_battle_panel.anchor_left = 0.05
		_battle_panel.anchor_top = 0.15
		_battle_panel.anchor_right = 0.95
		_battle_panel.anchor_bottom = 0.34
	else:
		_battle_panel.anchor_left = 0.31
		_battle_panel.anchor_top = 0.15
		_battle_panel.anchor_right = 0.69
		_battle_panel.anchor_bottom = 0.34
	_battle_panel.visible = false
	root.add_child(_battle_panel)
	var battle_margin := _make_margin(_battle_panel, 9.0)
	var battle_layout := VBoxContainer.new()
	battle_layout.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
	battle_margin.add_child(battle_layout)
	_battle_title_label = Label.new()
	_battle_title_label.text = "СРАЖЕНИЕ"
	_battle_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_battle_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	_battle_title_label.add_theme_color_override("font_color", Color("#e8b17c"))
	battle_layout.add_child(_battle_title_label)
	_battle_details_label = Label.new()
	_battle_details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_battle_details_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_battle_details_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_battle_details_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	_battle_details_label.add_theme_color_override("font_color", Color("#f0e5d1"))
	battle_layout.add_child(_battle_details_label)
	var battle_dismiss := _make_button("СКРЫТЬ", _hide_battle_notification)
	battle_dismiss.custom_minimum_size.y = UiThemeScript.touch_target(32.0)
	battle_layout.add_child(battle_dismiss)
	_battle_notice_timer = Timer.new()
	_battle_notice_timer.name = "BattleNoticeTimer"
	_battle_notice_timer.one_shot = true
	_battle_notice_timer.wait_time = 5.5
	_battle_notice_timer.timeout.connect(_hide_battle_notification)
	add_child(_battle_notice_timer)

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
		bottom_controls.add_child(_make_button("ОБЗОР", _fit_world_map))
		bottom_controls.add_child(_make_button("НАЗАД", _exit_to_campaign))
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
		controls.add_child(_make_button("ОБЗОР", _fit_world_map))
		controls.add_child(_make_button("НАЗАД", _exit_to_campaign))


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
		_map.call("set_live_world_zoom", float(_map.call("get_live_world_zoom")) * 1.28)


func _zoom_out() -> void:
	if is_instance_valid(_map):
		_map.call("set_live_world_zoom", float(_map.call("get_live_world_zoom")) / 1.28)


func _fit_world_map() -> void:
	if is_instance_valid(_map):
		_map.call("fit_live_world_map")


func _show_battle_notification(battles: Array) -> void:
	if not is_instance_valid(_battle_panel) or not is_instance_valid(_battle_details_label):
		return
	_battle_count += battles.size()
	var battle_lines: Array[String] = []
	for index in range(mini(3, battles.size())):
		var battle: Dictionary = battles[index]
		battle_lines.append("%s против %s" % [
			str(battle.get("attacker_name", "Держава")),
			str(battle.get("defender_name", "Держава")),
		])
		battle_lines.append(str(battle.get("result", "Сражение завершено")))
	if battles.size() > 1:
		_battle_title_label.text = "%d СРАЖЕНИЯ · ХОД %d" % [battles.size(), CampaignState.turn_number]
		if battles.size() > 3:
			battle_lines.append("И ещё %d столкновений" % (battles.size() - 3))
	else:
		_battle_title_label.text = "СРАЖЕНИЕ · ХОД %d" % CampaignState.turn_number
	_battle_details_label.text = "\n".join(battle_lines)
	_battle_panel.visible = true
	if is_instance_valid(_battle_notice_timer):
		_battle_notice_timer.start()
	_refresh_ui()


func _hide_battle_notification() -> void:
	if is_instance_valid(_battle_panel):
		_battle_panel.visible = false


func _exit_to_campaign() -> void:
	_save_live_world()
	get_tree().change_scene_to_file("res://scenes/strategy_map.tscn")


func _refresh_ui() -> void:
	if not is_instance_valid(_status_label):
		return
	var alive_count := 0
	var wars := 0
	var combined := LiveWorldSimulatorScript.build_combined_kingdoms(CampaignState, _observer_kingdom)
	for kingdom in combined:
		if bool(kingdom.get("alive", true)):
			alive_count += 1
	for first_id in range(combined.size()):
		for second_id in range(first_id + 1, combined.size()):
			var relation := DiplomacyCatalogScriptForLiveWorld.get_record(CampaignState.diplomacy_relations, first_id, second_id)
			if str(relation.get("treaty", "peace")) == "war":
				wars += 1
	var running_text := "ИДЁТ" if _simulation_running else "ПАУЗА"
	var is_portrait := get_viewport_rect().size.x < get_viewport_rect().size.y
	if is_portrait:
		_status_label.text = "ХОД %d · %d/10 · ВОЙНЫ %d · БОИ %d · ×%.0f · %s" % [
			CampaignState.turn_number, alive_count, wars, _battle_count, _speed_multiplier, running_text
		]
	else:
		_status_label.text = "ХОД %d  ·  ДЕРЖАВЫ %d/10  ·  ВОЙНЫ %d  ·  БОИ %d  ·  ×%.0f  ·  %s" % [
			CampaignState.turn_number, alive_count, wars, _battle_count, _speed_multiplier, running_text
		]
	if is_instance_valid(_pause_button):
		_pause_button.text = "ПАУЗА" if _simulation_running else "ПРОДОЛЖИТЬ"
	for multiplier in _speed_buttons.keys():
		var button: Button = _speed_buttons[multiplier]
		button.modulate = Color("#e4c487") if is_equal_approx(float(multiplier), _speed_multiplier) else Color.WHITE
	if is_instance_valid(_event_label):
		_event_label.text = "
".join(_event_history) if not _event_history.is_empty() else "Пока тихо. Державы собирают силы."


func _save_live_world() -> bool:
	var payload := {
		"version": SAVE_VERSION,
		"world_seed": CampaignState.world_seed,
		"world_size_id": CampaignState.world_size_id,
		"difficulty_id": CampaignState.difficulty_id,
		"world_generation_version": CampaignState.world_generation_version,
		"turn_number": CampaignState.turn_number,
		"kingdoms": CampaignState.kingdoms,
		"observer_kingdom": _observer_kingdom,
		"diplomacy_relations": CampaignState.diplomacy_relations,
		"neutral_locations": CampaignState.neutral_locations,
		"event_history": _event_history,
		"battle_count": _battle_count,
	}
	var file := FileAccess.open(SAVE_TEMP_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_TEMP_PATH))
		return false
	var parser := JSON.new()
	var check_file := FileAccess.open(SAVE_TEMP_PATH, FileAccess.READ)
	if check_file == null:
		return false
	var parse_error := parser.parse(check_file.get_as_text())
	check_file.close()
	if parse_error != OK or not parser.data is Dictionary:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_TEMP_PATH))
		return false
	var destination := ProjectSettings.globalize_path(SAVE_PATH)
	var backup := ProjectSettings.globalize_path(SAVE_BACKUP_PATH)
	if FileAccess.file_exists(SAVE_BACKUP_PATH):
		var remove_backup_error := DirAccess.remove_absolute(backup)
		if remove_backup_error != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_TEMP_PATH))
			return false
	if FileAccess.file_exists(SAVE_PATH):
		var rotate_error := DirAccess.rename_absolute(destination, backup)
		if rotate_error != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_TEMP_PATH))
			return false
	var rename_error := DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_TEMP_PATH), destination)
	if rename_error != OK:
		if FileAccess.file_exists(SAVE_BACKUP_PATH) and not FileAccess.file_exists(SAVE_PATH):
			DirAccess.rename_absolute(backup, destination)
		return false
	return true


static func has_saved_world() -> bool:
	return FileAccess.file_exists(SAVE_PATH)
