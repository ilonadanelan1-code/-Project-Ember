extends Node

const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const LiveWorldScene = preload("res://scenes/live_world.tscn")

var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	CampaignState.world_size_id = "standard"
	CampaignState.difficulty_id = "standard"
	CampaignState.new_campaign(false, 470046)
	CampaignState.live_world_observer_mode = true

	var observer := LiveWorldSimulatorScript.create_observer_kingdom(CampaignState)
	_check(int(observer.get("id", -1)) == WorldGeneratorScript.KINGDOM_COUNT, "observer realm receives a stable tenth kingdom ID")
	_check(not str(observer.get("name", "")).is_empty(), "observer realm has its own kingdom identity")
	_check(observer.get("cities", []).size() == 1, "observer realm starts with the player's capital")
	_check(observer.get("army", []).size() == CampaignState.player_units.size(), "observer realm inherits the initial field army")
	_check(observer.get("diplomacy_profile", {}) is Dictionary and not observer.get("diplomacy_profile", {}).is_empty(), "observer realm gets an AI diplomacy profile")

	var combined := LiveWorldSimulatorScript.build_combined_kingdoms(CampaignState, observer)
	_check(combined.size() == 10, "combined observer world contains all nine AI kingdoms plus the autonomous player realm")
	CampaignState.diplomacy_relations = DiplomacyCatalogScript.create_initial_relations(combined.size(), CampaignState.world_seed, combined, {})
	_check(CampaignState.diplomacy_relations.has("0:9"), "initial diplomacy contains relationships between all ten realms")

	# By the twelfth world turn, the observer simulation must create its first
	# real rivalry instead of leaving all ten realms indefinitely at peace.
	CampaignState.turn_number = 11
	var old_turn := CampaignState.turn_number
	var result := LiveWorldSimulatorScript.advance_turn(CampaignState, observer)
	_check(bool(result.get("success", false)), "the autonomous world advances a complete turn")
	_check(CampaignState.turn_number == old_turn + 1, "observer turn counter advances once")
	_check(result.get("conflict_events", []).size() == 1, "the first scheduled observer rivalry is announced")
	var initial_wars := LiveWorldSimulatorScript._count_active_ai_wars(
		LiveWorldSimulatorScript.build_combined_kingdoms(CampaignState, result.get("observer_kingdom", {})),
		CampaignState.diplomacy_relations
	)
	_check(initial_wars == 1, "the first scheduled rivalry becomes an actual AI-vs-AI war")
	_check(CampaignState.kingdoms.size() == WorldGeneratorScript.KINGDOM_COUNT, "the nine standard kingdoms remain in the campaign's normal slots")
	_check(int(result.get("observer_kingdom", {}).get("id", -1)) == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID, "observer realm survives as an independent tenth record")
	_check(CampaignState.cities.size() == 1, "observer realm city records are synchronized back to the map")
	_check(CampaignState.player_armies.size() == 1, "observer realm army records are synchronized back to the map")
	_check(CampaignState.live_world_observer_mode and CampaignState.is_cell_visible(CampaignState.player_cell) and CampaignState.is_cell_explored(CampaignState.player_cell), "observer mode keeps the full world visible without mutating fog data")
	_check(CampaignState._prevent_save_overwrite, "live-world simulation keeps the normal campaign save protected")

	# A second turn verifies that the observer record can be reconstructed after
	# being split from the nine regular AI kingdom slots.
	var second_result := LiveWorldSimulatorScript.advance_turn(CampaignState, result.get("observer_kingdom", {}))
	_check(bool(second_result.get("success", false)) and CampaignState.turn_number == old_turn + 2, "the tenth realm remains autonomous across consecutive turns")
	var tracked_observer: Dictionary = second_result.get("observer_kingdom", {})
	var observed_battle_count := 0
	for march_turn in range(24):
		var march_result := LiveWorldSimulatorScript.advance_turn(CampaignState, tracked_observer)
		if not bool(march_result.get("success", false)):
			break
		tracked_observer = march_result.get("observer_kingdom", {}).duplicate(true)
		observed_battle_count += march_result.get("battles", []).size()
	_check(observed_battle_count > 0, "the scheduled AI rivalry advances into at least one real field battle or siege")

	# Exercise the real observer scene: it must build the read-only map and
	# controls, then restore the in-memory campaign snapshot when it closes.
	var campaign_turn_before_scene := CampaignState.turn_number
	var normal_save_before := ""
	if FileAccess.file_exists("user://campaign_save.json"):
		var normal_file := FileAccess.open("user://campaign_save.json", FileAccess.READ)
		if normal_file != null:
			normal_save_before = normal_file.get_as_text()
			normal_file.close()
	CampaignState.live_world_observer_mode = false
	var live_scene := LiveWorldScene.instantiate()
	get_tree().root.add_child(live_scene)
	await get_tree().process_frame
	_check(live_scene.get_node_or_null("StrategyMap") is Node2D, "Live World opens the existing strategic map in observer mode")
	_check(live_scene.get_node_or_null("LiveWorldOverlay") is CanvasLayer, "Live World adds its own observer HUD instead of the campaign HUD")
	_check(live_scene.find_child("LiveWorldTransportPanel", true, false) is PanelContainer, "Live World exposes pause, speed and map-zoom controls")
	_check(live_scene.find_child("LiveWorldEventPanel", true, false) is PanelContainer, "Live World exposes the event feed")
	_check(AppSession.live_world_mode and CampaignState.live_world_observer_mode, "the active observer scene enables the full-map read-only mode")
	await get_tree().process_frame
	await get_tree().process_frame
	var terrain_renderer := live_scene.find_child("HexTerrainTileMapRenderer", true, false)
	_check(terrain_renderer != null and int(terrain_renderer.call("get_rendered_cell_count")) > 1000, "observer mode paints the complete world terrain instead of an empty fog index")
	live_scene.call("_show_battle_notification", [{
		"turn": CampaignState.turn_number,
		"attacker_name": "Северный Венец",
		"defender_name": "Западная Марка",
		"result": "Разбил полевую армию",
	}])
	var battle_panel := live_scene.find_child("LiveWorldBattlePanel", true, false) as PanelContainer
	_check(battle_panel != null and battle_panel.visible, "an AI battle result produces a visible battle notification")
	live_scene.set("_simulation_running", false)
	live_scene.queue_free()
	await get_tree().process_frame
	_check(not AppSession.live_world_mode and not CampaignState.live_world_observer_mode, "leaving Live World clears its runtime-only observer flags")
	_check(CampaignState.turn_number == campaign_turn_before_scene, "leaving Live World restores the previous campaign turn")
	_check(CampaignState._prevent_save_overwrite, "leaving Live World restores the normal campaign save protection state")
	_check(FileAccess.file_exists("user://live_world_save.json"), "Live World writes an independent observer save on exit")
	var normal_save_after := ""
	if FileAccess.file_exists("user://campaign_save.json"):
		var normal_file_after := FileAccess.open("user://campaign_save.json", FileAccess.READ)
		if normal_file_after != null:
			normal_save_after = normal_file_after.get_as_text()
			normal_file_after.close()
	_check(normal_save_before == normal_save_after, "Live World leaves the regular campaign save byte-for-byte unchanged")

	if _failures > 0:
		printerr("Live World simulation tests failed: %d" % _failures)
		get_tree().quit(1)
	else:
		print("All Live World simulation smoke tests passed.")
		get_tree().quit(0)
