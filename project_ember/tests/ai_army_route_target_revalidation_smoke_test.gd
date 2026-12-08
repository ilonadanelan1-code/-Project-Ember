extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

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


func _build_war_state(
		attacker: Dictionary,
		defender: Dictionary,
		start_cell: Vector2i,
		route_step: Vector2i,
		target_cell: Vector2i,
		world_seed: int
) -> Array[Dictionary]:
	var kingdoms: Array[Dictionary] = [attacker.duplicate(true), defender.duplicate(true)]
	var route_key := "1:army:-1"
	var raw_attacker := kingdoms[0].duplicate(true)
	raw_attacker["army_cell"] = WorldGeneratorScript.cell_to_array(start_cell)
	raw_attacker["war_target_kingdom_id"] = 1
	raw_attacker["war_target_kind"] = "army"
	raw_attacker["war_target_city_index"] = -1
	raw_attacker["war_target_cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	raw_attacker["war_target_key"] = route_key
	raw_attacker["army_route_target_key"] = route_key
	raw_attacker["army_route_detour_active"] = true
	raw_attacker["army_route_path"] = [WorldGeneratorScript.encode_cell(route_step)]
	raw_attacker["army_route_path_target_cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	raw_attacker["war_movement_status"] = "marching"
	var city_remap: Dictionary = {}
	kingdoms[0] = KingdomAIScript.normalize_kingdom(
		raw_attacker,
		attacker,
		world_seed,
		WorldGeneratorScript.WORLD_GENERATION_VERSION,
		city_remap
	)
	return kingdoms


func _run() -> void:
	var world_seed := 480049
	var initial := KingdomAIScript.create_initial_kingdoms(world_seed)
	var start_cell := WorldGeneratorScript.array_to_cell(initial[0].get("army_cell", []), Vector2i(9999, 9999))
	var route_step := Vector2i(9999, 9999)
	for offset in WorldGeneratorScript.neighbors():
		var candidate := start_cell + offset
		if WorldGeneratorScript.is_inside_world(candidate) and WorldGeneratorScript.terrain_at(candidate, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) != "water":
			route_step = candidate
			break
	_check(WorldGeneratorScript.is_inside_world(route_step), "test fixture finds a legal first movement step")
	
	var old_target_cell := Vector2i(9999, 9999)
	for offset in WorldGeneratorScript.neighbors():
		var candidate := route_step + offset
		if candidate == start_cell:
			continue
		if WorldGeneratorScript.is_inside_world(candidate) and WorldGeneratorScript.terrain_at(candidate, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) != "water":
			old_target_cell = candidate
			break
	_check(WorldGeneratorScript.is_inside_world(old_target_cell), "test fixture finds a legal target adjacent to cached route endpoint")
	
	var moved_target_cell := Vector2i(9999, 9999)
	for q in range(-30, 31):
		for r in range(-30, 31):
			var candidate := Vector2i(q, r)
			if WorldGeneratorScript.is_inside_world(candidate) and WorldGeneratorScript.hex_distance(candidate, start_cell) >= 8 and WorldGeneratorScript.terrain_at(candidate, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) != "water":
				moved_target_cell = candidate
				break
		if WorldGeneratorScript.is_inside_world(moved_target_cell):
			break
	_check(WorldGeneratorScript.is_inside_world(moved_target_cell), "test fixture finds a distant legal destination for the moved enemy army")

	var relations := DiplomacyCatalogScript.create_initial_relations(initial.size(), world_seed, initial)
	var relation_key := DiplomacyCatalogScript.pair_key(0, 1)
	var war_record: Dictionary = relations.get(relation_key, {}).duplicate(true)
	war_record["treaty"] = "war"
	relations[relation_key] = war_record
	
	var city_remaps: Array[Dictionary] = []
	for kingdom in initial:
		var remap: Dictionary = {}
		var city_values: Variant = kingdom.get("cities", [])
		if city_values is Array:
			for city_index in range(city_values.size()):
				remap[city_index] = city_index
		city_remaps.append(remap)

	var stable_kingdoms := _build_war_state(initial[0], initial[1], start_cell, route_step, old_target_cell, world_seed)
	var stable_defender: Dictionary = stable_kingdoms[1]
	stable_defender["army_cell"] = WorldGeneratorScript.cell_to_array(old_target_cell)
	stable_kingdoms[1] = stable_defender
	KingdomAIScript.normalize_loaded_kingdom_references(
		stable_kingdoms,
		WorldGeneratorScript.array_to_cell(initial[0].get("capital_cell", [])),
		[],
		{},
		city_remaps,
		relations
	)
	_check(stable_kingdoms[0].get("army_route_path", []).size() == 1, "cached route is retained while its enemy army target has not moved")

	var moved_kingdoms := _build_war_state(initial[0], initial[1], start_cell, route_step, old_target_cell, world_seed)
	var moved_defender: Dictionary = moved_kingdoms[1]
	moved_defender["army_cell"] = WorldGeneratorScript.cell_to_array(moved_target_cell)
	moved_kingdoms[1] = moved_defender
	KingdomAIScript.normalize_loaded_kingdom_references(
		moved_kingdoms,
		WorldGeneratorScript.array_to_cell(initial[0].get("capital_cell", [])),
		[],
		{},
		city_remaps,
		relations
	)
	_check(moved_kingdoms[0].get("army_route_path", []).is_empty(), "cached route is discarded when the actual enemy army target moved")
	_check(bool(moved_kingdoms[0].get("army_route_detour_active", false)), "pathfinding remains enabled after stale route cache is discarded")
	_check(WorldGeneratorScript.array_to_cell(moved_kingdoms[0].get("war_target_cell", [])) == moved_target_cell, "strategic war target is refreshed from the enemy army current cell")

	var audio_manager := root.get_node_or_null("AudioManager")
	if audio_manager != null:
		audio_manager.call("_shutdown_audio")
	if _failures > 0:
		printerr("AI army route target revalidation tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All AI army route target revalidation tests passed: %d checks." % _checks)
		quit(0)
