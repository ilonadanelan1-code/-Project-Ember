extends Node

const ArcaneVictoryScript = preload("res://scripts/arcane_victory_catalog.gd")
const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const ConquestCatalogScript = preload("res://scripts/conquest_catalog.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")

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


func _find_location_index(locations: Array, location_id: String) -> int:
	for index in range(locations.size()):
		if locations[index] is Dictionary and str(locations[index].get("id", "")) == location_id:
			return index
	return -1


func _find_nexus_index(locations: Array) -> int:
	for index in range(locations.size()):
		if str(locations[index].get("type", "")) == ArcaneVictoryScript.NEXUS_LOCATION_ID:
			return index
	return -1


func _run() -> void:
	var world_seed := 841207
	var generated := WorldLocationCatalogScript.generate_locations(world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION)
	var nexus_index := _find_nexus_index(generated)
	_check(nexus_index >= 0, "test world contains a leyline nexus")
	var only_nexus_has_garrison := true
	for location in generated:
		if str(location.get("type", "")) == ArcaneVictoryScript.NEXUS_LOCATION_ID:
			only_nexus_has_garrison = only_nexus_has_garrison and location.get("garrison", []) is Array
		else:
			only_nexus_has_garrison = only_nexus_has_garrison and not location.has("garrison")
	_check(only_nexus_has_garrison, "new garrison data exists only on leyline nexus records")

	var oversized: Array[Dictionary] = []
	for index in range(6):
		oversized.append({
			"role": UnitCatalogScript.ROLE_MELEE,
			"health": 70.0 + float(index),
			"experience": index * 10,
			"test_unit_id": "unit_%d" % index,
		})
	var normalized := ConquestCatalogScript.normalize_leyline_garrison(oversized)
	_check(ConquestCatalogScript.LEYLINE_GARRISON_CAPACITY == 4 and normalized.size() == 4, "leyline garrison has a hard capacity of four units")
	_check(ConquestCatalogScript.LEYLINE_GARRISON_UPKEEP_MULTIPLIER == 1.0, "leyline garrison upkeep multiplier is exactly 1.0")

	var transfer_source := oversized.duplicate(true)
	var transfer := ConquestCatalogScript.transfer_to_leyline_garrison(transfer_source, [], [0, 2, 4, 5])
	var moved_source: Array = transfer.get("source_units", [])
	var moved_garrison: Array = transfer.get("destination_units", [])
	var moved_ids: Array[String] = []
	for unit in moved_source + moved_garrison:
		moved_ids.append(str(unit.get("test_unit_id", "")))
	var unique_ids: Dictionary = {}
	for unit_id in moved_ids:
		unique_ids[unit_id] = true
	_check(bool(transfer.get("success", false)) and moved_source.size() == 2 and moved_garrison.size() == 4, "transfer removes selected units from the source and fills four garrison slots")
	_check(moved_ids.size() == 6 and unique_ids.size() == 6, "transfer preserves all six unit records exactly once without duplication")
	_check(str(moved_garrison[2].get("test_unit_id", "")) == "unit_4" and int(moved_garrison[2].get("experience", -1)) == 40, "transfer preserves unit identity and veterancy data")
	var over_capacity := ConquestCatalogScript.transfer_to_leyline_garrison(transfer_source, moved_garrison, [0])
	_check(not bool(over_capacity.get("success", false)) and over_capacity.get("source_units", []).size() == transfer_source.size() and over_capacity.get("destination_units", []).size() == moved_garrison.size(), "over-capacity transfer fails atomically without mutating either side")
	var invalid_selection := ConquestCatalogScript.transfer_to_leyline_garrison(transfer_source, [], [99])
	_check(not bool(invalid_selection.get("success", false)) and invalid_selection.get("source_units", []).size() == transfer_source.size() and invalid_selection.get("destination_units", []).is_empty(), "invalid transfer selection fails atomically")

	var unit_role := UnitCatalogScript.ROLE_MELEE
	var max_health := UnitCatalogScript.get_max_health(unit_role)
	var full_health := [{"role": unit_role, "health": max_health, "experience": 0}]
	var wounded := [{"role": unit_role, "health": max_health * 0.5, "experience": 0}]
	var veteran := [{"role": unit_role, "health": max_health, "experience": 999999}]
	var full_strength := ConquestCatalogScript.get_leyline_garrison_defense_strength(full_health)
	_check(full_strength > ConquestCatalogScript.get_leyline_garrison_defense_strength(wounded), "defensive strength decreases with current unit health")
	_check(ConquestCatalogScript.get_leyline_garrison_defense_strength(veteran) > full_strength, "defensive strength includes veterancy multipliers")
	var expected_upkeep := float(UnitCatalogScript.get_data(unit_role).get("upkeep", 0.0)) * ConquestCatalogScript.LEYLINE_GARRISON_UPKEEP_MULTIPLIER
	_check(is_equal_approx(ConquestCatalogScript.get_leyline_garrison_upkeep_fractional(full_health), expected_upkeep), "node garrison upkeep charges the full unit upkeep at coefficient 1.0")

	var legacy_records: Array[Dictionary] = []
	for location in generated:
		legacy_records.append(location.duplicate(true))
	var legacy_nexus_id := str(legacy_records[nexus_index].get("id", ""))
	legacy_records[nexus_index]["cleared"] = true
	legacy_records[nexus_index]["cleared_by"] = 4
	legacy_records[nexus_index]["cleared_turn"] = 12
	legacy_records[nexus_index].erase("garrison")
	var legacy_normalized := WorldLocationCatalogScript.normalize_locations(legacy_records, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION)
	var legacy_normalized_index := _find_location_index(legacy_normalized, legacy_nexus_id)
	_check(legacy_normalized_index >= 0 and legacy_normalized[legacy_normalized_index].get("garrison", []).is_empty(), "legacy save without a garrison loads the nexus with an empty garrison")
	_check(legacy_normalized_index >= 0 and int(legacy_normalized[legacy_normalized_index].get("cleared_by", -2)) == 4, "legacy normalization preserves the existing AI owner id")

	var ownership_preserved := true
	for owner_id in [-2, -1, 0, 8]:
		var ownership_records: Array[Dictionary] = []
		for location in generated:
			ownership_records.append(location.duplicate(true))
		ownership_records[nexus_index]["cleared"] = owner_id != -2
		ownership_records[nexus_index]["cleared_by"] = owner_id
		var normalized_owner := WorldLocationCatalogScript.normalize_locations(ownership_records, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION)
		var owner_record: Dictionary = normalized_owner[_find_location_index(normalized_owner, legacy_nexus_id)]
		ownership_preserved = ownership_preserved and int(owner_record.get("cleared_by", -99)) == owner_id
	_check(ownership_preserved, "neutral, player and AI owner ids retain the established cleared_by encoding")
	var unowned_garrison_records: Array[Dictionary] = []
	for location in generated:
		var copy: Dictionary = location.duplicate(true)
		if str(copy.get("type", "")) == ArcaneVictoryScript.NEXUS_LOCATION_ID:
			copy["garrison"] = [oversized[0].duplicate(true)]
		unowned_garrison_records.append(copy)
	var unowned_normalized := WorldLocationCatalogScript.normalize_locations(unowned_garrison_records, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION)
	var unowned_nexus := unowned_normalized[_find_location_index(unowned_normalized, legacy_nexus_id)]
	_check(unowned_nexus.get("garrison", []).is_empty(), "neutral or uncleared nexus cannot retain stored garrison units")

	var arcane_sites: Array = [
		{"type": "leyline_nexus", "cleared": true, "cleared_by": -1},
		{"type": "leyline_nexus", "cleared": true, "cleared_by": 0},
		{"type": "leyline_nexus", "cleared": true, "cleared_by": 2},
		{"type": "leyline_nexus", "cleared": false, "cleared_by": -2},
	]
	_check(ArcaneVictoryScript.count_controlled_nexuses(arcane_sites, -1) == 1, "arcane victory counts only player-owned cleared nexuses")
	_check(ArcaneVictoryScript.count_controlled_nexuses(arcane_sites, 0) == 1, "arcane victory counts only the selected AI kingdom's cleared nexuses")
	_check(ArcaneVictoryScript.count_controlled_nexuses(arcane_sites, 1) == 0, "arcane victory excludes neutral and differently owned nexuses")

	var ai_location := {
		"id": "ai_nexus_test",
		"type": ArcaneVictoryScript.NEXUS_LOCATION_ID,
		"cleared": true,
		"cleared_by": 2,
		"cleared_turn": 7,
		"garrison": [],
	}
	var ai_survivors: Array[Dictionary] = []
	for index in range(6):
		ai_survivors.append({
			"role": UnitCatalogScript.ROLE_MELEE if index % 2 == 0 else UnitCatalogScript.ROLE_SPEAR,
			"health": 80.0,
			"experience": 20 + index,
		})
	var ai_capture := KingdomAIScript.capture_leyline_nexus_garrison(ai_location, ai_survivors)
	var ai_field_army: Array = ai_capture.get("army", [])
	var ai_garrison: Array = ai_capture.get("garrison", [])
	_check(bool(ai_capture.get("success", false)) and ai_garrison.size() == 4 and ai_field_army.size() == 2, "AI capture moves up to four survivors into the nexus garrison and keeps the remainder in its field army")
	_check(ai_field_army.size() + ai_garrison.size() == ai_survivors.size(), "AI capture preserves every surviving unit exactly once")
	_check(int(ai_location.get("cleared_by", -2)) == 2 and str(ai_location.get("id", "")) == "ai_nexus_test", "AI garrison remains attached to the same kingdom-owned node")
	var empty_defense_location := {"type": "leyline_nexus", "guard_tier": 1, "guardian_health": 95.0, "guards": [], "garrison": []}
	var guarded_defense_location := empty_defense_location.duplicate(true)
	guarded_defense_location["garrison"] = full_health
	_check(KingdomAIScript._estimate_location_strength(guarded_defense_location) > KingdomAIScript._estimate_location_strength(empty_defense_location), "AI target-defense estimate includes stored nexus garrison strength")

	var state: Variant = CampaignStateScript.new()
	get_tree().root.add_child(state)
	state.new_campaign(false, world_seed)
	state._prevent_save_overwrite = false
	var state_nexus_index := _find_nexus_index(state.neutral_locations)
	_check(state_nexus_index >= 0, "campaign state exposes a generated nexus for transfer and persistence tests")
	if state_nexus_index >= 0:
		var node: Dictionary = state.neutral_locations[state_nexus_index]
		node["cleared"] = true
		node["cleared_by"] = -1
		node["cleared_turn"] = state.turn_number
		node["garrison"] = []
		state.neutral_locations[state_nexus_index] = node
		var node_id := str(node.get("id", ""))
		var node_cell := WorldGeneratorScript.array_to_cell(node.get("cell", []))
		var neighbors := WorldGeneratorScript.neighbors()
		state.player_cell = node_cell + neighbors[0] * 2
		_check(not state.can_manage_leyline_garrison(str(node.get("id", ""))), "node garrison cannot be managed from more than one hex away")
		state.player_cell = node_cell + neighbors[0]
		_check(state.can_manage_leyline_garrison(str(node.get("id", ""))), "owned adjacent nexus allows its garrison to be managed")
		var test_player_units: Array[Dictionary] = [
			{"role": UnitCatalogScript.ROLE_MELEE, "health": UnitCatalogScript.get_max_health(UnitCatalogScript.ROLE_MELEE), "experience": 0},
			{"role": UnitCatalogScript.ROLE_RANGED, "health": UnitCatalogScript.get_max_health(UnitCatalogScript.ROLE_RANGED), "experience": 25},
			{"role": UnitCatalogScript.ROLE_SPEAR, "health": UnitCatalogScript.get_max_health(UnitCatalogScript.ROLE_SPEAR), "experience": 10},
		]
		state.player_units = test_player_units
		state._sync_selected_player_army_from_legacy()
		var upkeep_before: int = state.get_army_upkeep_per_turn()
		var first_transfer: bool = state.transfer_unit_to_leyline_garrison(node_id, 0)
		var current_node: Dictionary = state.neutral_locations[state_nexus_index]
		_check(first_transfer and state.player_units.size() == 2 and current_node.get("garrison", []).size() == 1, "player transfer moves one real squad from field army to an owned adjacent nexus")
		_check(state.get_army_upkeep_per_turn() == upkeep_before, "moving a squad into a node does not reduce its upkeep or bypass maintenance")
		var second_transfer: bool = state.transfer_unit_to_leyline_garrison(node_id, 0)
		_check(second_transfer and state.player_units.size() == 1 and state.neutral_locations[state_nexus_index].get("garrison", []).size() == 2, "player can fill a node garrison while retaining one field squad")
		var strand_attempt: bool = state.transfer_unit_to_leyline_garrison(node_id, 0)
		_check(not strand_attempt and state.player_units.size() == 1, "player cannot transfer the final field squad into a nexus")
		var return_transfer: bool = state.transfer_unit_from_leyline_garrison(node_id, 0)
		_check(return_transfer and state.player_units.size() == 2 and state.neutral_locations[state_nexus_index].get("garrison", []).size() == 1, "player can return a stored squad to the field army without duplication")
		var protected_node: Dictionary = state.neutral_locations[state_nexus_index]
		protected_node["cleared_by"] = 0
		_check(not state.can_manage_leyline_garrison(node_id), "player cannot manage an AI-owned nexus garrison")
		state.neutral_locations[state_nexus_index] = protected_node
		_check(not state.transfer_unit_from_leyline_garrison(node_id, 0), "player cannot withdraw troops from an AI-owned nexus")
		protected_node["cleared_by"] = -1
		state.neutral_locations[state_nexus_index] = protected_node
		var expected_campaign_upkeep := 0.0
		for unit in protected_node.get("garrison", []):
			var role_id := str(unit.get("role", UnitCatalogScript.ROLE_MELEE))
			expected_campaign_upkeep += float(UnitCatalogScript.get_data(role_id).get("upkeep", 0.0)) * FactionCatalogScript.get_upkeep_multiplier(role_id, state.player_faction) * ConquestCatalogScript.LEYLINE_GARRISON_UPKEEP_MULTIPLIER
		_check(is_equal_approx(state.get_leyline_garrison_upkeep_for_location(protected_node), expected_campaign_upkeep), "campaign charges player nexus garrison with faction modifiers and coefficient 1.0")
		_check(state.save_campaign(), "campaign saves a populated leyline garrison")
		var saved_version := CampaignStateScript.SAVE_VERSION
		var loaded_state: Variant = CampaignStateScript.new()
		get_tree().root.add_child(loaded_state)
		loaded_state.load_campaign()
		var loaded_index := _find_location_index(loaded_state.neutral_locations, node_id)
		_check(loaded_index >= 0 and loaded_state.neutral_locations[loaded_index].get("garrison", []).size() == 1, "save/load round trip preserves the leyline garrison")
		_check(loaded_index >= 0 and int(loaded_state.neutral_locations[loaded_index].get("cleared_by", -2)) == -1, "save/load round trip preserves player ownership")
		_check(saved_version == 1 and CampaignStateScript.SAVE_VERSION == 1, "leyline garrisons remain backward-compatible without changing SAVE_VERSION from 1")

		var save_file := FileAccess.open(CampaignStateScript.SAVE_PATH, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(save_file.get_as_text()) if save_file != null else {}
		if save_file != null:
			save_file.close()
		var removed_garrison := false
		if parsed is Dictionary:
			var saved_locations: Variant = parsed.get("neutral_locations", [])
			if saved_locations is Array:
				for saved_location in saved_locations:
					if saved_location is Dictionary and str(saved_location.get("id", "")) == node_id:
						saved_location.erase("garrison")
						removed_garrison = true
			var rewrite := FileAccess.open(CampaignStateScript.SAVE_PATH, FileAccess.WRITE)
			if rewrite != null:
				rewrite.store_string(JSON.stringify(parsed))
				rewrite.close()
		_check(removed_garrison, "legacy fixture removes the new garrison field from a saved campaign")
		var legacy_state: Variant = CampaignStateScript.new()
		get_tree().root.add_child(legacy_state)
		legacy_state.load_campaign()
		var migrated_index := _find_location_index(legacy_state.neutral_locations, node_id)
		_check(migrated_index >= 0 and legacy_state.neutral_locations[migrated_index].get("garrison", []).is_empty(), "loading an old-format save supplies an empty leyline garrison")
		_check(migrated_index >= 0 and int(legacy_state.neutral_locations[migrated_index].get("cleared_by", -2)) == -1, "old-format loading preserves the node's player owner")
		legacy_state.free()
		loaded_state.free()
	else:
		_check(false, "campaign persistence criteria skipped because no nexus was generated")
	state.free()

	if _failures == 0:
		print("All %d leyline nexus garrison checks passed." % _checks)
	else:
		push_error("%d of %d leyline nexus garrison checks failed." % [_failures, _checks])
	get_tree().quit(0 if _failures == 0 else 1)
