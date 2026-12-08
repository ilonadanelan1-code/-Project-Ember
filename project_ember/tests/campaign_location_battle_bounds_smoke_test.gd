extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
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


func _make_state(seed_value: int) -> Variant:
	var state: Variant = CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false, seed_value)
	state._prevent_save_overwrite = true
	return state


func _run() -> void:
	await _test_out_of_world_player_position_is_rejected()
	await _test_out_of_world_location_is_rejected()
	await _test_missing_location_cell_is_rejected()
	await _test_leyline_assault_rejects_invalid_coordinates()
	await _test_city_capture_rejects_invalid_player_position()
	await _test_garrison_management_rejects_invalid_positions()
	await _test_army_movement_rejects_invalid_origin()
	await _test_valid_adjacent_location_still_starts_battle()
	var audio := root.get_node_or_null("AudioManager")
	if audio != null and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	print("CAMPAIGN_LOCATION_BATTLE_BOUNDS checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _prepare_location(state: Variant, location_index: int, cell: Vector2i) -> String:
	var location: Dictionary = state.neutral_locations[location_index].duplicate(true)
	location["cell"] = WorldGeneratorScript.cell_to_array(cell)
	state.neutral_locations[location_index] = location
	return str(location.get("id", ""))


func _test_out_of_world_player_position_is_rejected() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state: Variant = _make_state(520064)
	var radius := WorldGeneratorScript.get_active_world_radius()
	var location_cell := Vector2i(radius, 0)
	var invalid_player_cell := location_cell + Vector2i(1, 0)
	var location_id := _prepare_location(state, 0, location_cell)
	state.player_cell = invalid_player_cell
	_check(WorldGeneratorScript.is_inside_world(location_cell), "neutral location fixture is inside the world")
	_check(not WorldGeneratorScript.is_inside_world(invalid_player_cell), "player army fixture is outside the world")
	_check(WorldGeneratorScript.hex_distance(invalid_player_cell, location_cell) == 1, "invalid player cell appears adjacent to the edge location")
	_check(not state.begin_location_battle(location_id), "neutral battle rejects an out-of-world player army despite apparent adjacency")
	_check(not state.battle_in_progress, "rejected out-of-world position does not open a neutral battle")
	_check(not bool(state.get_neutral_location_by_id(location_id).get("cleared", false)), "rejected neutral battle leaves the location uncleared")
	state.free()
	await process_frame


func _test_out_of_world_location_is_rejected() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state: Variant = _make_state(520065)
	var radius := WorldGeneratorScript.get_active_world_radius()
	var edge_cell := Vector2i(radius, 0)
	var invalid_location_cell := edge_cell + Vector2i(1, 0)
	var location_id := _prepare_location(state, 0, invalid_location_cell)
	state.player_cell = edge_cell
	_check(WorldGeneratorScript.is_inside_world(edge_cell), "player army fixture is inside the world")
	_check(not WorldGeneratorScript.is_inside_world(invalid_location_cell), "neutral location fixture is outside the world")
	_check(WorldGeneratorScript.hex_distance(edge_cell, invalid_location_cell) == 1, "invalid neutral location appears adjacent to the edge army")
	_check(not state.begin_location_battle(location_id), "neutral battle rejects an out-of-world location coordinate")
	_check(not state.battle_in_progress, "invalid neutral location never opens a battle")
	state.free()
	await process_frame


func _test_missing_location_cell_is_rejected() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state: Variant = _make_state(520067)
	var location: Dictionary = state.neutral_locations[0].duplicate(true)
	var location_id := str(location.get("id", ""))
	location["cell"] = []
	state.neutral_locations[0] = location
	state.player_cell = Vector2i(1, 0)
	_check(not state.begin_location_battle(location_id), "neutral battle rejects a location record with a missing cell coordinate")
	_check(not state.battle_in_progress, "missing neutral location coordinate does not initialize a battle at the world origin")
	state.free()
	await process_frame


func _test_leyline_assault_rejects_invalid_coordinates() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state: Variant = _make_state(520068)
	state.turn_number = 20
	var nexus_index := -1
	for index in range(state.neutral_locations.size()):
		if str(state.neutral_locations[index].get("type", "")) == "leyline_nexus":
			nexus_index = index
			break
	_check(nexus_index >= 0, "test campaign contains a leyline nexus")
	if nexus_index < 0:
		state.free()
		await process_frame
		return
	var radius := WorldGeneratorScript.get_active_world_radius()
	var edge_cell := Vector2i(radius, 0)
	var invalid_cell := edge_cell + Vector2i(1, 0)
	var nexus: Dictionary = state.neutral_locations[nexus_index].duplicate(true)
	var nexus_id := str(nexus.get("id", ""))
	nexus["cell"] = WorldGeneratorScript.cell_to_array(edge_cell)
	nexus["cleared"] = true
	nexus["cleared_by"] = 2
	nexus["cleared_turn"] = 1
	nexus["garrison"] = [{"role": "melee", "health": 100.0, "experience": 0}]
	state.neutral_locations[nexus_index] = nexus
	var claim := DiplomacyCatalogScript.create_casus_belli(
		state.diplomacy_relations,
		DiplomacyCatalogScript.PLAYER_ID,
		2,
		"victory_race",
		state.turn_number,
		2
	)
	_check(not claim.is_empty(), "leyline boundary fixture has an active victory-race claim")
	state.player_cell = invalid_cell
	_check(state.get_leyline_nexus_assault_block_reason(nexus_id).contains("за пределами карты"), "leyline assault blocks a player army outside the world")
	_check(not state.begin_leyline_nexus_battle(nexus_id), "leyline assault entry rejects an out-of-world player army")
	_check(not state.battle_in_progress, "rejected leyline assault does not open a battle")
	var relation := DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 2)
	_check(str(relation.get("treaty", "peace")) == "peace", "rejected leyline assault does not declare war")
	_check(DiplomacyCatalogScript.has_active_casus_belli(relation, state.turn_number, DiplomacyCatalogScript.PLAYER_ID), "rejected leyline assault does not consume its casus belli")
	state.player_cell = edge_cell
	nexus = state.neutral_locations[nexus_index]
	nexus["cell"] = WorldGeneratorScript.cell_to_array(invalid_cell)
	state.neutral_locations[nexus_index] = nexus
	_check(state.get_leyline_nexus_assault_block_reason(nexus_id).contains("за пределами карты"), "leyline assault blocks a nexus coordinate outside the world")
	_check(not state.begin_leyline_nexus_battle(nexus_id), "leyline assault entry rejects an out-of-world nexus coordinate")
	relation = DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 2)
	_check(str(relation.get("treaty", "peace")) == "peace", "invalid nexus coordinate cannot trigger a declaration of war")
	nexus["cell"] = []
	state.neutral_locations[nexus_index] = nexus
	_check(state.get_leyline_nexus_assault_block_reason(nexus_id).contains("за пределами карты"), "leyline assault rejects a nexus record with a missing cell coordinate")
	_check(not state.begin_leyline_nexus_battle(nexus_id), "missing leyline coordinate cannot start a battle at the world origin")
	state.free()
	await process_frame


func _test_city_capture_rejects_invalid_player_position() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state: Variant = _make_state(520069)
	var radius := WorldGeneratorScript.get_active_world_radius()
	var city_cell := Vector2i(radius, 0)
	var invalid_player_cell := city_cell + Vector2i(1, 0)
	var target_kingdom_id := -1
	var target_city_index := -1
	for kingdom_index in range(1, state.kingdoms.size()):
		var candidate: Dictionary = state.kingdoms[kingdom_index]
		var candidate_cities: Variant = candidate.get("cities", [])
		if bool(candidate.get("alive", true)) and candidate_cities is Array and not candidate_cities.is_empty():
			target_kingdom_id = kingdom_index
			target_city_index = 0
			var city: Dictionary = candidate_cities[0].duplicate(true)
			city["cell"] = WorldGeneratorScript.cell_to_array(city_cell)
			candidate_cities[0] = city
			candidate["cities"] = candidate_cities
			candidate["army"] = []
			state.kingdoms[kingdom_index] = candidate
			break
	_check(target_kingdom_id >= 0, "city capture fixture has a living kingdom with a city")
	if target_kingdom_id < 0:
		state.free()
		await process_frame
		return
	state.player_cell = invalid_player_cell
	var player_city_count_before: int = state.cities.size()
	_check(not WorldGeneratorScript.is_inside_world(invalid_player_cell), "city capture fixture puts the army outside the world")
	_check(WorldGeneratorScript.is_inside_world(city_cell), "city capture fixture keeps the target city inside the world")
	_check(not state.capture_kingdom_city(target_kingdom_id, target_city_index), "direct city capture rejects an out-of-world player army despite apparent adjacency")
	_check(state.cities.size() == player_city_count_before, "rejected out-of-world capture does not add a player settlement")
	var retained_kingdom: Dictionary = state.kingdoms[target_kingdom_id]
	_check((retained_kingdom.get("cities", []) as Array).size() > 0, "rejected out-of-world capture preserves the source kingdom city")
	state.free()
	await process_frame


func _test_garrison_management_rejects_invalid_positions() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state: Variant = _make_state(520070)
	var radius := WorldGeneratorScript.get_active_world_radius()
	var edge_cell := Vector2i(radius, 0)
	var invalid_player_cell := edge_cell + Vector2i(1, 0)
	state.active_city_id = 0
	state.city_cell = edge_cell
	var player_city: Dictionary = state.cities[0].duplicate(true)
	player_city["cell"] = WorldGeneratorScript.cell_to_array(edge_cell)
	state.cities[0] = player_city
	var city_garrison_fixture: Array[Dictionary] = [{"role": "melee", "health": 100.0, "experience": 0}]
	state.city_garrison = city_garrison_fixture
	var invalid_cell := edge_cell + Vector2i(1, 0)
	var invalid_city: Dictionary = state.cities[0].duplicate(true)
	invalid_city["cell"] = WorldGeneratorScript.cell_to_array(invalid_cell)
	state.cities[0] = invalid_city
	state.player_cell = edge_cell
	_check(not state.can_manage_active_city_garrison(), "city garrison management rejects an active city outside the world")
	var restored_city: Dictionary = state.cities[0].duplicate(true)
	restored_city["cell"] = WorldGeneratorScript.cell_to_array(edge_cell)
	state.cities[0] = restored_city
	state.player_cell = invalid_player_cell
	_check(not state.can_manage_active_city_garrison(), "city garrison management rejects an out-of-world player army")
	_check(not state.transfer_unit_to_active_city_garrison(0), "out-of-world army cannot transfer units into a city garrison")
	_check(not state.transfer_unit_from_active_city_garrison(0), "out-of-world army cannot withdraw units from a city garrison")
	state.player_cell = edge_cell + Vector2i(-1, 0)
	_check(state.can_manage_active_city_garrison(), "adjacent in-world army retains city garrison access")

	var nexus_index := -1
	for index in range(state.neutral_locations.size()):
		if str(state.neutral_locations[index].get("type", "")) == "leyline_nexus":
			nexus_index = index
			break
	_check(nexus_index >= 0, "garrison fixture contains a leyline nexus")
	if nexus_index >= 0:
		var nexus: Dictionary = state.neutral_locations[nexus_index].duplicate(true)
		var nexus_id := str(nexus.get("id", ""))
		nexus["cell"] = WorldGeneratorScript.cell_to_array(edge_cell)
		nexus["cleared"] = true
		nexus["cleared_by"] = -1
		nexus["garrison"] = [{"role": "melee", "health": 100.0, "experience": 0}]
		nexus["cell"] = WorldGeneratorScript.cell_to_array(invalid_cell)
		state.neutral_locations[nexus_index] = nexus
		state.player_cell = edge_cell
		_check(not state.can_manage_leyline_garrison(nexus_id), "leyline garrison management rejects a nexus outside the world")
		nexus["cell"] = []
		state.neutral_locations[nexus_index] = nexus
		state.player_cell = Vector2i(1, 0)
		_check(not state.can_manage_leyline_garrison(nexus_id), "leyline garrison management rejects a nexus with a missing cell coordinate")
		nexus["cell"] = WorldGeneratorScript.cell_to_array(edge_cell)
		state.neutral_locations[nexus_index] = nexus
		state.player_cell = invalid_player_cell
		var player_units_before: Array = state.player_units.duplicate(true)
		var nexus_garrison_before: Array = nexus["garrison"].duplicate(true)
		_check(not state.can_manage_leyline_garrison(nexus_id), "leyline garrison management rejects an out-of-world player army")
		_check(not state.transfer_unit_to_leyline_garrison(nexus_id, 0), "out-of-world army cannot transfer units into a leyline garrison")
		_check(not state.transfer_unit_from_leyline_garrison(nexus_id, 0), "out-of-world army cannot withdraw units from a leyline garrison")
		_check(state.player_units.size() == player_units_before.size(), "blocked garrison transfers preserve the field army size")
		_check(state.get_neutral_location_by_id(nexus_id).get("garrison", []) == nexus_garrison_before, "blocked garrison transfers preserve the leyline garrison")
		state.player_cell = edge_cell + Vector2i(-1, 0)
		_check(state.can_manage_leyline_garrison(nexus_id), "adjacent in-world army retains leyline garrison access")
	state.free()
	await process_frame


func _test_army_movement_rejects_invalid_origin() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state: Variant = _make_state(520071)
	var target_cell := Vector2i(9999, 9999)
	var invalid_origin := Vector2i(9999, 9999)
	var radius := WorldGeneratorScript.get_active_world_radius()
	for q in range(-radius, radius + 1):
		for r in range(-radius, radius + 1):
			var candidate := Vector2i(q, r)
			if not WorldGeneratorScript.is_inside_world(candidate) or state.get_world_terrain(candidate) == "water":
				continue
			if state.get_city_index_at(candidate) >= 0 or state.get_kingdom_index_at_army(candidate) >= 0:
				continue
			var touches_world_edge := false
			for offset in WorldGeneratorScript.neighbors():
				var outside_candidate := candidate + offset
				if not WorldGeneratorScript.is_inside_world(outside_candidate):
					target_cell = candidate
					invalid_origin = outside_candidate
					touches_world_edge = true
					break
			if touches_world_edge:
				break
		if target_cell != Vector2i(9999, 9999):
			break
	_check(target_cell != Vector2i(9999, 9999), "movement fixture finds an empty traversable edge hex")
	if target_cell == Vector2i(9999, 9999):
		state.free()
		await process_frame
		return
	state.player_cell = invalid_origin
	var moves_before: int = state.player_moves_left
	_check(not state.move_selected_player_army(target_cell), "army movement rejects an out-of-world origin even when the target is adjacent")
	_check(state.player_cell == invalid_origin, "rejected movement preserves the invalid origin for save recovery")
	_check(state.player_moves_left == moves_before, "rejected movement does not consume movement points")
	state.free()
	await process_frame


func _test_valid_adjacent_location_still_starts_battle() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state: Variant = _make_state(520066)
	var radius := WorldGeneratorScript.get_active_world_radius()
	var location_cell := Vector2i(radius, 0)
	var player_cell := location_cell + Vector2i(-1, 0)
	var location_id := _prepare_location(state, 0, location_cell)
	state.player_cell = player_cell
	_check(WorldGeneratorScript.is_inside_world(player_cell), "positive-control army position is inside the world")
	_check(state.begin_location_battle(location_id), "valid adjacent army still starts a neutral location battle")
	_check(state.battle_in_progress and state.battle_target_type == "location", "valid neutral battle initializes the expected target type")
	state.free()
	await process_frame
