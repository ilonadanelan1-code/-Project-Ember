extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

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


func _force(count: int) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	for _index in range(count):
		units.append({"role": "melee", "health": 100.0, "experience": 0})
	return units


func _run() -> void:
	var capital_state := CampaignStateScript.new()
	root.add_child(capital_state)
	capital_state.new_campaign(true)
	capital_state.city_garrison = _force(1)
	capital_state._save_active_city()
	var attacker: Dictionary = capital_state.kingdoms[0]
	attacker["army"] = _force(3)
	attacker["army_cell"] = [capital_state.city_cell.x + 1, capital_state.city_cell.y]
	capital_state.kingdoms[0] = attacker
	DiplomacyCatalogScript.set_treaty(capital_state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "war", capital_state.turn_number)
	_check(capital_state.begin_player_city_defense_battle(0, 0), "the capital can enter the existing manual-defense battle")
	var no_defenders: Array[Dictionary] = []
	capital_state.complete_battle(no_defenders, _force(2), false, {"enemy_kills": 1, "enemy_damage": 20.0})
	_check(capital_state.player_capital_lost, "losing the original capital records capital loss")
	_check(capital_state.campaign_lost, "capital loss ends the campaign even while the field army survives")
	_check(not capital_state.can_manage_active_city_garrison(), "city garrison management is unavailable after defeat")
	var lost_turn := capital_state.turn_number
	capital_state.advance_campaign_turn()
	_check(capital_state.turn_number == lost_turn, "turn processing stops after the capital has been lost")

	# Losing another settlement is not the same as losing the original capital.
	var frontier_state := CampaignStateScript.new()
	root.add_child(frontier_state)
	frontier_state.new_campaign(true)
	frontier_state.player_capital_cell = frontier_state.city_cell + Vector2i(1, 0)
	frontier_state.city_garrison = _force(1)
	frontier_state._save_active_city()
	var frontier_attacker: Dictionary = frontier_state.kingdoms[0]
	frontier_attacker["army"] = _force(3)
	frontier_attacker["army_cell"] = [frontier_state.city_cell.x + 1, frontier_state.city_cell.y]
	frontier_state.kingdoms[0] = frontier_attacker
	DiplomacyCatalogScript.set_treaty(frontier_state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "war", frontier_state.turn_number)
	_check(frontier_state.begin_player_city_defense_battle(0, 0), "a non-capital settlement can be attacked")
	frontier_state.complete_battle(no_defenders, _force(2), false, {"enemy_kills": 1, "enemy_damage": 20.0})
	_check(not frontier_state.player_capital_lost and not frontier_state.campaign_lost, "losing a non-capital settlement does not end the campaign")

	# Automatic AI sieges are checked at the end of the AI turn as well.
	var auto_state := CampaignStateScript.new()
	root.add_child(auto_state)
	auto_state.new_campaign(true)
	auto_state.cities.clear()
	auto_state.active_city_id = -1
	auto_state.advance_campaign_turn()
	_check(auto_state.player_capital_lost and auto_state.campaign_lost, "automatic capture of the capital triggers defeat during AI turn processing")
	var auto_lost_turn := auto_state.turn_number
	auto_state.advance_campaign_turn()
	_check(auto_state.turn_number == auto_lost_turn, "automatic capital defeat prevents all later turn advancement")

	# Empty capital garrisons are captured immediately in manual-defense mode;
	# this must still produce a completed defeat and must not open an empty battle.
	var empty_state := CampaignStateScript.new()
	root.add_child(empty_state)
	empty_state.new_campaign(true)
	var empty_attacker: Dictionary = empty_state.kingdoms[0]
	empty_attacker["army"] = _force(3)
	empty_attacker["army_cell"] = [empty_state.city_cell.x + 1, empty_state.city_cell.y]
	empty_state.kingdoms[0] = empty_attacker
	DiplomacyCatalogScript.set_treaty(empty_state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "war", empty_state.turn_number)
	_check(empty_state.begin_player_city_defense_battle(0, 0), "an empty capital garrison is captured without starting a tactical battle")
	_check(empty_state.player_capital_lost and empty_state.campaign_lost and not empty_state.battle_in_progress, "empty-garrison capital capture still ends the campaign")

	# Rebuild a Stage 1b-style save: the capital-loss bit exists, but campaign_lost
	# has not yet been set. Loading it must migrate directly to final defeat.
	_check(capital_state.save_campaign(), "a defeated campaign can be safely saved")
	var save_path := "user://project_ember_campaign.json"
	var save_file := FileAccess.open(save_path, FileAccess.READ)
	var saved_data: Variant = JSON.parse_string(save_file.get_as_text()) if save_file != null else null
	if save_file != null:
		save_file.close()
	_check(saved_data is Dictionary and bool(saved_data.get("player_capital_lost", false)), "capital-loss state is present in the campaign save")
	if saved_data is Dictionary:
		saved_data["campaign_lost"] = false
		var legacy_file := FileAccess.open(save_path, FileAccess.WRITE)
		if legacy_file != null:
			legacy_file.store_string(JSON.stringify(saved_data))
			legacy_file.close()
	var migrated_state := CampaignStateScript.new()
	root.add_child(migrated_state)
	_check(migrated_state.load_campaign(), "a saved campaign with an already-lost capital can be loaded")
	_check(migrated_state.player_capital_lost and migrated_state.campaign_lost, "loading a Stage 1b capital-loss save completes the defeat migration")
	_check(CampaignStateScript.SAVE_VERSION == 1, "capital defeat retains campaign save version one")

	capital_state.queue_free()
	frontier_state.queue_free()
	auto_state.queue_free()
	migrated_state.queue_free()
	await process_frame
	var audio := root.get_node_or_null("AudioManager")
	if audio != null and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("Conquest Stage 1c smoke tests failed: %d/%d" % [_failures, _checks])
		quit(1)
	else:
		print("All Conquest Stage 1c tests passed. Checks: %d." % _checks)
		quit(0)
