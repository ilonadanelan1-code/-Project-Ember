extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const CitySiegeCatalogScript = preload("res://scripts/city_siege_catalog.gd")

var _checks: int = 0
var _failures: int = 0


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
	var state: Variant = CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign()
	var attacker: Dictionary = state.kingdoms[0].duplicate(true)
	attacker["war_target_kingdom_id"] = DiplomacyCatalogScript.PLAYER_ID
	attacker["war_target_kind"] = "city"
	attacker["war_target_city_index"] = 0
	attacker["war_target_key"] = "%d:city:0" % DiplomacyCatalogScript.PLAYER_ID
	attacker["target_kingdom_id"] = DiplomacyCatalogScript.PLAYER_ID
	attacker["siege_retry_target_key"] = "-1:0"
	attacker["siege_retry_after_turn"] = state.turn_number + 3
	var ai_cities: Array = attacker.get("cities", [])
	if not ai_cities.is_empty() and ai_cities[0] is Dictionary:
		var ai_city: Dictionary = ai_cities[0]
		ai_city["siege_state"] = {
			"attacker_id": CitySiegeCatalogScript.PLAYER_ATTACKER_ID,
			"started_turn": maxi(1, state.turn_number - 2),
			"last_progress_turn": maxi(1, state.turn_number - 1),
			"progress": 31.0,
			"ticks": 2,
			"wall_level": 1,
		}
		ai_cities[0] = ai_city
		attacker["cities"] = ai_cities
	state.kingdoms[0] = attacker

	var player_city: Dictionary = state.cities[0].duplicate(true)
	player_city["siege_state"] = {
		"attacker_id": 0,
		"started_turn": maxi(1, state.turn_number - 2),
		"last_progress_turn": maxi(1, state.turn_number - 1),
		"progress": 54.0,
		"ticks": 3,
		"wall_level": 1,
	}
	state.cities[0] = player_city
	DiplomacyCatalogScript.set_treaty(
		state.diplomacy_relations,
		DiplomacyCatalogScript.PLAYER_ID,
		0,
		"war",
		state.turn_number
	)
	var peace_offers: Array[Dictionary] = [{
		"offer_id": "pass40-player-peace-0",
		"kingdom_id": 0,
		"action": "offer_peace",
		"created_turn": state.turn_number,
		"expires_turn": state.turn_number + 3,
	}]
	state.pending_diplomacy_offers = peace_offers

	var response: Dictionary = state.respond_to_diplomacy_offer("pass40-player-peace-0", true)
	_check(bool(response.get("ok", false)), "CampaignState accepts a valid AI peace offer")
	_check(
		str(DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0).get("treaty", "")) == "peace",
		"accepted offer changes the player-AI treaty to peace"
	)
	var cleared_attacker: Dictionary = state.kingdoms[0]
	_check(int(cleared_attacker.get("war_target_kingdom_id", -99)) == -99, "accepted peace clears the AI field-war order")
	var updated_city: Dictionary = state.cities[0]
	var siege_value: Variant = updated_city.get("siege_state", {})
	_check(siege_value is Dictionary and siege_value.is_empty(), "accepted peace clears the AI siege marker from the player's city")
	_check(
		int(cleared_attacker.get("siege_retry_after_turn", 0)) == 0 and str(cleared_attacker.get("siege_retry_target_key", "")) == "",
		"accepted peace clears the obsolete retry cooldown"
	)
	var updated_ai_cities: Array = cleared_attacker.get("cities", [])
	if not updated_ai_cities.is_empty() and updated_ai_cities[0] is Dictionary:
		var updated_ai_city: Dictionary = updated_ai_cities[0]
		var player_siege_value: Variant = updated_ai_city.get("siege_state", {})
		_check(player_siege_value is Dictionary and player_siege_value.is_empty(), "accepted peace also clears the player's siege marker from the AI city")
	else:
		_check(true, "AI siege cleanup fixture has no first city to inspect")
	_check(CampaignStateScript.SAVE_VERSION == 1, "peace siege cleanup does not change SAVE_VERSION")

	# Exercise the second production entry point: a player-initiated peace offer
	# accepted deterministically by the AI, rather than a pending AI offer.
	var action_state: Variant = CampaignStateScript.new()
	root.add_child(action_state)
	action_state.new_campaign()
	var action_attacker: Dictionary = action_state.kingdoms[0].duplicate(true)
	action_attacker["war_target_kingdom_id"] = DiplomacyCatalogScript.PLAYER_ID
	action_attacker["war_target_kind"] = "city"
	action_attacker["war_target_city_index"] = 0
	action_attacker["war_target_key"] = "%d:city:0" % DiplomacyCatalogScript.PLAYER_ID
	action_attacker["target_kingdom_id"] = DiplomacyCatalogScript.PLAYER_ID
	action_state.kingdoms[0] = action_attacker
	var action_city: Dictionary = action_state.cities[0].duplicate(true)
	action_city["siege_state"] = {
		"attacker_id": 0,
		"started_turn": maxi(1, action_state.turn_number - 2),
		"last_progress_turn": maxi(1, action_state.turn_number - 1),
		"progress": 72.0,
		"ticks": 4,
		"wall_level": 1,
	}
	action_state.cities[0] = action_city
	DiplomacyCatalogScript.set_treaty(
		action_state.diplomacy_relations,
		DiplomacyCatalogScript.PLAYER_ID,
		0,
		"war",
		action_state.turn_number
	)
	var action_preview: Dictionary = action_state.get_diplomacy_action_preview(0, "offer_peace")
	_check(bool(action_preview.get("available", false)), "player-initiated peace offer is available during war")
	var acceptance_chance := int(action_preview.get("chance", 0))
	var accepted_seed := -1
	for seed_candidate in range(10000):
		if DiplomacyCatalogScript.deterministic_acceptance(
			"offer_peace", 0, action_state.turn_number, seed_candidate, acceptance_chance
		):
			accepted_seed = seed_candidate
			break
	_check(accepted_seed >= 0, "test finds deterministic seed for accepted player peace offer")
	if accepted_seed >= 0:
		action_state.world_seed = accepted_seed
		var action_response: Dictionary = action_state.perform_diplomacy_action("offer_peace", 0)
		_check(bool(action_response.get("accepted", false)), "AI accepts the deterministic player peace offer")
		var action_updated_city: Dictionary = action_state.cities[0]
		var action_siege: Variant = action_updated_city.get("siege_state", {})
		_check(action_siege is Dictionary and action_siege.is_empty(), "player-initiated peace also clears the AI siege marker immediately")
		_check(int(action_state.kingdoms[0].get("war_target_kingdom_id", -99)) == -99, "player-initiated peace clears the AI field order")

	var audio := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio) and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	print("CAMPAIGN_PLAYER_PEACE_CLEARS_AI_SIEGE_SUMMARY checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
