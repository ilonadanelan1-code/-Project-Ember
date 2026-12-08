extends Node

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const ConquestCatalogScript = preload("res://scripts/conquest_catalog.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _checks := 0
var _failures := 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _find_nexus_index(locations: Array) -> int:
	for index in range(locations.size()):
		if str(locations[index].get("type", "")) == "leyline_nexus":
			return index
	return -1


func _make_ai_nexus_state(world_seed: int, owner_id: int) -> Dictionary:
	var state: Variant = CampaignStateScript.new()
	get_tree().root.add_child(state)
	state.new_campaign(false, world_seed)
	state._prevent_save_overwrite = false
	state.turn_number = 10
	var nexus_index := _find_nexus_index(state.neutral_locations)
	if nexus_index < 0:
		return {"state": state, "index": -1, "id": ""}
	var location: Dictionary = state.neutral_locations[nexus_index]
	location["cleared"] = true
	location["cleared_by"] = owner_id
	location["cleared_turn"] = 7
	location["garrison"] = [
		{"role": UnitCatalogScript.ROLE_MELEE, "health": 125.0, "experience": 12},
		{"role": UnitCatalogScript.ROLE_RANGED, "health": 96.0, "experience": 8},
	]
	state.neutral_locations[nexus_index] = location
	var cell := WorldGeneratorScript.array_to_cell(location.get("cell", []))
	state.player_cell = cell + WorldGeneratorScript.neighbors()[0]
	return {"state": state, "index": nexus_index, "id": str(location.get("id", ""))}


func _run() -> void:
	var world_seed := 841209
	var fixture := _make_ai_nexus_state(world_seed, 2)
	var state: Variant = fixture.get("state")
	var nexus_index := int(fixture.get("index", -1))
	var node_id := str(fixture.get("id", ""))
	_check(nexus_index >= 0 and not node_id.is_empty(), "test campaign contains an AI-owned leyline nexus")
	if nexus_index < 0:
		state.free()
		get_tree().quit(1)
		return

	var node: Dictionary = state.neutral_locations[nexus_index]
	var node_cell := WorldGeneratorScript.array_to_cell(node.get("cell", []))
	var neighbors := WorldGeneratorScript.neighbors()
	state.player_cell = node_cell + neighbors[0] * 2
	_check(state.get_leyline_nexus_assault_block_reason(node_id).contains("соседний гекс"), "nexus assault requires an adjacent field army")
	state.player_cell = node_cell + neighbors[0]
	node["cleared_turn"] = state.turn_number - 1
	state.neutral_locations[nexus_index] = node
	_check(state.get_leyline_nexus_assault_block_reason(node_id).contains("защищён"), "recently captured nexus has a derived protection window")
	node["cleared_turn"] = state.turn_number - ConquestCatalogScript.LEYLINE_CAPTURE_PROTECTION_TURNS
	state.neutral_locations[nexus_index] = node
	_check(state.get_leyline_nexus_assault_block_reason(node_id).contains("защищён"), "the nexus remains protected throughout the third full turn after capture")
	state.turn_number += 1
	_check(state.get_leyline_nexus_assault_block_reason(node_id).contains("война"), "peace-time assault is blocked after the three-full-turn protection expires")

	DiplomacyCatalogScript.set_treaty(
		state.diplomacy_relations,
		DiplomacyCatalogScript.PLAYER_ID,
		2,
		"war",
		state.turn_number
	)
	_check(state.get_leyline_nexus_assault_block_reason(node_id).is_empty(), "existing war authorizes an adjacent nexus assault")
	var garrison_before: Array = state.neutral_locations[nexus_index].get("garrison", []).duplicate(true)
	_check(state.begin_leyline_nexus_battle(node_id), "AI nexus assault starts through the production battle entry point")
	_check(state.battle_target_type == "leyline_nexus" and state.battle_kingdom_id == 2, "nexus battle retains its location and owner identity")
	_check(state.enemy_units.size() == garrison_before.size(), "tactical enemy force is loaded from the stored nexus garrison")

	var player_survivors: Array[Dictionary] = [state.player_units[0].duplicate(true)]
	var enemy_survivors: Array[Dictionary] = [state.enemy_units[0].duplicate(true)]
	enemy_survivors[0]["health"] = 55.0
	enemy_survivors[0]["experience"] = 18
	state.complete_battle(
		player_survivors,
		enemy_survivors,
		false,
		{"player_kills": 1, "player_damage": 42.0},
		145.0,
		130.0
	)
	var after_loss: Dictionary = state.neutral_locations[nexus_index]
	_check(int(after_loss.get("cleared_by", -2)) == 2, "attacker defeat leaves the original AI owner unchanged")
	_check(after_loss.get("garrison", []).size() == 1, "attacker defeat persists the surviving enemy garrison")
	var retained_garrison: Array = after_loss.get("garrison", [])
	var retained_defender: Dictionary = retained_garrison[0] if not retained_garrison.is_empty() else {}
	_check(not retained_defender.is_empty() and is_equal_approx(float(retained_defender.get("health", 0.0)), 55.0), "surviving defender health is preserved after a lost assault")
	_check(int(after_loss.get("cleared_turn", 0)) == int(node.get("cleared_turn", 0)), "failed assault does not restart the ownership protection timer")
	var owner_kingdom: Dictionary = state.kingdoms[2]
	var owner_hero_value: Variant = owner_kingdom.get("hero", {})
	var owner_hero: Dictionary = owner_hero_value if owner_hero_value is Dictionary else {}
	_check(is_equal_approx(float(owner_hero.get("health", 0.0)), 130.0), "the defending kingdom ruler's remaining health is persisted")

	var gold_before: int = int(state.city_gold)
	var food_before: int = int(state.city_food)
	var production_before: int = int(state.city_production_bank)
	var reward_counter_before: int = int(state.battle_reward_counter)
	_check(state.begin_leyline_nexus_battle(node_id), "remaining enemy garrison can be challenged again while the war continues")
	var victorious_survivors: Array[Dictionary] = [state.player_units[0].duplicate(true)]
	var no_enemy_survivors: Array[Dictionary] = []
	state.complete_battle(
		victorious_survivors,
		no_enemy_survivors,
		true,
		{"player_kills": 2, "player_damage": 86.0},
		150.0,
		0.0
	)
	var after_win: Dictionary = state.neutral_locations[nexus_index]
	_check(int(after_win.get("cleared_by", -2)) == -1, "victory transfers nexus ownership to the player")
	_check(after_win.get("garrison", []).is_empty(), "captured nexus does not retain the defeated AI garrison")
	_check(int(after_win.get("cleared_turn", 0)) == state.turn_number, "successful capture starts its protection window from the current turn")
	_check(str(state.last_battle_result.get("equipment_reward_id", "")).is_empty(), "nexus recapture does not award repeatable battle equipment")
	_check(str(state.last_battle_result.get("location_reward", "")).is_empty(), "nexus recapture does not reuse the neutral-site reward route")
	_check(state.city_gold == gold_before and state.city_food == food_before and state.city_production_bank == production_before, "nexus recapture grants no repeatable city resources")
	_check(state.battle_reward_counter == reward_counter_before, "nexus recapture does not advance the deterministic loot counter")
	_check(state.last_battle_result.get("location_captured", false), "battle report records a successful nexus ownership transfer")
	_check(CampaignStateScript.SAVE_VERSION == 1, "nexus recapture does not change the campaign save version")
	_check(state.get_leyline_nexus_assault_block_reason(node_id).contains("контролем"), "a player-owned nexus cannot be attacked by its current owner")
	_check(state.save_campaign(), "recaptured nexus campaign saves successfully")
	var persisted_state: Variant = CampaignStateScript.new()
	get_tree().root.add_child(persisted_state)
	_check(persisted_state.load_campaign(), "recaptured nexus campaign loads successfully")
	var persisted_index := -1
	for index in range(persisted_state.neutral_locations.size()):
		if str(persisted_state.neutral_locations[index].get("id", "")) == node_id:
			persisted_index = index
			break
	_check(persisted_index >= 0, "save/load round trip retains the recaptured nexus record")
	if persisted_index >= 0:
		var persisted_node: Dictionary = persisted_state.neutral_locations[persisted_index]
		_check(int(persisted_node.get("cleared_by", -2)) == -1, "save/load round trip preserves player ownership of the recaptured nexus")
		_check(persisted_node.get("garrison", []).is_empty(), "save/load round trip does not recreate the defeated AI garrison")
		_check(int(persisted_node.get("cleared_turn", 0)) == state.turn_number, "save/load round trip preserves the recapture protection turn")
	_check(CampaignStateScript.SAVE_VERSION == 1, "recapture persistence retains SAVE_VERSION 1")
	persisted_state.free()

	var claim_fixture := _make_ai_nexus_state(world_seed + 1, 3)
	var claim_state: Variant = claim_fixture.get("state")
	var claim_id := str(claim_fixture.get("id", ""))
	var claim_index := int(claim_fixture.get("index", -1))
	_check(claim_index >= 0 and not claim_id.is_empty(), "second test campaign contains an AI-owned nexus for claim validation")
	if claim_index >= 0:
		var claim_node: Dictionary = claim_state.neutral_locations[claim_index]
		claim_node["cleared_turn"] = claim_state.turn_number - ConquestCatalogScript.LEYLINE_CAPTURE_PROTECTION_TURNS - 1
		claim_state.neutral_locations[claim_index] = claim_node
		var claim := DiplomacyCatalogScript.create_casus_belli(
			claim_state.diplomacy_relations,
			DiplomacyCatalogScript.PLAYER_ID,
			3,
			"victory_race",
			claim_state.turn_number,
			2
		)
		_check(not claim.is_empty(), "test creates an active victory-race casus belli")
		_check(claim_state.get_leyline_nexus_assault_block_reason(claim_id).is_empty(), "active victory-race claim authorizes the adjacent assault")
		_check(claim_state.begin_leyline_nexus_battle(claim_id), "victory-race claim can start the nexus battle")
		var war_record := DiplomacyCatalogScript.get_record(claim_state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 3)
		_check(str(war_record.get("treaty", "")) == "war" and str(war_record.get("war_reason", "")) == "victory_race", "using the claim declares a correctly attributed war")
		_check(not DiplomacyCatalogScript.has_active_casus_belli(war_record, claim_state.turn_number, DiplomacyCatalogScript.PLAYER_ID), "the temporary victory-race claim is consumed when the assault begins")
	claim_state.free()
	state.free()

	if _failures == 0:
		print("All %d leyline nexus retake checks passed." % _checks)
	else:
		push_error("%d of %d leyline nexus retake checks failed." % [_failures, _checks])
	get_tree().quit(0 if _failures == 0 else 1)
