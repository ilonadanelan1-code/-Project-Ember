extends SceneTree

const EventCatalog = preload("res://scripts/world_random_event_catalog.gd")
const EventDirector = preload("res://scripts/world_random_event_director.gd")
const WorldGenerator = preload("res://scripts/world_generator.gd")

const TEST_SEED := 470046
const TEST_TURN := 12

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
	var catalog := EventCatalog.get_all_events()
	_check(catalog.size() >= 12, "catalog contains at least twelve world events")
	var catalog_valid := true
	for event_data in catalog:
		var conditions_value: Variant = event_data.get("conditions", {})
		var effects_value: Variant = event_data.get("effects", {})
		catalog_valid = catalog_valid and not str(event_data.get("id", "")).is_empty()
		catalog_valid = catalog_valid and not str(event_data.get("name", "")).is_empty()
		catalog_valid = catalog_valid and not str(event_data.get("feed_text", "")).is_empty()
		catalog_valid = catalog_valid and float(event_data.get("weight", 0.0)) > 0.0
		catalog_valid = catalog_valid and int(event_data.get("duration_min", 0)) >= 1
		catalog_valid = catalog_valid and int(event_data.get("duration_max", 11)) <= EventCatalog.MAX_EVENT_DURATION
		catalog_valid = catalog_valid and int(event_data.get("duration_min", 0)) <= int(event_data.get("duration_max", 0))
		catalog_valid = catalog_valid and conditions_value is Dictionary and effects_value is Dictionary
		if effects_value is Dictionary:
			for effect_key in ["food_per_turn", "gold_per_turn", "growth_modifier", "loyalty_per_turn", "army_speed_modifier"]:
				catalog_valid = catalog_valid and effects_value.has(effect_key)
	_check(catalog_valid, "every event defines conditions, weight, duration, five modifiers and Russian feed text")

	var legacy_state := EventDirector.normalize_state({}, TEST_SEED)
	_check(int(legacy_state.get("seed", 0)) == TEST_SEED and int(legacy_state.get("events_without_trigger", -1)) == 0, "legacy saves receive safe random-event defaults")
	_check(int(EventDirector.create_state(TEST_SEED).get("sequence", -1)) == 0, "new event state starts with deterministic sequence zero")

	var source_city := _make_city(0, Vector2i(0, 0), 12)
	source_city["active_random_events"] = [{
		"event_id": "plague",
		"remaining_turns": 5,
		"duration": 5,
		"negative": true,
	}]
	var first_world: Array[Dictionary] = [_make_kingdom(0, "Север", [source_city, _make_city(1, Vector2i(1, 0), 12)])]
	var second_world: Array[Dictionary] = first_world.duplicate(true)
	var relation_data := {"0:1": {"relation": 25}}
	var first_result := EventDirector.prepare_turn(first_world, relation_data, EventDirector.create_state(TEST_SEED), TEST_SEED, WorldGenerator.WORLD_GENERATION_VERSION, TEST_TURN)
	var second_result := EventDirector.prepare_turn(second_world, relation_data, EventDirector.create_state(TEST_SEED), TEST_SEED, WorldGenerator.WORLD_GENERATION_VERSION, TEST_TURN)
	_check(first_result.get("events", []) == second_result.get("events", []), "same simulation seed and input produce identical event records")
	_check(first_result.get("state", {}) == second_result.get("state", {}), "same simulation seed and input produce identical event director state")
	_check((first_result.get("events", []) as Array).size() <= EventCatalog.MAX_NEW_EVENTS_PER_TURN, "one turn creates no more than three event records, including spread")

	var normalized_events: Variant = first_world[0]["cities"][0].get("active_random_events", [])
	var negative_count := 0
	if normalized_events is Array:
		for active_event in normalized_events:
			if active_event is Dictionary and bool(active_event.get("negative", false)):
				negative_count += 1
	_check(negative_count <= 1, "a city never retains more than one negative active event")

	var near_ref := {"kingdom_id": 0, "cell": Vector2i(0, 0)}
	var near_city_ref := {"kingdom_id": 0, "cell": Vector2i(1, 0)}
	var far_city_ref := {"kingdom_id": 0, "cell": Vector2i(8, 0)}
	var near_strength := EventDirector._get_link_strength(near_ref, near_city_ref, relation_data, "plague")
	var far_strength := EventDirector._get_link_strength(near_ref, far_city_ref, relation_data, "plague")
	_check(near_strength > far_strength and far_strength > 0.0, "disease spread link strength decreases with distance")
	var border_ref := {"kingdom_id": 1, "cell": Vector2i(2, 0)}
	_check(EventDirector._get_link_strength(near_ref, border_ref, relation_data, "border_epidemic") > 0.0, "border epidemic crosses a nearby political frontier")
	_check(EventDirector._get_link_strength(near_ref, border_ref, relation_data, "plague") > 0.0, "plague follows sufficiently friendly cross-realm trade links")
	_check(EventDirector._get_link_strength(near_ref, border_ref, {"0:1": {"relation": -40}}, "plague") == 0.0, "plague does not cross a hostile non-trading frontier")
	_check(EventDirector._get_link_strength(near_ref, near_city_ref, relation_data, "border_epidemic") == 0.0, "border epidemic does not spread inside the same realm")

	var effect_city := _make_city(0, Vector2i(0, 0), 10)
	effect_city["food"] = 10
	effect_city["gold"] = 10
	effect_city["loyalty"] = 70
	effect_city["active_random_events"] = [{
		"event_id": "fire",
		"remaining_turns": 2,
		"duration": 2,
		"negative": true,
	}]
	var effect_world: Array[Dictionary] = [_make_kingdom(0, "Тестовая держава", [effect_city])]
	EventDirector.apply_turn_effects(effect_world)
	var changed_city: Dictionary = effect_world[0]["cities"][0]
	_check(int(changed_city.get("food", -1)) == 9 and int(changed_city.get("gold", -1)) == 9, "event resource deltas apply separately to existing city economy")
	_check(int(changed_city.get("loyalty", -1)) == 69, "event loyalty modifier changes the independent loyalty value")
	_check(is_equal_approx(float(changed_city.get("event_loyalty_progress", 0.0)), 0.0), "integer event loyalty changes leave a zero fractional remainder")
	var fractional_loyalty_city := _make_city(1, Vector2i(2, 0), 10)
	fractional_loyalty_city["loyalty"] = 70
	fractional_loyalty_city["active_random_events"] = [{"event_id": "drought", "remaining_turns": 5, "duration": 5, "negative": true}]
	var fractional_world: Array[Dictionary] = [_make_kingdom(0, "Фракционная верность", [fractional_loyalty_city])]
	EventDirector.apply_turn_effects(fractional_world)
	var fractional_changed_city: Dictionary = fractional_world[0]["cities"][0]
	_check(int(fractional_changed_city.get("loyalty", 0)) == 70 and is_equal_approx(float(fractional_changed_city.get("event_loyalty_progress", 0.0)), -0.3), "fractional loyalty modifier accumulates instead of rounding away")
	_check(is_equal_approx(float(changed_city.get("event_growth_progress", 0.0)), -0.14), "event population growth is stored in a separate progress accumulator")
	_check(EventDirector.apply_army_speed_modifier(4, 0.40) == 3, "positive event army modifier accelerates the next movement interval")
	_check(EventDirector.apply_army_speed_modifier(4, -0.40) == 7, "negative event army modifier delays the next movement interval")
	var speed_city := _make_city(0, Vector2i(0, 0), 10)
	speed_city["active_random_events"] = [{"event_id": "garrison_mutiny", "remaining_turns": 3, "duration": 3, "negative": true}]
	var speed_world: Array[Dictionary] = [_make_kingdom(0, "Гарнизон", [speed_city])]
	speed_world[0]["next_move_turn"] = TEST_TURN + 4
	EventDirector._update_army_schedule_modifiers(speed_world, TEST_TURN)
	var delayed_move_turn := int(speed_world[0].get("next_move_turn", 0))
	_check(delayed_move_turn > TEST_TURN + 4, "new negative event immediately delays an already scheduled army move")
	EventDirector._update_army_schedule_modifiers(speed_world, TEST_TURN + 1)
	_check(int(speed_world[0].get("next_move_turn", 0)) == delayed_move_turn, "unchanged active event does not repeatedly rescale the army timer")

	var idle_state := EventDirector.normalize_state({"events_without_trigger": 10}, TEST_SEED)
	var idle_result := EventDirector.prepare_turn(
		[_make_kingdom(0, "Тест", [_make_city(0, Vector2i(0, 0), 12)])],
		{},
		idle_state,
		TEST_SEED,
		WorldGenerator.WORLD_GENERATION_VERSION,
		TEST_TURN
	)
	_check(float(idle_result.get("probability", 0.0)) > EventCatalog.BASE_WORLD_EVENT_CHANCE, "world event probability rises after eventless turns")
	_check(float(idle_result.get("probability", 1.0)) <= EventCatalog.MAX_WORLD_EVENT_CHANCE, "world event probability respects the configured upper bound")

	if _failures > 0:
		printerr("Random event smoke tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All random event smoke tests passed. Checks: %d." % _checks)
		quit(0)


func _make_kingdom(kingdom_id: int, kingdom_name: String, cities: Array) -> Dictionary:
	return {
		"id": kingdom_id,
		"name": kingdom_name,
		"alive": true,
		"cities": cities,
	}


func _make_city(city_id: int, cell: Vector2i, population: int) -> Dictionary:
	return {
		"id": city_id,
		"name": "Город %d" % city_id,
		"cell": [cell.x, cell.y],
		"population": population,
		"food": 12,
		"gold": 10,
		"loyalty": EventCatalog.DEFAULT_CITY_LOYALTY,
		"event_growth_progress": 0.0,
		"event_loyalty_progress": 0.0,
		"active_random_events": [],
	}
