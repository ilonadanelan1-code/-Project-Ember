extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const CitySiegeCatalogScript = preload("res://scripts/city_siege_catalog.gd")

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
	await _test_city_assault_requires_valid_player_position()
	_test_invalid_siege_target_does_not_switch_armies()
	var audio := root.get_node_or_null("AudioManager")
	if audio != null and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	print("CAMPAIGN_CITY_ASSAULT_WORLD_BOUNDS checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_city_assault_requires_valid_player_position() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false, 520062)
	state.set("_prevent_save_overwrite", true)

	var radius := WorldGeneratorScript.get_active_world_radius()
	var target_cell := Vector2i(radius, 0)
	var invalid_player_cell := target_cell + Vector2i(1, 0)
	_check(WorldGeneratorScript.is_inside_world(target_cell), "edge city fixture is inside the world")
	_check(not WorldGeneratorScript.is_inside_world(invalid_player_cell), "player army fixture is outside the world")
	_check(WorldGeneratorScript.hex_distance(target_cell, invalid_player_cell) == 1, "invalid player cell is directly adjacent to the edge city")

	var defender: Dictionary = state.kingdoms[0]
	var defender_cities: Array = defender.get("cities", [])
	var target_city: Dictionary = defender_cities[0].duplicate(true)
	target_city["cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	target_city["garrison"] = _force(1)
	target_city["siege_state"] = {}
	defender_cities[0] = target_city
	defender["cities"] = defender_cities
	defender["army"] = []
	state.kingdoms[0] = defender
	state.player_cell = invalid_player_cell
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "peace", state.turn_number)

	_check(not state.begin_city_battle(0, 0), "city assault rejects an out-of-world player army despite apparent adjacency")
	_check(str(DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0).get("treaty", "peace")) == "peace", "rejected out-of-world assault does not declare war")
	var updated_cities: Array = state.kingdoms[0].get("cities", [])
	_check((updated_cities[0].get("siege_state", {}) as Dictionary).is_empty(), "rejected out-of-world assault does not create siege progress")

	state.player_cell = target_cell + Vector2i(-1, 0)
	_check(WorldGeneratorScript.is_inside_world(state.player_cell), "positive-control player army position is inside the world")
	_check(state.begin_city_battle(0, 0), "a valid adjacent player army can still begin the city siege")
	_check(str(DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0).get("treaty", "peace")) == "war", "valid adjacent siege still declares war")
	updated_cities = state.kingdoms[0].get("cities", [])
	_check(not (updated_cities[0].get("siege_state", {}) as Dictionary).is_empty(), "valid adjacent siege still creates siege progress")
	state.free()


func _test_invalid_siege_target_does_not_switch_armies() -> void:
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false, 520063)
	state.set("_prevent_save_overwrite", true)

	var radius := WorldGeneratorScript.get_active_world_radius()
	var edge_cell := Vector2i(radius, 0)
	var invalid_city_cell := edge_cell + Vector2i(1, 0)
	var defender: Dictionary = state.kingdoms[0]
	var defender_cities: Array = defender.get("cities", [])
	var target_city: Dictionary = defender_cities[0].duplicate(true)
	target_city["cell"] = WorldGeneratorScript.cell_to_array(invalid_city_cell)
	target_city["siege_state"] = CitySiegeCatalogScript.create_siege_state(
		CitySiegeCatalogScript.PLAYER_ATTACKER_ID,
		state.turn_number,
		0
	)
	target_city["siege_state"]["attacker_army_id"] = "army_b"
	defender_cities[0] = target_city
	defender["cities"] = defender_cities
	state.kingdoms[0] = defender

	var army_a: Dictionary = state.player_armies[0].duplicate(true)
	army_a["id"] = "army_a"
	army_a["cell"] = WorldGeneratorScript.cell_to_array(edge_cell + Vector2i(-1, 0))
	var army_b: Dictionary = army_a.duplicate(true)
	army_b["id"] = "army_b"
	army_b["cell"] = WorldGeneratorScript.cell_to_array(edge_cell)
	state.player_armies = [army_a, army_b]
	state.selected_player_army_id = "army_a"
	state.player_cell = WorldGeneratorScript.array_to_cell(army_a["cell"])
	state.player_units = _force(3)

	_check(not WorldGeneratorScript.is_inside_world(invalid_city_cell), "delayed assault fixture uses an invalid city coordinate")
	_check(not state._begin_player_city_assault_battle(0, 0), "delayed assault rejects a target city outside the world")
	_check(state.selected_player_army_id == "army_a", "rejected invalid siege target does not switch the selected army")
	_check(state.player_cell == WorldGeneratorScript.array_to_cell(army_a["cell"]), "rejected invalid siege target preserves the selected army position")
	_check(not state.battle_in_progress, "rejected invalid siege target never opens a battle")	
	state.free()
