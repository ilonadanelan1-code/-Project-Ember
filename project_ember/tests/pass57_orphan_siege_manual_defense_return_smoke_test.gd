extends SceneTree

const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const World = preload("res://scripts/world_generator.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")

const TEST_SEED := 570057
const INVALID_CELL := Vector2i(9999, 9999)

var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		push_error("TEST FAILED: " + label)

func _find_land_neighbor(cell: Vector2i, world_seed: int) -> Vector2i:
	for offset in World.neighbors():
		var candidate := cell + offset
		if World.is_inside_world(candidate) and World.terrain_at(candidate, world_seed, World.WORLD_GENERATION_VERSION) != "water":
			return candidate
	return INVALID_CELL

func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED, "standard")
	_check(kingdoms.size() >= 5, "fixture creates enough independent kingdoms")
	if kingdoms.size() < 5:
		quit(1)
		return

	# Kingdom 0 has already been eliminated earlier in the same AI turn, but its
	# stale siege marker remains on a city belonging to kingdom 2.
	var dead_attacker: Dictionary = kingdoms[0].duplicate(true)
	dead_attacker["alive"] = false
	dead_attacker["army"] = []
	dead_attacker["cities"] = []
	dead_attacker["outposts"] = []
	kingdoms[0] = dead_attacker
	var dead_siege_owner: Dictionary = kingdoms[2].duplicate(true)
	var dead_siege_cities: Array = dead_siege_owner.get("cities", []).duplicate(true)
	var dead_siege_city: Dictionary = dead_siege_cities[0].duplicate(true)
	dead_siege_city["siege_state"] = {
		"attacker_id": 0,
		"started_turn": 1,
		"last_progress_turn": 1,
		"progress": 38.0,
		"ticks": 2,
		"wall_level": 0,
	}
	dead_siege_cities[0] = dead_siege_city
	dead_siege_owner["cities"] = dead_siege_cities
	dead_siege_owner["next_move_turn"] = 100000
	dead_siege_owner["next_expansion_turn"] = 100000
	kingdoms[2] = dead_siege_owner

	# Kingdom 1 already has a pending manual player-city defense. The turn
	# processor must return before processing later kingdoms, but should still
	# perform global orphan-siege cleanup before returning.
	var pending_defender: Dictionary = kingdoms[1].duplicate(true)
	pending_defender["pending_player_siege"] = {
		"city_index": 0,
		"turn": 2,
		"cell": pending_defender.get("cities", [])[0].get("cell", []),
	}
	pending_defender["next_move_turn"] = 100000
	pending_defender["next_expansion_turn"] = 100000
	kingdoms[1] = pending_defender

	# Preserve a positive control: a living adjacent army's siege marker must
	# remain intact when the orphan cleanup runs.
	var live_attacker: Dictionary = kingdoms[3].duplicate(true)
	var active_siege_owner: Dictionary = kingdoms[4].duplicate(true)
	var active_siege_cities: Array = active_siege_owner.get("cities", []).duplicate(true)
	var active_siege_city: Dictionary = active_siege_cities[0].duplicate(true)
	var active_siege_cell := World.array_to_cell(active_siege_city.get("cell", []), INVALID_CELL)
	var live_attacker_cell := _find_land_neighbor(active_siege_cell, TEST_SEED)
	_check(World.is_inside_world(live_attacker_cell), "fixture finds a legal neighboring cell for a live siege")
	if not World.is_inside_world(live_attacker_cell):
		quit(1)
		return
	live_attacker["army"] = [{
		"role": UnitCatalog.ROLE_MELEE,
		"health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE),
		"experience": 57,
	}]
	live_attacker["army_cell"] = World.cell_to_array(live_attacker_cell)
	live_attacker["next_move_turn"] = 100000
	live_attacker["next_expansion_turn"] = 100000
	kingdoms[3] = live_attacker
	active_siege_city["siege_state"] = {
		"attacker_id": 3,
		"started_turn": 1,
		"last_progress_turn": 1,
		"progress": 24.0,
		"ticks": 1,
		"wall_level": 0,
	}
	active_siege_cities[0] = active_siege_city
	active_siege_owner["cities"] = active_siege_cities
	active_siege_owner["next_move_turn"] = 100000
	active_siege_owner["next_expansion_turn"] = 100000
	kingdoms[4] = active_siege_owner

	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	var empty_cells: Array[Vector2i] = []
	var empty_locations: Array[Dictionary] = []
	var empty_cities: Array[Dictionary] = []
	var events := KingdomAI.process_turns(
		kingdoms,
		2,
		INVALID_CELL,
		empty_cells,
		TEST_SEED,
		World.WORLD_GENERATION_VERSION,
		empty_cells,
		relations,
		empty_locations,
		empty_cells,
		empty_cities,
		"manual",
		"standard",
		[]
	)
	_check(not events.is_empty(), "AI turn returns the pending manual-defense event stream")
	_check(kingdoms[1].has("pending_player_siege"), "early return preserves the pending player-defense request")
	_check(
		(kingdoms[2]["cities"][0].get("siege_state", {}) as Dictionary).is_empty(),
		"orphan siege owned by an eliminated attacker is cleared before the manual-defense early return"
	)
	_check(
		not (kingdoms[4]["cities"][0].get("siege_state", {}) as Dictionary).is_empty(),
		"valid siege from a living adjacent army remains intact"
	)
	_check(not bool(kingdoms[0].get("alive", true)), "the eliminated attacker remains eliminated")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	print("Pass57 orphan siege/manual defense: %d PASS / %d FAIL" % [_checks - _failures, _failures])
	quit(1 if _failures > 0 else 0)
