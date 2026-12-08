extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")

const TEST_SEED := 540054
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("TEST FAILED: " + label)

func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED, "standard")
	var dead_id := 1
	var surviving_id := 2
	var dead: Dictionary = kingdoms[dead_id].duplicate(true)
	dead["alive"] = false
	dead["army"] = [{"role": "melee", "health": 25.0, "experience": 77}]
	dead["outposts"] = [{"id": 0, "name": "Оставшийся форпост", "cell": [0, 0], "gold": 99}]
	dead["arcane_victory_progress"] = 6
	dead["war_target_kingdom_id"] = surviving_id
	dead["war_target_kind"] = "army"
	dead["war_target_city_index"] = -1
	dead["pending_player_siege"] = {"city_index": 0, "cell": [0, 0]}
	var stale_cities: Array = dead.get("cities", [])
	if not stale_cities.is_empty() and stale_cities[0] is Dictionary:
		var stale_city: Dictionary = stale_cities[0].duplicate(true)
		stale_city["garrison"] = [{"role": "melee", "health": 30.0}]
		stale_city["siege_state"] = {"attacker_id": surviving_id, "progress": 50.0}
		stale_cities[0] = stale_city
	dead["cities"] = stale_cities
	kingdoms[dead_id] = dead

	var surviving: Dictionary = kingdoms[surviving_id].duplicate(true)
	var surviving_city_count := (surviving.get("cities", []) as Array).size()
	var surviving_army_count := (surviving.get("army", []) as Array).size()
	kingdoms[surviving_id] = surviving
	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	Diplomacy.set_treaty(relations, 0, dead_id, "war", 77)
	var city_remaps: Array[Dictionary] = []
	for _index in range(kingdoms.size()):
		city_remaps.append({})

	KingdomAI.normalize_loaded_kingdom_references(
		kingdoms, Vector2i(9999, 9999), [], {}, city_remaps, relations, [], 77
	)

	var restored_dead: Dictionary = kingdoms[dead_id]
	var restored_survivor: Dictionary = kingdoms[surviving_id]
	_check(not bool(restored_dead.get("alive", true)), "eliminated realm remains eliminated after load normalization")
	_check((restored_dead.get("cities", []) as Array).is_empty(), "eliminated realm cannot retain stale owned cities")
	_check((restored_dead.get("army", []) as Array).is_empty(), "eliminated realm cannot retain stale field armies")
	_check((restored_dead.get("outposts", []) as Array).is_empty(), "eliminated realm cannot retain stale outposts")
	_check(int(restored_dead.get("arcane_victory_progress", -1)) == 0, "eliminated realm cannot retain arcane victory progress")
	_check(int(restored_dead.get("war_target_kingdom_id", -1)) == -99, "eliminated realm has no surviving strategic target")
	_check(not restored_dead.has("pending_player_siege"), "eliminated realm has no pending player siege")
	_check(str(Diplomacy.get_record(relations, 0, dead_id).get("treaty", "peace")) == "peace", "eliminated realm diplomacy remains normalized")
	_check((restored_survivor.get("cities", []) as Array).size() == surviving_city_count, "living realm cities remain unchanged")
	_check((restored_survivor.get("army", []) as Array).size() == surviving_army_count, "living realm army remains unchanged")
	print("Pass54 eliminated kingdom owned-entity load cleanup: %d PASS / %d FAIL" % [checks - failures, failures])
	quit(0 if failures == 0 else 1)
