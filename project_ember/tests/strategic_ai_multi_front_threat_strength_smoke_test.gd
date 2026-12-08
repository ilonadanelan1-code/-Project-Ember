extends SceneTree

const Planner = preload("res://scripts/strategic_ai_planner.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const World = preload("res://scripts/world_generator.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("TEST FAILED: " + message)

func _make_force(count: int) -> Array[Dictionary]:
	var force: Array[Dictionary] = []
	for _i in range(count):
		force.append({"role": UnitCatalog.ROLE_MELEE, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE), "experience": 0})
	return force

func _make_scenario(strong_enemy_first: bool) -> Dictionary:
	var test_seed := 620052
	var kingdoms := KingdomAI.create_initial_kingdoms(test_seed)
	var defender: Dictionary = kingdoms[0].duplicate(true)
	var cities: Array = defender.get("cities", []).duplicate(true)
	var city: Dictionary = cities[0].duplicate(true)
	city["gold"] = 10000
	city["food"] = 100
	city["population"] = 18
	city["buildings"] = ["market", "farm", "workshop", "barracks", "archery_range", "stable"]
	city["building_levels"] = {"market": 3, "farm": 3, "workshop": 3, "barracks": 3, "archery_range": 3, "stable": 3}
	city["build_queue"] = []
	city["production_bank"] = 500
	cities[0] = city
	defender["cities"] = cities
	defender["army"] = _make_force(5)
	defender["army_cell"] = World.cell_to_array(World.array_to_cell(city.get("cell", [])) + Vector2i(-4, 0))
	kingdoms[0] = defender

	var weak: Dictionary = kingdoms[1].duplicate(true)
	weak["army"] = _make_force(1)
	var weak_distance := 5 if strong_enemy_first else 1
	weak["army_cell"] = World.cell_to_array(World.array_to_cell(city.get("cell", [])) + Vector2i(weak_distance, 0))
	weak["cities"] = []
	kingdoms[1] = weak

	var strong: Dictionary = kingdoms[2].duplicate(true)
	strong["army"] = _make_force(12)
	var strong_distance := 1 if strong_enemy_first else 5
	strong["army_cell"] = World.cell_to_array(World.array_to_cell(city.get("cell", [])) + Vector2i(strong_distance, 0))
	strong["cities"] = []
	kingdoms[2] = strong

	var relations := Diplomacy.create_initial_relations(kingdoms.size(), test_seed, kingdoms)
	Diplomacy.set_treaty(relations, 0, 1, "war", 1)
	Diplomacy.set_treaty(relations, 0, 2, "war", 1)

	var plan := Planner.evaluate_kingdom(defender, kingdoms, relations, 20, Vector2i(9999, 9999), [])
	return {"plan": plan, "kingdoms": kingdoms, "relations": relations, "defender": defender}

func _run() -> void:
	var weak_first := _make_scenario(false)
	var strong_first := _make_scenario(true)
	var weak_plan: Dictionary = weak_first["plan"]
	var strong_plan: Dictionary = strong_first["plan"]
	print("DEBUG weak_first=", weak_plan)
	print("DEBUG strong_first=", strong_plan)
	_check(bool(weak_plan.get("war_active", false)) and bool(weak_plan.get("threatened", false)), "the threatened state is detected with a weak nearest and strong farther enemy")
	_check(float(weak_plan.get("threat_strength", 0.0)) < float(weak_plan.get("strongest_threat_strength", 0.0)), "the planner keeps nearest and strongest threat strengths as separate values")
	_check(not bool(weak_plan.get("expansion_allowed", true)), "a strong secondary front prevents expansion even when a weaker enemy is closer")
	_check(not bool(strong_plan.get("expansion_allowed", true)), "moving the strong army to the nearest front preserves the same defensive decision")
	_check(is_equal_approx(float(weak_plan.get("strongest_threat_strength", 0.0)), float(strong_plan.get("strongest_threat_strength", 0.0))), "the strongest-threat assessment is independent of which enemy is encountered first")
	_check(int(weak_plan.get("desired_army_size", 0)) >= 8, "the threatened realm is assigned an elevated defensive army target")
	_check(bool(weak_plan.get("can_recruit", false)), "the one-city realm with adequate reserves is allowed to rebuild its field army")
	var defender: Dictionary = weak_first["defender"]
	var city_value: Dictionary = (defender.get("cities", []) as Array)[0]
	var queue_event := KingdomAI._queue_next_order(city_value, defender, defender.get("army", []), 20, 0, 620052, World.WORLD_GENERATION_VERSION, weak_plan)
	var queue: Array = city_value.get("build_queue", [])
	_check(not queue_event.is_empty() and not queue.is_empty(), "the surviving city accepts a post-loss AI order")
	if not queue.is_empty():
		_check(str(queue[0].get("kind", "")) == "recruit", "the surviving city prioritizes army replacement while under military threat")
	else:
		_check(false, "the surviving city has a recruitment order")

	var empty_kingdoms: Array[Dictionary] = weak_first["kingdoms"].duplicate(true)
	for empty_enemy_id in [1, 2]:
		var empty_enemy: Dictionary = empty_kingdoms[empty_enemy_id]
		empty_enemy["army"] = []
		empty_kingdoms[empty_enemy_id] = empty_enemy
	var empty_defender: Dictionary = empty_kingdoms[0]
	empty_defender["army"] = []
	empty_kingdoms[0] = empty_defender
	var empty_plan := Planner.evaluate_kingdom(empty_defender, empty_kingdoms, weak_first["relations"], 21, Vector2i(9999, 9999), [])
	_check(bool(empty_plan.get("war_active", false)), "the surviving realm still tracks active wars after all field armies are lost")
	_check(not bool(empty_plan.get("threatened", true)), "empty enemy field armies do not create false physical threats")
	_check(float(empty_plan.get("strongest_threat_strength", -1.0)) == 0.0, "an empty field army contributes no military threat strength")

	var audio := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio) and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
	print("AI_MULTI_FRONT_THREAT_STRENGTH_SUMMARY checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
