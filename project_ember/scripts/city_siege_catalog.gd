extends RefCounted
class_name EmberCitySiegeCatalog

## Pure data rules for city walls and multi-turn sieges. Worker-safe: no SceneTree,
## autoload access or global RNG. Mutations are limited to the caller-owned snapshot dictionaries.

const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")

const PLAYER_ATTACKER_ID := -1
const WALL_BUILDING_ID := "walls"
const MAX_WALL_LEVEL := 3
const WALL_UNLOCK_CITY_LEVEL := 2
const CITY_LEVEL_2_POPULATION_MIN := 8
const CITY_LEVEL_3_POPULATION_MIN := 14
const WALL_GOLD_COST := 58
const WALL_PRODUCTION_COST := 14
const WALL_UPGRADE_COSTS := {
	2: {"gold_cost": 76, "production_cost": 20},
	3: {"gold_cost": 112, "production_cost": 30},
}
const WALL_DEFENSE_PER_LEVEL := 0.16
const WALL_SIEGE_PROGRESS_REDUCTION_PER_LEVEL := 4.0
const WALL_DAMAGE_REDUCTION_PER_LEVEL := 0.10
const WALL_MANUAL_BATTLE_ARMOR_PER_LEVEL := 0.75
const WALL_MAX_DAMAGE_REDUCTION := 0.70

const SIEGE_MIN_FORCE_STRENGTH := 0.1
const SIEGE_PERCENT_SCALE := 100.0
const SIEGE_INITIAL_PROGRESS := 0.0
const SIEGE_BASE_PROGRESS_PER_TICK := 28.0
const SIEGE_STRENGTH_PROGRESS_FACTOR := 18.0
const SIEGE_MIN_PROGRESS_PER_TICK := 6.0
const SIEGE_MAX_PROGRESS_PER_TICK := 42.0
const SIEGE_RELIEF_PROGRESS_REDUCTION := 35.0
const SIEGE_RELIEF_REQUIRED_RATIO := 0.72
const SIEGE_MAX_TICKS := 9
const SIEGE_SURRENDER_PROGRESS := 100.0
const SIEGE_FOOD_COST_PER_TURN := 3
const SIEGE_GOLD_INCOME_MULTIPLIER := 0.68
const SIEGE_PRODUCTION_INCOME_MULTIPLIER := 0.72
const SIEGE_FOOD_INCOME_MULTIPLIER := 0.80
const SIEGE_TRIBUTE_MIN_TICKS := 2
const SIEGE_TRIBUTE_MIN_GOLD := 35
const SIEGE_TRIBUTE_BASE_AMOUNT := 30
const SIEGE_TRIBUTE_WALL_SURCHARGE := 12
const SIEGE_TRIBUTE_ATTACKER_RATIO := 1.30
const SIEGE_TRIBUTE_TREATY_TURNS := 8
const SIEGE_RELIEF_RANGE := 2
const SIEGE_REAR_THREAT_RANGE := 2
const SIEGE_REAR_THREAT_RATIO := 0.80
const SIEGE_RETRY_COOLDOWN_TURNS := 3
const SIEGE_STATE_MAX_PROGRESS := 100.0
const SIEGE_STATE_MAX_TICKS := 1000

const MAX_SIEGE_FEED_ENTRIES_PER_TURN := 4
const MAX_VISIBLE_SIEGE_MARKERS := 12
const SIEGE_MARKER_MIN_ZOOM := 0.28
const SIEGE_MARKER_RING_RADIUS := 31.0
const WALL_MARKER_MIN_RADIUS := 23.0
const WALL_MARKER_MIN_WIDTH := 1.2
const SIEGE_MARKER_MIN_RADIUS := 28.0
const SIEGE_MARKER_RADIUS_OFFSET := 6.0
const SIEGE_MARKER_RING_WIDTH := 2.4
const SIEGE_MARKER_MIN_BACKGROUND_WIDTH := 2.0
const SIEGE_MARKER_PROGRESS_WIDTH := 3.8
const SIEGE_MARKER_MIN_PROGRESS_WIDTH := 2.4
const SIEGE_MARKER_BACKGROUND_ALPHA := 0.84
const SIEGE_MARKER_ARC_SEGMENTS := 24


static func get_wall_level(city: Dictionary) -> int:
	var buildings_value: Variant = city.get("buildings", [])
	if not buildings_value is Array or not buildings_value.has(WALL_BUILDING_ID):
		return 0
	var levels_value: Variant = city.get("building_levels", {})
	var levels: Dictionary = levels_value if levels_value is Dictionary else {}
	var population := clampi(int(city.get("population", 1)), 1, 20)
	var city_level := 1
	if population >= CITY_LEVEL_3_POPULATION_MIN:
		city_level = 3
	elif population >= CITY_LEVEL_2_POPULATION_MIN:
		city_level = 2
	if city_level < WALL_UNLOCK_CITY_LEVEL:
		return 0
	var building_level := clampi(int(levels.get(WALL_BUILDING_ID, 1)), 1, MAX_WALL_LEVEL)
	return clampi(mini(city_level, building_level), 0, MAX_WALL_LEVEL)


static func get_wall_description(wall_level: int) -> String:
	var level := clampi(wall_level, 0, MAX_WALL_LEVEL)
	if level <= 0:
		return "Укрепления отсутствуют"
	return "Стены %d/3 · +%d%% защиты в осаде" % [level, roundi(float(level) * WALL_DEFENSE_PER_LEVEL * SIEGE_PERCENT_SCALE)]


static func normalize_siege_state(raw_value: Variant) -> Dictionary:
	if not raw_value is Dictionary:
		return {}
	var raw: Dictionary = raw_value
	var attacker_id := int(raw.get("attacker_id", -1))
	var progress := clampf(float(raw.get("progress", 0.0)), 0.0, SIEGE_STATE_MAX_PROGRESS)
	var started_turn := clampi(int(raw.get("started_turn", 0)), 0, 100000000)
	var last_progress_turn := clampi(int(raw.get("last_progress_turn", started_turn)), 0, 100000000)
	var ticks := clampi(int(raw.get("ticks", 0)), 0, SIEGE_STATE_MAX_TICKS)
	if attacker_id < PLAYER_ATTACKER_ID or started_turn <= 0 or ticks <= 0 and progress > 0.0:
		return {}
	var normalized := {
		"attacker_id": attacker_id,
		"started_turn": started_turn,
		"last_progress_turn": last_progress_turn,
		"progress": progress,
		"ticks": ticks,
		"wall_level": clampi(int(raw.get("wall_level", 0)), 0, MAX_WALL_LEVEL),
		"last_relief_turn": clampi(int(raw.get("last_relief_turn", 0)), 0, 100000000),
	}
	if attacker_id == PLAYER_ATTACKER_ID:
		var attacker_army_id := str(raw.get("attacker_army_id", "")).strip_edges()
		if attacker_army_id.length() <= 64:
			normalized["attacker_army_id"] = attacker_army_id
	return normalized


static func create_siege_state(attacker_id: int, turn_number: int, wall_level: int) -> Dictionary:
	return {
		"attacker_id": PLAYER_ATTACKER_ID if attacker_id == PLAYER_ATTACKER_ID else maxi(0, attacker_id),
		"started_turn": maxi(1, turn_number),
		"last_progress_turn": 0,
		"progress": SIEGE_INITIAL_PROGRESS,
		"ticks": 0,
		"wall_level": clampi(wall_level, 0, MAX_WALL_LEVEL),
		"last_relief_turn": 0,
	}


static func get_force_strength(force_value: Variant) -> float:
	if not force_value is Array:
		return 0.0
	var strength := 0.0
	for unit_value in force_value:
		if not unit_value is Dictionary:
			continue
		var unit: Dictionary = unit_value
		var role := str(unit.get("role", UnitCatalogScript.ROLE_MELEE))
		var data := UnitCatalogScript.get_data(role)
		var maximum_health := maxf(1.0, float(data.get("max_health", 100.0)))
		var health_ratio := clampf(float(unit.get("health", maximum_health)) / maximum_health, 0.0, 1.0)
		var attack_weight := maxf(0.25, float(data.get("damage", 16.0)) / 18.0)
		var armor_weight := maxf(0.0, float(data.get("armor", 0.0))) * 0.025
		strength += (attack_weight + armor_weight) * health_ratio
	return strength


static func advance_siege(
		city: Dictionary,
		attacker_id: int,
		turn_number: int,
		attacker_strength: float,
		defender_strength: float,
		wall_level: int,
		relief_strength: float
) -> Dictionary:
	var state := normalize_siege_state(city.get("siege_state", {}))
	if not state.is_empty() and int(state.get("attacker_id", -1)) != attacker_id:
		return {
			"outcome": "contested",
			"started": false,
			"progress": float(state.get("progress", 0.0)),
			"ticks": int(state.get("ticks", 0)),
			"attacker_id": int(state.get("attacker_id", -1)),
			"state": state.duplicate(true),
		}
	var started := state.is_empty()
	if started:
		state = create_siege_state(attacker_id, turn_number, wall_level)
		city["siege_state"] = state
	if turn_number <= int(state.get("last_progress_turn", 0)):
		return {"outcome": "active", "started": started, "progress": float(state.get("progress", 0.0)), "ticks": int(state.get("ticks", 0))}

	var progress := clampf(float(state.get("progress", 0.0)), 0.0, SIEGE_STATE_MAX_PROGRESS)
	var ticks := clampi(int(state.get("ticks", 0)) + 1, 0, SIEGE_STATE_MAX_TICKS)
	var outcome := "active"
	var safe_attacker_strength := maxf(SIEGE_MIN_FORCE_STRENGTH, attacker_strength)
	var safe_defender_strength := maxf(SIEGE_MIN_FORCE_STRENGTH, defender_strength)
	if relief_strength >= safe_attacker_strength * SIEGE_RELIEF_REQUIRED_RATIO:
		progress = maxf(0.0, progress - SIEGE_RELIEF_PROGRESS_REDUCTION)
		state["last_relief_turn"] = turn_number
		outcome = "relief"
		if progress <= 0.0:
			city["siege_state"] = {}
			return {"outcome": "relieved", "started": started, "progress": 0.0, "ticks": ticks}
	else:
		var strength_ratio := safe_attacker_strength / safe_defender_strength
		var gain := SIEGE_BASE_PROGRESS_PER_TICK + (strength_ratio - 1.0) * SIEGE_STRENGTH_PROGRESS_FACTOR
		gain -= float(clampi(wall_level, 0, MAX_WALL_LEVEL)) * WALL_SIEGE_PROGRESS_REDUCTION_PER_LEVEL
		progress += clampf(gain, SIEGE_MIN_PROGRESS_PER_TICK, SIEGE_MAX_PROGRESS_PER_TICK)

	state["progress"] = clampf(progress, 0.0, SIEGE_STATE_MAX_PROGRESS)
	state["ticks"] = ticks
	state["last_progress_turn"] = turn_number
	state["wall_level"] = clampi(wall_level, 0, MAX_WALL_LEVEL)
	city["siege_state"] = state
	if progress >= SIEGE_SURRENDER_PROGRESS or (int(city.get("food", 0)) <= 0 and ticks >= SIEGE_MAX_TICKS):
		outcome = "surrender"
	return {
		"outcome": outcome,
		"started": started,
		"progress": clampf(progress, 0.0, SIEGE_STATE_MAX_PROGRESS),
		"ticks": ticks,
		"state": state,
	}


static func can_accept_tribute(city: Dictionary, attacker_strength: float, defender_strength: float, ticks: int, wall_level: int) -> bool:
	if ticks < SIEGE_TRIBUTE_MIN_TICKS or int(city.get("gold", 0)) < SIEGE_TRIBUTE_MIN_GOLD:
		return false
	return attacker_strength >= maxf(SIEGE_MIN_FORCE_STRENGTH, defender_strength) * SIEGE_TRIBUTE_ATTACKER_RATIO and wall_level < MAX_WALL_LEVEL


static func get_tribute_amount(city: Dictionary, wall_level: int) -> int:
	var requested := SIEGE_TRIBUTE_BASE_AMOUNT + clampi(wall_level, 0, MAX_WALL_LEVEL) * SIEGE_TRIBUTE_WALL_SURCHARGE
	return mini(maxi(0, int(city.get("gold", 0))), requested)
