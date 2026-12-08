extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const World = preload("res://scripts/world_generator.gd")
const ConquestCatalog = preload("res://scripts/conquest_catalog.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")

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


func _run() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(true)

	state.player_cell = state.city_cell
	_check(state.can_manage_active_city_garrison(), "the player can manage the active city garrison while adjacent to its city")
	var upkeep_before := state.get_army_upkeep_per_turn()
	var original_army_size := state.player_units.size()
	_check(state.transfer_unit_to_active_city_garrison(0), "an existing field squad can be moved into the active city garrison")
	_check(state.player_units.size() == original_army_size - 1 and state.city_garrison.size() == 1, "garrison transfer moves the same squad instead of duplicating it")
	_check(state.get_army_upkeep_per_turn() == upkeep_before, "moving a squad into a garrison does not reduce total military upkeep")
	_check(not state.transfer_unit_to_active_city_garrison(99), "invalid campaign transfer indices are rejected")

	while state.player_units.size() > 1:
		_check(state.transfer_unit_to_active_city_garrison(0), "additional field squads can be assigned while garrison capacity remains")
	_check(not state.transfer_unit_to_active_city_garrison(0), "the last field squad cannot be stranded inside a city")
	_check(state.can_manage_active_city_garrison(), "garrison controls remain available while the field army is empty")
	state.player_units.clear()
	state._sync_selected_player_army_from_legacy()
	var garrison_size_before_recall := state.city_garrison.size()
	_check(state.transfer_unit_from_active_city_garrison(0), "a squad can be recalled from a garrison into an empty field army")
	_check(state.player_units.size() == 1 and state.city_garrison.size() == garrison_size_before_recall - 1, "recalling a squad updates both rosters without duplication")

	var legacy_kingdoms := KingdomAI.create_initial_kingdoms(86123)
	var first_ai_city: Dictionary = legacy_kingdoms[0]["cities"][0]
	_check(first_ai_city.get("garrison", []) is Array and not first_ai_city.get("garrison", []).is_empty(), "new AI cities receive a separate defensive garrison")
	var normalized_legacy: Dictionary = KingdomAI.normalize_kingdom(
		{"id": 0, "cities": [{"cell": first_ai_city.get("cell", []), "name": "Старый город"}]},
		legacy_kingdoms[0]
	)
	_check(not normalized_legacy["cities"][0].get("garrison", []).is_empty(), "legacy AI city records receive a safe default garrison")
	var cityless := KingdomAI.normalize_kingdom({"id": 0, "cities": [], "army": []}, legacy_kingdoms[0])
	_check(cityless.get("cities", []).is_empty(), "a conquered final city is not silently recreated by legacy normalization")
	var cityless_kingdoms: Array[Dictionary] = [cityless]
	KingdomAI.process_turns(cityless_kingdoms, 20, Vector2i.ZERO, [], 86123)
	_check(cityless_kingdoms[0].get("cities", []).is_empty() and not bool(cityless_kingdoms[0].get("alive", true)), "a cityless defeated realm is eliminated safely during turn processing")

	# The field army must be defeated before any AI city can be attacked.
	var target_kingdom: Dictionary = state.kingdoms[0]
	var target_cities: Array = target_kingdom.get("cities", [])
	var target_city: Dictionary = target_cities[0]
	var target_city_count_before := target_cities.size()
	var target_cell := World.array_to_cell(target_city.get("cell", []))
	target_kingdom["army"] = [{"role": "melee", "health": 100.0, "experience": 0}]
	state.kingdoms[0] = target_kingdom
	state.player_cell = target_cell + Vector2i(1, 0)
	_check(not state.begin_city_battle(0, 0), "a city cannot be assaulted while its kingdom still has a field army")
	_check(state.get_kingdom_field_army_units(0).size() == 1, "campaign exposes the defending kingdom's field army separately from its city garrison")

	# After the field army is removed, an attack begins a persistent siege.
	# The existing tactical battle is entered only after siege progress completes.
	target_kingdom = state.kingdoms[0]
	target_kingdom["army"] = []
	state.kingdoms[0] = target_kingdom
	var player_city_count_before := state.cities.size()
	_check(state.begin_city_battle(0, 0), "a city siege can begin after its field army has been defeated")
	_check(not state.battle_in_progress, "city assault does not bypass the multi-turn siege")
	target_kingdom = state.kingdoms[0]
	target_cities = target_kingdom.get("cities", [])
	target_city = target_cities[0]
	var player_siege: Dictionary = target_city.get("siege_state", {})
	_check(int(player_siege.get("attacker_id", -99)) == -1, "player-led siege is saved on the target city")
	player_siege["progress"] = 100.0
	player_siege["ticks"] = 2
	player_siege["last_progress_turn"] = state.turn_number
	target_city["siege_state"] = player_siege
	target_cities[0] = target_city
	target_kingdom["cities"] = target_cities
	state.kingdoms[0] = target_kingdom
	_check(state.begin_city_battle(0, 0), "a completed siege can enter the existing city battle")
	_check(state.battle_in_progress and state.battle_target_type == "city", "city defense uses the existing tactical battle state with a distinct city target")
	_check(state.enemy_units.size() == ConquestCatalog.normalize_garrison(target_city.get("garrison", [])).size(), "the tactical encounter contains the city garrison, not the defeated field army")
	var no_enemy_survivors: Array[Dictionary] = []
	state.complete_battle(state.player_units, no_enemy_survivors, true, {"player_kills": 2, "player_damage": 30.0})
	_check(state.cities.size() == player_city_count_before + 1, "winning the city battle adds one player-owned settlement")
	_check(state.kingdoms[0].get("cities", []).size() == target_city_count_before - 1, "the conquered city is removed from the former kingdom instead of being restored")
	_check(state.get_city_index_at(target_cell) >= 0, "the conquered city remains on its original strategic-map hex")
	_check(state.cities[state.get_city_index_at(target_cell)].get("garrison", []).is_empty(), "the newly conquered city starts with an empty garrison after its defenders are defeated")
	_check(bool(state.last_battle_result.get("city_captured", false)), "the battle report records a successful city capture")

	# A city with an empty garrison still requires siege progress before capture.
	var empty_state := CampaignStateScript.new()
	root.add_child(empty_state)
	empty_state.new_campaign(true)
	var empty_kingdom: Dictionary = empty_state.kingdoms[0]
	var empty_cities: Array = empty_kingdom.get("cities", [])
	var empty_city: Dictionary = empty_cities[0]
	var empty_cell := World.array_to_cell(empty_city.get("cell", []))
	empty_city["garrison"] = []
	empty_cities[0] = empty_city
	empty_kingdom["cities"] = empty_cities
	empty_kingdom["army"] = []
	empty_state.kingdoms[0] = empty_kingdom
	empty_state.player_cell = empty_cell + Vector2i(1, 0)
	_check(empty_state.begin_city_battle(0, 0), "an undefended city still begins a siege after the field army is gone")
	_check(empty_state.get_city_index_at(empty_cell) < 0, "an undefended city is not captured instantly on siege start")
	empty_kingdom = empty_state.kingdoms[0]
	empty_cities = empty_kingdom.get("cities", [])
	empty_city = empty_cities[0]
	var empty_siege: Dictionary = empty_city.get("siege_state", {})
	empty_siege["progress"] = 100.0
	empty_siege["ticks"] = 2
	empty_siege["last_progress_turn"] = empty_state.turn_number
	empty_city["siege_state"] = empty_siege
	empty_cities[0] = empty_city
	empty_kingdom["cities"] = empty_cities
	empty_state.kingdoms[0] = empty_kingdom
	_check(empty_state.begin_city_battle(0, 0), "a besieged undefended city can be captured after surrender")
	_check(not empty_state.battle_in_progress and empty_state.get_city_index_at(empty_cell) >= 0, "empty garrisons capture without starting a pointless tactical battle after siege")

	state.queue_free()
	empty_state.queue_free()
	await process_frame
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("Conquest Stage 1a smoke tests failed: %d/%d" % [_failures, _checks])
		quit(1)
	else:
		print("All conquest Stage 1a tests passed. Checks: %d." % _checks)
		quit(0)
