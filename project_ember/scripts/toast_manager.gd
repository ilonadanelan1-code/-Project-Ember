extends Control
class_name ToastManager

const Palette = preload("res://scripts/art_palette.gd")
const NotificationCatalog = preload("res://scripts/live_world_notification_catalog.gd")
const MAX_TOASTS := 2
const DEFAULT_DURATION := 2.6

signal notification_activated(notification: Dictionary)
signal notification_settings_changed(settings: Dictionary)

var _toasts: Array[Dictionary] = []
var _notifications: Array[Dictionary] = []
var _notification_card_pool: Array[Button] = []
var _notification_card_labels: Array[Label] = []
var _notification_button: Button
var _notification_settings_panel: PanelContainer
var _notification_setting_buttons: Dictionary = {}
var _notification_styles: Dictionary = {}
var _notification_settings: Dictionary = NotificationCatalog.default_settings()
var _notifications_enabled: bool = false
var _next_notification_id: int = 1


func _dp(value: float) -> float:
	var metrics := get_node_or_null("/root/UiMetrics")
	if is_instance_valid(metrics) and metrics.has_method("dp"):
		return float(metrics.call("dp", value))
	return value


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	add_to_group("ember_toast_manager")
	var journal := get_node_or_null("/root/ErrorJournal")
	if is_instance_valid(journal) and journal.has_method("flush_pending_notices"):
		journal.call_deferred("flush_pending_notices", self)


func show_toast(message: String, duration: float = DEFAULT_DURATION, icon_text: String = "•") -> void:
	if message.strip_edges().is_empty():
		return
	var lower_message := message.to_lower()
	if lower_message.contains("ошибка") or lower_message.contains("не удалось") or lower_message.contains("не хватает") or lower_message.contains("недостаточно"):
		var audio_manager := get_node_or_null("/root/AudioManager")
		if is_instance_valid(audio_manager):
			audio_manager.call("play_ui", "ui_error", 0.8)
	while _toasts.size() >= MAX_TOASTS:
		var oldest: Dictionary = _toasts.pop_front()
		var old_panel := oldest.get("panel") as Control
		if is_instance_valid(old_panel):
			old_panel.queue_free()

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate.a = 0.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.UI_BRONZE_DARK.r, Palette.UI_BRONZE_DARK.g, Palette.UI_BRONZE_DARK.b, 0.92)
	style.border_color = Palette.UI_GOLD
	style.set_border_width_all(int(_dp(1.5)))
	style.set_corner_radius_all(int(_dp(8.0)))
	style.content_margin_left = _dp(12.0)
	style.content_margin_right = _dp(12.0)
	style.content_margin_top = _dp(8.0)
	style.content_margin_bottom = _dp(8.0)
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(_dp(8.0)))
	panel.add_child(row)
	var icon := Label.new()
	icon.text = icon_text
	icon.add_theme_font_size_override("font_size", int(_dp(24.0)))
	icon.add_theme_color_override("font_color", Palette.UI_GOLD)
	row.add_child(icon)
	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", int(_dp(14.0)))
	label.add_theme_color_override("font_color", Palette.UI_TEXT)
	label.custom_minimum_size.x = _dp(180.0)
	row.add_child(label)
	add_child(panel)
	_toasts.append({"panel": panel, "remaining": maxf(0.5, duration)})
	_relayout()
	set_process(true)
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.12)


func configure_notifications(settings: Dictionary = {}) -> void:
	_notifications_enabled = true
	_notification_settings = NotificationCatalog.normalize_settings(settings)
	_create_notification_ui()
	_refresh_notification_ui()


func get_notification_settings() -> Dictionary:
	return _notification_settings.duplicate(true)


func _handle_back_request() -> bool:
	if is_instance_valid(_notification_settings_panel) and _notification_settings_panel.visible:
		_notification_settings_panel.visible = false
		return true
	return false


func set_notification_settings(settings: Dictionary) -> void:
	_notification_settings = NotificationCatalog.normalize_settings(settings)
	_remove_disabled_notifications()
	_refresh_notification_ui()


func notify_event(notification_value: Dictionary) -> void:
	if not _notifications_enabled or notification_value.is_empty():
		return
	var priority := str(notification_value.get("priority", NotificationCatalog.PRIORITY_BACKGROUND))
	if not NotificationCatalog.is_priority_enabled(_notification_settings, priority):
		return
	var dedupe_key := str(notification_value.get("dedupe_key", ""))
	if dedupe_key.is_empty():
		dedupe_key = str(notification_value.get("message", "")).strip_edges().to_lower()
	for index in range(_notifications.size()):
		var existing: Dictionary = _notifications[index]
		if str(existing.get("dedupe_key", "")) != dedupe_key:
			continue
		var old_priority := str(existing.get("priority", NotificationCatalog.PRIORITY_BACKGROUND))
		var merged_priority := priority if _priority_rank(priority) < _priority_rank(old_priority) else old_priority
		existing["count"] = mini(999, int(existing.get("count", 1)) + 1)
		existing["priority"] = merged_priority
		if merged_priority == NotificationCatalog.PRIORITY_CRITICAL:
			existing["remaining"] = -1.0
		else:
			existing["remaining"] = NotificationCatalog.NOTIFICATION_LIFETIME_SECONDS
			existing["started"] = false
		if not str(notification_value.get("message", "")).is_empty():
			existing["message"] = str(notification_value.get("message", ""))
		if merged_priority != old_priority:
			_notifications.remove_at(index)
			_insert_notification_sorted(existing)
			if merged_priority == NotificationCatalog.PRIORITY_CRITICAL and old_priority != NotificationCatalog.PRIORITY_CRITICAL:
				_vibrate_for_critical_event()
		else:
			_notifications[index] = existing
		_refresh_notification_ui()
		return

	var record := notification_value.duplicate(true)
	record["id"] = _next_notification_id
	_next_notification_id += 1
	record["count"] = 1
	record["remaining"] = -1.0 if priority == NotificationCatalog.PRIORITY_CRITICAL else NotificationCatalog.NOTIFICATION_LIFETIME_SECONDS
	record["started"] = false
	record["priority"] = priority
	record["dedupe_key"] = dedupe_key
	_insert_notification_sorted(record)
	while _notifications.size() > NotificationCatalog.MAX_QUEUED_NOTIFICATIONS:
		var removable_index := _find_oldest_non_critical_notification()
		if removable_index < 0:
			break
		_notifications.remove_at(removable_index)
	if priority == NotificationCatalog.PRIORITY_CRITICAL:
		_vibrate_for_critical_event()
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("play_notification", priority)
	_refresh_notification_ui()
	set_process(true)


func _vibrate_for_critical_event() -> void:
	if not bool(_notification_settings.get("vibration_critical", true)):
		return
	var haptics := get_node_or_null("/root/Haptics")
	if is_instance_valid(haptics) and haptics.has_method("warn"):
		haptics.call("warn", NotificationCatalog.CRITICAL_VIBRATION_MSEC)


func _insert_notification_sorted(notification: Dictionary) -> void:
	var insert_index := 0
	var new_priority_rank := _priority_rank(str(notification.get("priority", NotificationCatalog.PRIORITY_BACKGROUND)))
	while insert_index < _notifications.size():
		var existing_priority := str(_notifications[insert_index].get("priority", NotificationCatalog.PRIORITY_BACKGROUND))
		if _priority_rank(existing_priority) >= new_priority_rank:
			break
		insert_index += 1
	_notifications.insert(insert_index, notification)


func _priority_rank(priority: String) -> int:
	match priority:
		NotificationCatalog.PRIORITY_CRITICAL:
			return 0
		NotificationCatalog.PRIORITY_IMPORTANT:
			return 1
		_:
			return 2


func _find_oldest_non_critical_notification() -> int:
	for index in range(_notifications.size() - 1, -1, -1):
		if str(_notifications[index].get("priority", "")) != NotificationCatalog.PRIORITY_CRITICAL:
			return index
	return -1


func _create_notification_ui() -> void:
	if is_instance_valid(_notification_button):
		return
	_notification_button = Button.new()
	_notification_button.name = "LiveWorldNotificationBadge"
	_notification_button.text = "УВЕДОМЛЕНИЯ"
	_notification_button.focus_mode = Control.FOCUS_NONE
	_notification_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_notification_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_notification_button.custom_minimum_size = Vector2(_dp(NotificationCatalog.NOTIFICATION_BADGE_WIDTH), _dp(NotificationCatalog.NOTIFICATION_BADGE_HEIGHT))
	_notification_button.anchor_left = 0.96
	_notification_button.anchor_right = 0.96
	_notification_button.anchor_top = 0.135
	_notification_button.anchor_bottom = 0.135
	_notification_button.offset_left = -_dp(NotificationCatalog.NOTIFICATION_BADGE_WIDTH)
	_notification_button.offset_right = 0.0
	_notification_button.offset_top = _dp(2.0)
	_notification_button.offset_bottom = _dp(NotificationCatalog.NOTIFICATION_BADGE_HEIGHT + 2.0)
	_notification_button.add_theme_font_size_override("font_size", int(_dp(12.0)))
	_notification_button.pressed.connect(_toggle_notification_settings)
	add_child(_notification_button)

	for index in range(NotificationCatalog.MAX_VISIBLE_NOTIFICATIONS):
		var card := _create_notification_card(index)
		_notification_card_pool.append(card)
		_notification_card_labels.append(card.get_node("NotificationText") as Label)
		add_child(card)


func _create_notification_card(index: int) -> Button:
	var card := Button.new()
	card.name = "LiveWorldNotificationCard%d" % index
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.text = ""
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var viewport_size := get_viewport_rect().size
	var portrait := viewport_size.x < viewport_size.y
	var card_height := 60.0 if portrait else NotificationCatalog.NOTIFICATION_CARD_HEIGHT
	if portrait:
		card.anchor_left = 0.02
		card.anchor_right = 0.48
		card.offset_left = 0.0
		card.offset_right = 0.0
		card.custom_minimum_size = Vector2(0.0, _dp(card_height))
	else:
		card.anchor_left = 0.5
		card.anchor_right = 0.5
		card.offset_left = -_dp(NotificationCatalog.NOTIFICATION_CARD_WIDTH * 0.5)
		card.offset_right = _dp(NotificationCatalog.NOTIFICATION_CARD_WIDTH * 0.5)
		card.custom_minimum_size = Vector2(_dp(NotificationCatalog.NOTIFICATION_CARD_WIDTH), _dp(card_height))
	card.anchor_top = 0.17
	card.anchor_bottom = 0.17
	var top_offset := _dp(2.0 + float(index) * (card_height + NotificationCatalog.NOTIFICATION_CARD_GAP))
	card.offset_top = top_offset
	card.offset_bottom = top_offset + _dp(card_height)
	card.add_theme_stylebox_override("normal", _make_notification_style(NotificationCatalog.PRIORITY_BACKGROUND))
	card.add_theme_stylebox_override("hover", _make_notification_style(NotificationCatalog.PRIORITY_IMPORTANT))
	card.add_theme_stylebox_override("pressed", _make_notification_style(NotificationCatalog.PRIORITY_CRITICAL))
	var label := Label.new()
	label.name = "NotificationText"
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = _dp(9.0)
	label.offset_right = -_dp(9.0)
	label.offset_top = _dp(4.0)
	label.offset_bottom = -_dp(4.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", int(_dp(12.0)))
	label.add_theme_color_override("font_color", Palette.UI_TEXT)
	card.add_child(label)
	card.pressed.connect(_on_notification_card_pressed.bind(index))
	card.visible = false
	return card


func _make_notification_style(priority: String) -> StyleBoxFlat:
	if _notification_styles.has(priority):
		return _notification_styles[priority] as StyleBoxFlat
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.UI_BRONZE_DARK.r, Palette.UI_BRONZE_DARK.g, Palette.UI_BRONZE_DARK.b, 0.96)
	match priority:
		NotificationCatalog.PRIORITY_CRITICAL:
			style.border_color = Color("#d45c50")
		NotificationCatalog.PRIORITY_IMPORTANT:
			style.border_color = Color("#d7ad63")
		_:
			style.border_color = Color("#777064")
	style.set_border_width_all(int(_dp(1.5)))
	style.set_corner_radius_all(int(_dp(7.0)))
	style.content_margin_left = _dp(7.0)
	style.content_margin_right = _dp(7.0)
	style.content_margin_top = _dp(4.0)
	style.content_margin_bottom = _dp(4.0)
	_notification_styles[priority] = style
	return style


func _refresh_notification_ui() -> void:
	if not _notifications_enabled:
		return
	if not is_instance_valid(_notification_button):
		_create_notification_ui()
	var unread_count := 0
	var has_critical := false
	for notification in _notifications:
		unread_count = mini(999, unread_count + int(notification.get("count", 1)))
		if str(notification.get("priority", "")) == NotificationCatalog.PRIORITY_CRITICAL:
			has_critical = true
	_notification_button.text = ("⚠ " if has_critical else "◆ ") + str(unread_count)

	var visible_count := mini(NotificationCatalog.MAX_VISIBLE_NOTIFICATIONS, _notifications.size())
	for index in range(_notification_card_pool.size()):
		var card := _notification_card_pool[index]
		var card_is_visible: bool = index < visible_count
		card.visible = card_is_visible
		if not card_is_visible:
			continue
		var notification: Dictionary = _notifications[index]
		var priority := str(notification.get("priority", NotificationCatalog.PRIORITY_BACKGROUND))
		var label := _notification_card_labels[index]
		var count := int(notification.get("count", 1))
		var prefix := NotificationCatalog.priority_icon(priority)
		var message := str(notification.get("message", "Событие мира"))
		if message.begins_with("Ход "):
			var separator := message.find(" · ")
			if separator >= 0:
				message = message.substr(separator + 3)
		var count_suffix := "  ×%d" % count if count > 1 else ""
		label.text = "%s %s%s" % [prefix, message, count_suffix]
		card.add_theme_stylebox_override("normal", _make_notification_style(priority))
		card.set_meta("notification_id", int(notification.get("id", -1)))
		if not bool(notification.get("started", false)):
			notification["started"] = true
			_notifications[index] = notification
	
	if not _notifications.is_empty():
		set_process(true)
	elif _toasts.is_empty():
		set_process(false)


func _toggle_notification_settings() -> void:
	if not is_instance_valid(_notification_settings_panel):
		_create_notification_settings_panel()
	_notification_settings_panel.visible = not _notification_settings_panel.visible


func _create_notification_settings_panel() -> void:
	_notification_settings_panel = PanelContainer.new()
	_notification_settings_panel.name = "LiveWorldNotificationSettings"
	_notification_settings_panel.anchor_left = 0.5
	_notification_settings_panel.anchor_right = 0.5
	_notification_settings_panel.anchor_top = 0.17
	_notification_settings_panel.anchor_bottom = 0.17
	_notification_settings_panel.offset_left = -_dp(NotificationCatalog.SETTINGS_PANEL_WIDTH * 0.5)
	_notification_settings_panel.offset_right = _dp(NotificationCatalog.SETTINGS_PANEL_WIDTH * 0.5)
	_notification_settings_panel.offset_top = _dp(3.0)
	_notification_settings_panel.offset_bottom = _dp(NotificationCatalog.SETTINGS_PANEL_HEIGHT + 3.0)
	_notification_settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_notification_settings_panel.add_theme_stylebox_override("panel", _make_notification_style(NotificationCatalog.PRIORITY_IMPORTANT))
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(_dp(3.0)))
	_notification_settings_panel.add_child(layout)
	var title := Label.new()
	title.text = "УВЕДОМЛЕНИЯ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", int(_dp(12.0)))
	title.add_theme_color_override("font_color", Palette.UI_GOLD)
	layout.add_child(title)
	_add_notification_setting(layout, "critical", "Критичные события")
	_add_notification_setting(layout, "important", "Важные события")
	_add_notification_setting(layout, "background", "Фоновые события")
	_add_notification_setting(layout, "vibration_critical", "Вибрация для критичных")
	var close_button := Button.new()
	close_button.text = "ГОТОВО"
	close_button.custom_minimum_size.y = _dp(48.0)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.mouse_filter = Control.MOUSE_FILTER_STOP
	close_button.pressed.connect(func() -> void: _notification_settings_panel.visible = false)
	layout.add_child(close_button)
	add_child(_notification_settings_panel)
	_notification_settings_panel.visible = false


func _add_notification_setting(parent: VBoxContainer, key: String, label_text: String) -> void:
	var toggle := CheckButton.new()
	toggle.text = label_text
	toggle.button_pressed = bool(_notification_settings.get(key, false))
	toggle.custom_minimum_size.y = _dp(48.0)
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	toggle.add_theme_font_size_override("font_size", int(_dp(12.0)))
	toggle.toggled.connect(_on_notification_setting_toggled.bind(key))
	parent.add_child(toggle)
	_notification_setting_buttons[key] = toggle


func _on_notification_setting_toggled(enabled: bool, key: String) -> void:
	_notification_settings[key] = enabled
	if key != "vibration_critical":
		_remove_disabled_notifications()
	_refresh_notification_ui()
	notification_settings_changed.emit(get_notification_settings())


func _remove_disabled_notifications() -> void:
	for index in range(_notifications.size() - 1, -1, -1):
		var priority := str(_notifications[index].get("priority", NotificationCatalog.PRIORITY_BACKGROUND))
		if not bool(_notification_settings.get(priority, false)):
			_notifications.remove_at(index)


func _on_notification_card_pressed(pool_index: int) -> void:
	if pool_index < 0 or pool_index >= _notification_card_pool.size():
		return
	var notification_id := int(_notification_card_pool[pool_index].get_meta("notification_id", -1))
	if notification_id < 0:
		return
	for index in range(_notifications.size()):
		if int(_notifications[index].get("id", -1)) != notification_id:
			continue
		var notification: Dictionary = _notifications[index].duplicate(true)
		_notifications.remove_at(index)
		_refresh_notification_ui()
		notification_activated.emit(notification)
		return


func _process(delta: float) -> void:
	var toasts_changed := false
	for index in range(_toasts.size() - 1, -1, -1):
		var entry: Dictionary = _toasts[index]
		entry["remaining"] = float(entry.get("remaining", 0.0)) - delta
		if float(entry.get("remaining", 0.0)) <= 0.0:
			var panel := entry.get("panel") as Control
			if is_instance_valid(panel):
				panel.queue_free()
			_toasts.remove_at(index)
			toasts_changed = true
		else:
			_toasts[index] = entry
	if toasts_changed:
		_relayout()

	var notifications_changed := false
	var notification_index := 0
	while notification_index < _notifications.size():
		var notification: Dictionary = _notifications[notification_index]
		if str(notification.get("priority", "")) != NotificationCatalog.PRIORITY_CRITICAL:
			notification["remaining"] = float(notification.get("remaining", NotificationCatalog.NOTIFICATION_LIFETIME_SECONDS)) - delta
			if float(notification.get("remaining", 0.0)) <= 0.0:
				_notifications.remove_at(notification_index)
				notifications_changed = true
				continue
			_notifications[notification_index] = notification
		notification_index += 1
	if notifications_changed:
		_refresh_notification_ui()
	if _toasts.is_empty() and _notifications.is_empty():
		set_process(false)


func _relayout() -> void:
	for index in range(_toasts.size()):
		var panel := _toasts[index].get("panel") as Control
		if not is_instance_valid(panel):
			continue
		panel.anchor_left = 0.5
		panel.anchor_right = 0.5
		panel.anchor_top = 0.0
		panel.anchor_bottom = 0.0
		panel.offset_left = -_dp(160.0)
		panel.offset_right = _dp(160.0)
		var top := _dp(12.0 + float(index) * 64.0)
		panel.offset_top = top
		panel.offset_bottom = top + _dp(56.0)


func get_toast_count() -> int:
	return _toasts.size()


func get_notification_count() -> int:
	return _notifications.size()
