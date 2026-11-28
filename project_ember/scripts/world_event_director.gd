extends RefCounted
class_name EmberWorldEventDirector

## Deterministic, campaign-aware storyteller. It changes event pacing and selection
## without introducing new resources or making event outcomes mandatory.
const WorldEventCatalog = preload("res://scripts/world_event_catalog.gd")

const FIRST_EVENT_TURN := 5
const HISTORY_LIMIT := 3
const MIX_MODULUS := 2147483629


static func create_state() -> Dictionary:
	return {
		"last_trigger_turn": 0,
		"last_event_id": "",
		"recent_event_ids": [],
		"mode": "calm",
		"events_triggered": 0,
	}


static func normalize_state(raw_state: Variant, current_turn: int = 0) -> Dictionary:
	var result := create_state()
	if not raw_state is Dictionary or raw_state.is_empty():
		result["last_trigger_turn"] = maxi(0, current_turn)
		return result

	var source: Dictionary = raw_state
	var last_trigger_turn := maxi(0, int(source.get("last_trigger_turn", current_turn)))
	if current_turn > 0:
		last_trigger_turn = mini(last_trigger_turn, current_turn)
	result["last_trigger_turn"] = last_trigger_turn
	result["last_event_id"] = str(source.get("last_event_id", ""))
	result["events_triggered"] = maxi(0, int(source.get("events_triggered", 0)))

	var mode := str(source.get("mode", "calm"))
	if not ["calm", "steady", "strained", "crisis"].has(mode):
		mode = "calm"
	result["mode"] = mode

	var recent_value: Variant = source.get("recent_event_ids", [])
	var recent_ids: Array[String] = []
	if recent_value is Array:
		for value in recent_value:
			var event_id := str(value)
			if event_id.is_empty() or WorldEventCatalog.get_event_by_id(event_id).is_empty():
				continue
			if not recent_ids.has(event_id):
				recent_ids.append(event_id)
			if recent_ids.size() >= HISTORY_LIMIT:
				break
	var last_event_id := str(result.get("last_event_id", ""))
	if not last_event_id.is_empty() and not WorldEventCatalog.get_event_by_id(last_event_id).is_empty() and not recent_ids.has(last_event_id):
		recent_ids.push_front(last_event_id)
	while recent_ids.size() > HISTORY_LIMIT:
		recent_ids.pop_back()
	result["recent_event_ids"] = recent_ids
	return result


static func get_pressure(snapshot: Dictionary) -> int:
	var pressure := 0
	var gold := maxi(0, int(snapshot.get("gold", 0)))
	var food := maxi(0, int(snapshot.get("food", 0)))
	var production := maxi(0, int(snapshot.get("production", 0)))
	var army_count := maxi(0, int(snapshot.get("army_count", 0)))
	var war_count := maxi(0, int(snapshot.get("war_count", 0)))
	var city_count := maxi(1, int(snapshot.get("city_count", 1)))
	var turn_number := maxi(1, int(snapshot.get("turn_number", 1)))

	if gold < 20:
		pressure += 24
	elif gold < 45:
		pressure += 14
	elif gold < 80:
		pressure += 6

	if food < 8:
		pressure += 24
	elif food < 16:
		pressure += 15
	elif food < 28:
		pressure += 7

	if production < 4:
		pressure += 6
	if army_count < 3:
		pressure += 8
	elif army_count < 5:
		pressure += 4
	if war_count > 0:
		pressure += mini(32, 18 + (war_count - 1) * 8)
	if city_count == 1 and turn_number >= 12:
		pressure += 4
	return clampi(pressure, 0, 100)


static func get_mode(snapshot: Dictionary) -> String:
	var pressure := get_pressure(snapshot)
	if pressure >= 65:
		return "crisis"
	if pressure >= 40:
		return "strained"
	if pressure >= 18:
		return "steady"
	return "calm"


static func get_min_interval(snapshot: Dictionary) -> int:
	match get_mode(snapshot):
		"crisis":
			return 3
		"strained":
			return 4
		"steady":
			return 5
		_:
			return 6


static func get_trigger_chance(snapshot: Dictionary) -> int:
	match get_mode(snapshot):
		"crisis":
			return 78
		"strained":
			return 60
		"steady":
			return 43
		_:
			return 30


static func evaluate(
		snapshot: Dictionary,
		raw_state: Variant,
		world_seed: int,
		turn_number: int
) -> Dictionary:
	var state := normalize_state(raw_state, turn_number)
	var pressure := get_pressure(snapshot)
	var mode := get_mode(snapshot)
	var minimum_interval := get_min_interval(snapshot)
	var elapsed := turn_number - int(state.get("last_trigger_turn", 0))
	if turn_number < FIRST_EVENT_TURN or elapsed < minimum_interval:
		return {
			"trigger": false,
			"pressure": pressure,
			"mode": mode,
			"state": state,
		}

	var chance := get_trigger_chance(snapshot)
	var roll := _deterministic_roll(world_seed, turn_number, 100, 11)
	if roll >= chance:
		return {
			"trigger": false,
			"pressure": pressure,
			"mode": mode,
			"roll": roll,
			"chance": chance,
			"state": state,
		}

	var event_id := choose_event_id(world_seed, turn_number, snapshot, state)
	if event_id.is_empty():
		return {"trigger": false, "pressure": pressure, "mode": mode, "state": state}

	state["last_trigger_turn"] = turn_number
	state["last_event_id"] = event_id
	state["mode"] = mode
	state["events_triggered"] = int(state.get("events_triggered", 0)) + 1
	var recent_value: Variant = state.get("recent_event_ids", [])
	var recent_ids: Array[String] = []
	if recent_value is Array:
		for value in recent_value:
			recent_ids.append(str(value))
	recent_ids.push_front(event_id)
	while recent_ids.size() > HISTORY_LIMIT:
		recent_ids.pop_back()
	state["recent_event_ids"] = recent_ids
	return {
		"trigger": true,
		"event_id": event_id,
		"pressure": pressure,
		"mode": mode,
		"roll": roll,
		"chance": chance,
		"state": state,
	}


static func choose_event_id(
		world_seed: int,
		turn_number: int,
		snapshot: Dictionary,
		raw_state: Variant = {}
) -> String:
	var state := normalize_state(raw_state, turn_number)
	var recent_value: Variant = state.get("recent_event_ids", [])
	var recent_ids: Array = recent_value if recent_value is Array else []
	var weighted_events: Array[Dictionary] = []
	var total_weight := 0
	for event_value in WorldEventCatalog.EVENTS:
		if not event_value is Dictionary:
			continue
		var event_data: Dictionary = event_value
		var event_id := str(event_data.get("id", ""))
		if event_id.is_empty() or recent_ids.has(event_id):
			continue
		var weight := _get_event_weight(event_id, snapshot)
		if weight <= 0:
			continue
		weighted_events.append({"id": event_id, "weight": weight})
		total_weight += weight

	if weighted_events.is_empty():
		for event_value in WorldEventCatalog.EVENTS:
			if event_value is Dictionary:
				var event_data: Dictionary = event_value
				var event_id := str(event_data.get("id", ""))
				if not event_id.is_empty():
					weighted_events.append({"id": event_id, "weight": 1})
					total_weight += 1
	if weighted_events.is_empty() or total_weight <= 0:
		return ""

	var remaining := _deterministic_roll(world_seed, turn_number, total_weight, 53)
	for weighted_event in weighted_events:
		var weight := int(weighted_event.get("weight", 1))
		if remaining < weight:
			return str(weighted_event.get("id", ""))
		remaining -= weight
	return str(weighted_events.back().get("id", ""))


static func _get_event_weight(event_id: String, snapshot: Dictionary) -> int:
	var gold := maxi(0, int(snapshot.get("gold", 0)))
	var food := maxi(0, int(snapshot.get("food", 0)))
	var production := maxi(0, int(snapshot.get("production", 0)))
	var population := clampi(int(snapshot.get("population", 1)), 1, 20)
	var army_count := maxi(0, int(snapshot.get("army_count", 0)))
	var explored_cells := maxi(0, int(snapshot.get("explored_cells", 0)))
	var turn_number := maxi(1, int(snapshot.get("turn_number", 1)))
	var weight := 10

	match event_id:
		"merchant_caravan":
			weight += 5 if gold >= 45 else -7
		"refugees":
			if population >= 20 or food < 10:
				weight -= 7
			else:
				weight += 12
		"scout_report":
			if explored_cells < 500:
				weight += 8
			if turn_number < 25:
				weight += 5
		"abandoned_wagon":
			if food < 20:
				weight += 15
			if gold < 40:
				weight += 10
		"veteran_instructor":
			if army_count >= 5:
				weight += 9
			if gold >= 25:
				weight += 4
			else:
				weight -= 5
		"workshop_wagon":
			if production < 10:
				weight += 12
			if gold >= 20:
				weight += 3
			else:
				weight -= 4
	return maxi(1, weight)


static func _deterministic_roll(world_seed: int, turn_number: int, modulus: int, salt: int) -> int:
	var safe_modulus := maxi(1, modulus)
	var mixed := int(posmod(world_seed, MIX_MODULUS))
	mixed = int(posmod(
		mixed * 48271 + (turn_number + salt + 1) * 69621 + salt * 97 + 17,
		MIX_MODULUS
	))
	return int(posmod(mixed, safe_modulus))
