extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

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


func _hero(location_id: String, status: String = "active") -> Dictionary:
	return {
		"name": "Тестовый полководец",
		"live_world_progression": {
			"status": status,
			"location_type": "city",
			"location_id": location_id,
			"location_name": "Старое поселение",
			"captor_kingdom_id": -1,
			"captured_turn": 0,
			"ransom_cost": 0,
		},
	}


func _normalize(raw: Dictionary, fallback: Dictionary, city_remap: Dictionary) -> Dictionary:
	return KingdomAIScript.normalize_kingdom(
		raw,
		fallback,
		480048,
		WorldGeneratorScript.WORLD_GENERATION_VERSION,
		city_remap
	)


func _run() -> void:
	var fallback_kingdoms := KingdomAIScript.create_initial_kingdoms(480048)
	var fallback: Dictionary = fallback_kingdoms[0]
	var capital_cell: Array = fallback.get("capital_cell", [])
	var army_cell: Array = fallback.get("army_cell", [])
	var base_raw := {
		"capital_cell": capital_cell,
		"army_cell": army_cell,
		"army": fallback.get("army", []).duplicate(true),
		"cities": [
			{"name": "Повреждённая запись", "cell": [9999, 9999]},
			{"name": "Северный город", "cell": capital_cell},
		],
		"hero": _hero("1"),
	}
	var remap: Dictionary = {}
	var normalized := _normalize(base_raw, fallback, remap)
	var hero: Dictionary = normalized.get("hero", {})
	var progression: Dictionary = hero.get("live_world_progression", {})
	_check(normalized.get("cities", []).size() == 1, "invalid city record is removed before hero references are resolved")
	_check(int(str(progression.get("location_id", "-1"))) == 0, "commander city reference is remapped after an earlier city is filtered")
	_check(str(progression.get("location_name", "")) == "Северный город", "commander location name follows the remapped city")
	_check(remap.get(1, -1) == 0, "city remap table exposes the source-to-normalized index")

	var army_fallback_raw := base_raw.duplicate(true)
	army_fallback_raw["hero"] = _hero("99")
	army_fallback_raw["army"] = fallback.get("army", []).duplicate(true)
	var army_fallback := _normalize(army_fallback_raw, fallback, {})
	var army_progression: Dictionary = army_fallback.get("hero", {}).get("live_world_progression", {})
	_check(str(army_progression.get("location_type", "")) == "army", "missing commander city falls back to the field army when one exists")
	_check(str(army_progression.get("location_id", "")) == "field_army", "field-army fallback uses the canonical location ID")

	var city_fallback_raw := base_raw.duplicate(true)
	city_fallback_raw["hero"] = _hero("99")
	city_fallback_raw["army"] = []
	var city_fallback := _normalize(city_fallback_raw, fallback, {})
	var city_progression: Dictionary = city_fallback.get("hero", {}).get("live_world_progression", {})
	_check(int(str(city_progression.get("location_id", "-1"))) == 0, "commander falls back to the first surviving city when no army exists")

	var no_location_raw := base_raw.duplicate(true)
	no_location_raw["hero"] = _hero("99")
	no_location_raw["army"] = []
	no_location_raw["cities"] = []
	var no_location := _normalize(no_location_raw, fallback, {})
	var no_location_progression: Dictionary = no_location.get("hero", {}).get("live_world_progression", {})
	_check(int(str(no_location_progression.get("location_id", "0"))) == -1, "commander receives the no-garrison sentinel when no city or army remains")

	var captured_raw := base_raw.duplicate(true)
	captured_raw["hero"] = _hero("1", "captured")
	var captured := _normalize(captured_raw, fallback, {})
	var captured_progression: Dictionary = captured.get("hero", {}).get("live_world_progression", {})
	_check(str(captured_progression.get("status", "")) == "captured", "prisoner state is not rewritten as an active city assignment")

	var start_cell := WorldGeneratorScript.array_to_cell(fallback.get("army_cell", []), Vector2i(9999, 9999))
	var next_cell := Vector2i(9999, 9999)
	for offset in WorldGeneratorScript.neighbors():
		var candidate := start_cell + offset
		if WorldGeneratorScript.is_inside_world(candidate) and WorldGeneratorScript.terrain_at(candidate, 480048, WorldGeneratorScript.WORLD_GENERATION_VERSION) != "water":
			next_cell = candidate
			break
	var target_cell := WorldGeneratorScript.array_to_cell(fallback_kingdoms[1].get("capital_cell", []), Vector2i(9999, 9999))
	var target_key := "1:city:0"
	var route_raw := base_raw.duplicate(true)
	route_raw.merge({
		"war_target_kingdom_id": 1,
		"war_target_kind": "city",
		"war_target_city_index": 0,
		"war_target_cell": WorldGeneratorScript.cell_to_array(target_cell),
		"war_target_key": target_key,
		"army_route_target_key": target_key,
		"army_route_detour_active": true,
		"army_route_path": [
			WorldGeneratorScript.encode_cell(next_cell),
			WorldGeneratorScript.encode_cell(start_cell),
			WorldGeneratorScript.encode_cell(next_cell),
		],
		"army_route_path_target_cell": WorldGeneratorScript.cell_to_array(target_cell),
	}, true)
	var cyclic_route := _normalize(route_raw, fallback, {})
	_check(cyclic_route.get("army_route_path", []).is_empty(), "repeated movement route cells are rejected instead of replaying a movement loop")

	var wrong_endpoint_raw := route_raw.duplicate(true)
	wrong_endpoint_raw["army_route_path"] = [WorldGeneratorScript.encode_cell(next_cell)]
	var wrong_endpoint := _normalize(wrong_endpoint_raw, fallback, {})
	_check(wrong_endpoint.get("army_route_path", []).is_empty(), "cached movement route must end adjacent to its declared strategic target")

	var wrong_target_raw := route_raw.duplicate(true)
	wrong_target_raw["army_route_path"] = [WorldGeneratorScript.encode_cell(next_cell)]
	wrong_target_raw["army_route_path_target_cell"] = WorldGeneratorScript.cell_to_array(start_cell)
	var wrong_target := _normalize(wrong_target_raw, fallback, {})
	_check(wrong_target.get("army_route_path", []).is_empty(), "cached route target cell must match the saved war target cell")

	var audio_manager := root.get_node_or_null("AudioManager")
	if audio_manager != null:
		audio_manager.call("_shutdown_audio")
	if _failures > 0:
		printerr("AI commander city reference tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All AI commander city reference tests passed: %d checks." % _checks)
		quit(0)
