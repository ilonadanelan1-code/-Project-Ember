extends Node

const LiveWorldScene = preload("res://scenes/live_world.tscn")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _wait_for_campaign_startup(max_frames: int = 1800) -> bool:
	var campaign := get_node_or_null("/root/CampaignState")
	if not is_instance_valid(campaign):
		return false
	for _frame in range(max_frames):
		var read_task_id := int(campaign.get("_startup_campaign_read_task_id"))
		var prewarm_task_id := int(campaign.get("_startup_world_prewarm_task_id"))
		var loading_canvas: Variant = campaign.get("_startup_loading_canvas")
		if read_task_id < 0 and prewarm_task_id < 0 and not is_instance_valid(loading_canvas):
			return true
		await get_tree().process_frame
	return false


func _wait_for_live_world_map(live_world: Node, max_frames: int = 1800) -> Node:
	for _frame in range(max_frames):
		var map := live_world.get_node_or_null("StrategyMap")
		if is_instance_valid(map) and bool(live_world.get("_live_world_initialized")):
			return map
		await get_tree().process_frame
	return null


func _make_force(count: int) -> Array[Dictionary]:
	var force: Array[Dictionary] = []
	var health := float(UnitCatalogScript.get_data(UnitCatalogScript.ROLE_MELEE).get("max_health", 100.0))
	for _index in range(count):
		force.append({"role": UnitCatalogScript.ROLE_MELEE, "health": health, "experience": 0})
	return force


func _run() -> void:
	var campaign_ready := await _wait_for_campaign_startup()
	_check(campaign_ready, "CampaignState startup workers finish before battle-panel setup")
	if not campaign_ready:
		get_tree().quit(1)
		return
	CampaignState.new_campaign(false, 470201)
	CampaignState.live_world_observer_mode = true
	var observer := LiveWorldSimulatorScript.create_observer_kingdom(CampaignState)
	var combined := LiveWorldSimulatorScript.build_combined_kingdoms(CampaignState, observer)
	var relations := DiplomacyCatalogScript.create_initial_relations(combined.size(), CampaignState.world_seed, combined, {})
	DiplomacyCatalogScript.set_treaty(relations, 0, 1, "war", 2)

	var attacker: Dictionary = combined[0].duplicate(true)
	var defender: Dictionary = combined[1].duplicate(true)
	attacker["army_cell"] = WorldGeneratorScript.cell_to_array(Vector2i(0, 0))
	defender["army_cell"] = WorldGeneratorScript.cell_to_array(Vector2i(1, 0))
	attacker["army"] = _make_force(7)
	defender["army"] = _make_force(2)
	attacker["next_move_turn"] = 2
	defender["next_move_turn"] = 100000
	combined[0] = attacker
	combined[1] = defender
	var ai_kingdoms: Array[Dictionary] = []
	for index in range(WorldGeneratorScript.KINGDOM_COUNT):
		ai_kingdoms.append(combined[index])
	CampaignState.kingdoms = ai_kingdoms
	CampaignState.diplomacy_relations = relations
	CampaignState.turn_number = 1
	CampaignState.live_world_observer_mode = true

	var turn_result := LiveWorldSimulatorScript.advance_turn(CampaignState, observer)
	_check(bool(turn_result.get("success", false)), "Live World resolves a full observer turn with an active AI war")
	var battle_values: Variant = turn_result.get("battles", [])
	_check(battle_values is Array and not battle_values.is_empty(), "the AI combat resolver returns structured battle reports")
	var battle: Dictionary = {}
	if battle_values is Array and not battle_values.is_empty() and battle_values[0] is Dictionary:
		battle = battle_values[0]
	_check(str(battle.get("battle_type", "")) in ["field", "siege", "neutral"], "battle reports identify the encounter type")
	_check(not str(battle.get("attacker_name", "")).is_empty() and not str(battle.get("defender_name", "")).is_empty(), "battle reports identify both combatants")
	_check(int(battle.get("attacker_before", 0)) >= int(battle.get("attacker_after", -1)), "battle reports preserve attacker survivor counts")
	_check(int(battle.get("defender_before", 0)) >= int(battle.get("defender_after", -1)), "battle reports preserve defender survivor counts")
	_check(int(battle.get("attacker_losses", -1)) >= 0 and int(battle.get("defender_losses", -1)) >= 0, "battle reports include non-negative losses for both sides")
	var attacker_force_value: Variant = battle.get("attacker_force", [])
	var defender_force_value: Variant = battle.get("defender_force", [])
	_check(attacker_force_value is Array and defender_force_value is Array and not attacker_force_value.is_empty() and not defender_force_value.is_empty(), "AI battle reports preserve exact pre-battle troop records for tactical viewing")
	_check((attacker_force_value as Array).size() == int(battle.get("attacker_before", -1)) and (defender_force_value as Array).size() == int(battle.get("defender_before", -1)), "tactical snapshots preserve both exact starting force sizes")

	var live_scene := LiveWorldScene.instantiate()
	get_tree().root.add_child(live_scene)
	var bootstrap_frames := 0
	var strategy_map: Node = live_scene.get_node_or_null("StrategyMap")
	while (not is_instance_valid(strategy_map) or not is_instance_valid(live_scene.get("_battle_overlay"))) and bootstrap_frames < 300:
		await get_tree().process_frame
		bootstrap_frames += 1
		strategy_map = live_scene.get_node_or_null("StrategyMap")
	if not is_instance_valid(strategy_map) or not is_instance_valid(live_scene.get("_battle_overlay")):
		_check(false, "Live World creates its map and battle overlay before battle notification checks")
		live_scene.queue_free()
		get_tree().quit(1)
		return
	# Keep the world clock active for notification checks without allowing a
	# background turn to race this focused UI regression.
	live_scene.set("_turn_interval", 100000.0)
	live_scene.set("_application_backgrounded", false)
	live_scene.set("_background_pause_latched", false)
	_check(bool(live_scene.get("_simulation_running")), "a newly opened Live World starts in autonomous running state")
	var remote_cell := Vector2i(WorldGeneratorScript.get_active_world_radius() - 1, 0)
	_check(is_instance_valid(strategy_map) and not CampaignState.explored_cells.has(WorldGeneratorScript.encode_cell(remote_cell)) and bool(strategy_map.call("_is_map_cell_visible", remote_cell)), "observer map can draw unvisited cells without editing saved exploration")
	if is_instance_valid(strategy_map):
		strategy_map.call("_zoom_map", 10.0, get_viewport().get_visible_rect().size * 0.5)
		await get_tree().process_frame
		_check(float(strategy_map.call("get_live_world_zoom")) <= 0.5601, "observer pinch zoom reaches the detail range without an unbounded zoom")
		var close_zoom := float(strategy_map.call("get_live_world_zoom"))
		strategy_map.call("set_live_world_zoom", 0.42)
		strategy_map.set("_map_motion_active", false)
		_check(bool(strategy_map.call("_should_show_city_labels", 0)), "observer capitals gain readable labels at detail zoom")
		strategy_map.call("set_live_world_overview")
		_check(float(strategy_map.call("get_live_world_zoom")) < close_zoom, "Overview control restores the complete-world map framing")
	var second_battle := battle.duplicate(true)
	second_battle["attacker_name"] = "Вторая проверочная держава"
	var ui_battles: Array[Dictionary] = [battle, second_battle]
	live_scene.set("_battle_queue", ui_battles)
	live_scene.call("_show_next_battle")
	var overlay: ColorRect = live_scene.get("_battle_overlay")
	_check(is_instance_valid(overlay) and overlay.visible, "a detected battle opens a battle summary notification")
	_check(bool(live_scene.get("_simulation_running")), "a battle notification does not pause autonomous world simulation")
	_check(is_instance_valid(overlay) and overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE and overlay.color.a < 0.30, "battle notification keeps the map visible and does not block touches outside its card")
	var gesture_router := strategy_map.get_node_or_null("TouchGestureRouter")
	var battle_card: Control = null
	if is_instance_valid(overlay):
		battle_card = overlay.get_node_or_null("LiveWorldBattlePanel") as Control
	_check(is_instance_valid(gesture_router) and gesture_router.get("additional_ui_roots").has(live_scene.get("_live_world_ui_root")), "Live World registers its separate CanvasLayer HUD as a touch UI root")
	_check(is_instance_valid(gesture_router) and is_instance_valid(battle_card) and bool(gesture_router.call("is_pointer_over_ui", battle_card.get_global_rect().get_center())), "battle-card touches are classified as UI, not map gestures")
	var outside_card_point := Vector2(get_viewport().get_visible_rect().size.x * 0.01, get_viewport().get_visible_rect().size.y * 0.50)
	_check(is_instance_valid(gesture_router) and not bool(gesture_router.call("is_pointer_over_ui", outside_card_point)), "map touch input remains available outside the battle card")
	var title_label: Label = live_scene.get("_battle_title_label")
	var summary_label: Label = live_scene.get("_battle_summary_label")
	_check(is_instance_valid(title_label) and title_label.text.contains("СРАЖЕНИЕ"), "battle overlay shows a clear encounter heading")
	_check(is_instance_valid(summary_label) and summary_label.text.contains(str(battle.get("attacker_name", ""))), "battle overlay shows attacker and defender details")
	var watch_button: Button = live_scene.get("_battle_watch_button")
	_check(is_instance_valid(watch_button) and not watch_button.disabled and watch_button.text.contains("ПОСМОТРЕТЬ"), "battle overlay offers a real tactical watch option when exact forces are available")
	_check(bool(live_scene.call("_save_live_world")), "active battle state is saved with the independent observer world")
	var save_wait_frames := 0
	while (int(live_scene.get("_save_snapshot_task_id")) >= 0 or int(live_scene.get("_save_task_id")) >= 0) and save_wait_frames < 300:
		await get_tree().process_frame
		save_wait_frames += 1
	var save_file := FileAccess.open("user://live_world_save.json", FileAccess.READ)
	var saved_pending_count := 0
	var saved_force_snapshot_ok := false
	if save_file != null:
		var save_parser := JSON.new()
		if save_parser.parse(save_file.get_as_text()) == OK and save_parser.data is Dictionary:
			var saved_battles: Array = save_parser.data.get("pending_battles", [])
			saved_pending_count = saved_battles.size()
			if not saved_battles.is_empty() and saved_battles[0] is Dictionary:
				var saved_first_battle: Dictionary = saved_battles[0]
				saved_force_snapshot_ok = (saved_first_battle.get("attacker_force", []) as Array).size() == int(saved_first_battle.get("attacker_before", -1)) and (saved_first_battle.get("defender_force", []) as Array).size() == int(saved_first_battle.get("defender_before", -1))
		save_file.close()
	_check(saved_pending_count == 2, "observer autosave preserves the active battle and the queued encounter")
	_check(saved_force_snapshot_ok, "observer autosave persists exact attacker and defender rosters for later tactical viewing")
	var continue_button: Button = live_scene.get("_battle_continue_button")
	_check(continue_button.text.contains("СЛЕДУЮЩЕЕ") and (live_scene.get("_battle_queue") as Array).size() == 1, "battle card advertises and queues the next encounter")
	live_scene.call("_acknowledge_battle")
	_check(overlay.visible and summary_label.text.contains("Вторая проверочная держава"), "the next queued battle replaces the previous summary without closing the overlay")
	watch_button = live_scene.get("_battle_watch_button")
	_check(is_instance_valid(watch_button) and not watch_button.disabled, "queued encounters retain the tactical watch option")
	# The long interval above prevents unrelated turns during the notification
	# assertions. Restore a real-time interval before verifying that observer
	# simulation continues while the tactical replay is open.
	live_scene.set("_turn_interval", 0.20)
	live_scene.set("_turn_accumulator", 0.0)
	live_scene.set("_application_backgrounded", false)
	live_scene.set("_background_pause_latched", false)
	live_scene.set("_simulation_running", true)
	var campaign_turn_before_watch := int(CampaignState.turn_number)
	var campaign_kingdoms_before_watch: Array = CampaignState.kingdoms.duplicate(true)
	var campaign_battle_flag_before_watch := bool(CampaignState.battle_in_progress)
	live_scene.call("_watch_active_battle")
	await get_tree().process_frame
	await get_tree().process_frame
	var tactical_scene := live_scene.get_node_or_null("LiveWorldTacticalBattle")
	_check(is_instance_valid(tactical_scene) and tactical_scene is Node3D, "watch action opens the production 3D tactical battle scene")
	_check(is_instance_valid(tactical_scene) and bool(tactical_scene.get("_live_world_preview_mode")), "opened scene enters isolated Live World observer mode")
	_check(not strategy_map.visible and not (live_scene.get("_live_world_canvas") as CanvasLayer).visible, "tactical battle replaces the map and report overlay while it is being watched")
	_check(not AppSession.live_world_battle_preview.is_empty(), "exact battle snapshot is passed to the tactical scene through temporary session data")
	var attacker_units_spawned := 0
	var defender_units_spawned := 0
	for unit_node in get_tree().get_nodes_in_group("battle_units"):
		if unit_node is BattleUnit:
			if (unit_node as BattleUnit).team == 0:
				attacker_units_spawned += 1
			elif (unit_node as BattleUnit).team == 1:
				defender_units_spawned += 1
	_check(attacker_units_spawned >= (attacker_force_value as Array).size() and defender_units_spawned >= (defender_force_value as Array).size(), "tactical scene spawns the recorded attacker and defender troop counts")
	var first_unit_before: Vector3 = Vector3.ZERO
	var first_unit_found := false
	var total_health_before := 0.0
	for unit_node in get_tree().get_nodes_in_group("battle_units"):
		if unit_node is BattleUnit and not unit_node.is_queued_for_deletion():
			total_health_before += (unit_node as BattleUnit).health
			if not first_unit_found and (unit_node as BattleUnit).team == 0:
				first_unit_before = (unit_node as BattleUnit).global_position
				first_unit_found = true
	await get_tree().create_timer(1.4).timeout
	var battle_units_are_moving := false
	if first_unit_found:
		for unit_node in get_tree().get_nodes_in_group("battle_units"):
			if unit_node is BattleUnit and (unit_node as BattleUnit).team == 0:
				if (unit_node as BattleUnit).global_position.distance_to(first_unit_before) > 0.05:
					battle_units_are_moving = true
					break
	_check(battle_units_are_moving, "both sides are running the live tactical AI instead of a static battle illustration")
	var pause_button: Button = tactical_scene.get("_pause_button")
	var speed_button: Button = tactical_scene.get("_speed_button")
	var observer_commands_button: Button = tactical_scene.get("_commands_button")
	_check(is_instance_valid(pause_button) and is_instance_valid(speed_button) and is_instance_valid(observer_commands_button) and not observer_commands_button.visible, "observer HUD keeps pause and speed controls but hides manual command controls")
	tactical_scene.call("_toggle_pause")
	var position_at_pause := Vector3.ZERO
	if first_unit_found:
		for unit_node in get_tree().get_nodes_in_group("battle_units"):
			if unit_node is BattleUnit and (unit_node as BattleUnit).team == 0:
				position_at_pause = (unit_node as BattleUnit).global_position
				break
	await get_tree().create_timer(0.35).timeout
	var position_after_pause := position_at_pause
	if first_unit_found:
		for unit_node in get_tree().get_nodes_in_group("battle_units"):
			if unit_node is BattleUnit and (unit_node as BattleUnit).team == 0:
				position_after_pause = (unit_node as BattleUnit).global_position
				break
	_check(position_after_pause.distance_to(position_at_pause) < 0.01, "observer pause actually freezes tactical unit movement")
	tactical_scene.call("_toggle_pause")
	await get_tree().create_timer(2.2).timeout
	var total_health_after := 0.0
	for unit_node in get_tree().get_nodes_in_group("battle_units"):
		if unit_node is BattleUnit and not unit_node.is_queued_for_deletion():
			total_health_after += (unit_node as BattleUnit).health
	_check(total_health_after < total_health_before - 0.1, "tactical units exchange attacks and reduce health during the watched battle")
	var live_world_progress: Dictionary = live_scene.call("get_live_world_performance_snapshot")
	var world_advanced_during_watch := int(CampaignState.turn_number) > campaign_turn_before_watch or bool(live_world_progress.get("simulation_task_pending", false))
	_check(world_advanced_during_watch and bool(live_scene.get("_simulation_running")), "autonomous world simulation continues while the separate tactical replay is open")
	_check(bool(CampaignState.battle_in_progress) == campaign_battle_flag_before_watch, "tactical replay does not replace the authoritative strategic battle state")
	# The headless test runner may emit an application-focus notification while
	# the tactical preview is running. Keep this regression in the foreground
	# so it exercises the user's explicit pause choice rather than OS backgrounding.
	live_scene.set("_application_backgrounded", false)
	live_scene.set("_background_pause_latched", false)
	tactical_scene.call("_return_to_strategy_map")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(live_scene.get_node_or_null("LiveWorldTacticalBattle") == null, "return action removes the tactical scene cleanly")
	_check(strategy_map.visible and (live_scene.get("_live_world_canvas") as CanvasLayer).visible, "return action restores the observer map and battle report")
	_check(AppSession.live_world_battle_preview.is_empty() and summary_label.text.contains("ПРОСМОТР ОСТАНОВЛЕН"), "aborting a watch clears temporary data without changing the authoritative battle result")
	_check(bool(live_scene.get("_simulation_running")), "watching or returning from a tactical preview does not stop a running world")
	# Stop scheduling new turns only after proving that the world advanced while
	# the tactical replay was open. Let any already-running turn finish so its
	# battle reports join the queue before testing dismissal semantics.
	live_scene.set("_turn_interval", 100000.0)
	live_scene.set("_turn_accumulator", 0.0)
	var turn_settle_frames := 0
	while (
		int(live_scene.get("_simulation_task_id")) >= 0
		or bool(live_scene.get("_pending_turn_result_commit_active"))
	) and turn_settle_frames < 1800:
		await get_tree().process_frame
		turn_settle_frames += 1
	_check(
		int(live_scene.get("_simulation_task_id")) < 0 and not bool(live_scene.get("_pending_turn_result_commit_active")),
		"the in-flight observer turn finishes before the report-dismissal assertions"
	)

	# A fast autonomous world may legitimately queue additional reports while a
	# tactical replay is open. Dismiss each queued report in order; the overlay
	# must remain visible until the final queued encounter is acknowledged.
	var queued_acknowledgements := 0
	while not (live_scene.get("_battle_queue") as Array).is_empty() and queued_acknowledgements < 8:
		var running_before_queued_ack := bool(live_scene.get("_simulation_running"))
		live_scene.call("_acknowledge_battle")
		_check(overlay.visible, "acknowledging a report reveals the next queued battle")
		_check(bool(live_scene.get("_simulation_running")) == running_before_queued_ack, "advancing queued battle reports does not change the world clock")
		queued_acknowledgements += 1
	_check((live_scene.get("_battle_queue") as Array).is_empty(), "the test drains all reports queued by the observed autonomous turn")
	var running_before_final_dismiss := bool(live_scene.get("_simulation_running"))
	live_scene.call("_acknowledge_battle")
	_check(not overlay.visible and running_before_final_dismiss and bool(live_scene.get("_simulation_running")) == running_before_final_dismiss, "dismissing the final battle report leaves the world running")
	# A user-selected pause must also remain a pause when an AI report arrives.
	live_scene.set("_simulation_running", false)
	live_scene.set("_application_backgrounded", false)
	live_scene.set("_background_pause_latched", false)
	live_scene.call("_enqueue_battle_report", second_battle)
	live_scene.call("_show_next_battle")
	_check(overlay.visible and not bool(live_scene.get("_simulation_running")), "battle notifications respect an explicit player pause")
	live_scene.call("_acknowledge_battle")
	_check(not overlay.visible and not bool(live_scene.get("_simulation_running")), "dismissing a notification never overrides the player's pause choice")
	live_scene.queue_free()
	await get_tree().process_frame

	if _failures > 0:
		printerr("Live World battle panel tests failed: %d / %d" % [_failures, _checks])
		get_tree().quit(1)
	else:
		print("All Live World battle panel checks passed. (%d assertions)" % _checks)
		get_tree().quit(0)
