extends SceneTree

const StrategyMapScript = preload("res://scripts/strategy_map.gd")
const CombatTestScript = preload("res://scripts/combat_test.gd")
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
	var strategy := StrategyMapScript.new()
	var empty_hint := str(strategy.call("_get_city_food_growth_hint", 12, 5, 2))
	var low_food_hint := str(strategy.call("_get_city_food_growth_hint", 0, 5, 2))
	var no_income_hint := str(strategy.call("_get_city_food_growth_hint", 7, 5, 0))
	var max_population_hint := str(strategy.call("_get_city_food_growth_hint", 0, 20, 2))
	_check(empty_hint.is_empty(), "food hint remains hidden once the growth threshold is met")
	_check(low_food_hint.contains("0/12") and low_food_hint.contains("+2/ход"), "low food hint shows the 12-food threshold and current positive income")
	_check(no_income_hint.contains("прироста еды сейчас нет"), "food hint does not invent an income when it is zero")
	_check(max_population_hint.is_empty(), "food hint is hidden at the population cap")
	_check(strategy_source.contains("Еды недостаточно для роста населения") and strategy_source.contains("_city_food_hint_label.visible"), "city panel displays the conditional food-growth hint")
	var combat := CombatTestScript.new()
	var summary := str(combat.call("_build_battle_result_summary", 3, 12, 8, 10, 9, 0, "02:14"))
	var summary_lines := summary.split("\n")
	_check(summary_lines.size() == 3, "battle result summary stays within three lines")
	_check(summary.contains("Твои потери: 3 из 12"), "battle summary labels player casualties unambiguously")
	_check(summary.contains("Потери врага: 8 из 10"), "battle summary labels enemy casualties unambiguously")
	_check(combat_source.contains("ПОДРОБНАЯ СТАТИСТИКА") and combat_source.contains("_result_details_scroll.visible = _result_details_expanded"), "full battle statistics can be expanded and collapsed")
	_check(combat_source.contains("_add_action_button(content, \"НА КАРТУ\""), "battle results return with the requested map button label")
	_check(strategy_source.contains("КОМАНДИР ВЫБРАННОЙ АРМИИ"), "city panel identifies the selected army commander, not a city ruler")
	_check(strategy_source.contains("selected_army_name") and strategy_source.contains("Армия: %s"), "city panel identifies which field army the commander leads")
	_check(strategy_source.contains("Армия: %s\\n%s · Командир"), "commander panel does not display a potentially unrelated ruler title")
	_check(strategy_source.contains("roster_lines.append(\"%s%s · ур. %d\""), "commander roster lists names and levels without city-ruler titles")
	var landscape_size := BattlefieldVisualsScript.calculate_camera_size_for_bounds(Rect2(-12.0, -4.0, 24.0, 8.0), 16.0 / 9.0)
	var portrait_size := BattlefieldVisualsScript.calculate_camera_size_for_bounds(Rect2(-12.0, -4.0, 24.0, 8.0), 9.0 / 16.0)
	_check(landscape_size < portrait_size, "camera fit respects the viewport aspect ratio")
	_check(landscape_size >= 16.0 and portrait_size <= 42.0, "camera fit remains within supported zoom bounds")
	_check(combat_source.contains("call_deferred(\"_fit_camera_to_armies\")") and combat_source.contains("func _fit_camera_to_armies()"), "tactical camera automatically fits both deployed armies")
	_check(combat_source.contains("calculate_camera_size_for_bounds(projected_bounds, aspect_ratio)"), "camera fit uses projected army bounds rather than a fixed zoom")
	strategy.free()
	combat.free()
	if _failures == 0:
		print("All %d rc3 UI and tactical camera checks passed." % _checks)
	else:
		push_error("rc3 UI smoke test failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
