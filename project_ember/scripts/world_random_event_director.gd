extends RefCounted
class_name EmberWorldRandomEventDirector

## Детерминированная симуляция случайных событий Live World.
## Файл не обращается к SceneTree, автозагрузкам, узлам сцены или глобальному RNG.

const EventCatalog = preload("res://scripts/world_random_event_catalog.gd")
const WorldGenerator = preload("res://scripts/world_generator.gd")
const CityDevelopment = preload("res://scripts/city_development_catalog.gd")

# Алиасы на единый каталог баланса: значения настраиваются в catalog.gd.
const BASE_WORLD_EVENT_CHANCE := EventCatalog.BASE_WORLD_EVENT_CHANCE
const CHANCE_PER_EVENTLESS_TURN := EventCatalog.CHANCE_PER_EVENTLESS_TURN
const MAX_WORLD_EVENT_CHANCE := EventCatalog.MAX_WORLD_EVENT_CHANCE
const EVENTLESS_TURNS_PER_EXTRA_EVENT := EventCatalog.EVENTLESS_TURNS_PER_EXTRA_EVENT
const MAX_NEW_EVENTS_PER_TURN := EventCatalog.MAX_NEW_EVENTS_PER_TURN
const MAX_ACTIVE_EVENTS_PER_CITY := EventCatalog.MAX_ACTIVE_EVENTS_PER_CITY
const MAX_ACTIVE_POSITIVE_EVENTS_PER_CITY := EventCatalog.MAX_ACTIVE_POSITIVE_EVENTS_PER_CITY
const TRADE_LINK_MAX_DISTANCE := EventCatalog.TRADE_LINK_MAX_DISTANCE
const BORDER_LINK_MAX_DISTANCE := EventCatalog.BORDER_LINK_MAX_DISTANCE
const TRADE_LINK_MIN_RELATION := EventCatalog.TRADE_LINK_MIN_RELATION
const SPREAD_DISTANCE_DECAY := EventCatalog.SPREAD_DISTANCE_DECAY
const PROPAGATED_DURATION_SCALE := EventCatalog.PROPAGATED_DURATION_SCALE
const EXTRA_GROWTH_FOOD_COST := EventCatalog.EXTRA_GROWTH_FOOD_COST
const EVENT_GROWTH_PROGRESS_LIMIT := EventCatalog.EVENT_GROWTH_PROGRESS_LIMIT
const EVENT_LOYALTY_PROGRESS_LIMIT := EventCatalog.EVENT_LOYALTY_PROGRESS_LIMIT
const MAX_ABS_FOOD_DELTA_PER_TURN := EventCatalog.MAX_ABS_FOOD_DELTA_PER_TURN
const MAX_ABS_GOLD_DELTA_PER_TURN := EventCatalog.MAX_ABS_GOLD_DELTA_PER_TURN
const MAX_ABS_LOYALTY_DELTA_PER_TURN := EventCatalog.MAX_ABS_LOYALTY_DELTA_PER_TURN
const MAX_ABS_ARMY_SPEED_MODIFIER := EventCatalog.MAX_ABS_ARMY_SPEED_MODIFIER
const MIN_ARMY_SPEED_MULTIPLIER := EventCatalog.MIN_ARMY_SPEED_MULTIPLIER
const MAX_ARMY_SPEED_MULTIPLIER := EventCatalog.MAX_ARMY_SPEED_MULTIPLIER
const MAX_ARMY_MOVE_DELAY := EventCatalog.MAX_ARMY_MOVE_DELAY
const MAX_SAVED_SEQUENCE := EventCatalog.MAX_SAVED_SEQUENCE
const MIN_SPREAD_DURATION_SCALE := EventCatalog.MIN_SPREAD_DURATION_SCALE
const MAX_SPREAD_DURATION_SCALE := EventCatalog.MAX_SPREAD_DURATION_SCALE
const PLAGUE_TRADE_LINK_STRENGTH_MULTIPLIER := EventCatalog.PLAGUE_TRADE_LINK_STRENGTH_MULTIPLIER
const BORDER_EPIDEMIC_LINK_STRENGTH_MULTIPLIER := EventCatalog.BORDER_EPIDEMIC_LINK_STRENGTH_MULTIPLIER
const MAX_EVENT_SPREAD_CHANCE := EventCatalog.MAX_EVENT_SPREAD_CHANCE

static func create_state(world_seed: int) -> Dictionary:
	return {
		"seed": clampi(world_seed, EventCatalog.MIN_WORLD_SEED, EventCatalog.MAX_WORLD_SEED),
		"events_without_trigger": 0,
		"last_event_turn": 0,
		"sequence": 0,
		"last_probability": BASE_WORLD_EVENT_CHANCE,
		"last_new_event_count": 0,
	}


static func normalize_state(raw_value: Variant, world_seed: int) -> Dictionary:
	var source: Dictionary = raw_value if raw_value is Dictionary else {}
	return {
		"seed": clampi(int(source.get("seed", world_seed)), EventCatalog.MIN_WORLD_SEED, EventCatalog.MAX_WORLD_SEED),
		"events_without_trigger": clampi(int(source.get("events_without_trigger", 0)), 0, MAX_SAVED_SEQUENCE),
		"last_event_turn": clampi(int(source.get("last_event_turn", 0)), 0, EventCatalog.MAX_EVENT_TURN),
		"sequence": clampi(int(source.get("sequence", 0)), 0, MAX_SAVED_SEQUENCE),
		"last_probability": clampf(float(source.get("last_probability", BASE_WORLD_EVENT_CHANCE)), 0.0, MAX_WORLD_EVENT_CHANCE),
		"last_new_event_count": clampi(int(source.get("last_new_event_count", 0)), 0, MAX_NEW_EVENTS_PER_TURN),
	}


static func prepare_turn(
		kingdoms: Array[Dictionary],
		relations: Dictionary,
		raw_state: Variant,
		world_seed: int,
		world_generation_version: int,
		turn_number: int
) -> Dictionary:
	var state := normalize_state(raw_state, world_seed)
	var city_refs := _collect_city_refs(kingdoms, relations, world_seed, world_generation_version)
	for city_ref in city_refs:
		_tick_city_events(city_ref)

	var new_records: Array[Dictionary] = []
	var sequence := int(state.get("sequence", 0))
	sequence = _spread_active_diseases(city_refs, relations, world_seed, turn_number, sequence, new_records)

	var idle_turns := int(state.get("events_without_trigger", 0))
	var world_chance := minf(
		MAX_WORLD_EVENT_CHANCE,
		BASE_WORLD_EVENT_CHANCE + float(idle_turns) * CHANCE_PER_EVENTLESS_TURN
	)
	state["last_probability"] = world_chance
	var world_roll := _deterministic_unit(world_seed, turn_number, sequence, "world-event-roll")
	if world_roll < world_chance and new_records.size() < MAX_NEW_EVENTS_PER_TURN:
		var planned_count := clampi(1 + floori(float(idle_turns) / float(EVENTLESS_TURNS_PER_EXTRA_EVENT)), 1, MAX_NEW_EVENTS_PER_TURN)
		var direct_count := mini(planned_count, MAX_NEW_EVENTS_PER_TURN - new_records.size())
		for selection_index in range(direct_count):
			var candidates := _build_candidates(city_refs, relations)
			if candidates.is_empty():
				break
			var selected := _pick_weighted_candidate(
				candidates,
				_deterministic_unit(world_seed, turn_number, sequence, "event-choice:%d" % selection_index)
			)
			if selected.is_empty():
				break
			var event_data: Dictionary = selected.get("event", {})
			var city_ref: Dictionary = selected.get("city_ref", {})
			var duration := _roll_duration(event_data, world_seed, turn_number, sequence, "duration:%d" % selection_index)
			var record := _add_event(city_ref, event_data, duration, "random", "", turn_number)
			if record.is_empty():
				break
			new_records.append(record)
			sequence += 1

	if new_records.is_empty():
		state["events_without_trigger"] = mini(MAX_SAVED_SEQUENCE, idle_turns + 1)
	else:
		state["events_without_trigger"] = 0
		state["last_event_turn"] = turn_number
	state["sequence"] = sequence
	state["last_new_event_count"] = mini(new_records.size(), MAX_NEW_EVENTS_PER_TURN)
	_update_army_schedule_modifiers(kingdoms, turn_number)
	return {
		"state": state,
		"events": new_records,
		"probability": world_chance,
		"events_without_trigger": int(state["events_without_trigger"]),
	}


static func apply_turn_effects(kingdoms: Array[Dictionary]) -> void:
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var city_values: Variant = kingdom.get("cities", [])
		if not city_values is Array:
			continue
		var cities: Array = city_values
		for city_index in range(cities.size()):
			var city_value: Variant = cities[city_index]
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			var active_events := _normalize_active_events(city.get("active_random_events", []))
			city["active_random_events"] = active_events
			city["loyalty"] = clampi(int(city.get("loyalty", EventCatalog.DEFAULT_CITY_LOYALTY)), EventCatalog.MIN_CITY_LOYALTY, EventCatalog.MAX_CITY_LOYALTY)
			city["event_growth_progress"] = clampf(float(city.get("event_growth_progress", 0.0)), -EVENT_GROWTH_PROGRESS_LIMIT, EVENT_GROWTH_PROGRESS_LIMIT)
			city["event_loyalty_progress"] = clampf(float(city.get("event_loyalty_progress", 0.0)), -EVENT_LOYALTY_PROGRESS_LIMIT, EVENT_LOYALTY_PROGRESS_LIMIT)
			if active_events.is_empty():
				cities[city_index] = city
				continue

			var food_delta := 0
			var gold_delta := 0
			var growth_modifier := 0.0
			var loyalty_delta := 0.0
			for active_event in active_events:
				var event_data := EventCatalog.get_event(str(active_event.get("event_id", "")))
				var effects_value: Variant = event_data.get("effects", {})
				if not effects_value is Dictionary:
					continue
				var effects: Dictionary = effects_value
				food_delta += int(effects.get("food_per_turn", 0))
				gold_delta += int(effects.get("gold_per_turn", 0))
				growth_modifier += float(effects.get("growth_modifier", 0.0))
				loyalty_delta += float(effects.get("loyalty_per_turn", 0.0))

			food_delta = clampi(food_delta, -MAX_ABS_FOOD_DELTA_PER_TURN, MAX_ABS_FOOD_DELTA_PER_TURN)
			gold_delta = clampi(gold_delta, -MAX_ABS_GOLD_DELTA_PER_TURN, MAX_ABS_GOLD_DELTA_PER_TURN)
			loyalty_delta = clampf(loyalty_delta, -MAX_ABS_LOYALTY_DELTA_PER_TURN, MAX_ABS_LOYALTY_DELTA_PER_TURN)
			city["food"] = maxi(0, int(city.get("food", 0)) + food_delta)
			city["gold"] = maxi(0, int(city.get("gold", 0)) + gold_delta)
			var loyalty := clampi(int(city.get("loyalty", EventCatalog.DEFAULT_CITY_LOYALTY)), EventCatalog.MIN_CITY_LOYALTY, EventCatalog.MAX_CITY_LOYALTY)
			var loyalty_progress := clampf(
				float(city.get("event_loyalty_progress", 0.0)) + loyalty_delta,
				-EVENT_LOYALTY_PROGRESS_LIMIT - 1.0,
				EVENT_LOYALTY_PROGRESS_LIMIT + 1.0
			)
			var loyalty_steps := floori(loyalty_progress) if loyalty_progress >= 0.0 else ceili(loyalty_progress)
			var next_loyalty := clampi(loyalty + loyalty_steps, EventCatalog.MIN_CITY_LOYALTY, EventCatalog.MAX_CITY_LOYALTY)
			if (next_loyalty == EventCatalog.MIN_CITY_LOYALTY and loyalty_steps < 0) or (next_loyalty == EventCatalog.MAX_CITY_LOYALTY and loyalty_steps > 0):
				loyalty_progress = 0.0
			else:
				loyalty_progress -= float(loyalty_steps)
			city["loyalty"] = next_loyalty
			city["event_loyalty_progress"] = clampf(loyalty_progress, -EVENT_LOYALTY_PROGRESS_LIMIT, EVENT_LOYALTY_PROGRESS_LIMIT)
			var siege_state_value: Variant = city.get("siege_state", {})
			var city_is_besieged: bool = siege_state_value is Dictionary and not siege_state_value.is_empty()
			if not city_is_besieged:
				_apply_growth_modifier(city, growth_modifier)
			cities[city_index] = city
		kingdom["cities"] = cities
		kingdoms[kingdom_index] = kingdom


static func get_kingdom_army_speed_modifier(kingdom: Dictionary) -> float:
	var city_values: Variant = kingdom.get("cities", [])
	if not city_values is Array:
		return 0.0
	var strongest_modifier := 0.0
	for city_value in city_values:
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		var active_value: Variant = city.get("active_random_events", [])
		if not active_value is Array:
			continue
		var city_modifier := 0.0
		for active_event_value in active_value:
			if not active_event_value is Dictionary:
				continue
			var event_data := EventCatalog.get_event(str(active_event_value.get("event_id", "")))
			var effects_value: Variant = event_data.get("effects", {})
			if effects_value is Dictionary:
				city_modifier += float(effects_value.get("army_speed_modifier", 0.0))
		city_modifier = clampf(city_modifier, -MAX_ABS_ARMY_SPEED_MODIFIER, MAX_ABS_ARMY_SPEED_MODIFIER)
		if absf(city_modifier) > absf(strongest_modifier):
			strongest_modifier = city_modifier
	return strongest_modifier


static func apply_army_speed_modifier(base_delay: int, modifier: float) -> int:
	var speed_multiplier := clampf(1.0 + modifier, MIN_ARMY_SPEED_MULTIPLIER, MAX_ARMY_SPEED_MULTIPLIER)
	return clampi(ceili(float(maxi(1, base_delay)) / speed_multiplier), 1, MAX_ARMY_MOVE_DELAY)


static func _update_army_schedule_modifiers(kingdoms: Array[Dictionary], turn_number: int) -> void:
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var previous_modifier := clampf(float(kingdom.get("random_event_army_speed_modifier", 0.0)), -MAX_ABS_ARMY_SPEED_MODIFIER, MAX_ABS_ARMY_SPEED_MODIFIER)
		var next_modifier := get_kingdom_army_speed_modifier(kingdom)
		if not is_equal_approx(previous_modifier, next_modifier):
			if kingdom.has("next_move_turn"):
				var remaining_turns := maxi(0, int(kingdom.get("next_move_turn", turn_number)) - turn_number)
				var previous_multiplier := clampf(1.0 + previous_modifier, MIN_ARMY_SPEED_MULTIPLIER, MAX_ARMY_SPEED_MULTIPLIER)
				var next_multiplier := clampf(1.0 + next_modifier, MIN_ARMY_SPEED_MULTIPLIER, MAX_ARMY_SPEED_MULTIPLIER)
				var adjusted_remaining := ceili(float(remaining_turns) * previous_multiplier / next_multiplier)
				kingdom["next_move_turn"] = turn_number + clampi(adjusted_remaining, 0, MAX_ARMY_MOVE_DELAY)
			kingdom["random_event_army_speed_modifier"] = next_modifier
			kingdoms[kingdom_index] = kingdom


static func _collect_city_refs(
		kingdoms: Array[Dictionary],
		relations: Dictionary,
		world_seed: int,
		world_generation_version: int
) -> Array[Dictionary]:
	var refs: Array[Dictionary] = []
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		if not bool(kingdom.get("alive", true)):
			continue
		var city_values: Variant = kingdom.get("cities", [])
		if not city_values is Array:
			continue
		var cities: Array = city_values
		var kingdom_id := int(kingdom.get("id", kingdom_index))
		var relation_data := _get_relation_extremes(kingdom_id, kingdoms, relations)
		for city_index in range(cities.size()):
			var city_value: Variant = cities[city_index]
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			var cell: Vector2i = WorldGenerator.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
			var terrain := WorldGenerator.terrain_at(cell, world_seed, world_generation_version)
			city["loyalty"] = clampi(int(city.get("loyalty", EventCatalog.DEFAULT_CITY_LOYALTY)), EventCatalog.MIN_CITY_LOYALTY, EventCatalog.MAX_CITY_LOYALTY)
			city["event_growth_progress"] = clampf(float(city.get("event_growth_progress", 0.0)), -EVENT_GROWTH_PROGRESS_LIMIT, EVENT_GROWTH_PROGRESS_LIMIT)
			city["event_loyalty_progress"] = clampf(float(city.get("event_loyalty_progress", 0.0)), -EVENT_LOYALTY_PROGRESS_LIMIT, EVENT_LOYALTY_PROGRESS_LIMIT)
			city["active_random_events"] = _normalize_active_events(city.get("active_random_events", []))
			cities[city_index] = city
			refs.append({
				"kingdom_index": kingdom_index,
				"kingdom_id": kingdom_id,
				"kingdom_name": str(kingdom.get("name", "Неизвестная держава")),
				"city_index": city_index,
				"city_id": int(city.get("id", city_index)),
				"city_name": str(city.get("name", "Поселение")),
				"city": city,
				"kingdom": kingdom,
				"cell": cell,
				"terrain": terrain,
				"city_level": CityDevelopment.get_city_level(int(city.get("population", 1))),
				"population": int(city.get("population", 1)),
				"loyalty": int(city.get("loyalty", EventCatalog.DEFAULT_CITY_LOYALTY)),
				"relation_values": relation_data.get("values", [0]),
				"best_relation": int(relation_data.get("best", 0)),
				"worst_relation": int(relation_data.get("worst", 0)),
				"key": _city_key(kingdom_id, int(city.get("id", city_index)), cell),
			})
		kingdom["cities"] = cities
		kingdoms[kingdom_index] = kingdom
	return refs

static func _get_relation_extremes(kingdom_id: int, kingdoms: Array[Dictionary], relations: Dictionary) -> Dictionary:
	var values: Array[int] = []
	for other_value in kingdoms:
		if not other_value is Dictionary:
			continue
		var other: Dictionary = other_value
		var other_id := int(other.get("id", -1))
		if other_id == kingdom_id or not bool(other.get("alive", true)):
			continue
		var key := "%d:%d" % [mini(kingdom_id, other_id), maxi(kingdom_id, other_id)]
		var relation_value: Variant = relations.get(key, {})
		var relation := int(relation_value.get("relation", 0)) if relation_value is Dictionary else 0
		values.append(relation)
	if values.is_empty():
		values.append(0)
	var best_relation := values[0]
	var worst_relation := values[0]
	for relation in values:
		best_relation = maxi(best_relation, relation)
		worst_relation = mini(worst_relation, relation)
	return {"values": values, "best": best_relation, "worst": worst_relation}


static func _tick_city_events(city_ref: Dictionary) -> void:
	var city: Dictionary = city_ref.get("city", {})
	var active_events := _normalize_active_events(city.get("active_random_events", []))
	var kept_events: Array[Dictionary] = []
	for active_event in active_events:
		var remaining := int(active_event.get("remaining_turns", 0)) - 1
		if remaining <= 0:
			continue
		active_event["remaining_turns"] = remaining
		kept_events.append(active_event)
	city["active_random_events"] = kept_events
	city_ref["city"] = city


static func _normalize_active_events(raw_value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not raw_value is Array:
		return result
	var negative_added := false
	var positive_added := 0
	for raw_event in raw_value:
		if not raw_event is Dictionary:
			continue
		var event_id := str(raw_event.get("event_id", ""))
		var event_data := EventCatalog.get_event(event_id)
		if event_data.is_empty() or result.size() >= MAX_ACTIVE_EVENTS_PER_CITY:
			continue
		var remaining := clampi(int(raw_event.get("remaining_turns", 0)), 0, EventCatalog.MAX_EVENT_DURATION)
		if remaining <= 0:
			continue
		var duration := clampi(int(raw_event.get("duration", remaining)), 1, EventCatalog.MAX_EVENT_DURATION)
		var is_negative := bool(event_data.get("negative", false))
		if is_negative and negative_added:
			continue
		if not is_negative and positive_added >= MAX_ACTIVE_POSITIVE_EVENTS_PER_CITY:
			continue
		negative_added = negative_added or is_negative
		if not is_negative:
			positive_added += 1
		result.append({
			"event_id": event_id,
			"remaining_turns": remaining,
			"duration": duration,
			"started_turn": maxi(0, int(raw_event.get("started_turn", 0))),
			"negative": is_negative,
			"source": str(raw_event.get("source", "random")),
			"origin_key": str(raw_event.get("origin_key", "")),
		})
	return result


static func _spread_active_diseases(
		city_refs: Array[Dictionary],
		relations: Dictionary,
		world_seed: int,
		turn_number: int,
		initial_sequence: int,
		new_records: Array[Dictionary]
) -> int:
	var sources: Array[Dictionary] = []
	for city_ref in city_refs:
		var city: Dictionary = city_ref.get("city", {})
		var active_value: Variant = city.get("active_random_events", [])
		if not active_value is Array:
			continue
		for active_value_item in active_value:
			if not active_value_item is Dictionary:
				continue
			var event_id := str(active_value_item.get("event_id", ""))
			if event_id not in ["plague", "border_epidemic"]:
				continue
			var event_data := EventCatalog.get_event(event_id)
			if float(event_data.get("spread_chance", 0.0)) <= 0.0:
				continue
			sources.append({"city_ref": city_ref, "event_data": event_data, "event_id": event_id})

	var sequence := initial_sequence
	for source in sources:
		if new_records.size() >= MAX_NEW_EVENTS_PER_TURN:
			break
		var source_ref: Dictionary = source.get("city_ref", {})
		var source_event: Dictionary = source.get("event_data", {})
		for target_ref in city_refs:
			if new_records.size() >= MAX_NEW_EVENTS_PER_TURN:
				break
			if str(target_ref.get("key", "")) == str(source_ref.get("key", "")):
				continue
			if not _conditions_met(source_event, target_ref, city_refs, relations, true):
				continue
			var link_strength := _get_link_strength(source_ref, target_ref, relations, str(source.get("event_id", "")))
			if link_strength <= 0.0:
				continue
			var target_city: Dictionary = target_ref.get("city", {})
			if _has_active_event(target_city, str(source.get("event_id", ""))) or _has_active_negative_event(target_city):
				continue
			var spread_chance := clampf(float(source_event.get("spread_chance", 0.0)) * link_strength, 0.0, MAX_EVENT_SPREAD_CHANCE)
			var roll_token := "spread:%s:%s:%s" % [str(source_ref.get("key", "")), str(target_ref.get("key", "")), str(source.get("event_id", ""))]
			var roll := _deterministic_unit(world_seed, turn_number, sequence, roll_token)
			if roll >= spread_chance:
				continue
			var duration := _roll_duration(source_event, world_seed, turn_number, sequence, "spread-duration:%s" % roll_token)
			var duration_scale := clampf(float(source_event.get("spread_duration_scale", PROPAGATED_DURATION_SCALE)), MIN_SPREAD_DURATION_SCALE, MAX_SPREAD_DURATION_SCALE)
			duration = maxi(1, ceili(float(duration) * duration_scale))
			var record := _add_event(
				target_ref,
				source_event,
				duration,
				"spread",
				str(source_ref.get("key", "")),
				turn_number
			)
			if not record.is_empty():
				new_records.append(record)
				sequence += 1
	return sequence


static func _build_candidates(city_refs: Array[Dictionary], relations: Dictionary) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for city_ref in city_refs:
		var city: Dictionary = city_ref.get("city", {})
		var active_events := _normalize_active_events(city.get("active_random_events", []))
		var active_count := active_events.size()
		if active_count >= MAX_ACTIVE_EVENTS_PER_CITY:
			continue
		var negative_active := _has_active_negative_event(city)
		var positive_count := 0
		for active_event in active_events:
			if not bool(active_event.get("negative", false)):
				positive_count += 1
		for event_value in EventCatalog.get_all_events():
			if not event_value is Dictionary:
				continue
			var event_data: Dictionary = event_value
			var event_id := str(event_data.get("id", ""))
			if event_id.is_empty() or _has_active_event(city, event_id):
				continue
			var is_negative := bool(event_data.get("negative", false))
			if is_negative and negative_active:
				continue
			if not is_negative and positive_count >= MAX_ACTIVE_POSITIVE_EVENTS_PER_CITY:
				continue
			if not _conditions_met(event_data, city_ref, city_refs, relations, false):
				continue
			var weight := maxf(0.0, float(event_data.get("weight", 0.0)))
			if weight <= 0.0:
				continue
			candidates.append({"city_ref": city_ref, "event": event_data, "weight": weight})
	return candidates


static func _conditions_met(
		event_data: Dictionary,
		city_ref: Dictionary,
		city_refs: Array[Dictionary],
		relations: Dictionary,
		ignore_link_requirement: bool
) -> bool:
	var conditions_value: Variant = event_data.get("conditions", {})
	if not conditions_value is Dictionary:
		return false
	var conditions: Dictionary = conditions_value
	var city_level := int(city_ref.get("city_level", 1))
	var population := int(city_ref.get("population", 1))
	var loyalty := int(city_ref.get("loyalty", EventCatalog.DEFAULT_CITY_LOYALTY))
	var biome := str(city_ref.get("terrain", "plain"))
	if city_level < int(conditions.get("min_city_level", 1)) or city_level > int(conditions.get("max_city_level", 3)):
		return false
	if population < int(conditions.get("min_population", 1)) or population > int(conditions.get("max_population", 20)):
		return false
	if loyalty < int(conditions.get("min_loyalty", EventCatalog.MIN_CITY_LOYALTY)) or loyalty > int(conditions.get("max_loyalty", EventCatalog.MAX_CITY_LOYALTY)):
		return false
	var biomes_value: Variant = conditions.get("biomes", [])
	if biomes_value is Array and not (biomes_value as Array).is_empty() and not (biomes_value as Array).has(biome):
		return false

	var relation_min := int(conditions.get("relation_min", -100))
	var relation_max := int(conditions.get("relation_max", 100))
	var relation_mode := str(conditions.get("relation_mode", "any"))
	var relation_values: Array = city_ref.get("relation_values", [0])
	match relation_mode:
		"friendly":
			var best_relation := int(city_ref.get("best_relation", 0))
			if best_relation < relation_min or best_relation > relation_max:
				return false
		"hostile":
			var worst_relation := int(city_ref.get("worst_relation", 0))
			if worst_relation < relation_min or worst_relation > relation_max:
				return false
		_:
			var relation_matches := false
			for relation_value in relation_values:
				var relation := int(relation_value)
				if relation >= relation_min and relation <= relation_max:
					relation_matches = true
					break
			if not relation_matches:
				return false

	if ignore_link_requirement:
		return true
	if bool(conditions.get("requires_trade_link", false)):
		if not _city_has_link(city_ref, city_refs, relations, true):
			return false
	if bool(conditions.get("requires_border_link", false)):
		if not _city_has_link(city_ref, city_refs, relations, false):
			return false
	return true


static func _city_has_link(
		city_ref: Dictionary,
		city_refs: Array[Dictionary],
		relations: Dictionary,
		trade_link: bool
) -> bool:
	for other_ref in city_refs:
		if str(other_ref.get("key", "")) == str(city_ref.get("key", "")):
			continue
		var first_cell: Vector2i = city_ref.get("cell", Vector2i.ZERO)
		var second_cell: Vector2i = other_ref.get("cell", Vector2i.ZERO)
		var distance := WorldGenerator.hex_distance(first_cell, second_cell)
		var first_id := int(city_ref.get("kingdom_id", -1))
		var second_id := int(other_ref.get("kingdom_id", -1))
		if trade_link:
			if first_id == second_id and distance <= TRADE_LINK_MAX_DISTANCE:
				return true
			if first_id != second_id and distance <= TRADE_LINK_MAX_DISTANCE:
				var relation := _get_relation(relations, first_id, second_id)
				if relation >= TRADE_LINK_MIN_RELATION:
					return true
		else:
			if first_id != second_id and distance <= BORDER_LINK_MAX_DISTANCE:
				return true
	return false


static func _get_link_strength(source_ref: Dictionary, target_ref: Dictionary, relations: Dictionary, event_id: String = "") -> float:
	var first_id := int(source_ref.get("kingdom_id", -1))
	var second_id := int(target_ref.get("kingdom_id", -1))
	var first_cell: Vector2i = source_ref.get("cell", Vector2i.ZERO)
	var second_cell: Vector2i = target_ref.get("cell", Vector2i.ZERO)
	var distance := WorldGenerator.hex_distance(first_cell, second_cell)
	var decay := 1.0 / (1.0 + float(distance) * SPREAD_DISTANCE_DECAY)
	var strength := 0.0
	if event_id == "plague":
		# Plague follows trade connectivity. Cities in one realm use a distance
		# proxy; cross-realm trade requires sufficiently positive relations.
		if distance <= TRADE_LINK_MAX_DISTANCE:
			if first_id == second_id:
				strength = decay
			elif _get_relation(relations, first_id, second_id) >= TRADE_LINK_MIN_RELATION:
				strength = decay * PLAGUE_TRADE_LINK_STRENGTH_MULTIPLIER
	elif event_id == "border_epidemic":
		# Border outbreaks cross only a political frontier, not internal trade.
		if first_id != second_id and distance <= BORDER_LINK_MAX_DISTANCE:
			strength = decay * BORDER_EPIDEMIC_LINK_STRENGTH_MULTIPLIER
	return clampf(strength, 0.0, 1.0)


static func _get_relation(relations: Dictionary, first_id: int, second_id: int) -> int:
	var key := "%d:%d" % [mini(first_id, second_id), maxi(first_id, second_id)]
	var value: Variant = relations.get(key, {})
	return int(value.get("relation", 0)) if value is Dictionary else 0


static func _pick_weighted_candidate(candidates: Array[Dictionary], unit_roll: float) -> Dictionary:
	var total_weight := 0.0
	for candidate in candidates:
		total_weight += maxf(0.0, float(candidate.get("weight", 0.0)))
	if total_weight <= 0.0:
		return {}
	var target := clampf(unit_roll, 0.0, 0.999999) * total_weight
	for candidate in candidates:
		target -= maxf(0.0, float(candidate.get("weight", 0.0)))
		if target < 0.0:
			return candidate
	return candidates.back() if not candidates.is_empty() else {}


static func _roll_duration(event_data: Dictionary, world_seed: int, turn_number: int, sequence: int, salt: String) -> int:
	var minimum := clampi(int(event_data.get("duration_min", 1)), 1, EventCatalog.MAX_EVENT_DURATION)
	var maximum := clampi(int(event_data.get("duration_max", minimum)), minimum, EventCatalog.MAX_EVENT_DURATION)
	var span := maximum - minimum + 1
	var roll := floori(_deterministic_unit(world_seed, turn_number, sequence, salt) * float(span))
	return clampi(minimum + roll, 1, EventCatalog.MAX_EVENT_DURATION)


static func _add_event(
		city_ref: Dictionary,
		event_data: Dictionary,
		duration: int,
		source: String,
		origin_key: String,
		turn_number: int
) -> Dictionary:
	var city: Dictionary = city_ref.get("city", {})
	var event_id := str(event_data.get("id", ""))
	if event_id.is_empty() or _has_active_event(city, event_id):
		return {}
	var is_negative := bool(event_data.get("negative", false))
	if is_negative and _has_active_negative_event(city):
		return {}
	var active_events := _normalize_active_events(city.get("active_random_events", []))
	if active_events.size() >= MAX_ACTIVE_EVENTS_PER_CITY:
		return {}
	if not is_negative:
		var positive_count := 0
		for active_event in active_events:
			if not bool(active_event.get("negative", false)):
				positive_count += 1
		if positive_count >= MAX_ACTIVE_POSITIVE_EVENTS_PER_CITY:
			return {}
	var safe_duration := clampi(duration, 1, EventCatalog.MAX_EVENT_DURATION)
	active_events.append({
		"event_id": event_id,
		"remaining_turns": safe_duration,
		"duration": safe_duration,
		"started_turn": maxi(1, turn_number),
		"negative": is_negative,
		"source": source,
		"origin_key": origin_key,
	})
	city["active_random_events"] = active_events
	city["loyalty"] = clampi(int(city.get("loyalty", EventCatalog.DEFAULT_CITY_LOYALTY)), EventCatalog.MIN_CITY_LOYALTY, EventCatalog.MAX_CITY_LOYALTY)
	city_ref["city"] = city
	var message := _build_feed_message(event_data, city_ref, source)
	var cell: Vector2i = city_ref.get("cell", Vector2i(9999, 9999))
	return {
		"turn": turn_number,
		"event_id": event_id,
		"event_name": str(event_data.get("name", event_id)),
		"message": message,
		"category": "events",
		"cell": [cell.x, cell.y],
		"kingdom_ids": [int(city_ref.get("kingdom_id", -1))],
		"city_id": int(city_ref.get("city_id", -1)),
		"remaining_turns": safe_duration,
		"source": source,
	}


static func _build_feed_message(event_data: Dictionary, city_ref: Dictionary, source: String) -> String:
	var city_name := str(city_ref.get("city_name", "Поселение"))
	var kingdom_name := str(city_ref.get("kingdom_name", "Неизвестная держава"))
	if source == "spread":
		return "%s распространилась в «%s» державы «%s»." % [str(event_data.get("name", "Эпидемия")), city_name, kingdom_name]
	var message := str(event_data.get("feed_text", "В городе «{city}» произошло событие."))
	message = message.replace("{city}", city_name)
	message = message.replace("{kingdom}", kingdom_name)
	return message


static func _has_active_event(city: Dictionary, event_id: String) -> bool:
	var active_value: Variant = city.get("active_random_events", [])
	if not active_value is Array:
		return false
	for event_value in active_value:
		if event_value is Dictionary and str(event_value.get("event_id", "")) == event_id:
			return true
	return false


static func _has_active_negative_event(city: Dictionary) -> bool:
	var active_value: Variant = city.get("active_random_events", [])
	if not active_value is Array:
		return false
	for event_value in active_value:
		if event_value is Dictionary and bool(event_value.get("negative", false)):
			return true
	return false


static func _apply_growth_modifier(city: Dictionary, growth_modifier: float) -> void:
	var progress := clampf(float(city.get("event_growth_progress", 0.0)), -EVENT_GROWTH_PROGRESS_LIMIT, EVENT_GROWTH_PROGRESS_LIMIT)
	progress = clampf(progress + growth_modifier, -EVENT_GROWTH_PROGRESS_LIMIT, EVENT_GROWTH_PROGRESS_LIMIT)
	var population := clampi(int(city.get("population", 1)), 1, 20)
	var food := maxi(0, int(city.get("food", 0)))
	if progress >= 1.0:
		if population < 20 and food >= EXTRA_GROWTH_FOOD_COST:
			population += 1
			food -= EXTRA_GROWTH_FOOD_COST
			progress -= 1.0
		else:
			progress = minf(progress, 0.99)
	elif progress <= -1.0:
		if population > 1:
			population -= 1
			progress += 1.0
		else:
			progress = maxf(progress, -0.99)
	city["population"] = population
	city["food"] = food
	city["event_growth_progress"] = progress


static func _city_key(kingdom_id: int, city_id: int, cell: Vector2i) -> String:
	return "%d:%d:%d:%d" % [kingdom_id, city_id, cell.x, cell.y]


static func _deterministic_unit(world_seed: int, turn_number: int, sequence: int, salt: String) -> float:
	var token := "project-ember-world-event|%d|%d|%d|%s" % [world_seed, turn_number, sequence, salt]
	var hashed: int = 216613626
	for byte_value in token.to_utf8_buffer():
		hashed = posmod(hashed * 131 + int(byte_value), 2147483647)
	return float(posmod(hashed, 1000000)) / 1000000.0
