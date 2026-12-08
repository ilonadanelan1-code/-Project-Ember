extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")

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
	var world_seed := 470046
	var generation := World.WORLD_GENERATION_VERSION
	var start := Vector2i(-25, -19)
	var target := Vector2i(-25, -15)
	var blocked_direct_step := Vector2i(-25, -18)
	var neutral_blockers: Array[Vector2i] = [blocked_direct_step]
	var no_kingdoms: Array[Dictionary] = []
	var no_player_cell := Vector2i(9999, 9999)
	var next_step: Vector2i = KingdomAIScript._find_next_land_path_step(
		start, target, no_kingdoms, no_player_cell, [], [], neutral_blockers,
		world_seed, generation
	)
	_check(World.terrain_at(start, world_seed, generation) != "water", "pathfinding fixture starts on land")
	_check(World.terrain_at(target, world_seed, generation) != "water", "pathfinding fixture target is on land")
	_check(World.hex_distance(blocked_direct_step, target) < World.hex_distance(start, target), "fixture blocks the only direct closer cell")
	_check(next_step != Vector2i(9999, 9999), "army finds a detour around a blocked direct route")
	_check(not neutral_blockers.has(next_step), "army does not enter a neutral-location blocker")
	_check(World.terrain_at(next_step, world_seed, generation) != "water", "army route remains on traversable land")
	_check(World.hex_distance(next_step, target) >= World.hex_distance(start, target), "first step deliberately routes around the obstacle instead of greedily getting stuck")
	var forced_route_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
		start, target, no_kingdoms, no_player_cell, [], [], neutral_blockers,
		world_seed, generation, true
	)
	_check(bool(forced_route_step.get("pathfinding_active", false)), "an army that entered detour mode keeps pathfinding active on later turns")
	_check(forced_route_step.get("cell", Vector2i(9999, 9999)) == next_step, "detour mode follows the BFS route instead of reverting to the greedy neighbour choice")
	_check(not bool(forced_route_step.get("used_cached_route", true)), "the first detour step is calculated once before a route cache exists")
	var cached_route_path: Array[int] = [World.encode_cell(next_step)]
	var cached_route_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
		start, target, no_kingdoms, no_player_cell, [], [], neutral_blockers,
		world_seed, generation, true, cached_route_path, target
	)
	_check(bool(cached_route_step.get("used_cached_route", false)), "a valid saved route step is reused without running BFS again")
	_check(cached_route_step.get("cell", Vector2i(9999, 9999)) == next_step, "cached route returns its first adjacent cell")
	var changed_target_cache_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
		start, target, no_kingdoms, no_player_cell, [], [], neutral_blockers,
		world_seed, generation, true, cached_route_path, target + Vector2i(0, 1)
	)
	_check(not bool(changed_target_cache_step.get("used_cached_route", true)), "a moving target invalidates the cached route and triggers a new path search")
	var blocked_cached_cells: Array[Vector2i] = [blocked_direct_step, next_step]
	var blocked_cache_step: Dictionary = KingdomAIScript._select_next_land_movement_step(
		start, target, no_kingdoms, no_player_cell, [], [], blocked_cached_cells,
		world_seed, generation, true, cached_route_path, target
	)
	_check(not bool(blocked_cache_step.get("used_cached_route", true)), "a newly blocked cached cell invalidates the route and triggers replanning")
	_check(blocked_cache_step.get("cell", Vector2i(9999, 9999)) != next_step, "replanning does not walk into the newly blocked cached cell")

	var empty_army_cell := Vector2i(4, 0)
	var empty_army_kingdoms: Array[Dictionary] = [{
		"id": 0,
		"alive": true,
		"capital_cell": [8, 0],
		"army_cell": [empty_army_cell.x, empty_army_cell.y],
		"army": [],
		"cities": [],
		"outposts": [],
	}]
	_check(not KingdomAIScript._cell_occupied(empty_army_cell, empty_army_kingdoms, no_player_cell, [], []), "a defeated empty army no longer blocks a movement cell")
	var empty_army_lookup: Dictionary = KingdomAIScript._build_occupied_cell_lookup(empty_army_kingdoms, no_player_cell, [])
	_check(not empty_army_lookup.has(empty_army_cell), "expansion occupancy lookup excludes an empty army marker")
	empty_army_kingdoms[0]["army"] = [{"role": "melee", "health": 10.0, "experience": 0}]
	_check(KingdomAIScript._cell_occupied(empty_army_cell, empty_army_kingdoms, no_player_cell, [], []), "a deployed non-empty army still blocks its actual cell")
	var navigation_seed := 470047
	var navigation_defaults := KingdomAIScript.create_initial_kingdoms(navigation_seed)
	var navigation_raw: Dictionary = navigation_defaults[0].duplicate(true)
	navigation_raw["army_route_target_key"] = "0:city:1"
	navigation_raw["army_route_detour_active"] = true
	navigation_raw["army_cell"] = World.cell_to_array(start)
	var navigation_route: Array[int] = KingdomAIScript._find_land_path_cell_ids(
		start, target, no_kingdoms, no_player_cell, [], [], neutral_blockers, navigation_seed, generation
	)
	navigation_raw["army_route_path"] = navigation_route
	navigation_raw["army_route_path_target_cell"] = World.cell_to_array(target)
	var navigation_normalized: Dictionary = KingdomAIScript.normalize_kingdom(navigation_raw, navigation_defaults[0], navigation_seed)
	_check(str(navigation_normalized.get("army_route_target_key", "")) == "0:city:1" and bool(navigation_normalized.get("army_route_detour_active", false)), "detour continuation survives kingdom save normalization")
	_check(navigation_route.size() > 1 and navigation_normalized.get("army_route_path", []) == navigation_route and World.array_to_cell(navigation_normalized.get("army_route_path_target_cell", []), Vector2i(9999, 9999)) == target, "complete cached route cells and target survive save normalization")
	var legacy_navigation_raw: Dictionary = navigation_defaults[0].duplicate(true)
	legacy_navigation_raw.erase("army_route_target_key")
	legacy_navigation_raw.erase("army_route_detour_active")
	legacy_navigation_raw.erase("army_route_path")
	legacy_navigation_raw.erase("army_route_path_target_cell")
	var legacy_navigation: Dictionary = KingdomAIScript.normalize_kingdom(legacy_navigation_raw, navigation_defaults[0], navigation_seed)
	_check(str(legacy_navigation.get("army_route_target_key", "")) == "" and not bool(legacy_navigation.get("army_route_detour_active", true)) and legacy_navigation.get("army_route_path", []).is_empty(), "old kingdom saves default to normal greedy movement until a detour is detected")

	var fully_blocked: Array[Vector2i] = []
	for offset in World.neighbors():
		fully_blocked.append(start + offset)
	var no_route: Vector2i = KingdomAIScript._find_next_land_path_step(
		start, target, no_kingdoms, no_player_cell, [], [], fully_blocked,
		world_seed, generation
	)
	_check(no_route == Vector2i(9999, 9999), "army waits safely when every exit is blocked")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("Kingdom pathfinding tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All kingdom pathfinding smoke tests passed: %d checks." % _checks)
		quit(0)
