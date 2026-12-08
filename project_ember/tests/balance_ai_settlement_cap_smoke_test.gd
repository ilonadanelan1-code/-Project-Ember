extends SceneTree

const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const SettlementCatalog = preload("res://scripts/settlement_catalog.gd")
const World = preload("res://scripts/world_generator.gd")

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


func _run() -> void:
	_check(SettlementCatalog.can_found_ai_city(3, 6), "AI may found a city while total settlements remain below ten")
	_check(not SettlementCatalog.can_found_ai_city(3, 7), "AI cannot found a city when three cities plus seven outposts already reach ten")
	_check(not SettlementCatalog.can_found_ai_city(4, 0), "AI cannot exceed the four-city limit")

	var cities: Array = [
		{"id": 0, "name": "Столица", "cell": [0, 0], "gold": 500, "population": 10},
		{"id": 1, "name": "Город 2", "cell": [10, 0], "gold": 100, "population": 8},
		{"id": 2, "name": "Город 3", "cell": [20, 0], "gold": 100, "population": 8},
	]
	var outposts: Array = []
	for outpost_index in range(7):
		outposts.append({"id": outpost_index, "name": "Застава %d" % outpost_index, "cell": [30 + outpost_index * 3, 0], "gold": 0})
	var kingdom := {"id": 0, "name": "Тестовая держава", "cities": cities.duplicate(true), "outposts": outposts.duplicate(true)}
	var all_kingdoms: Array[Dictionary] = []
	var no_player_city_cells: Array[Vector2i] = []
	var no_player_outpost_cells: Array[Vector2i] = []
	var no_neutral_cells: Array[Vector2i] = []
	var event := KingdomAI._try_found_ai_city(
		kingdom,
		all_kingdoms,
		Vector2i(9999, 9999),
		no_player_city_cells,
		991,
		World.WORLD_GENERATION_VERSION,
		no_neutral_cells,
		no_player_outpost_cells
	)
	_check(event.is_empty(), "actual AI city-foundation path refuses a foundation at ten total settlements")
	_check(kingdom["cities"].size() == 3 and kingdom["outposts"].size() == 7, "blocked foundation leaves all existing settlements unchanged")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures == 0:
		print("All %d AI settlement cap checks passed." % _checks)
		quit(0)
	else:
		push_error("AI settlement cap tests failed: %d/%d checks." % [_failures, _checks])
		quit(1)
