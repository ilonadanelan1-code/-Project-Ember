extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

const TEST_SEED := 470049
const INVALID_CELL := Vector2i(9999, 9999)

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
	World.set_active_world_radius(World.WORLD_RADIUS)
	_test_city_capture_clears_previous_owner_siege()
	_test_player_city_cells_rebuild_after_capture()
	_test_city_capture_action_matching()


func _test_city_capture_clears_previous_owner_siege() -> void:
	var kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(TEST_SEED)
	var defender: Dictionary = kingdoms[1].duplicate(true)
	var defender_cities: Array = defender.get("cities", []).duplicate(true)
	var captured_city: Dictionary = defender_cities[0].duplicate(true)
	var captured_cell := World.array_to_cell(captured_city.get("cell", []), INVALID_CELL)
	var retained_cell := captured_cell + Vector2i(3, 0)
	if not World.is_inside_world(retained_cell):
		retained_cell = captured_cell + Vector2i(-3, 0)
	if not World.is_inside_world(retained_cell):
		_check(false, "city-transfer fixture has a valid retained settlement cell")
		return
	captured_city["siege_state"] = {
		"attacker_id": 2,
		"started_turn": 1,
		"last_progress_turn": 1,
		"progress": 35.0,
		"ticks": 2,
		"wall_level": 1,
		"last_relief_turn": 0,
	}
	defender_cities[0] = captured_city
	defender_cities.append(KingdomAIScript._make_city_record(1, "Оставшийся город", retained_cell, 3, 5, 40))
	defender["cities"] = defender_cities
	kingdoms[1] = defender
	var relations := DiplomacyCatalogScript.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	DiplomacyCatalogScript.set_treaty(relations, 1, 2, "war", 1)
	var player_cities: Array[Dictionary] = []
	KingdomAIScript._capture_city_for_kingdom(kingdoms, 0, 1, 0, player_cities, [], 2, relations)
	var attacker_cities: Array = kingdoms[0].get("cities", [])
	var transferred_city: Dictionary = attacker_cities[attacker_cities.size() - 1] if not attacker_cities.is_empty() else {}
	var defender_after: Dictionary = kingdoms[1]
	_check(
		transferred_city.get("siege_state", {}) is Dictionary and transferred_city.get("siege_state", {}).is_empty(),
		"a captured settlement does not inherit siege progress from its previous owner and the previous war context"
	)
	_check(
		bool(defender_after.get("alive", false)) and defender_after.get("cities", []).size() == 1,
		"capturing one city leaves the former owner alive when another settlement remains"
	)


func _test_player_city_cells_rebuild_after_capture() -> void:
	var first_city_cell := Vector2i(-20, -10)
	var second_city_cell := Vector2i(-18, -10)
	var kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(TEST_SEED + 1)
	var player_cities: Array[Dictionary] = [
		{"id": 0, "name": "Первый город", "cell": World.cell_to_array(first_city_cell), "garrison": [], "siege_state": {}},
		{"id": 1, "name": "Второй город", "cell": World.cell_to_array(second_city_cell), "garrison": [], "siege_state": {}},
	]
	var original_cells := KingdomAIScript._build_player_city_cells(player_cities)
	KingdomAIScript._capture_city_for_kingdom(
		kingdoms, 0, DiplomacyCatalogScript.PLAYER_ID, 0, player_cities, [], 2, {}
	)
	var refreshed_cells := KingdomAIScript._build_player_city_cells(player_cities)
	_check(
		original_cells.size() == 2 and player_cities.size() == 1 and int(player_cities[0].get("id", -1)) == 0
		and refreshed_cells.size() == 1 and refreshed_cells[0] == second_city_cell,
		"the player city-cell snapshot is rebuilt after an actual capture and preserves the reindexed remaining settlement"
	)


func _test_legacy_capital_recovery() -> void:
	var initial_kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(TEST_SEED)
	var fallback: Dictionary = initial_kingdoms[0]
	var capital_cell := World.array_to_cell(fallback.get("capital_cell", []), INVALID_CELL)
	var ordinary_cell := capital_cell + Vector2i(3, 0)
	if not World.is_inside_world(ordinary_cell):
		ordinary_cell = capital_cell + Vector2i(-3, 0)
	var capital_cities: Array = fallback.get("cities", []).duplicate(true)
	if capital_cities.is_empty() or not capital_cities[0] is Dictionary or not World.is_inside_world(ordinary_cell):
		_check(false, "legacy capital fixture has valid capital and secondary settlement cells")
		return
	var capital_record: Dictionary = capital_cities[0].duplicate(true)
	var ordinary_record: Dictionary = KingdomAIScript._make_city_record(1, "Второй город", ordinary_cell, 3, 5, 40)
	capital_record.erase("is_capital")
	ordinary_record.erase("is_capital")
	var legacy_raw := fallback.duplicate(true)
	legacy_raw["cities"] = [ordinary_record, capital_record]
	var normalized := KingdomAIScript.normalize_kingdom(legacy_raw, fallback, TEST_SEED)
	var normalized_cities: Array = normalized.get("cities", [])
	_check(
		normalized_cities.size() == 2
		and not bool(normalized_cities[0].get("is_capital", true))
		and bool(normalized_cities[1].get("is_capital", false))
		and World.array_to_cell(normalized_cities[1].get("cell", []), INVALID_CELL) == capital_cell,
		"legacy AI saves recover the capital by its persistent world coordinate after city-array reindexing"
	)
	var duplicate_raw := fallback.duplicate(true)
	var duplicate_flag_city: Dictionary = ordinary_record.duplicate(true)
	duplicate_flag_city["is_capital"] = true
	var duplicate_capital_city: Dictionary = capital_record.duplicate(true)
	duplicate_capital_city["is_capital"] = true
	duplicate_raw["cities"] = [duplicate_flag_city, duplicate_capital_city]
	var repaired_duplicate := KingdomAIScript.normalize_kingdom(duplicate_raw, fallback, TEST_SEED)
	var repaired_cities: Array = repaired_duplicate.get("cities", [])
	_check(
		repaired_cities.size() == 2
		and not bool(repaired_cities[0].get("is_capital", true))
		and bool(repaired_cities[1].get("is_capital", false)),
		"legacy duplicate capital flags are repaired against the owning realm's canonical capital coordinate"
	)
	var malformed_raw := fallback.duplicate(true)
	var malformed_city: Dictionary = ordinary_record.duplicate(true)
	malformed_city["cell"] = ["not-a-coordinate", 17]
	malformed_city["is_capital"] = true
	malformed_raw["cities"] = [malformed_city, capital_record.duplicate(true)]
	var repaired_malformed := KingdomAIScript.normalize_kingdom(malformed_raw, fallback, TEST_SEED)
	var malformed_cities: Array = repaired_malformed.get("cities", [])
	_check(
		malformed_cities.size() == 1
		and bool(malformed_cities[0].get("is_capital", false))
		and World.array_to_cell(malformed_cities[0].get("cell", []), INVALID_CELL) == capital_cell,
		"malformed city coordinates are rejected instead of being coerced into a false capital at the fallback coordinate"
	)
	var malformed_capital_raw := fallback.duplicate(true)
	malformed_capital_raw["capital_cell"] = ["not-a-coordinate", capital_cell.y]
	var repaired_capital := KingdomAIScript.normalize_kingdom(malformed_capital_raw, fallback, TEST_SEED)
	var repaired_capital_cities: Array = repaired_capital.get("cities", [])
	_check(
		World.array_to_cell(repaired_capital.get("capital_cell", []), INVALID_CELL) == capital_cell
		and not repaired_capital_cities.is_empty()
		and bool(repaired_capital_cities[0].get("is_capital", false)),
		"malformed AI capital coordinates fall back to the validated template capital"
	)
	var malformed_army_raw := fallback.duplicate(true)
	var fallback_army_cell := World.array_to_cell(fallback.get("army_cell", []), INVALID_CELL)
	malformed_army_raw["army_cell"] = ["not-a-coordinate", fallback_army_cell.y]
	var repaired_army_cell := KingdomAIScript.normalize_kingdom(malformed_army_raw, fallback, TEST_SEED)
	_check(
		World.array_to_cell(repaired_army_cell.get("army_cell", []), INVALID_CELL) == fallback_army_cell,
		"malformed AI army coordinates fall back to the validated template army position"
	)


func _test_city_capture_action_matching() -> void:
	_test_legacy_capital_recovery()
	var recapture_kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(TEST_SEED)
	var recapture_attacker: Dictionary = recapture_kingdoms[0].duplicate(true)
	var recapture_capital_cell := World.array_to_cell(recapture_attacker.get("capital_cell", []), INVALID_CELL)
	recapture_attacker["cities"] = []
	recapture_kingdoms[0] = recapture_attacker
	var returning_capital: Dictionary = recapture_kingdoms[1]["cities"][0].duplicate(true)
	returning_capital["cell"] = World.cell_to_array(recapture_capital_cell)
	var recapture_defender: Dictionary = recapture_kingdoms[1].duplicate(true)
	recapture_defender["cities"] = [returning_capital]
	recapture_kingdoms[1] = recapture_defender
	var recapture_relations := DiplomacyCatalogScript.create_initial_relations(recapture_kingdoms.size(), TEST_SEED, recapture_kingdoms, {})
	var no_surviving_units: Array[Dictionary] = []
	KingdomAIScript._capture_city_for_kingdom(recapture_kingdoms, 0, 1, 0, [], no_surviving_units, 1, recapture_relations)
	var recaptured_cities: Array = recapture_kingdoms[0].get("cities", [])
	_check(
		recaptured_cities.size() == 1
		and bool(recaptured_cities[0].get("is_capital", false)),
		"recapturing the owning realm's original capital restores its capital flag by the saved world coordinate"
	)
	_check(
		KingdomAIScript._is_city_capture_action("захватил незащищённый город «Тест»"),
		"an unguarded-city capture is recognized for high-priority action summaries"
	)
	_check(
		KingdomAIScript._is_city_capture_action("Захватил город игрока «Тест»"),
		"player-city capture wording is recognized case-insensitively"
	)
	_check(
		not KingdomAIScript._is_city_capture_action("штурм города не удался; гарнизон удержал оборону"),
		"a failed assault is not misclassified as a city capture"
	)
	var kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(TEST_SEED)
	var attacker: Dictionary = kingdoms[0]
	var defender: Dictionary = kingdoms[1]
	var target_city: Dictionary = defender["cities"][0].duplicate(true)
	var target_cell := World.array_to_cell(target_city.get("cell", []))
	var army_cell := INVALID_CELL
	var planned_first_step := INVALID_CELL
	# Start several hexes away so this verifies actual AI movement, not only the
	# adjacent-city capture branch. Try deterministic offsets until a land route
	# to the enemy capital exists in this generated world.
	var candidate_offsets: Array[Vector2i] = [
		Vector2i(-8, 0), Vector2i(8, 0), Vector2i(0, -8), Vector2i(0, 8),
		Vector2i(-8, 8), Vector2i(8, -8), Vector2i(-10, 5), Vector2i(10, -5),
		Vector2i(-6, -6), Vector2i(6, 6), Vector2i(-12, 0), Vector2i(12, 0),
	]
	for offset in candidate_offsets:
		var candidate := target_cell + offset
		if not World.is_inside_world(candidate):
			continue
		if World.hex_distance(candidate, target_cell) < 8:
			continue
		if World.terrain_at(candidate, TEST_SEED, World.WORLD_GENERATION_VERSION) == "water":
			continue
		if KingdomAIScript._cell_occupied(candidate, kingdoms, INVALID_CELL, [], []):
			continue
		var first_step := KingdomAIScript._find_next_land_path_step(
			candidate, target_cell, kingdoms, INVALID_CELL, [], [], [],
			TEST_SEED, World.WORLD_GENERATION_VERSION
		)
		if first_step != INVALID_CELL:
			army_cell = candidate
			planned_first_step = first_step
			break

	_check(army_cell != INVALID_CELL, "fixture finds a free land starting hex with a valid route to the defender capital")
	_check(planned_first_step != INVALID_CELL and planned_first_step != army_cell, "the land route starts with a distinct traversable step toward the enemy city")
	if army_cell == INVALID_CELL:
		_finish()
		return

	attacker["army_cell"] = World.cell_to_array(army_cell)
	var assault_force: Array = attacker.get("army", []).duplicate(true)
	var assault_unit: Dictionary = assault_force[0].duplicate(true)
	while assault_force.size() < 16:
		assault_force.append(assault_unit.duplicate(true))
	attacker["army"] = assault_force
	attacker["next_move_turn"] = 1
	attacker["last_action"] = "Ожидает приказа"
	kingdoms[0] = attacker

	# The deterministic scenario verifies an actual city siege: the defender
	# has no field army, but its capital retains the normal starting garrison.
	defender["cities"] = [target_city]
	defender["army"] = []
	defender["next_move_turn"] = 100000
	kingdoms[1] = defender
	for kingdom_id in range(2, kingdoms.size()):
		var other: Dictionary = kingdoms[kingdom_id]
		other["next_move_turn"] = 100000
		kingdoms[kingdom_id] = other

	var relations := DiplomacyCatalogScript.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	DiplomacyCatalogScript.set_treaty(relations, 0, 1, "war", 1)
	var no_player_cells: Array[Vector2i] = []
	var no_player_cities: Array[Dictionary] = []
	var no_neutral_locations: Array[Dictionary] = []
	var no_battle_reports: Array[Dictionary] = []
	var events: Array[String] = []
	var capture_reached := false
	var saw_correct_city_target_metadata := false
	var starting_distance := World.hex_distance(army_cell, target_cell)
	var last_distance := starting_distance
	for turn_number in range(1, 81):
		events = KingdomAIScript.process_turns(
			kingdoms,
			turn_number,
			INVALID_CELL,
			no_player_cells,
			TEST_SEED,
			World.WORLD_GENERATION_VERSION,
			no_player_cells,
			relations,
			no_neutral_locations,
			no_player_cells,
			no_player_cities,
			"auto",
			"standard",
			no_battle_reports
		)
		var current_attacker: Dictionary = kingdoms[0]
		var current_army_cell := World.array_to_cell(current_attacker.get("army_cell", []))
		last_distance = World.hex_distance(current_army_cell, target_cell)
		if str(current_attacker.get("war_target_kind", "")) == "city" and int(current_attacker.get("war_target_city_index", -1)) == 0:
			saw_correct_city_target_metadata = true
		var current_cities: Array = current_attacker.get("cities", [])
		if current_cities.size() >= 2:
			capture_reached = true
			break

	var attacker_after: Dictionary = kingdoms[0]
	var defender_after: Dictionary = kingdoms[1]
	var attacker_cities: Array = attacker_after.get("cities", [])
	var defender_cities: Array = defender_after.get("cities", [])
	_check(capture_reached and attacker_cities.size() == 2, "the AI attacker marches across the map and receives the enemy capital through the normal turn processor")
	_check(
		attacker_cities.size() == 2
		and bool(attacker_cities[0].get("is_capital", false))
		and not bool(attacker_cities[1].get("is_capital", true)),
		"capturing an enemy capital does not transfer its capital flag to the attacker or create a second capital"
	)
	_check(last_distance < starting_distance, "the army advances from its distant starting hex toward the target city")
	_check(saw_correct_city_target_metadata, "the movement record exposes the exact city target used by AI navigation and the map overlay")
	_check(defender_cities.is_empty(), "the defeated realm loses its last city")
	_check(not bool(defender_after.get("alive", true)), "the cityless defender is eliminated")
	_check(KingdomAIScript._is_city_capture_action(str(attacker_after.get("last_action", ""))), "the attacker records a readable city-capture action")
	_check(DiplomacyCatalogScript.get_record(relations, 0, 1).get("treaty", "peace") == "peace", "eliminating the defender clears the obsolete war treaty")
	var capture_event_found := false
	for event in events:
		if KingdomAIScript._is_city_capture_action(str(event)):
			capture_event_found = true
			break
	_check(capture_event_found, "the captured city is included in the world event stream")
	if not defender_cities.is_empty():
		_finish()
		return
	_check(World.array_to_cell(attacker_cities[1].get("cell", [])) == target_cell, "the captured settlement retains its original world-map coordinates")
	var victorious_siege_report_found := false
	for report in no_battle_reports:
		if str(report.get("battle_type", "")) == "siege" and bool(report.get("attacker_won", false)) and int(report.get("defender_losses", 0)) > 0:
			victorious_siege_report_found = true
			break
	_check(victorious_siege_report_found, "the victorious siege emits a structured battle report with casualties for the Live World tactical viewer")
	_finish()


func _finish() -> void:
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("Live World AI conquest tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All Live World AI conquest smoke tests passed. Checks: %d." % _checks)
		quit(0)
