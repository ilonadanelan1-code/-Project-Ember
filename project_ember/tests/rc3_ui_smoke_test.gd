extends SceneTree

const BattlefieldVisualsScript = preload("res://scripts/battlefield_visuals.gd")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var source := file.get_as_text()
	file.close()
	return source


func _run() -> void:
	var strategy_source := _read_source("res://scripts/strategy_map.gd")
	var combat_source := _read_source("res://scripts/combat_test.gd")
	var empty_hint_source := strategy_source.contains("_get_city_food_growth_hint")
	_check(empty_hint_source, "city panel has a dedicated conditional food-growth hint")
	_check(strategy_source.contains("Еды недостаточно для роста населения"), "low-food hint explains the 12-food growth threshold")
	_check(strategy_source.contains("_city_food_hint_label.visible"), "food-growth hint is shown or hidden by the city panel state")
	_check(strategy_source.contains("Прироста еды сейчас нет"), "food hint handles zero food income without inventing growth")
	_check(combat_source.contains("func _build_battle_result_summary("), "battle result summary is built by a dedicated formatter")
	_check(combat_source.contains("Твои потери: %d из %d") and combat_source.contains("Потери врага: %d из %d"), "battle summary labels player and enemy casualties unambiguously")
	_check(combat_source.contains("Выжившие: ты — %d · враг — %d · время: %s"), "battle result summary retains survivors and duration")
	_check(combat_source.contains("ПОДРОБНАЯ СТАТИСТИКА") and combat_source.contains("_result_details_scroll.visible = _result_details_expanded"), "full battle statistics can be expanded and collapsed")
	_check(
		combat_source.contains('_add_action_button(content, "В ЖИВОЙ МИР" if _live_world_preview_mode else "НА КАРТУ", _return_to_strategy_map)'),
		"battle results return with the requested context-specific destination label"
	)
	_check(strategy_source.contains("КОМАНДИР ВЫБРАННОЙ АРМИИ"), "city panel identifies the selected army commander, not a city ruler")
	_check(strategy_source.contains("selected_army_name") and strategy_source.contains("Армия: %s"), "city panel identifies which field army the commander leads")
	_check(strategy_source.contains("Армия: %s\\n%s · Командир"), "commander panel does not display a potentially unrelated ruler title")
	_check(strategy_source.contains("roster_lines.append(\"%s%s · ур. %d\""), "commander roster lists names and levels without city-ruler titles")

	var bounds := Rect2(-17.0, -8.0, 34.0, 16.0)
	var landscape_16_9 := BattlefieldVisualsScript.calculate_camera_size_for_bounds(bounds, 16.0 / 9.0)
	var landscape_20_9 := BattlefieldVisualsScript.calculate_camera_size_for_bounds(bounds, 20.0 / 9.0)
	var portrait_20_9 := BattlefieldVisualsScript.calculate_camera_size_for_bounds(bounds, 9.0 / 20.0)
	_check(landscape_16_9 >= 16.0 and landscape_20_9 >= 16.0, "camera fit stays within its lower zoom bound in landscape")
	_check(portrait_20_9 > landscape_20_9 and portrait_20_9 < 96.0, "camera fit reserves enough vertical space for the narrow 9:20 portrait viewport")
	_check(landscape_20_9 <= landscape_16_9, "20:9 landscape uses its wider viewport instead of portrait sizing")
	var manual_zoom_factor := 0.90
	var landscape_manual := BattlefieldVisualsScript.apply_camera_zoom_factor(landscape_20_9, manual_zoom_factor)
	var portrait_manual := BattlefieldVisualsScript.apply_camera_zoom_factor(portrait_20_9, manual_zoom_factor)
	_check(is_equal_approx(landscape_manual, landscape_20_9 * manual_zoom_factor), "manual zoom factor is applied after landscape auto-fit")
	_check(is_equal_approx(portrait_manual, portrait_20_9 * manual_zoom_factor), "manual zoom factor survives portrait auto-fit after rotation")
	_check(combat_source.contains("viewport.size_changed.connect(_on_camera_viewport_size_changed)"), "camera refits when the phone orientation changes")
	_check(combat_source.contains("_camera_manual_zoom_factor") and combat_source.contains("apply_camera_zoom_factor(_camera_fit_base_size, _camera_manual_zoom_factor)"), "orientation refit preserves the user's manual zoom multiplier")
	_check(combat_source.contains("call_deferred(\"_fit_camera_to_armies\")") and combat_source.contains("func _fit_camera_to_armies()"), "tactical camera automatically fits both deployed armies")
	_check(combat_source.contains("calculate_camera_size_for_bounds(projected_bounds, aspect_ratio)"), "camera fit uses projected army bounds rather than a fixed zoom")

	if _failures == 0:
		print("All %d rc3 UI and tactical camera checks passed." % _checks)
	else:
		push_error("rc3 UI smoke test failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
