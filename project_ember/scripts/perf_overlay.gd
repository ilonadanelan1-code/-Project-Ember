extends CanvasLayer
class_name PerfOverlay

const UiThemeScript = preload("res://scripts/ui_theme.gd")
const Palette = preload("res://scripts/art_palette.gd")
const PerformanceReportScript = preload("res://scripts/performance_report.gd")
const PerformanceBenchmarkScript = preload("res://scripts/performance_benchmark.gd")

const SAMPLE_INTERVAL_MSEC := 500
const TAP_DEBOUNCE_MSEC := 350
const REPORT_WINDOW_MS := 5000
const MEMORY_CHECKPOINT_MINUTES: Array[int] = [1, 5, 10]
const MEMORY_CHECKPOINT_WINDOW_MSEC := 5000

var _label: Label
var _panel: PanelContainer
var _root_control: Control
var _scroll_container: ScrollContainer
var _collapse_button: Button
var _restore_button: Button
var _live_world_mode: bool = false
var _panel_expanded: bool = true
var _copy_button: Button
var _benchmark_button: Button
var _benchmark_status_label: RichTextLabel
var _feedback_label: Label
var _benchmark_runner: RefCounted
var _benchmark_active: bool = false
var _benchmark_stage_advance_queued: bool = false
var _benchmark_finalize_queued: bool = false
var _last_benchmark_report_text: String = ""
var _last_memory_sample_msec: int = -1
var _sample_times: Array[int] = []
var _fps_samples: Array[float] = []
var _time_process_samples_ms: Array[float] = []
var _frame_sample_times: Array[int] = []
var _frame_ms_samples: Array[float] = []
var _last_frame_ms: float = 0.0
var _feedback_until_ms: int = 0
var _last_action_msec: int = 0
var _performance_tracker: RefCounted
var _last_overlay_touch_msec: int = -10000
var _last_overlay_touch_position: Vector2 = Vector2.ZERO
var _memory_sample_initialized: bool = false
var _session_started_msec: int = -1
var _memory_checkpoint_index: int = 0
var _memory_checkpoint_samples: Array[Dictionary] = []
var _ram_static_current_bytes: int = 0
var _ram_static_start_bytes: int = 0
var _ram_static_peak_bytes: int = 0
var _video_memory_current_bytes: int = 0
var _video_memory_start_bytes: int = 0
var _video_memory_peak_bytes: int = 0
var _texture_memory_current_bytes: int = 0
var _texture_memory_start_bytes: int = 0
var _texture_memory_peak_bytes: int = 0
var _buffer_memory_current_bytes: int = 0
var _buffer_memory_start_bytes: int = 0
var _buffer_memory_peak_bytes: int = 0
var _object_count_current: int = 0
var _object_count_start: int = 0
var _object_count_peak: int = 0
var _resource_count_current: int = 0
var _resource_count_start: int = 0
var _resource_count_peak: int = 0
var _node_count_current: int = 0
var _node_count_start: int = 0
var _node_count_peak: int = 0
var _orphan_node_count_current: int = 0
var _orphan_node_count_start: int = 0
var _orphan_node_count_peak: int = 0


func _ready() -> void:
	_session_started_msec = Time.get_ticks_msec()
	if _live_world_mode:
		add_to_group("live_world_performance_overlay")
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

	var safe_area := SafeAreaContainer.new()
	add_child(safe_area)
	var root := safe_area.get_content_root()
	_root_control = root

	_panel = PanelContainer.new()
	_panel.name = "PerformancePanel"
	_panel.anchor_left = 0.0
	_panel.anchor_top = 1.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = UiMetrics.dp(4.0)
	_panel.offset_top = -UiMetrics.dp(440.0)
	_panel.offset_right = UiMetrics.dp(324.0)
	_panel.offset_bottom = -UiMetrics.dp(148.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.clip_contents = true
	_panel.theme = UiThemeScript.create_theme(GameSettings.ui_scale)
	root.add_child(_panel)

	var panel_margin := MarginContainer.new()
	panel_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for margin_name in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		panel_margin.add_theme_constant_override(margin_name, int(UiMetrics.dp(7.0)))
	_panel.add_child(panel_margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_margin.add_child(layout)

	_scroll_container = ScrollContainer.new()
	_scroll_container.name = "PerformanceReportScroll"
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_scroll_container)

	# ScrollContainer supports one content child. Keep metrics and status in one VBox.
	var report_content := VBoxContainer.new()
	report_content.name = "PerformanceReportContent"
	report_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	report_content.add_theme_constant_override("separation", int(UiMetrics.dp(7.0)))
	_scroll_container.add_child(report_content)

	_label = Label.new()
	_label.name = "PerformanceMetrics"
	_label.add_theme_font_size_override("font_size", int(UiMetrics.dp(11.0)))
	_label.add_theme_constant_override("line_spacing", int(UiMetrics.dp(5.0)))
	_label.add_theme_color_override("font_color", Palette.UI_TEXT)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	report_content.add_child(_label)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	layout.add_child(actions)

	_copy_button = Button.new()
	_copy_button.name = "CopyPerformanceReport"
	_copy_button.text = "СКОПИРОВАТЬ ОТЧЁТ"
	_copy_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_copy_button.focus_mode = Control.FOCUS_NONE
	_copy_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_copy_button.custom_minimum_size = Vector2(UiMetrics.dp(166.0), UiMetrics.dp(48.0))
	_copy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_copy_button.add_theme_font_size_override("font_size", int(UiMetrics.dp(12.0)))
	_copy_button.button_down.connect(_do_action.bind("copy"))
	actions.add_child(_copy_button)

	_collapse_button = Button.new()
	_collapse_button.name = "CollapsePerformancePanel"
	_collapse_button.text = "Скрыть"
	_collapse_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_collapse_button.focus_mode = Control.FOCUS_NONE
	_collapse_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_collapse_button.custom_minimum_size = Vector2(UiMetrics.dp(62.0), UiMetrics.dp(52.0))
	_collapse_button.add_theme_font_size_override("font_size", int(UiMetrics.dp(12.0)))
	_collapse_button.button_down.connect(_do_action.bind("toggle"))
	actions.add_child(_collapse_button)

	_benchmark_button = Button.new()
	_benchmark_button.name = "RunPerformanceBenchmark"
	_benchmark_button.text = "ЗАПУСТИТЬ ТЕСТ 60 С"
	_benchmark_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_benchmark_button.focus_mode = Control.FOCUS_NONE
	_benchmark_button.custom_minimum_size = Vector2(0.0, UiMetrics.dp(48.0))
	_benchmark_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_benchmark_button.add_theme_font_size_override("font_size", int(UiMetrics.dp(12.0)))
	_benchmark_button.button_down.connect(_do_action.bind("benchmark"))
	_benchmark_button.visible = _live_world_mode
	layout.add_child(_benchmark_button)

	_benchmark_status_label = RichTextLabel.new()
	_benchmark_status_label.name = "PerformanceBenchmarkStatus"
	_benchmark_status_label.bbcode_enabled = true
	_benchmark_status_label.fit_content = true
	_benchmark_status_label.scroll_active = false
	_benchmark_status_label.custom_minimum_size = Vector2(0.0, UiMetrics.dp(28.0))
	_benchmark_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_benchmark_status_label.add_theme_font_size_override("normal_font_size", int(UiMetrics.dp(11.0)))
	report_content.add_child(_benchmark_status_label)

	_feedback_label = Label.new()
	_feedback_label.name = "CopyFeedback"
	_feedback_label.add_theme_font_size_override("font_size", int(UiMetrics.dp(12.0)))
	_feedback_label.add_theme_color_override("font_color", Color("#8BCF9A"))
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(_feedback_label)

	_restore_button = Button.new()
	_restore_button.name = "RestorePerformancePanel"
	_restore_button.text = "FPS"
	_restore_button.anchor_left = 0.0
	_restore_button.anchor_top = 1.0
	_restore_button.anchor_right = 0.0
	_restore_button.anchor_bottom = 1.0
	_restore_button.offset_left = UiMetrics.dp(4.0)
	_restore_button.offset_top = -UiMetrics.dp(146.0)
	_restore_button.offset_right = UiMetrics.dp(64.0)
	_restore_button.offset_bottom = -UiMetrics.dp(98.0)
	_restore_button.custom_minimum_size = Vector2(UiMetrics.dp(60.0), UiMetrics.dp(48.0))
	_restore_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_restore_button.focus_mode = Control.FOCUS_NONE
	_restore_button.add_theme_font_size_override("font_size", int(UiMetrics.dp(12.0)))
	_restore_button.button_down.connect(_do_action.bind("toggle"))
	root.add_child(_restore_button)
	root.resized.connect(_update_panel_layout)
	_update_panel_layout()
	_restore_button.visible = false
	_benchmark_runner = PerformanceBenchmarkScript.new()

	visible = true if _live_world_mode else GameSettings.show_fps_overlay
	if _live_world_mode:
		_panel_expanded = false
		_panel.visible = false
		_restore_button.visible = true
	_record_sample()
	_last_memory_sample_msec = Time.get_ticks_msec()
	_update_text()


func _update_panel_layout() -> void:
	if not is_instance_valid(_root_control) or not is_instance_valid(_panel):
		return
	var viewport_size := _root_control.size
	var panel_width := minf(UiMetrics.dp(320.0), maxf(UiMetrics.dp(220.0), viewport_size.x - UiMetrics.dp(8.0)))
	var panel_height := minf(maxf(UiMetrics.dp(188.0), viewport_size.y * 0.46), maxf(UiMetrics.dp(188.0), viewport_size.y - UiMetrics.dp(188.0)))
	var bottom_reserve := UiMetrics.dp(148.0)
	_panel.anchor_left = 0.0
	_panel.anchor_top = 1.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = UiMetrics.dp(4.0)
	_panel.offset_right = UiMetrics.dp(4.0) + panel_width
	_panel.offset_top = -(bottom_reserve + panel_height)
	_panel.offset_bottom = -bottom_reserve
	if is_instance_valid(_restore_button):
		_restore_button.anchor_left = 0.0
		_restore_button.anchor_top = 1.0
		_restore_button.anchor_right = 0.0
		_restore_button.anchor_bottom = 1.0
		_restore_button.offset_left = UiMetrics.dp(4.0)
		_restore_button.offset_right = UiMetrics.dp(64.0)
		_restore_button.offset_top = -UiMetrics.dp(146.0)
		_restore_button.offset_bottom = -UiMetrics.dp(98.0)


func _exit_tree() -> void:
	if _benchmark_active and _benchmark_runner != null and bool(_benchmark_runner.call("is_running")):
		_benchmark_runner.call("cancel")
	_benchmark_active = false


func _notification(what: int) -> void:
	# Android multi-window/PiP can emit FOCUS_OUT while the game remains visible
	# and continues rendering. Do not truncate a real-game benchmark for that
	# notification; a real background pause still cancels it below.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if _benchmark_active and _benchmark_runner != null:
			_benchmark_runner.call("cancel")
			_on_benchmark_finished()
			var controller_node := get_tree().get_first_node_in_group("live_world_controller")
			if is_instance_valid(controller_node) and controller_node.has_method("get_performance_benchmark_state") and controller_node.has_method("set_performance_benchmark_state"):
				var restored_state: Dictionary = controller_node.call("get_performance_benchmark_state")
				restored_state["simulation_running"] = false
				controller_node.call("set_performance_benchmark_state", restored_state)


func _do_action(action: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_action_msec < TAP_DEBOUNCE_MSEC:
		return
	_last_action_msec = now
	if action == "copy":
		_copy_report()
	elif action == "benchmark":
		_toggle_benchmark()
	elif action == "toggle" and _benchmark_active:
		_toggle_benchmark()
	else:
		_toggle_panel()


# Lag-proof direct hit test: works even when the frame rate collapses and the
# GUI pipeline drops or delays a press during pinch-zoom.
func _input(event: InputEvent) -> void:
	var input_started_usec := Time.get_ticks_usec()
	var pressed_at := Vector2.ZERO
	var is_touch := false
	if event is InputEventScreenTouch and event.pressed:
		pressed_at = event.position
		is_touch = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed_at = event.position
		# Ignore the synthetic mouse press corresponding to a touch already
		# handled directly above. This prevents a second action from being fired.
		if Time.get_ticks_msec() - _last_overlay_touch_msec <= 350 and pressed_at.distance_to(_last_overlay_touch_position) <= UiMetrics.dp(36.0):
			get_viewport().set_input_as_handled()
			_record_input_usec(input_started_usec)
			return
	else:
		return
	if visible:
		var action := ""
		if is_instance_valid(_panel) and _panel.visible:
			if is_instance_valid(_copy_button) and _copy_button.get_global_rect().has_point(pressed_at):
				action = "copy"
			elif is_instance_valid(_benchmark_button) and _benchmark_button.visible and _benchmark_button.get_global_rect().has_point(pressed_at):
				action = "benchmark"
			elif is_instance_valid(_collapse_button) and _collapse_button.get_global_rect().has_point(pressed_at):
				action = "toggle"
		elif is_instance_valid(_restore_button) and _restore_button.visible and _restore_button.get_global_rect().has_point(pressed_at):
			action = "toggle"
		if not action.is_empty():
			_do_action(action)
			if is_touch:
				_last_overlay_touch_msec = Time.get_ticks_msec()
				_last_overlay_touch_position = pressed_at
			get_viewport().set_input_as_handled()
	_record_input_usec(input_started_usec)


func set_performance_tracker(tracker: RefCounted) -> void:
	_performance_tracker = tracker


func _record_input_usec(started_usec: int) -> void:
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "Ввод · PerfOverlay", Time.get_ticks_usec() - started_usec)


func get_touch_ui_controls() -> Array[Control]:
	var controls: Array[Control] = []
	if is_instance_valid(_panel):
		_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		controls.append(_panel)
	if is_instance_valid(_restore_button):
		_restore_button.mouse_filter = Control.MOUSE_FILTER_STOP
		_restore_button.focus_mode = Control.FOCUS_NONE
		controls.append(_restore_button)
	return controls


func set_live_world_mode(enabled: bool) -> void:
	_live_world_mode = enabled
	if enabled:
		add_to_group("live_world_performance_overlay")
	else:
		remove_from_group("live_world_performance_overlay")
	_panel_expanded = not enabled
	if is_inside_tree():
		visible = true if enabled else GameSettings.show_fps_overlay
		if is_instance_valid(_panel):
			_panel.visible = _panel_expanded
		if is_instance_valid(_restore_button):
			_restore_button.visible = not _panel_expanded
		if is_instance_valid(_benchmark_button):
			_benchmark_button.visible = enabled


func _toggle_benchmark() -> void:
	if _benchmark_runner == null:
		return
	if _benchmark_active:
		_benchmark_runner.call("cancel")
		_benchmark_active = false
		_benchmark_stage_advance_queued = false
		_benchmark_finalize_queued = false
		_on_benchmark_finished()
		return
	if not _live_world_mode:
		_set_benchmark_status("[color=#e3a15a]Стенд запускается в режиме Live World.[/color]")
		return
	var map_node := get_tree().get_first_node_in_group("live_world_strategy_map")
	var controller_node := get_tree().get_first_node_in_group("live_world_controller")
	if not is_instance_valid(map_node) or not is_instance_valid(controller_node):
		_set_benchmark_status("[color=#e36c60]Нет активной карты или контроллера Live World.[/color]")
		return
	if not bool(_benchmark_runner.call("start", map_node, controller_node)):
		_set_benchmark_status("[color=#e36c60]Не удалось запустить стенд. Проверь режим Live World.[/color]")
		return
	_last_benchmark_report_text = ""
	_benchmark_stage_advance_queued = false
	_benchmark_finalize_queued = false
	_benchmark_active = true
	_benchmark_button.text = "ОТМЕНИТЬ ТЕСТ"
	_panel_expanded = false
	_panel.visible = false
	_restore_button.visible = true
	_restore_button.text = "СТОП"
	_set_benchmark_status("[color=#e4c487]Тест выполняется 60 секунд. Панель свёрнута для точного замера.[/color]")


func _process_benchmark_frame(delta: float) -> void:
	var update_value: Variant = _benchmark_runner.call("process_frame", delta)
	if update_value is Dictionary and bool((update_value as Dictionary).get("stage_transition_pending", false)) and not _benchmark_stage_advance_queued:
		_benchmark_stage_advance_queued = true
		call_deferred("_advance_benchmark_stage")


func _advance_benchmark_stage() -> void:
	_benchmark_stage_advance_queued = false
	if not _benchmark_active or _benchmark_runner == null:
		return
	var advance_value: Variant = _benchmark_runner.call("advance_pending_stage")
	if advance_value is Dictionary and bool((advance_value as Dictionary).get("finish_pending", false)) and not _benchmark_finalize_queued:
		_benchmark_finalize_queued = true
		call_deferred("_finalize_benchmark_deferred")


func _finalize_benchmark_deferred() -> void:
	_benchmark_finalize_queued = false
	if _benchmark_runner != null and _benchmark_runner.has_method("finalize_pending"):
		_benchmark_runner.call("finalize_pending")
	_benchmark_active = false
	_on_benchmark_finished()


func _on_benchmark_finished() -> void:
	_benchmark_active = false
	_panel_expanded = true
	if is_instance_valid(_panel):
		_panel.visible = true
	if is_instance_valid(_restore_button):
		_restore_button.visible = false
		_restore_button.text = "FPS"
	if is_instance_valid(_benchmark_button):
		_benchmark_button.visible = _live_world_mode
		_benchmark_button.text = "ПОВТОРИТЬ ТЕСТ 60 С"
	_last_benchmark_report_text = str(_benchmark_runner.call("get_last_report_text"))
	var result_path := str(_benchmark_runner.call("get_saved_report_path"))
	if not _last_benchmark_report_text.is_empty():
		var completed := bool((_benchmark_runner.call("get_last_result") as Dictionary).get("completed", false))
		var result_color := "#8bcf9a" if not result_path.is_empty() else "#e36c60"
		var result_message := "Тест завершён. Отчёт сохранён: %s" % result_path if completed and not result_path.is_empty() else ("Тест прерван. Частичный отчёт: %s" % result_path if not completed and not result_path.is_empty() else "Не удалось сохранить файл отчёта.")
		_set_benchmark_status("[color=%s]%s[/color]\n%s" % [result_color, result_message, _format_benchmark_result_markup()])
	else:
		var status := str(_benchmark_runner.call("get_status_text"))
		_set_benchmark_status("[color=#e3a15a]%s[/color]" % status)


func _format_benchmark_result_markup() -> String:
	if _benchmark_runner == null:
		return ""
	var result_value: Variant = _benchmark_runner.call("get_last_result")
	if not result_value is Dictionary:
		return ""
	var stages_value: Variant = (result_value as Dictionary).get("stages", [])
	if not stages_value is Array:
		return ""
	var lines := PackedStringArray()
	for stage_value in stages_value:
		if not stage_value is Dictionary:
			continue
		var stage: Dictionary = stage_value
		var metrics_value: Variant = stage.get("metrics", {})
		if not metrics_value is Dictionary:
			continue
		var metrics: Dictionary = metrics_value
		var budgets_value: Variant = metrics.get("budgets", {})
		if not budgets_value is Dictionary:
			continue
		lines.append("[b]%s[/b]" % str(stage.get("title", "Этап")))
		lines.append("FPS %.1f · кадр p50/p95/p99 %.1f/%.1f/%.1f мс · макс %.1f мс" % [
			float(metrics.get("avg_fps", 0.0)),
			float(metrics.get("p50_ms", 0.0)),
			float(metrics.get("p95_ms", 0.0)),
			float(metrics.get("p99_ms", 0.0)),
			float(metrics.get("max_frame_ms", 0.0)),
		])
		lines.append("Кадры >33: %d (%.1f%%) · >50: %d (%.1f%%) · Draw calls ср./макс. %.0f/%.0f" % [
			int(metrics.get("frames_over_33", 0)),
			float(metrics.get("frames_over_33_pct", 0.0)),
			int(metrics.get("frames_over_50", 0)),
			float(metrics.get("frames_over_50_pct", 0.0)),
			float(metrics.get("draw_calls_avg", 0.0)),
			float(metrics.get("draw_calls_max", 0.0)),
		])
		lines.append("Ход avg/p95/max %s/%s/%s · Worker avg %s" % [
			_format_benchmark_metric(metrics.get("turn_avg_ms", -1.0)),
			_format_benchmark_metric(metrics.get("turn_p95_ms", -1.0)),
			_format_benchmark_metric(metrics.get("turn_max_ms", -1.0)),
			_format_benchmark_metric(metrics.get("turn_worker_avg_ms", -1.0)),
		])
		lines.append("Применение avg/max %s/%s · блокировка потока avg/max %s/%s" % [
			_format_benchmark_metric(metrics.get("turn_commit_avg_ms", -1.0)),
			_format_benchmark_metric(metrics.get("turn_commit_max_ms", -1.0)),
			_format_benchmark_metric(metrics.get("turn_block_avg_ms", -1.0)),
			_format_benchmark_metric(metrics.get("turn_block_max_ms", -1.0)),
		])
		lines.append("RAM ср./пик %s/%s МБ · GPU-память %s/%s МБ · загрузка GPU %s/%s %%" % [
			_format_benchmark_memory(metrics.get("ram_avg_mb", -1.0)),
			_format_benchmark_memory(metrics.get("ram_peak_mb", -1.0)),
			_format_benchmark_memory(metrics.get("gpu_avg_mb", -1.0)),
			_format_benchmark_memory(metrics.get("gpu_peak_mb", -1.0)),
			_format_benchmark_metric(metrics.get("gpu_util_avg_pct", -1.0)),
			_format_benchmark_metric(metrics.get("gpu_util_peak_pct", -1.0)),
		])
		for budget in PerformanceBenchmarkScript.BUDGETS:
			var key := str(budget.get("key", ""))
			var status := str((budgets_value as Dictionary).get(key, "Н/Д"))
			var color := "#8bcf9a" if status == "OK" else ("#e36c60" if status == "ПЛОХО" else "#a9a9a9")
			lines.append("[color=%s]%s[/color] %s" % [color, status, str(budget.get("title", key))])
	return "\n".join(lines)


func _format_benchmark_metric(value: Variant) -> String:
	var metric := float(value)
	return "Н/Д" if metric < 0.0 else "%.1f мс" % metric


func _format_benchmark_memory(value: Variant) -> String:
	var metric := float(value)
	return "Н/Д" if metric < 0.0 else "%.0f" % metric


func _set_benchmark_status(markup: String) -> void:
	if is_instance_valid(_benchmark_status_label) and _benchmark_status_label.text != markup:
		_benchmark_status_label.text = markup


func _toggle_panel() -> void:
	_panel_expanded = not _panel_expanded
	_panel.visible = _panel_expanded
	_restore_button.visible = not _panel_expanded
	if _live_world_mode and _panel_expanded:
		var controller_node := get_tree().get_first_node_in_group("live_world_controller")
		if is_instance_valid(controller_node) and controller_node.has_method("on_live_world_performance_panel_opened"):
			controller_node.call("on_live_world_performance_panel_opened")


func collapse_for_other_panel() -> void:
	if not _live_world_mode or not _panel_expanded:
		return
	_panel_expanded = false
	if is_instance_valid(_panel):
		_panel.visible = false
	if is_instance_valid(_restore_button):
		_restore_button.visible = true


func _process(delta: float) -> void:
	var overlay_process_started_usec := Time.get_ticks_usec()
	visible = true if _live_world_mode else GameSettings.show_fps_overlay
	if _benchmark_active:
		_process_benchmark_frame(delta)
		_record_overlay_process_cost(overlay_process_started_usec)
		return
	if not visible:
		return
	_last_frame_ms = maxf(0.0, delta * 1000.0)
	_record_frame_sample(_last_frame_ms)
	var now_msec := Time.get_ticks_msec()
	if _last_memory_sample_msec < 0 or now_msec - _last_memory_sample_msec >= SAMPLE_INTERVAL_MSEC:
		_last_memory_sample_msec = now_msec
		_record_sample()
		if _panel_expanded:
			_update_text()

	if _feedback_until_ms > 0 and Time.get_ticks_msec() >= _feedback_until_ms:
		_feedback_label.text = ""
		_feedback_until_ms = 0
	_record_overlay_process_cost(overlay_process_started_usec)


func _record_overlay_process_cost(started_usec: int) -> void:
	if _performance_tracker != null and is_instance_valid(_performance_tracker):
		_performance_tracker.call("record_usec", "PerfOverlay._process", Time.get_ticks_usec() - started_usec)


func _record_sample() -> void:
	var now := Time.get_ticks_msec()
	_sample_times.append(now)
	_fps_samples.append(float(Engine.get_frames_per_second()))
	_time_process_samples_ms.append(float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0)
	_record_memory_sample()

	while not _sample_times.is_empty() and now - _sample_times[0] > REPORT_WINDOW_MS:
		_sample_times.pop_front()
		_fps_samples.pop_front()
		_time_process_samples_ms.pop_front()


func _record_memory_sample() -> void:
	_ram_static_current_bytes = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	_video_memory_current_bytes = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	_texture_memory_current_bytes = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	_buffer_memory_current_bytes = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED))
	_object_count_current = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	_resource_count_current = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	_node_count_current = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_orphan_node_count_current = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	if not _memory_sample_initialized:
		_memory_sample_initialized = true
		_ram_static_start_bytes = _ram_static_current_bytes
		_video_memory_start_bytes = _video_memory_current_bytes
		_texture_memory_start_bytes = _texture_memory_current_bytes
		_buffer_memory_start_bytes = _buffer_memory_current_bytes
		_object_count_start = _object_count_current
		_resource_count_start = _resource_count_current
		_node_count_start = _node_count_current
		_orphan_node_count_start = _orphan_node_count_current
		_ram_static_peak_bytes = _ram_static_current_bytes
		_video_memory_peak_bytes = _video_memory_current_bytes
		_texture_memory_peak_bytes = _texture_memory_current_bytes
		_buffer_memory_peak_bytes = _buffer_memory_current_bytes
		_object_count_peak = _object_count_current
		_resource_count_peak = _resource_count_current
		_node_count_peak = _node_count_current
		_orphan_node_count_peak = _orphan_node_count_current
	else:
		_ram_static_peak_bytes = maxi(_ram_static_peak_bytes, _ram_static_current_bytes)
		_video_memory_peak_bytes = maxi(_video_memory_peak_bytes, _video_memory_current_bytes)
		_texture_memory_peak_bytes = maxi(_texture_memory_peak_bytes, _texture_memory_current_bytes)
		_buffer_memory_peak_bytes = maxi(_buffer_memory_peak_bytes, _buffer_memory_current_bytes)
		_object_count_peak = maxi(_object_count_peak, _object_count_current)
		_resource_count_peak = maxi(_resource_count_peak, _resource_count_current)
		_node_count_peak = maxi(_node_count_peak, _node_count_current)
		_orphan_node_count_peak = maxi(_orphan_node_count_peak, _orphan_node_count_current)

	_record_memory_checkpoint(Time.get_ticks_msec())


func _record_memory_checkpoint(now_msec: int) -> void:
	if _session_started_msec < 0:
		return
	var elapsed_msec := maxi(0, now_msec - _session_started_msec)
	while _memory_checkpoint_index < MEMORY_CHECKPOINT_MINUTES.size():
		var target_minutes: int = MEMORY_CHECKPOINT_MINUTES[_memory_checkpoint_index]
		var target_msec := target_minutes * 60 * 1000
		if elapsed_msec < target_msec:
			break
		var captured_on_time := elapsed_msec - target_msec <= MEMORY_CHECKPOINT_WINDOW_MSEC
		var checkpoint: Dictionary = {
			"target_minutes": target_minutes,
			"elapsed_seconds": float(elapsed_msec) / 1000.0,
			"captured": captured_on_time,
		}
		if captured_on_time:
			checkpoint["ram_static_bytes"] = _ram_static_current_bytes
			checkpoint["video_memory_bytes"] = _video_memory_current_bytes
			checkpoint["texture_memory_bytes"] = _texture_memory_current_bytes
			checkpoint["buffer_memory_bytes"] = _buffer_memory_current_bytes
			checkpoint["object_count"] = _object_count_current
			checkpoint["resource_count"] = _resource_count_current
			checkpoint["node_count"] = _node_count_current
			checkpoint["orphan_node_count"] = _orphan_node_count_current
		_memory_checkpoint_samples.append(checkpoint)
		_memory_checkpoint_index += 1


func _format_memory_checkpoint_status() -> String:
	var lines := PackedStringArray()
	for target_minutes in MEMORY_CHECKPOINT_MINUTES:
		var checkpoint: Dictionary = {}
		for sample in _memory_checkpoint_samples:
			if int(sample.get("target_minutes", 0)) == target_minutes:
				checkpoint = sample
				break
		if checkpoint.is_empty():
			lines.append("%d мин: ожидание" % target_minutes)
			continue
		if not bool(checkpoint.get("captured", false)):
			lines.append("%d мин: пропущено (первый опрос через %.1f мин)" % [
				target_minutes, float(checkpoint.get("elapsed_seconds", 0.0)) / 60.0,
			])
			continue
		lines.append("%d мин: RAM %s · GPU %s · узлы %d · ресурсы %d · orphan %d" % [
			target_minutes,
			PerformanceReportScript.format_bytes(int(checkpoint.get("ram_static_bytes", 0))),
			PerformanceReportScript.format_bytes(int(checkpoint.get("video_memory_bytes", 0))),
			int(checkpoint.get("node_count", 0)),
			int(checkpoint.get("resource_count", 0)),
			int(checkpoint.get("orphan_node_count", 0)),
		])
	return "\n".join(lines)


func _format_memory_trend(current: int, baseline: int, peak: int) -> String:
	if current <= 0:
		return "n/a"
	var delta_mb := float(current - baseline) / 1048576.0
	return "%s (старт %s · пик %s · Δ%+.1f MB)" % [
		PerformanceReportScript.format_bytes(current),
		PerformanceReportScript.format_bytes(baseline),
		PerformanceReportScript.format_bytes(peak),
		delta_mb,
	]


func _format_count_trend(current: int, baseline: int, peak: int) -> String:
	return "%d (старт %d · пик %d · Δ%+d)" % [current, baseline, peak, current - baseline]


func _record_frame_sample(frame_ms: float) -> void:
	var now := Time.get_ticks_msec()
	_frame_sample_times.append(now)
	_frame_ms_samples.append(frame_ms)
	while not _frame_sample_times.is_empty() and now - _frame_sample_times[0] > REPORT_WINDOW_MS:
		_frame_sample_times.pop_front()
		_frame_ms_samples.pop_front()


func _update_text() -> void:
	var ui_started_usec := Time.get_ticks_usec()
	if not is_instance_valid(_label):
		_record_ui_update_usec(ui_started_usec)
		return
	var snapshot := _build_snapshot()
	var top5: Array = snapshot.get("performance_top5", [])
	var top_line := "Узкое место: нет данных"
	if not top5.is_empty():
		var top_entry: Dictionary = top5[0]
		top_line = "ТОП-1: %s · пик %.1f мс" % [str(top_entry.get("name", "?")), float(top_entry.get("peak_ms", 0.0))]
	var cache_state := "пересобирается" if bool(snapshot.get("live_world_static_cache_building", false)) or bool(snapshot.get("live_world_detail_cache_building", false)) else "готов"
	var memory_summary := "RAM %s · GPU %s" % [
		PerformanceReportScript.format_bytes(_ram_static_current_bytes),
		PerformanceReportScript.format_bytes(_video_memory_current_bytes),
	]
	var object_summary := "Объекты %s · ресурсы %s" % [
		_format_count_trend(_object_count_current, _object_count_start, _object_count_peak),
		_format_count_trend(_resource_count_current, _resource_count_start, _resource_count_peak),
	]
	var node_summary := "Узлы %s · orphan %s" % [
		_format_count_trend(_node_count_current, _node_count_start, _node_count_peak),
		_format_count_trend(_orphan_node_count_current, _orphan_node_count_start, _orphan_node_count_peak),
	]
	_label.text = "FPS: %d · среднее %.1f\nКадр: %.2f мс · пик за 5 с %.2f мс\nTIME_PROCESS: %.1f мс · draw calls: %d\nКэш карты: %s\n%s\n%s\n%s\n%s\nКонтроль памяти (1 / 5 / 10 мин):\n%s\nПолный отчёт — кнопка ниже." % [
		int(snapshot["fps_current"]),
		float(snapshot["fps_average"]),
		float(snapshot["frame_ms_current"]),
		float(snapshot["frame_ms_max"]),
		float(snapshot["time_process_current_ms"]),
		int(snapshot["draw_calls"]),
		cache_state,
		top_line,
		memory_summary,
		object_summary,
		node_summary,
		_format_memory_checkpoint_status(),
	]
	_record_ui_update_usec(ui_started_usec)


func _record_ui_update_usec(started_usec: int) -> void:
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", "UI · оверлей и отчёт", Time.get_ticks_usec() - started_usec)


func _copy_report() -> void:
	if not _last_benchmark_report_text.is_empty():
		DisplayServer.clipboard_set(_last_benchmark_report_text)
	else:
		_record_sample()
		var report := PerformanceReportScript.build_report(_build_snapshot())
		DisplayServer.clipboard_set(report)
	_feedback_label.text = "Скопировано — вставь сюда"
	_feedback_until_ms = Time.get_ticks_msec() + 3500


func _build_snapshot() -> Dictionary:
	var fps_current := float(Engine.get_frames_per_second())
	var time_process_current_ms := float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	var fps_average := _average(_fps_samples, fps_current)
	var fps_min := _minimum(_fps_samples, fps_current)
	var fps_max := _maximum(_fps_samples, fps_current)
	var time_process_average_ms := _average(_time_process_samples_ms, time_process_current_ms)
	var time_process_max_ms := _maximum(_time_process_samples_ms, time_process_current_ms)
	var frame_ms_min := _minimum(_frame_ms_samples, _last_frame_ms)
	var frame_ms_max := _maximum(_frame_ms_samples, _last_frame_ms)

	var live_world_map_available := false
	var live_world_map_snapshot: Dictionary = {}
	for live_map in get_tree().get_nodes_in_group("live_world_strategy_map"):
		if is_instance_valid(live_map) and live_map.has_method("get_live_world_performance_snapshot"):
			live_world_map_available = true
			live_world_map_snapshot = live_map.call("get_live_world_performance_snapshot")
			break

	var map_available := false
	var viewport_cells := 0
	var tile_instances := 0
	var tile_feature_instances := 0
	var tile_quadrant_size := 16
	var lod_rebuild_count := 0
	var lod_chunk_size := 1
	var map_zoom := 0.0
	var terrain_initial_preview_ms := 0.0
	var terrain_initial_preview_lod_step := 0
	var terrain_initial_requested_lod_ms := 0.0
	var terrain_rebuild_ms := 0.0
	var terrain_rebuild_running := false
	var terrain_cache_covers_view := false
	var terrain_cache_rendered_tiles := 0
	var terrain_cache_source_cells := 0
	var terrain_cached_lod_windows := 0
	var terrain_visible_ground_layers := 0
	var terrain_visible_feature_layers := 0
	var terrain_visible_tilemap_layers := 0
	var terrain_active_lod_step := 0
	var terrain_requested_lod_step := 0
	var map_summary := "Карта: нет активного рендерера"
	for map_renderer in get_tree().get_nodes_in_group("map_batch_renderer"):
		if not is_instance_valid(map_renderer):
			continue
		if not map_renderer.has_method("get_tile_instance_count"):
			continue
		map_available = true
		viewport_cells = int(map_renderer.call("get_source_cell_count"))
		tile_instances = int(map_renderer.call("get_tile_instance_count"))
		if map_renderer.has_method("get_feature_instance_count"):
			tile_feature_instances = int(map_renderer.call("get_feature_instance_count"))
		if map_renderer.has_method("get_rendering_quadrant_size"):
			tile_quadrant_size = int(map_renderer.call("get_rendering_quadrant_size"))
		if map_renderer.has_method("get_lod_rebuild_count"):
			lod_rebuild_count = int(map_renderer.call("get_lod_rebuild_count"))
		lod_chunk_size = int(map_renderer.call("get_lod_chunk_size"))
		if map_renderer.has_method("get_last_zoom"):
			map_zoom = float(map_renderer.call("get_last_zoom"))
		if map_renderer.has_method("get_initial_terrain_preview_ms"):
			terrain_initial_preview_ms = float(map_renderer.call("get_initial_terrain_preview_ms"))
		if map_renderer.has_method("get_initial_terrain_preview_lod_step"):
			terrain_initial_preview_lod_step = int(map_renderer.call("get_initial_terrain_preview_lod_step"))
		if map_renderer.has_method("get_initial_requested_lod_ready_ms"):
			terrain_initial_requested_lod_ms = float(map_renderer.call("get_initial_requested_lod_ready_ms"))
		if map_renderer.has_method("get_last_rebuild_ms"):
			terrain_rebuild_ms = float(map_renderer.call("get_last_rebuild_ms"))
		if map_renderer.has_method("is_live_world_rebuild_running"):
			terrain_rebuild_running = bool(map_renderer.call("is_live_world_rebuild_running"))
		if map_renderer.has_method("get_live_world_terrain_cache_stats"):
			var terrain_cache_stats: Dictionary = map_renderer.call("get_live_world_terrain_cache_stats")
			terrain_cache_covers_view = bool(terrain_cache_stats.get("covers_current_view", false))
			terrain_cache_rendered_tiles = int(terrain_cache_stats.get("rendered_tiles", tile_instances))
			terrain_cache_source_cells = int(terrain_cache_stats.get("source_cells", viewport_cells))
			terrain_cached_lod_windows = int(terrain_cache_stats.get("cached_lod_windows", 0))
			terrain_visible_ground_layers = int(terrain_cache_stats.get("visible_ground_layers", 0))
			terrain_visible_feature_layers = int(terrain_cache_stats.get("visible_feature_layers", 0))
			terrain_visible_tilemap_layers = int(terrain_cache_stats.get("visible_tilemap_layers", 0))
			terrain_active_lod_step = int(terrain_cache_stats.get("active_lod_step", 0))
			terrain_requested_lod_step = int(terrain_cache_stats.get("requested_lod_step", 0))
		map_summary = "Карта: разведано %d · terrain %d · декор %d · LOD %dx · zoom %.3f · quad %d · bake %d" % [
			int(CampaignState.get_explored_cell_count()),
			tile_instances,
			tile_feature_instances,
			lod_chunk_size,
			map_zoom,
			tile_quadrant_size,
			lod_rebuild_count,
		]
		break

	var live_world_turn_snapshot: Dictionary = {}
	for controller in get_tree().get_nodes_in_group("live_world_controller"):
		if is_instance_valid(controller) and controller.has_method("get_live_world_performance_snapshot"):
			live_world_turn_snapshot = controller.call("get_live_world_performance_snapshot")
			break
	var performance_top5: Array = live_world_turn_snapshot.get("performance_top5", live_world_map_snapshot.get("performance_top5", []))

	var fill_texture_size: Vector2i = live_world_map_snapshot.get("fill_texture_size", Vector2i.ZERO)
	var engine_version: Dictionary = Engine.get_version_info()
	var version_line := "Project Ember"
	var version_file := FileAccess.open("res://VERSION.txt", FileAccess.READ)
	if version_file != null:
		version_line = version_file.get_line().strip_edges()
		version_file.close()

	return {
		"build": version_line,
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"godot_version": str(engine_version.get("string", "unknown")),
		"platform": OS.get_name(),
		"os_version": OS.get_version(),
		"viewport": Vector2i(get_viewport().get_visible_rect().size),
		"fps_current": fps_current,
		"fps_average": fps_average,
		"fps_min": fps_min,
		"fps_max": fps_max,
		"sample_count": _fps_samples.size(),
		"frame_ms_current": _last_frame_ms,
		"frame_ms_min": frame_ms_min,
		"frame_ms_max": frame_ms_max,
		"frame_sample_count": _frame_ms_samples.size(),
		"time_process_current_ms": time_process_current_ms,
		"time_process_average_ms": time_process_average_ms,
		"time_process_max_ms": time_process_max_ms,
		"draw_calls": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		"render_objects": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)),
		"primitives": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)),
		"node_count": _node_count_current,
		"node_count_start": _node_count_start,
		"node_count_peak": _node_count_peak,
		"orphan_node_count_start": _orphan_node_count_start,
		"memory_session_elapsed_seconds": float(maxi(0, Time.get_ticks_msec() - _session_started_msec)) / 1000.0,
		"memory_checkpoints": _memory_checkpoint_samples,
		"ram_static_bytes": _ram_static_current_bytes,
		"ram_static_start_bytes": _ram_static_start_bytes,
		"ram_static_peak_bytes": _ram_static_peak_bytes,
		"video_memory_bytes": _video_memory_current_bytes,
		"video_memory_start_bytes": _video_memory_start_bytes,
		"video_memory_peak_bytes": _video_memory_peak_bytes,
		"texture_memory_bytes": _texture_memory_current_bytes,
		"texture_memory_start_bytes": _texture_memory_start_bytes,
		"texture_memory_peak_bytes": _texture_memory_peak_bytes,
		"buffer_memory_bytes": _buffer_memory_current_bytes,
		"buffer_memory_start_bytes": _buffer_memory_start_bytes,
		"buffer_memory_peak_bytes": _buffer_memory_peak_bytes,
		"object_count": _object_count_current,
		"object_count_start": _object_count_start,
		"object_count_peak": _object_count_peak,
		"resource_count": _resource_count_current,
		"resource_count_start": _resource_count_start,
		"resource_count_peak": _resource_count_peak,
		"orphan_node_count": _orphan_node_count_current,
		"orphan_node_count_peak": _orphan_node_count_peak,
		"map_available": map_available,
		"map_summary": map_summary,
		"viewport_cells": viewport_cells,
		"tile_instances": tile_instances,
		"lod_chunk_size": lod_chunk_size,
		"map_zoom": map_zoom,
		"live_world_map_available": live_world_map_available,
		"detail_cache_records": int(live_world_map_snapshot.get("detail_cache_records", 0)),
		"live_world_visible_detail_records": int(live_world_map_snapshot.get("visible_detail_records", 0)),
		"live_world_detail_cache_building": bool(live_world_map_snapshot.get("detail_cache_building", false)),
		"live_world_dynamic_state_revision": int(live_world_map_snapshot.get("dynamic_state_revision", 0)),
		"map_tile_source_cells": viewport_cells,
		"map_tile_ground_instances": tile_instances,
		"map_tile_feature_instances": tile_feature_instances,
		"map_tile_quadrant_size": tile_quadrant_size,
		"map_lod_rebuild_count": lod_rebuild_count,
		"terrain_initial_preview_ms": terrain_initial_preview_ms,
		"terrain_initial_preview_lod_step": terrain_initial_preview_lod_step,
		"terrain_initial_requested_lod_ms": terrain_initial_requested_lod_ms,
		"terrain_last_rebuild_ms": terrain_rebuild_ms,
		"terrain_rebuild_running": terrain_rebuild_running,
		"terrain_cache_covers_view": terrain_cache_covers_view,
		"terrain_cache_rendered_tiles": terrain_cache_rendered_tiles,
		"terrain_cache_source_cells": terrain_cache_source_cells,
		"terrain_cached_lod_windows": terrain_cached_lod_windows,
		"terrain_visible_ground_layers": terrain_visible_ground_layers,
		"terrain_visible_feature_layers": terrain_visible_feature_layers,
		"terrain_visible_tilemap_layers": terrain_visible_tilemap_layers,
		"terrain_active_lod_step": terrain_active_lod_step,
		"terrain_requested_lod_step": terrain_requested_lod_step,
		"live_world_full_draw_ms": float(live_world_map_snapshot.get("last_full_draw_usec", 0)) / 1000.0,
		"live_world_cache_rebuild_ms": float(live_world_map_snapshot.get("last_cache_rebuild_usec", 0)) / 1000.0,
		"live_world_polygon_count": int(live_world_map_snapshot.get("cached_polygon_count", 0)),
		"live_world_cell_count": int(live_world_map_snapshot.get("drawn_cell_count", 0)),
		"live_world_fill_cell_count": int(live_world_map_snapshot.get("cached_fill_cell_count", 0)),
		"live_world_fill_texture_size": str(fill_texture_size),
		"live_world_fill_texture_width": fill_texture_size.x,
		"live_world_fill_texture_height": fill_texture_size.y,
		"live_world_fill_draw_calls": int(live_world_map_snapshot.get("fill_draw_calls", 0)),
		"live_world_border_vertices": int(live_world_map_snapshot.get("border_line_vertices", 0)),
		"live_world_border_groups": int(live_world_map_snapshot.get("border_line_groups", 0)),
		"live_world_border_antialiased_groups": int(live_world_map_snapshot.get("border_antialiased_groups", 0)),
		"live_world_border_circle_markers": int(live_world_map_snapshot.get("border_circle_markers", 0)),
		"live_world_visible_cache_cells": int(live_world_map_snapshot.get("world_cache_cells", live_world_map_snapshot.get("visible_cache_cells", 0))),
		"live_world_world_state_bootstrap_ms": float(live_world_turn_snapshot.get("world_state_bootstrap_ms", 0.0)),
		"live_world_turn_ms": float(live_world_turn_snapshot.get("last_turn_ms", 0.0)),
		"live_world_turn_max_5s_ms": float(live_world_turn_snapshot.get("turn_max_5s_ms", 0.0)),
		"performance_top5": performance_top5,
		"live_world_fast_draw_count": int(live_world_map_snapshot.get("fast_motion_draw_count", 0)),
		"live_world_fast_cells": int(live_world_map_snapshot.get("fast_cell_draw_count", 0)),
		"live_world_visible_cells": int(live_world_map_snapshot.get("last_visible_cell_count", 0)),
		"live_world_camera_updates": int(live_world_map_snapshot.get("motion_frame_apply_count", 0)),
		"live_world_cache_rebuilds": int(live_world_map_snapshot.get("static_cache_rebuild_count", 0)),
		"live_world_static_cache_building": bool(live_world_map_snapshot.get("static_cache_building", false)),
		"live_world_last_draw_ms": float(live_world_map_snapshot.get("last_draw_usec", 0)) / 1000.0,
		"live_world_improvement_markers": int(live_world_map_snapshot.get("province_improvement_markers", 0)),
		"live_world_neutral_markers": int(live_world_map_snapshot.get("neutral_location_markers", 0)),
		"live_world_city_markers": int(live_world_map_snapshot.get("city_markers", 0)),
		"live_world_outpost_markers": int(live_world_map_snapshot.get("outpost_markers", 0)),
		"live_world_army_markers": int(live_world_map_snapshot.get("army_markers", 0)),
		"live_world_army_motion_active": int(live_world_map_snapshot.get("army_motion_active", 0)),
	}


func _average(values: Array[float], fallback: float) -> float:
	if values.is_empty():
		return fallback
	var total := 0.0
	for value in values:
		total += value
	return total / float(values.size())


func _minimum(values: Array[float], fallback: float) -> float:
	if values.is_empty():
		return fallback
	var result := values[0]
	for value in values:
		result = minf(result, value)
	return result


func _maximum(values: Array[float], fallback: float) -> float:
	if values.is_empty():
		return fallback
	var result := values[0]
	for value in values:
		result = maxf(result, value)
	return result
