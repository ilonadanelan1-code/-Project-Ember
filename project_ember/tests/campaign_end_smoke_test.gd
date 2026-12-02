extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const ConquestCatalogScript = preload("res://scripts/conquest_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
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
	# A surviving player city prevents defeat, including when its garrison is
	# the only remaining military force.
	var garrison_state := CampaignStateScript.new()
	root.add_child(garrison_state)
	garrison_state.new_campaign(false)
	garrison_state.player_units.clear()
	garrison_state.city_garrison = _force(1)
	garrison_state._save_active_city()
	garrison_state._sync_selected_player_army_from_legacy()
	garrison_state.evaluate_campaign_end_state()
	_check(not garrison_state.campaign_lost, "a surviving city with a garrison prevents defeat")
	_check(garrison_state.get_player_army_total_units() == 0 and not garrison_state.cities.is_empty(), "the garrison-survival case has no field army and retains its city")
	# This was a real load regression: the old guard rejected a nonterminal save
	# before it inspected the cities array, despite the city being valid and alive.
	garrison_state._prevent_save_overwrite = false
	_check(garrison_state.save_campaign(), "a campaign with only a surviving city and its garrison can be saved")
	var restored_garrison_state := CampaignStateScript.new()
	root.add_child(restored_garrison_state)
	_check(restored_garrison_state.load_campaign(), "a campaign with no field army but a surviving city can be loaded")
	_check(
		not restored_garrison_state.campaign_lost
		and restored_garrison_state.get_player_army_total_units() == 0
		and restored_garrison_state.cities.size() == 1
		and restored_garrison_state.city_garrison.size() == 1,
		"save/load preserves the city and its garrison without inventing a field army"
	)
	# Pre-city-system saves omit the cities field. The loader's legacy fallback
	# must recreate the original capital even when the saved field army is empty.
	var legacy_save_file := FileAccess.open("user://project_ember_campaign.json", FileAccess.READ)
	var legacy_data: Variant = JSON.parse_string(legacy_save_file.get_as_text()) if legacy_save_file != null else null
	if legacy_save_file != null:
		legacy_save_file.close()
	var legacy_save_rewritten := false
	if legacy_data is Dictionary:
		legacy_data.erase("cities")
		var legacy_write_file := FileAccess.open("user://project_ember_campaign.json", FileAccess.WRITE)
		if legacy_write_file != null:
			legacy_write_file.store_string(JSON.stringify(legacy_data))
			legacy_write_file.flush()
			legacy_save_rewritten = legacy_write_file.get_error() == OK
			legacy_write_file.close()
	_check(legacy_save_rewritten, "legacy fixture without the cities field is prepared")
	var legacy_city_state := CampaignStateScript.new()
	root.add_child(legacy_city_state)
	_check(legacy_city_state.load_campaign(), "legacy save without cities or field-army units remains loadable")
	_check(
		legacy_city_state.cities.size() == 1
		and legacy_city_state.get_player_army_total_units() == 0
		and not legacy_city_state.campaign_lost,
		"legacy city fallback recreates a surviving capital before defeat evaluation"
	)
	garrison_state.campaign_winner_id = DiplomacyCatalogScript.PLAYER_ID
	_check(not garrison_state.move_selected_player_army(garrison_state.player_cell + Vector2i(1, 0)), "army movement is blocked after a campaign result")
	_check(not garrison_state.queue_settler(), "settler recruitment is blocked after a campaign result")
	garrison_state.campaign_winner_id = -2

	# A field army prevents defeat even when no city currently remains.
	var army_state := CampaignStateScript.new()
	root.add_child(army_state)
	army_state.new_campaign(false)
	army_state.cities.clear()
	army_state.active_city_id = -1
	army_state.city_garrison.clear()
	army_state.player_units = _force(2)
	army_state._sync_selected_player_army_from_legacy()
	army_state.evaluate_campaign_end_state()
	_check(not army_state.campaign_lost, "a surviving field army prevents defeat while no city remains and capital loss is not recorded")

	# Defeat without capital loss occurs only when both city and field-army lists
	# are empty.
	army_state.player_units.clear()
	army_state._sync_selected_player_army_from_legacy()
	army_state.evaluate_campaign_end_state()
	_check(army_state.campaign_lost, "no cities and no field armies trigger defeat")
	_check(army_state.campaign_end_reason == "realm_eliminated", "cityless defeat records the realm-eliminated end reason")

	# Capital loss is an unconditional defeat, even if a field army survives.
	var capital_state := CampaignStateScript.new()
	root.add_child(capital_state)
	capital_state.new_campaign(false)
	capital_state.player_capital_lost = true
	capital_state.evaluate_campaign_end_state()
	_check(capital_state.get_player_army_total_units() > 0, "capital-loss test retains a surviving field army")
	_check(capital_state.campaign_lost and capital_state.campaign_end_reason == "capital_lost", "loss of the original capital always ends the campaign")

	# The catalogue's conquest threshold is explicit, bounded and reusable.
	_check(ConquestCatalogScript.is_city_share_victory(75, 100), "75 percent city control satisfies conquest victory")
	_check(not ConquestCatalogScript.is_city_share_victory(74, 100), "74 percent city control does not satisfy conquest victory")
	_check(not ConquestCatalogScript.is_city_share_victory(1, 0), "an empty world cannot award a city-share victory")
	var capital_cells := WorldGeneratorScript.kingdom_capital_cells()
	var capital_records: Array[Dictionary] = []
	for index in range(capital_cells.size()):
		var cell: Vector2i = capital_cells[index]
		capital_records.append({"cell": [cell.x, cell.y]})
	_check(ConquestCatalogScript.owns_all_capitals(capital_records, capital_cells), "holding every AI capital satisfies the capital victory condition")
	_check(not ConquestCatalogScript.owns_all_capitals(capital_records.slice(0, capital_records.size() - 1), capital_cells), "missing one AI capital prevents capital victory")

	# Player conquest victory becomes terminal and blocks map-related gameplay
	# actions, turn advancement and battle entry.
	var winner_state := CampaignStateScript.new()
	root.add_child(winner_state)
	winner_state.new_campaign(false)
	winner_state.cities.clear()
	winner_state.active_city_id = -1
	for city_record in capital_records:
		winner_state.cities.append(winner_state._make_city_record(
			winner_state.cities.size(),
			"Завоёванная столица",
			WorldGeneratorScript.array_to_cell(city_record.get("cell", [])),
			5, 0, 0, 0, [], []
		))
	winner_state.campaign_winner_id = -2
	winner_state.evaluate_campaign_end_state()
	_check(winner_state.campaign_winner_id == DiplomacyCatalogScript.PLAYER_ID, "holding every AI capital awards an integrated conquest victory")
	_check(winner_state.campaign_end_reason == "conquest", "capital victory records the conquest end reason")
	_check(winner_state.is_campaign_finished(), "a conquest or magic winner is a terminal campaign state")
	var finished_turn := winner_state.turn_number
	winner_state.advance_campaign_turn()
	_check(winner_state.turn_number == finished_turn, "turn advancement is blocked after any campaign victory")
	_check(not winner_state.begin_battle(), "new tactical battles are blocked after campaign victory")
	_check(not winner_state.select_city_by_id(0), "city switching is blocked after campaign victory")
	_check(not winner_state.set_city_defense_mode("manual"), "city defense settings are blocked after campaign victory")

	# Every winner ID, including an AI winner, is terminal.
	var ai_winner := CampaignStateScript.new()
	root.add_child(ai_winner)
	ai_winner.new_campaign(false)
	ai_winner.campaign_winner_id = 0
	var ai_finished_turn := ai_winner.turn_number
	ai_winner.advance_campaign_turn()
	_check(ai_winner.is_campaign_finished() and ai_winner.turn_number == ai_finished_turn, "an AI victory also locks the campaign")

	# Statistics and terminal state are optional save data and remain compatible
	# with SAVE_VERSION 1. Use a structurally valid campaign with its active city.
	var saved_winner := CampaignStateScript.new()
	root.add_child(saved_winner)
	saved_winner.new_campaign(true)
	saved_winner.campaign_winner_id = DiplomacyCatalogScript.PLAYER_ID
	saved_winner.campaign_end_reason = "conquest"
	saved_winner.campaign_statistics = {
		"battles_total": 8,
		"battles_won": 5,
		"battles_lost": 3,
		"player_unit_losses": 17,
		"enemy_unit_losses": 29,
		"cities_captured": 6,
		"cities_lost": 1,
	}
	_check(saved_winner.save_campaign(), "terminal campaign statistics save successfully")
	var loaded_winner := CampaignStateScript.new()
	root.add_child(loaded_winner)
	_check(loaded_winner.load_campaign(), "a completed campaign with an active city can be loaded")
	_check(loaded_winner.is_campaign_finished() and loaded_winner.campaign_winner_id == DiplomacyCatalogScript.PLAYER_ID, "the winning state survives save/load")
	_check(int(loaded_winner.campaign_statistics.get("battles_won", 0)) == 5 and int(loaded_winner.campaign_statistics.get("cities_captured", 0)) == 6, "campaign statistics survive save/load")

	# Old Stage 1c saves could mark defeat when the field army and garrisons
	# were empty even though a player city still existed. Re-evaluate those saves.
	var legacy_state := CampaignStateScript.new()
	root.add_child(legacy_state)
	legacy_state.new_campaign(true)
	legacy_state.campaign_winner_id = -2
	legacy_state.campaign_end_reason = ""
	legacy_state.player_capital_lost = false
	legacy_state.campaign_lost = true
	legacy_state.player_units.clear()
	legacy_state._sync_selected_player_army_from_legacy()
	legacy_state._save_active_city()
	_check(legacy_state.save_campaign(), "a legacy-style false defeat can be represented in a save")
	var migrated_state := CampaignStateScript.new()
	root.add_child(migrated_state)
	_check(migrated_state.load_campaign(), "a legacy-style save with a false defeat can be loaded")
	_check(not migrated_state.campaign_lost and not migrated_state.is_campaign_finished(), "a surviving city clears the obsolete no-army defeat flag on load")
	_check(CampaignStateScript.SAVE_VERSION == 1, "campaign result data does not change the save schema version")

	garrison_state.queue_free()
	army_state.queue_free()
	capital_state.queue_free()
	winner_state.queue_free()
	ai_winner.queue_free()
	saved_winner.queue_free()
	loaded_winner.queue_free()
	legacy_state.queue_free()
	migrated_state.queue_free()
	await process_frame
	if _failures > 0:
		printerr("Campaign end smoke tests failed: %d/%d" % [_failures, _checks])
		quit(1)
	else:
		print("All Campaign end smoke tests passed. Checks: %d." % _checks)
		quit(0)
