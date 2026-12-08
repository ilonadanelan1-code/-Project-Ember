extends PanelContainer
class_name SettingsPanel

const Palette = preload("res://scripts/art_palette.gd")
var pause_game_on_open: bool = false
var _paused_tree_here: bool = false
var _quality_option: OptionButton
var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _ui_volume_slider: HSlider
var _voices_volume_slider: HSlider
var _background_audio_toggle: CheckButton
var _music_background_toggle: CheckButton
var _x4_muffle_toggle: CheckButton
var _scale_slider: HSlider
var _fps_toggle: CheckButton
var _vibration_toggle: CheckButton
var _hero_abilities_test_toggle: CheckButton
var _camera_slider: HSlider
var _city_defense_option: OptionButton
var _modal_input_shield: ColorRect
func _ready() -> void:
	anchor_left = 0.06
	anchor_top = 0.04
	anchor_right = 0.94
	anchor_bottom = 0.96
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = maxi(z_index, 80)
	_create_modal_input_shield()
	_build_contents()
func _create_modal_input_shield() -> void:
	var parent := get_parent()
	if not is_instance_valid(parent):
		return
	_modal_input_shield = ColorRect.new()
	_modal_input_shield.name = "SettingsPanelInputShield"
	_modal_input_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_input_shield.color = Color(0.0, 0.0, 0.0, 0.0)
	_modal_input_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_input_shield.process_mode = Node.PROCESS_MODE_ALWAYS
	_modal_input_shield.z_index = z_index - 1
	_modal_input_shield.visible = false
	parent.add_child(_modal_input_shield)
	parent.move_child(_modal_input_shield, get_index())
func open_panel() -> void:
	if pause_game_on_open and not get_tree().paused:
		get_tree().paused = true
		_paused_tree_here = true
	visible = true
	if is_instance_valid(_modal_input_shield):
		_modal_input_shield.visible = true
func close_panel() -> void:
	visible = false
	if is_instance_valid(_modal_input_shield):
		_modal_input_shield.visible = false
	if _paused_tree_here:
		get_tree().paused = false
		_paused_tree_here = false
func _release_pause_ownership() -> void:
	# The game controller owns the pause after an Android background transition.
	# Closing this panel must not undo the pause requested by the OS lifecycle.
	_paused_tree_here = false
func _exit_tree() -> void:
	if is_instance_valid(_modal_input_shield):
		_modal_input_shield.queue_free()

func _build_contents() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(14.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(14.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(12.0)))
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	margin.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "НАСТРОЙКИ"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", int(UiMetrics.dp(22.0)))
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.mouse_filter = Control.MOUSE_FILTER_STOP
	close_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	close_button.custom_minimum_size = Vector2(UiMetrics.dp(120.0), UiMetrics.dp(48.0))
	close_button.pressed.connect(close_panel)
	header.add_child(close_button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var settings := VBoxContainer.new()
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_theme_constant_override("separation", int(UiMetrics.dp(7.0)))
	scroll.add_child(settings)
	_add_section_label(settings, "ГРАФИКА")
	_quality_option = OptionButton.new()
	_quality_option.focus_mode = Control.FOCUS_NONE
	_quality_option.mouse_filter = Control.MOUSE_FILTER_STOP
	_quality_option.custom_minimum_size.y = UiMetrics.dp(48.0)
	_quality_option.add_item("Низкое", GameSettings.GraphicsQuality.LOW)
	_quality_option.add_item("Среднее", GameSettings.GraphicsQuality.MEDIUM)
	_quality_option.add_item("Высокое", GameSettings.GraphicsQuality.HIGH)
	_quality_option.select(GameSettings.graphics_quality)
	_quality_option.item_selected.connect(_on_quality_selected)
	settings.add_child(_quality_option)
	_add_section_label(settings, "ЗВУК")
	_master_slider = _add_slider(settings, "Общая громкость", 0.0, 1.0, GameSettings.master_volume, func(value: float) -> void: GameSettings.set_master_volume(value))
	_music_slider = _add_slider(settings, "Музыка", 0.0, 1.0, GameSettings.music_volume, func(value: float) -> void: GameSettings.set_music_volume(value))
	_sfx_slider = _add_slider(settings, "Эффекты", 0.0, 1.0, GameSettings.sfx_volume, func(value: float) -> void: GameSettings.set_sfx_volume(value))
	_ui_volume_slider = _add_slider(settings, "Интерфейс", 0.0, 1.0, GameSettings.ui_volume, func(value: float) -> void: GameSettings.set_ui_volume(value))
	_voices_volume_slider = _add_slider(settings, "Голоса", 0.0, 1.0, GameSettings.voices_volume, func(value: float) -> void: GameSettings.set_voices_volume(value))
	_background_audio_toggle = CheckButton.new()
	_background_audio_toggle.text = "Звук при сворачивании"
	_background_audio_toggle.button_pressed = GameSettings.sound_on_background
	_background_audio_toggle.focus_mode = Control.FOCUS_NONE
	_background_audio_toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_background_audio_toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_background_audio_toggle.custom_minimum_size.y = UiMetrics.dp(48.0)
	_background_audio_toggle.toggled.connect(GameSettings.set_sound_on_background)
	settings.add_child(_background_audio_toggle)
	_music_background_toggle = CheckButton.new()
	_music_background_toggle.text = "Отключить музыку при сворачивании"
	_music_background_toggle.button_pressed = GameSettings.disable_music_on_background
	_music_background_toggle.focus_mode = Control.FOCUS_NONE
	_music_background_toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_music_background_toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_music_background_toggle.custom_minimum_size.y = UiMetrics.dp(48.0)
	_music_background_toggle.toggled.connect(GameSettings.set_disable_music_on_background)
	settings.add_child(_music_background_toggle)
	_x4_muffle_toggle = CheckButton.new()
	_x4_muffle_toggle.text = "Приглушать звук на скорости ×4"
	_x4_muffle_toggle.button_pressed = GameSettings.muffle_sounds_at_x4
	_x4_muffle_toggle.focus_mode = Control.FOCUS_NONE
	_x4_muffle_toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_x4_muffle_toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_x4_muffle_toggle.custom_minimum_size.y = UiMetrics.dp(48.0)
	_x4_muffle_toggle.toggled.connect(GameSettings.set_muffle_sounds_at_x4)
	settings.add_child(_x4_muffle_toggle)
	_add_section_label(settings, "УПРАВЛЕНИЕ И ИНТЕРФЕЙС")
	_scale_slider = _add_slider(settings, "Масштаб интерфейса", 0.8, 1.6, GameSettings.ui_scale, func(value: float) -> void: GameSettings.set_ui_scale(value))
	_camera_slider = _add_slider(settings, "Скорость камеры", 0.5, 2.0, GameSettings.camera_speed, func(value: float) -> void: GameSettings.set_camera_speed(value))
	_fps_toggle = CheckButton.new()
	_fps_toggle.text = "Показывать FPS и статистику"
	_fps_toggle.button_pressed = GameSettings.show_fps_overlay
	_fps_toggle.focus_mode = Control.FOCUS_NONE
	_fps_toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_fps_toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_fps_toggle.custom_minimum_size.y = UiMetrics.dp(48.0)
	_fps_toggle.toggled.connect(GameSettings.set_show_fps_overlay)
	settings.add_child(_fps_toggle)
	_vibration_toggle = CheckButton.new()
	_vibration_toggle.text = "Вибрация"
	_vibration_toggle.button_pressed = GameSettings.vibration_enabled
	_vibration_toggle.focus_mode = Control.FOCUS_NONE
	_vibration_toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_vibration_toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_vibration_toggle.custom_minimum_size.y = UiMetrics.dp(48.0)
	_vibration_toggle.toggled.connect(GameSettings.set_vibration_enabled)
	settings.add_child(_vibration_toggle)
	_add_section_label(settings, "ТЕСТИРОВАНИЕ")
	_hero_abilities_test_toggle = CheckButton.new()
	_hero_abilities_test_toggle.name = "HeroAbilitiesTestToggle"
	_hero_abilities_test_toggle.text = "Способности героев (тест)"
	_hero_abilities_test_toggle.button_pressed = GameSettings.hero_abilities_enabled
	_hero_abilities_test_toggle.focus_mode = Control.FOCUS_NONE
	_hero_abilities_test_toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_hero_abilities_test_toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hero_abilities_test_toggle.custom_minimum_size.y = UiMetrics.dp(48.0)
	_hero_abilities_test_toggle.toggled.connect(GameSettings.set_hero_abilities_enabled)
	settings.add_child(_hero_abilities_test_toggle)
	var abilities_help := Label.new()
	abilities_help.text = "Показывает панель способностей в тактическом бою. Выбор сохраняется в настройках устройства отдельно от кампании."
	abilities_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	abilities_help.add_theme_font_size_override("font_size", int(UiMetrics.dp(12.0)))
	abilities_help.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	settings.add_child(abilities_help)
	_add_section_label(settings, "ОБОРОНА ГОРОДОВ")
	_city_defense_option = OptionButton.new()
	_city_defense_option.focus_mode = Control.FOCUS_NONE
	_city_defense_option.mouse_filter = Control.MOUSE_FILTER_STOP
	_city_defense_option.custom_minimum_size.y = UiMetrics.dp(48.0)
	_city_defense_option.add_item("Автобой", 0)
	_city_defense_option.add_item("Ручной бой", 1)
	_city_defense_option.select(1 if CampaignState.city_defense_mode == "manual" else 0)
	_city_defense_option.item_selected.connect(_on_city_defense_mode_selected)
	settings.add_child(_city_defense_option)
	var defense_help := Label.new()
	defense_help.text = "Автобой разрешает ИИ рассчитывать осады без паузы. Ручной бой открывает тактическую битву при нападении на твой город."
	defense_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	defense_help.add_theme_font_size_override("font_size", int(UiMetrics.dp(12.0)))
	defense_help.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	settings.add_child(defense_help)
	_add_section_label(settings, "ДИАГНОСТИКА")
	var copy_log_button := Button.new()
	copy_log_button.text = "СКОПИРОВАТЬ ЖУРНАЛ ОШИБОК"
	copy_log_button.focus_mode = Control.FOCUS_NONE
	copy_log_button.mouse_filter = Control.MOUSE_FILTER_STOP
	copy_log_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy_log_button.custom_minimum_size.y = UiMetrics.dp(48.0)
	copy_log_button.pressed.connect(_copy_error_log)
	settings.add_child(copy_log_button)
	var diagnostics_help := Label.new()
	diagnostics_help.text = "Журнал хранится в данных приложения. Кнопка копирует последние ошибки и предупреждения (не более 128 КБ)."
	diagnostics_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diagnostics_help.add_theme_font_size_override("font_size", int(UiMetrics.dp(12.0)))
	diagnostics_help.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	settings.add_child(diagnostics_help)
func _copy_error_log() -> void:
	var journal := get_node_or_null("/root/ErrorJournal")
	if not is_instance_valid(journal) or not journal.has_method("copy_log_to_clipboard"):
		return
	if bool(journal.call("copy_log_to_clipboard")):
		var toast := get_tree().get_first_node_in_group("ember_toast_manager")
		if is_instance_valid(toast) and toast.has_method("show_toast"):
			toast.call("show_toast", "Журнал диагностики скопирован.", 2.4, "✓")
func _add_section_label(parent: VBoxContainer, text_value: String) -> void:
	var label := Label.new()
	label.text = text_value
	label.add_theme_color_override("font_color", Palette.UI_GOLD)
	label.add_theme_font_size_override("font_size", int(UiMetrics.dp(14.0)))
	parent.add_child(label)
func _add_slider(parent: VBoxContainer, title: String, minimum: float, maximum: float, initial: float, callback: Callable) -> HSlider:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", int(UiMetrics.dp(2.0)))
	parent.add_child(group)
	var label := Label.new()
	label.text = "%s · %d%%" % [title, roundi(initial * 100.0)]
	label.add_theme_font_size_override("font_size", int(UiMetrics.dp(14.0)))
	group.add_child(label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.05
	slider.value = initial
	slider.custom_minimum_size = Vector2(0.0, UiMetrics.dp(48.0))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void:
		label.text = "%s · %d%%" % [title, roundi(value * 100.0)]
		callback.call(value)
	)
	group.add_child(slider)
	return slider
func _on_quality_selected(index: int) -> void:
	GameSettings.set_graphics_quality(_quality_option.get_item_id(index))



func _on_city_defense_mode_selected(index: int) -> void:
	CampaignState.set_city_defense_mode("manual" if index == 1 else "auto")
