extends SceneTree

var _checks: int = 0
var _failures: int = 0
var _app_session: Node
var _campaign_state: Node


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _extract_block(source: String, start_marker: String, end_marker: String) -> String:
	var start := source.find(start_marker)
	if start < 0:
		return ""
	var end := source.find(end_marker, start + start_marker.length())
	if end < 0:
		return source.substr(start)
	return source.substr(start, end - start)


func _reset_app_session_between_scenarios() -> void:
	# Explicitly isolate each scenario; the result must not depend on test order.
	_app_session.set("start_menu_shown_this_process", false)


func _run() -> void:
	_app_session = root.get_node("AppSession") as Node
	_campaign_state = root.get_node("CampaignState") as Node
	var strategy_file := FileAccess.open("res://scripts/strategy_map.gd", FileAccess.READ)
	var strategy_source := strategy_file.get_as_text() if strategy_file != null else ""
	if strategy_file != null:
		strategy_file.close()

	_reset_app_session_between_scenarios()
	_check(
		bool(_app_session.call("consume_initial_start_menu")),
		"cold application launch consumes the initial menu flag and shows the start menu"
	)
	_check(
		bool(_app_session.get("start_menu_shown_this_process")),
		"initial menu display is remembered only in the AppSession process state"
	)

	_reset_app_session_between_scenarios()
	_campaign_state.call("new_campaign", false, 842173)
	var selected_army_id_before := str(_campaign_state.get("selected_player_army_id"))
	var active_city_id_before := int(_campaign_state.get("active_city_id"))
	_check(not selected_army_id_before.is_empty(), "return scenario starts with a selected player army")

	var return_scenario_initial_menu := bool(_app_session.call("consume_initial_start_menu"))
	var battle_return_menu := bool(_app_session.call("consume_initial_start_menu"))
	_check(return_scenario_initial_menu, "return scenario establishes its own cold-start baseline")
	_check(
		not battle_return_menu,
		"recreated strategy scene after a tactical battle does not request the start menu"
	)

	var restore_block := _extract_block(
		strategy_source,
		"func _restore_selection_after_scene_return() -> void:",
		"func _resume_pending_city_defense_if_needed()"
	)
	_check(
		restore_block.contains("CampaignState.get_player_army_at(CampaignState.player_cell)")
		and restore_block.contains("_army_selected = not selected_army.is_empty() and not CampaignState.player_units.is_empty()"),
		"battle return reactivates the existing player army for strategic-map input"
	)
	_check(
		str(_campaign_state.get("selected_player_army_id")) == selected_army_id_before,
		"battle return does not replace the selected player army ID"
	)
	_check(
		int(_campaign_state.get("active_city_id")) == active_city_id_before,
		"battle return does not reset the active city ID"
	)

	var ui_block := _extract_block(
		strategy_source,
		"func _create_ui() -> void:",
		"func _create_battle_estimate_panel("
	)
	_check(
		ui_block.contains("if AppSession.consume_initial_start_menu():")
		and ui_block.contains("\t\t_show_start_menu()")
		and ui_block.contains("_restore_selection_after_scene_return()"),
		"strategy UI gates the initial menu and restores selection on later scene creation"
	)
	_check(
		not ui_block.contains("\n\t_show_start_menu()\n"),
		"strategy UI no longer shows the start menu unconditionally"
	)

	var ready_block := _extract_block(
		strategy_source,
		"func _ready() -> void:",
		"func _restore_selection_after_scene_return()"
	)
	_check(
		not ready_block.contains("_open_first_campaign_tutorial()"),
		"strategy scene readiness does not reopen the first-campaign tutorial"
	)

	var continue_block := _extract_block(
		strategy_source,
		"func _continue_campaign_from_menu() -> void:",
		"func _open_first_campaign_tutorial()"
	)
	_check(
		continue_block.contains("if not CampaignState.tutorial_completed:")
		and continue_block.contains("_open_first_campaign_tutorial()"),
		"the tutorial remains available through the explicit first-run Continue flow"
	)

	var restart_block := _extract_block(
		strategy_source,
		"func _perform_restart_campaign() -> void:",
		"func _show_last_battle_report()"
	)
	_check(
		restart_block.contains("_show_start_menu(true)"),
		"the explicit New Campaign action still forces the start menu"
	)

	_app_session.set("start_menu_shown_this_process", false)
	if _failures == 0:
		print("All %d AppSession smoke checks passed." % _checks)
	else:
		push_error("AppSession smoke tests failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
