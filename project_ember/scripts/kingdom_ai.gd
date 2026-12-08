extends RefCounted
class_name EmberKingdomAI

const World = preload("res://scripts/world_generator.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const CityDevelopment = preload("res://scripts/city_development_catalog.gd")
const WorldGenerator = preload("res://scripts/world_generator.gd")
const FactionCatalog = preload("res://scripts/faction_catalog.gd")
const DiplomacyCatalog = preload("res://scripts/diplomacy_catalog.gd")
const WorldLocationCatalog = preload("res://scripts/world_location_catalog.gd")
const StrategicAI = preload("res://scripts/strategic_ai_planner.gd")
const SettlementCatalog = preload("res://scripts/settlement_catalog.gd")
const ArcaneVictory = preload("res://scripts/arcane_victory_catalog.gd")
const ConquestCatalog = preload("res://scripts/conquest_catalog.gd")
const RandomEventDirectorScript = preload("res://scripts/world_random_event_director.gd")
const RandomEventCatalogScript = preload("res://scripts/world_random_event_catalog.gd")
const CampaignSetupCatalog = preload("res://scripts/campaign_setup_catalog.gd")
const CitySiegeCatalog = preload("res://scripts/city_siege_catalog.gd")
const LiveWorldHeroProgressionCatalogScript = preload("res://scripts/live_world_hero_progression_catalog.gd")
const SaveDataValidatorScript = preload("res://scripts/save_data_validator.gd")

const KINGDOM_NAMES := [
	"Королевство Алых Парусов",
	"Северный Венец",
	"Княжество Серебряных Гор",
	"Западная Марка",
	"Королевство Трёх Рек",
	"Лесной Престол",
	"Степной Доминион",
	"Восточная Корона",
	"Королевство Чёрного Камня",
]
const RULER_NAMES := [
	"Варг",
	"Хальвар",
	"Эйрина",
	"Роланд",
	"Мирена",
	"Торвальд",
	"Кассия",
	"Дарион",
	"Морвен",
]
const CAPITAL_NAMES := [
	"Красный Приют",
	"Североград",
	"Серебряный Шпиль",
	"Западный Дозор",
	"Трибродье",
	"Дубовый Венец",
	"Степная Крепь",
	"Восточный Оплот",
	"Чёрный Утёс",
]
const BUILDING_COSTS := {
	"farm": {"name": "Ферма", "gold": 25, "production": 5},
	"market": {"name": "Рынок", "gold": 35, "production": 6},
	"workshop": {"name": "Мастерская", "gold": 45, "production": 8},
	"barracks": {"name": "Казармы", "gold": 50, "production": 8},
	"archery_range": {"name": "Стрельбище", "gold": 40, "production": 8},
	"stable": {"name": "Конюшня", "gold": 60, "production": 10},
	"walls": {"name": "Городские стены", "gold": CitySiegeCatalog.WALL_GOLD_COST, "production": CitySiegeCatalog.WALL_PRODUCTION_COST},
}


static func create_initial_kingdoms(
		_seed: int = World.DEFAULT_SEED,
		difficulty_id: String = "standard"
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var capitals := World.kingdom_capital_cells()
	var army_offsets: Array[Vector2i] = [
		Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, -1),
		Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, -1),
		Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0),
	]
	for index in range(World.KINGDOM_COUNT):
		var capital := capitals[index]
		var army_cell := capital + army_offsets[index]
		var city := _make_city_record(0, CAPITAL_NAMES[index], capital, 5 + (index % 2), 8 + (index % 3), 95 + index * 5)
		city["garrison"] = ConquestCatalog.get_starting_capital_garrison(difficulty_id)
		var kingdom_faction := FactionCatalog.make_ai_selection(index, KINGDOM_NAMES[index])
		var starting_army := _make_starting_army(index)
		var starting_resources := FactionCatalog.apply_starting_bonus(
			kingdom_faction,
			{"food": int(city.get("food", 0)), "gold": int(city.get("gold", 0)), "production": int(city.get("production_bank", 0))},
			starting_army
		)
		city["food"] = int(starting_resources.get("food", city.get("food", 0)))
		city["gold"] = int(starting_resources.get("gold", city.get("gold", 0)))
		city["production_bank"] = int(starting_resources.get("production", city.get("production_bank", 0)))
		var record := {
			"id": index,
			"name": KINGDOM_NAMES[index],
			"faction": kingdom_faction,
			"diplomacy_profile": DiplomacyCatalog.create_leader_profile(index, kingdom_faction, index % 4, _seed),
			"ruler": RULER_NAMES[index],
			"capital_name": CAPITAL_NAMES[index],
			"capital_cell": World.cell_to_array(capital),
			"army_cell": World.cell_to_array(army_cell),
			"army": starting_army,
			"cities": [city],
			"outposts": [],
			"hero": _make_hero_record(RULER_NAMES[index], "Правитель " + KINGDOM_NAMES[index]),
			"alive": true,
			"last_action": "Развивает столицу и собирает войска",
			"next_move_turn": 2 + (index % 3),
			"next_expansion_turn": 8 + (index % 4),
			"target_kingdom_id": (index + 1) % World.KINGDOM_COUNT,
			"military_doctrine": index % 4,
			"arcane_victory_progress": 0,
			"neutral_target_id": "",
			"war_target_kingdom_id": -99,
			"war_target_kind": "",
			"war_target_city_index": -1,
			"war_target_cell": [],
			"war_target_key": "",
			"war_target_lock_until_turn": 0,
			"war_movement_status": "idle",
			"war_stall_count": 0,
			"war_movement_reason": "",
			"war_last_move_turn": 0,
			"last_field_battle_turn": -1,
		}
		result.append(record)
	return result


static func _normalize_world_cell(value: Variant, fallback_cell: Vector2i) -> Vector2i:
	var cell := fallback_cell
	if value is Vector2i:
		cell = value
	elif value is Array and value.size() >= 2:
		var raw_q: Variant = value[0]
		var raw_r: Variant = value[1]
		var valid_q := raw_q is int
		var valid_r := raw_r is int
		if raw_q is float:
			var raw_q_float := float(raw_q)
			valid_q = is_finite(raw_q_float) and is_equal_approx(raw_q_float, roundf(raw_q_float))
		if raw_r is float:
			var raw_r_float := float(raw_r)
			valid_r = is_finite(raw_r_float) and is_equal_approx(raw_r_float, roundf(raw_r_float))
		if not valid_q or not valid_r:
			return fallback_cell
		cell = Vector2i(int(raw_q), int(raw_r))
	else:
		return fallback_cell
	return cell if World.is_inside_world(cell) else fallback_cell


static func _is_valid_settlement_cell(cell: Vector2i, world_seed: int, world_generation_version: int) -> bool:
	if not World.is_inside_world(cell):
		return false
	var terrain := World.terrain_at(cell, world_seed, world_generation_version)
	return terrain != "water" and terrain != "void"


static func normalize_kingdom(
		raw: Dictionary,
		fallback: Dictionary,
		world_seed: int = World.DEFAULT_SEED,
		world_generation_version: int = World.WORLD_GENERATION_VERSION,
		city_index_remap_out: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = fallback.duplicate(true)
	var index := int(fallback.get("id", 0))
	result["name"] = str(raw.get("name", result.get("name", KINGDOM_NAMES[index % KINGDOM_NAMES.size()])))
	result["faction"] = FactionCatalog.normalize_selection(raw.get("faction", result.get("faction", {})))
	result["ruler"] = str(raw.get("ruler", result.get("ruler", RULER_NAMES[index % RULER_NAMES.size()])))
	result["alive"] = bool(raw.get("alive", true))
	var invalid_cell := Vector2i(9999, 9999)
	var fallback_capital := _normalize_world_cell(fallback.get("capital_cell", []), invalid_cell)
	if not _is_valid_settlement_cell(fallback_capital, world_seed, world_generation_version):
		fallback_capital = invalid_cell
	var capital := _normalize_world_cell(raw.get("capital_cell", result.get("capital_cell", [])), fallback_capital)
	if not _is_valid_settlement_cell(capital, world_seed, world_generation_version):
		capital = fallback_capital
	var fallback_army_cell := _normalize_world_cell(fallback.get("army_cell", []), fallback_capital)
	if not _is_valid_settlement_cell(fallback_army_cell, world_seed, world_generation_version):
		fallback_army_cell = fallback_capital
	var army_cell := _normalize_world_cell(raw.get("army_cell", result.get("army_cell", [])), fallback_army_cell)
	if not _is_valid_settlement_cell(army_cell, world_seed, world_generation_version):
		army_cell = fallback_army_cell
	if World.is_inside_world(capital):
		result["capital_cell"] = World.cell_to_array(capital)
	if World.is_inside_world(army_cell):
		result["army_cell"] = World.cell_to_array(army_cell)

	var raw_army: Variant = raw.get("army", result.get("army", []))
	var army: Array[Dictionary] = []
	if raw_army is Array:
		for unit_value in raw_army:
			if not unit_value is Dictionary:
				continue
			var role := str(unit_value.get("role", UnitCatalog.ROLE_MELEE))
			if not UnitCatalog.is_valid_role(role):
				continue
			var maximum := UnitCatalog.get_max_health(role)
			var health := clampf(float(unit_value.get("health", maximum)), 0.0, maximum)
			var experience := clampi(int(unit_value.get("experience", 0)), 0, 999999)
			if health > 0.0 and army.size() < 24:
				army.append({"role": role, "health": health, "experience": experience})
	result["army"] = army

	var raw_cities: Variant = raw.get("cities", result.get("cities", []))
	var cities: Array[Dictionary] = []
	var occupied_city_cells: Dictionary = {}
	var city_index_remap: Dictionary = {}
	if raw_cities is Array:
		for source_city_index in range(raw_cities.size()):
			var city_value: Variant = raw_cities[source_city_index]
			if not city_value is Dictionary:
				continue
			var raw_city_cell: Variant = city_value.get("cell", [])
			if city_value.has("cell") and not (raw_city_cell is Vector2i or raw_city_cell is Array):
				continue
			var has_explicit_city_cell := raw_city_cell is Vector2i
			var cell := capital
			if raw_city_cell is Vector2i:
				cell = raw_city_cell
			elif raw_city_cell is Array:
				if raw_city_cell.is_empty():
					if raw_cities.size() > 1:
						continue
				elif raw_city_cell.size() >= 2:
					var raw_q: Variant = raw_city_cell[0]
					var raw_r: Variant = raw_city_cell[1]
					var valid_q := raw_q is int
					var valid_r := raw_r is int
					if raw_q is float:
						var raw_q_float := float(raw_q)
						valid_q = is_finite(raw_q_float) and is_equal_approx(raw_q_float, roundf(raw_q_float))
					if raw_r is float:
						var raw_r_float := float(raw_r)
						valid_r = is_finite(raw_r_float) and is_equal_approx(raw_r_float, roundf(raw_r_float))
					if not valid_q or not valid_r:
						continue
					cell = Vector2i(int(raw_q), int(raw_r))
					has_explicit_city_cell = true
				else:
					continue
			if not _is_valid_settlement_cell(cell, world_seed, world_generation_version) or cities.size() >= SettlementCatalog.MAX_AI_CITIES:
				continue
			var city_cell_key := "%d:%d" % [cell.x, cell.y]
			if occupied_city_cells.has(city_cell_key):
				continue
			occupied_city_cells[city_cell_key] = true
			var city_index := cities.size()
			var city_name := str(city_value.get("name", "Поселение %d" % (city_index + 1)))
			var city := _make_city_record(
				city_index,
				city_name,
				cell,
				clampi(int(city_value.get("population", 3)), 1, 20),
				maxi(0, int(city_value.get("food", 0))),
				maxi(0, int(city_value.get("gold", 0)))
			)
			city["production_bank"] = maxi(0, int(city_value.get("production_bank", 0)))
			var raw_buildings: Variant = city_value.get("buildings", [])
			if raw_buildings is Array:
				for building in raw_buildings:
					if BUILDING_COSTS.has(str(building)) and not city["buildings"].has(str(building)):
						city["buildings"].append(str(building))
			city["building_levels"] = CityDevelopment.normalize_building_levels(city["buildings"], city_value.get("building_levels", {}))
			var specialization := str(city_value.get("specialization", ""))
			city["specialization"] = specialization if CityDevelopment.is_valid_specialization(specialization) else ""
			city["province_improvements"] = CityDevelopment.normalize_province_improvements(city_value.get("province_improvements", []))
			var raw_queue: Variant = city_value.get("build_queue", [])
			if raw_queue is Array:
				for order in raw_queue:
					if not order is Dictionary or city["build_queue"].size() >= 8:
						continue
					var kind := str(order.get("kind", ""))
					var order_id := str(order.get("id", ""))
					if kind == "building" and BUILDING_COSTS.has(order_id):
						city["build_queue"].append(order.duplicate(true))
					elif kind == "recruit" and UnitCatalog.is_valid_role(order_id):
						city["build_queue"].append(order.duplicate(true))
					elif kind == "building_upgrade" and CityDevelopment.BUILDING_UPGRADES.has(order_id) and int(order.get("target_level", 0)) in [2, 3]:
						city["build_queue"].append(order.duplicate(true))
					elif kind == "province_improvement" and CityDevelopment.PROVINCE_IMPROVEMENTS.has(order_id) and order.get("cell", []) is Array and order.get("cell", []).size() >= 2:
						city["build_queue"].append(order.duplicate(true))
			city["last_event"] = str(city_value.get("last_event", ""))
			city["loyalty"] = clampi(int(city_value.get("loyalty", RandomEventCatalogScript.DEFAULT_CITY_LOYALTY)), RandomEventCatalogScript.MIN_CITY_LOYALTY, RandomEventCatalogScript.MAX_CITY_LOYALTY)
			city["event_growth_progress"] = clampf(float(city_value.get("event_growth_progress", 0.0)), -RandomEventCatalogScript.EVENT_GROWTH_PROGRESS_LIMIT, RandomEventCatalogScript.EVENT_GROWTH_PROGRESS_LIMIT)
			city["event_loyalty_progress"] = clampf(float(city_value.get("event_loyalty_progress", 0.0)), -RandomEventCatalogScript.EVENT_LOYALTY_PROGRESS_LIMIT, RandomEventCatalogScript.EVENT_LOYALTY_PROGRESS_LIMIT)
			var active_random_events_value: Variant = city_value.get("active_random_events", [])
			city["active_random_events"] = active_random_events_value.duplicate(true) if active_random_events_value is Array else []
			city["garrison"] = ConquestCatalog.normalize_garrison(city_value.get("garrison", city.get("garrison", [])))
			city["siege_state"] = CitySiegeCatalog.normalize_siege_state(city_value.get("siege_state", {}))
			if World.is_inside_world(capital):
				# The realm's saved capital coordinate is canonical. This also repairs duplicate or foreign capital flags in old saves.
				# Records without coordinates retain a first-city fallback for legacy saves; malformed coordinates are rejected above.
				city["is_capital"] = (cell == capital) if has_explicit_city_cell else (city_index == 0 and bool(city_value.get("is_capital", true)))
			else:
				city["is_capital"] = bool(city_value.get("is_capital", city_index == 0))
			cities.append(city)
			city_index_remap[source_city_index] = city_index
	for source_city_index in city_index_remap:
		city_index_remap_out[source_city_index] = city_index_remap[source_city_index]
	if cities.is_empty() and not (raw.get("cities", null) is Array):
		cities = result.get("cities", [])
		for fallback_city_index in range(cities.size()):
			city_index_remap_out[fallback_city_index] = fallback_city_index
	result["cities"] = cities
	var raw_outposts: Variant = raw.get("outposts", result.get("outposts", []))
	var outposts: Array[Dictionary] = []
	var occupied_outpost_cells: Dictionary = {}
	for city_value in cities:
		var city_cell := World.array_to_cell(city_value.get("cell", []))
		occupied_outpost_cells["%d:%d" % [city_cell.x, city_cell.y]] = true
	if raw_outposts is Array:
		for outpost_value in raw_outposts:
			if not outpost_value is Dictionary or outposts.size() + cities.size() >= SettlementCatalog.MAX_AI_SETTLEMENTS:
				continue
			var outpost_cell := World.array_to_cell(outpost_value.get("cell", []), Vector2i(9999, 9999))
			var outpost_key := "%d:%d" % [outpost_cell.x, outpost_cell.y]
			if not World.is_inside_world(outpost_cell) or occupied_outpost_cells.has(outpost_key):
				continue
			occupied_outpost_cells[outpost_key] = true
			var raw_improvements: Variant = outpost_value.get("province_improvements", [])
			var improvements: Array = raw_improvements if raw_improvements is Array else []
			outposts.append({
				"id": outposts.size(),
				"name": str(outpost_value.get("name", "Пограничная застава %d" % (outposts.size() + 1))),
				"cell": World.cell_to_array(outpost_cell),
				"food": maxi(0, int(outpost_value.get("food", 0))),
				"gold": maxi(0, int(outpost_value.get("gold", 0))),
				"production_bank": maxi(0, int(outpost_value.get("production_bank", 0))),
				"province_improvements": improvements.slice(0, SettlementCatalog.OUTPOST_MAX_PROVINCE_IMPROVEMENTS),
			})
	result["outposts"] = outposts
	var raw_hero: Variant = raw.get("hero", result.get("hero", {}))
	var normalized_hero := LiveWorldHeroProgressionCatalogScript.normalize_hero_record(
		raw_hero,
		result,
		index,
		clampi(int(raw.get("turn_number", 1)), 1, 100000000)
	)
	result["hero"] = _normalize_kingdom_hero_city_reference(
		normalized_hero, cities, army, city_index_remap
	)
	result["last_action"] = str(raw.get("last_action", result.get("last_action", "Развивает королевство")))
	result["next_move_turn"] = clampi(int(raw.get("next_move_turn", result.get("next_move_turn", 2))), 1, 100000000)
	result["random_event_army_speed_modifier"] = clampf(
		float(raw.get("random_event_army_speed_modifier", 0.0)),
		-RandomEventCatalogScript.MAX_ABS_ARMY_SPEED_MODIFIER,
		RandomEventCatalogScript.MAX_ABS_ARMY_SPEED_MODIFIER
	)
	result["next_expansion_turn"] = clampi(int(raw.get("next_expansion_turn", result.get("next_expansion_turn", 8))), 1, 100000000)
	var target_kingdom_value: Variant = raw.get("target_kingdom_id", result.get("target_kingdom_id", (index + 1) % World.KINGDOM_COUNT))
	var target_kingdom_id := -99
	if SaveDataValidatorScript.is_integer_number(target_kingdom_value):
		target_kingdom_id = int(target_kingdom_value)
	if target_kingdom_id == index or (target_kingdom_id != -99 and target_kingdom_id != DiplomacyCatalog.PLAYER_ID and (target_kingdom_id < 0 or target_kingdom_id >= World.KINGDOM_COUNT)):
		target_kingdom_id = -99
	result["target_kingdom_id"] = target_kingdom_id
	result["military_doctrine"] = clampi(int(raw.get("military_doctrine", index % 4)), 0, 3)
	result["diplomacy_profile"] = DiplomacyCatalog.normalize_leader_profile(
		raw.get("diplomacy_profile", {}),
		index,
		result["faction"],
		int(result["military_doctrine"]),
		world_seed
	)
	result["arcane_victory_progress"] = clampi(int(raw.get("arcane_victory_progress", result.get("arcane_victory_progress", 0))), 0, 120)
	result["neutral_target_id"] = str(raw.get("neutral_target_id", result.get("neutral_target_id", "")))
	var war_target_value: Variant = raw.get("war_target_kingdom_id", -99)
	var war_target_id := -99
	if SaveDataValidatorScript.is_integer_number(war_target_value):
		var candidate_war_target_id := int(war_target_value)
		if candidate_war_target_id == -99 or candidate_war_target_id == DiplomacyCatalog.PLAYER_ID or (candidate_war_target_id >= 0 and candidate_war_target_id < World.KINGDOM_COUNT and candidate_war_target_id != index):
			war_target_id = candidate_war_target_id
	result["war_target_kingdom_id"] = war_target_id
	var war_target_kind := str(raw.get("war_target_kind", ""))
	result["war_target_kind"] = war_target_kind if war_target_id != -99 and war_target_kind in ["army", "city", "player"] else ""
	var maximum_target_city_index := maxi(SettlementCatalog.MAX_AI_SETTLEMENTS, SettlementCatalog.MAX_PLAYER_SETTLEMENTS) - 1
	var raw_war_target_city_index: Variant = raw.get("war_target_city_index", -1)
	var war_target_city_index := -1
	if SaveDataValidatorScript.is_integer_number(raw_war_target_city_index):
		var candidate_city_index := int(raw_war_target_city_index)
		if candidate_city_index >= -1 and candidate_city_index <= maximum_target_city_index:
			war_target_city_index = candidate_city_index
	result["war_target_city_index"] = war_target_city_index
	var war_target_cell := World.array_to_cell(raw.get("war_target_cell", []), Vector2i(9999, 9999))
	result["war_target_cell"] = World.cell_to_array(war_target_cell) if World.is_inside_world(war_target_cell) else []
	result["war_target_key"] = str(raw.get("war_target_key", ""))
	result["war_target_lock_until_turn"] = clampi(int(raw.get("war_target_lock_until_turn", 0)), 0, 100000000)
	var movement_status := str(raw.get("war_movement_status", "idle"))
	result["war_movement_status"] = movement_status if movement_status in ["idle", "marching", "engaging", "blocked", "no_target"] else "idle"
	result["war_stall_count"] = clampi(int(raw.get("war_stall_count", 0)), 0, 999)
	result["war_movement_reason"] = str(raw.get("war_movement_reason", ""))
	result["war_last_move_turn"] = clampi(int(raw.get("war_last_move_turn", 0)), 0, 100000000)
	result["army_route_target_key"] = str(raw.get("army_route_target_key", ""))
	result["army_route_detour_active"] = bool(raw.get("army_route_detour_active", false))
	var army_route_path: Array[int] = []
	var army_route_path_value: Variant = raw.get("army_route_path", [])
	var route_path_is_valid := army_route_path_value is Array and bool(result["army_route_detour_active"]) and not str(result["army_route_target_key"]).is_empty()
	var previous_route_cell := Vector2i(9999, 9999)
	var seen_route_cell_ids: Dictionary = {}
	if route_path_is_valid:
		for route_cell_value in army_route_path_value:
			if army_route_path.size() >= 1 + 3 * World.WORLD_RADIUS * (World.WORLD_RADIUS + 1) or not SaveDataValidatorScript.is_integer_number(route_cell_value):
				route_path_is_valid = false
				break
			var route_cell_id := int(route_cell_value)
			if seen_route_cell_ids.has(route_cell_id):
				# A repeated cell makes a persisted route capable of walking an army
				# around the same loop for one movement step per turn.
				route_path_is_valid = false
				break
			var route_cell := World.decode_cell(route_cell_id)
			if not World.is_inside_world(route_cell):
				route_path_is_valid = false
				break
			if World.is_inside_world(previous_route_cell) and World.hex_distance(previous_route_cell, route_cell) != 1:
				route_path_is_valid = false
				break
			seen_route_cell_ids[route_cell_id] = true
			army_route_path.append(route_cell_id)
			previous_route_cell = route_cell
	var route_path_target := World.array_to_cell(raw.get("army_route_path_target_cell", []), Vector2i(9999, 9999))
	if not army_route_path.is_empty():
		var current_army_cell := World.array_to_cell(result.get("army_cell", []), Vector2i(9999, 9999))
		var first_route_cell := World.decode_cell(army_route_path[0])
		var route_endpoint := World.decode_cell(army_route_path[army_route_path.size() - 1])
		if (
			not World.is_inside_world(route_path_target)
			or not World.is_inside_world(current_army_cell)
			or World.hex_distance(current_army_cell, first_route_cell) != 1
			or World.hex_distance(route_endpoint, route_path_target) > 1
		):
			route_path_is_valid = false
		var saved_war_target_kind := str(result.get("war_target_kind", ""))
		if saved_war_target_kind in ["army", "city", "player"]:
			var saved_war_target_cell := World.array_to_cell(result.get("war_target_cell", []), Vector2i(9999, 9999))
			if not World.is_inside_world(saved_war_target_cell) or route_path_target != saved_war_target_cell:
				route_path_is_valid = false
	if not route_path_is_valid:
		army_route_path.clear()
		route_path_target = Vector2i(9999, 9999)
	result["army_route_path"] = army_route_path
	result["army_route_path_target_cell"] = World.cell_to_array(route_path_target) if World.is_inside_world(route_path_target) and not army_route_path.is_empty() else []
	var last_field_battle_turn_value: Variant = raw.get("last_field_battle_turn", -1)
	var last_field_battle_turn := -1
	if SaveDataValidatorScript.is_integer_number(last_field_battle_turn_value):
		last_field_battle_turn = clampi(int(last_field_battle_turn_value), -1, 100000000)
	result["last_field_battle_turn"] = last_field_battle_turn
	var pending_siege_value: Variant = raw.get("pending_player_siege", {})
	if pending_siege_value is Dictionary and not pending_siege_value.is_empty():
		var pending_city_index_value: Variant = pending_siege_value.get("city_index", -1)
		var pending_city_index := -1
		if SaveDataValidatorScript.is_integer_number(pending_city_index_value):
			var candidate_pending_city_index := int(pending_city_index_value)
			if candidate_pending_city_index >= 0 and candidate_pending_city_index < SettlementCatalog.MAX_PLAYER_SETTLEMENTS:
				pending_city_index = candidate_pending_city_index
		if pending_city_index >= 0:
			var pending_siege := {
				"city_index": pending_city_index,
				"turn": clampi(int(pending_siege_value.get("turn", 1)), 1, 100000000),
			}
			var pending_cell := World.array_to_cell(pending_siege_value.get("cell", []), Vector2i(9999, 9999))
			if World.is_inside_world(pending_cell):
				pending_siege["cell"] = World.cell_to_array(pending_cell)
			result["pending_player_siege"] = pending_siege
		else:
			result.erase("pending_player_siege")
	else:
		result.erase("pending_player_siege")
	return result


static func _normalize_kingdom_hero_city_reference(
		hero_value: Variant,
		cities: Array[Dictionary],
		army: Array[Dictionary],
		city_index_remap: Dictionary
) -> Dictionary:
	var hero: Dictionary = hero_value.duplicate(true) if hero_value is Dictionary else {}
	var progression_value: Variant = hero.get("live_world_progression", {})
	if not progression_value is Dictionary:
		return hero
	var progression: Dictionary = progression_value.duplicate(true)
	if str(progression.get("status", "active")) != "active" or str(progression.get("location_type", "army")) != "city":
		return hero
	var location_id_text := str(progression.get("location_id", "-1")).strip_edges()
	var saved_city_index := int(location_id_text) if location_id_text.is_valid_int() else -1
	if city_index_remap.has(saved_city_index):
		var normalized_city_index := int(city_index_remap[saved_city_index])
		if normalized_city_index >= 0 and normalized_city_index < cities.size():
			var city: Dictionary = cities[normalized_city_index]
			progression["location_id"] = str(normalized_city_index)
			progression["location_name"] = str(city.get("name", "Поселение"))
			hero["live_world_progression"] = progression
			return hero
	# The referenced city was filtered out. Do not leave a stale index that can
	# silently point at another city after the array has been compacted.
	if not army.is_empty():
		progression["location_type"] = "army"
		progression["location_id"] = "field_army"
		progression["location_name"] = "Полевой армии"
	elif not cities.is_empty():
		var fallback_city: Dictionary = cities[0]
		progression["location_id"] = "0"
		progression["location_name"] = str(fallback_city.get("name", "Поселение"))
	else:
		progression["location_type"] = "city"
		progression["location_id"] = "-1"
		progression["location_name"] = "Без постоянного гарнизона"
	hero["live_world_progression"] = progression
	return hero


static func clear_eliminated_kingdom_orders(kingdom: Dictionary) -> void:
	# A dead realm must not retain commands that refer to surviving realms or
	# neutral objectives. Keep the final action text for history, but detach all
	# autonomous movement and siege state from the eliminated record.
	_clear_loaded_war_target(kingdom)
	kingdom["target_kingdom_id"] = -99
	kingdom["neutral_target_id"] = ""


static func _clear_loaded_war_target(kingdom: Dictionary) -> void:
	var previous_target_id := int(kingdom.get("war_target_kingdom_id", -99))
	kingdom["war_target_kingdom_id"] = -99
	kingdom["war_target_kind"] = ""
	kingdom["war_target_city_index"] = -1
	kingdom["war_target_cell"] = []
	kingdom["war_target_key"] = ""
	kingdom["war_target_lock_until_turn"] = 0
	kingdom["war_movement_status"] = "idle"
	kingdom["war_stall_count"] = 0
	kingdom["war_movement_reason"] = ""
	kingdom["war_last_move_turn"] = 0
	kingdom["army_route_target_key"] = ""
	kingdom["army_route_detour_active"] = false
	kingdom["army_route_path"] = []
	kingdom["army_route_path_target_cell"] = []
	kingdom["siege_retry_target_key"] = ""
	kingdom["siege_retry_after_turn"] = 0
	kingdom.erase("pending_player_siege")
	if int(kingdom.get("target_kingdom_id", -999)) == previous_target_id:
		kingdom["target_kingdom_id"] = -99


static func clear_war_order_for_pair(
		kingdoms: Array[Dictionary],
		attacker_id: int,
		target_kingdom_id: int
) -> void:
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		if int(kingdom.get("id", kingdom_index)) != attacker_id:
			continue
		if int(kingdom.get("war_target_kingdom_id", -99)) == target_kingdom_id:
			_clear_loaded_war_target(kingdom)
		elif int(kingdom.get("target_kingdom_id", -99)) == target_kingdom_id:
			kingdom["target_kingdom_id"] = -99
		else:
			continue
		kingdoms[kingdom_index] = kingdom


static func clear_war_orders_targeting_kingdom(
		kingdoms: Array[Dictionary],
		target_kingdom_id: int,
		target_kind_filter: String = ""
) -> void:
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var war_target_matches := int(kingdom.get("war_target_kingdom_id", -99)) == target_kingdom_id
		var strategic_target_matches := int(kingdom.get("target_kingdom_id", -99)) == target_kingdom_id
		if not target_kind_filter.is_empty():
			if not war_target_matches or str(kingdom.get("war_target_kind", "")) != target_kind_filter:
				continue
			_clear_loaded_war_target(kingdom)
		elif war_target_matches:
			_clear_loaded_war_target(kingdom)
		elif strategic_target_matches:
			# A stale strategic pointer can survive independently of the detailed
			# war order. Clear only that pointer; preserve any unrelated active order.
			kingdom["target_kingdom_id"] = -99
		else:
			continue
		kingdoms[kingdom_index] = kingdom


static func remap_hero_city_assignment_after_city_removal(kingdom: Dictionary, removed_city_index: int) -> void:
	if removed_city_index < 0:
		return
	var hero_value: Variant = kingdom.get("hero", {})
	if not hero_value is Dictionary:
		return
	var hero: Dictionary = hero_value.duplicate(true)
	var progression_value: Variant = hero.get("live_world_progression", {})
	if not progression_value is Dictionary:
		return
	var progression: Dictionary = progression_value.duplicate(true)
	if str(progression.get("status", "active")) != "active" or str(progression.get("location_type", "army")) != "city":
		return
	var location_id_text := str(progression.get("location_id", "-1")).strip_edges()
	if not location_id_text.is_valid_int():
		return
	var assigned_city_index := int(location_id_text)
	if assigned_city_index < removed_city_index or assigned_city_index < 0:
		return
	var cities_value: Variant = kingdom.get("cities", [])
	var cities: Array = cities_value if cities_value is Array else []
	if assigned_city_index > removed_city_index:
		var remapped_city_index := assigned_city_index - 1
		if remapped_city_index >= 0 and remapped_city_index < cities.size() and cities[remapped_city_index] is Dictionary:
			progression["location_id"] = str(remapped_city_index)
			progression["location_name"] = str(cities[remapped_city_index].get("name", "Поселение"))
		else:
			assigned_city_index = removed_city_index
	if assigned_city_index == removed_city_index:
		var army_value: Variant = kingdom.get("army", [])
		if army_value is Array and not army_value.is_empty():
			progression["location_type"] = "army"
			progression["location_id"] = "field_army"
			progression["location_name"] = "Полевой армии"
		elif not cities.is_empty() and cities[0] is Dictionary:
			progression["location_type"] = "city"
			progression["location_id"] = "0"
			progression["location_name"] = str(cities[0].get("name", "Поселение"))
		else:
			progression["location_type"] = "city"
			progression["location_id"] = "-1"
			progression["location_name"] = "Без постоянного гарнизона"
	hero["live_world_progression"] = progression
	kingdom["hero"] = hero


static func remap_war_city_orders_after_city_removal(
		kingdoms: Array[Dictionary],
		defender_id: int,
		removed_city_index: int,
		removed_city_cell: Vector2i
) -> void:
	if defender_id >= 0 and defender_id < kingdoms.size():
		var defender: Dictionary = kingdoms[defender_id]
		remap_hero_city_assignment_after_city_removal(defender, removed_city_index)
		kingdoms[defender_id] = defender
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		if int(kingdom.get("war_target_kingdom_id", -99)) == defender_id and str(kingdom.get("war_target_kind", "")) == "city":
			var target_city_index := int(kingdom.get("war_target_city_index", -1))
			var target_cell := World.array_to_cell(kingdom.get("war_target_cell", []), Vector2i(9999, 9999))
			if target_city_index == removed_city_index or target_cell == removed_city_cell:
				_clear_loaded_war_target(kingdom)
			elif target_city_index > removed_city_index:
				var remapped_city_index := target_city_index - 1
				var remapped_target_key := "%d:city:%d" % [defender_id, remapped_city_index]
				kingdom["war_target_city_index"] = remapped_city_index
				kingdom["war_target_key"] = remapped_target_key
				kingdom["army_route_target_key"] = remapped_target_key
				kingdom["army_route_detour_active"] = false
				kingdom["army_route_path"] = []
				kingdom["army_route_path_target_cell"] = []
				kingdom["war_stall_count"] = 0
				kingdom["war_movement_reason"] = ""
		# A relieved/repelled siege keeps a short retry cooldown keyed by
		# defender city index. City removal compacts that defender's array, so
		# keep the cooldown attached to the same settlement rather than leaving
		# it on a stale index (or transferring it to a different city).
		var retry_key_parts := str(kingdom.get("siege_retry_target_key", "")).split(":", false)
		if retry_key_parts.size() == 2 and retry_key_parts[0].is_valid_int() and retry_key_parts[1].is_valid_int():
			var retry_defender_id := int(retry_key_parts[0])
			var retry_city_index := int(retry_key_parts[1])
			if retry_defender_id == defender_id:
				if retry_city_index == removed_city_index:
					kingdom["siege_retry_target_key"] = ""
					kingdom["siege_retry_after_turn"] = 0
				elif retry_city_index > removed_city_index:
					kingdom["siege_retry_target_key"] = "%d:%d" % [defender_id, retry_city_index - 1]
		if defender_id == DiplomacyCatalog.PLAYER_ID:
			var pending_siege_value: Variant = kingdom.get("pending_player_siege", {})
			if pending_siege_value is Dictionary and not pending_siege_value.is_empty():
				var pending_index_value: Variant = pending_siege_value.get("city_index", -1)
				if SaveDataValidatorScript.is_integer_number(pending_index_value):
					var pending_index := int(pending_index_value)
					var pending_cell := World.array_to_cell(pending_siege_value.get("cell", []), Vector2i(9999, 9999))
					if pending_index == removed_city_index or pending_cell == removed_city_cell:
						kingdom.erase("pending_player_siege")
					elif pending_index > removed_city_index:
						var pending_siege: Dictionary = pending_siege_value.duplicate(true)
						pending_siege["city_index"] = pending_index - 1
						kingdom["pending_player_siege"] = pending_siege
		kingdoms[kingdom_index] = kingdom


static func _normalize_loaded_city_siege_state(
		city: Dictionary,
		defender_id: int,
		kingdoms: Array[Dictionary],
		diplomacy_relations: Dictionary,
		player_army_cell: Vector2i,
		player_armies: Array[Dictionary] = []
) -> void:
	var raw_state_value: Variant = city.get("siege_state", {})
	if not raw_state_value is Dictionary or raw_state_value.is_empty():
		city["siege_state"] = {}
		return
	var raw_state: Dictionary = raw_state_value
	var raw_attacker_id: Variant = raw_state.get("attacker_id", -1)
	if not SaveDataValidatorScript.is_integer_number(raw_attacker_id):
		city["siege_state"] = {}
		return
	var state := CitySiegeCatalog.normalize_siege_state(raw_state)
	if state.is_empty():
		city["siege_state"] = {}
		return
	var attacker_id := int(state.get("attacker_id", -99))
	if attacker_id == DiplomacyCatalog.PLAYER_ID:
		if defender_id == DiplomacyCatalog.PLAYER_ID or defender_id < 0 or defender_id >= kingdoms.size() or not bool(kingdoms[defender_id].get("alive", true)):
			city["siege_state"] = {}
			return
		var player_relation := DiplomacyCatalog.get_record(diplomacy_relations, defender_id, DiplomacyCatalog.PLAYER_ID)
		var player_siege_city_cell := World.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
		var resolved_player_army_cell := player_army_cell
		var player_siege_force_valid := true
		var requested_player_army_id := str(state.get("attacker_army_id", "")).strip_edges()
		if not requested_player_army_id.is_empty():
			# Multi-army saves identify the exact force maintaining a siege. The
			# currently selected army can be elsewhere; do not erase a valid siege
			# just because player_cell mirrors a different army.
			player_siege_force_valid = false
			for player_army_value in player_armies:
				if str(player_army_value.get("id", "")).strip_edges() != requested_player_army_id:
					continue
				var units_value: Variant = player_army_value.get("units", [])
				if not units_value is Array or CitySiegeCatalog.get_force_strength(units_value) <= 0.0:
					break
				resolved_player_army_cell = World.array_to_cell(player_army_value.get("cell", []), Vector2i(9999, 9999))
				player_siege_force_valid = true
				break
		if (
			str(player_relation.get("treaty", "peace")) != "war"
				or not player_siege_force_valid
				or not World.is_inside_world(resolved_player_army_cell)
				or not World.is_inside_world(player_siege_city_cell)
				or World.hex_distance(resolved_player_army_cell, player_siege_city_cell) > 1
		):
			city["siege_state"] = {}
			return
	else:
		if attacker_id < 0 or attacker_id >= kingdoms.size() or attacker_id == defender_id:
			city["siege_state"] = {}
			return
		var attacker: Dictionary = kingdoms[attacker_id]
		var attacker_army_value: Variant = attacker.get("army", [])
		var attacker_cell := World.array_to_cell(attacker.get("army_cell", []), Vector2i(9999, 9999))
		var city_cell := World.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
		var relation := DiplomacyCatalog.get_record(diplomacy_relations, defender_id, attacker_id)
		if (
			not bool(attacker.get("alive", true))
			or not attacker_army_value is Array
			or attacker_army_value.is_empty()
			or not World.is_inside_world(attacker_cell)
			or not World.is_inside_world(city_cell)
			or World.hex_distance(attacker_cell, city_cell) > 1
			or str(relation.get("treaty", "peace")) != "war"
		):
			city["siege_state"] = {}
			return
	city["siege_state"] = state


static func normalize_loaded_kingdom_references(
		kingdoms: Array[Dictionary],
		player_army_cell: Vector2i,
		player_cities: Array[Dictionary],
		player_city_index_map: Dictionary,
		kingdom_city_index_remaps: Array[Dictionary],
		diplomacy_relations: Dictionary,
		player_armies: Array[Dictionary] = [],
		turn_number: int = 1
) -> void:
	# Kingdom IDs remain their canonical array indexes. City indexes, however,
	# can shift when malformed saved city records are filtered during loading.
	for source_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[source_index]
		var kingdom_id := int(kingdom.get("id", source_index))
		var strategic_target_value: Variant = kingdom.get("target_kingdom_id", -99)
		var strategic_target_id := -99
		if SaveDataValidatorScript.is_integer_number(strategic_target_value):
			strategic_target_id = int(strategic_target_value)
		if strategic_target_id == DiplomacyCatalog.PLAYER_ID:
			pass
		elif strategic_target_id < 0 or strategic_target_id >= kingdoms.size() or strategic_target_id == kingdom_id or not bool(kingdoms[strategic_target_id].get("alive", true)):
			strategic_target_id = -99
		kingdom["target_kingdom_id"] = strategic_target_id

		if not bool(kingdom.get("alive", true)):
			# An eliminated realm owns no active settlements or forces. Older or
			# partially corrupted saves can retain stale arrays even when alive=false;
			# discard those entities before maps, economy and autonomous simulation
			# rebuild their ownership state from the normalized campaign records.
			kingdom["cities"] = []
			kingdom["army"] = []
			kingdom["outposts"] = []
			kingdom["arcane_victory_progress"] = 0
			clear_eliminated_kingdom_orders(kingdom)
			# Older saves can contain a dead realm while its diplomatic records still
			# advertise wars, treaties, claims or coalition membership. Reapply the
			# same elimination normalization used by live conquest before AI resumes.
			DiplomacyCatalog.eliminate_kingdom(
				diplomacy_relations, source_index, kingdoms.size(), maxi(1, turn_number)
			)
			kingdoms[source_index] = kingdom
			continue

		var war_target_value: Variant = kingdom.get("war_target_kingdom_id", -99)
		var war_target_id := -99
		if SaveDataValidatorScript.is_integer_number(war_target_value):
			war_target_id = int(war_target_value)
		var target_kind := str(kingdom.get("war_target_kind", ""))
		var saved_city_index := int(kingdom.get("war_target_city_index", -1))
		var normalized_city_index := -1
		var target_cell := Vector2i(9999, 9999)
		var target_valid := false

		if war_target_id == DiplomacyCatalog.PLAYER_ID:
			var relation_to_player := DiplomacyCatalog.get_record(diplomacy_relations, kingdom_id, DiplomacyCatalog.PLAYER_ID)
			if str(relation_to_player.get("treaty", "peace")) == "war":
				if target_kind == "player" and World.is_inside_world(player_army_cell):
					target_cell = player_army_cell
					target_valid = true
				elif target_kind == "city" and player_city_index_map.has(saved_city_index):
					normalized_city_index = int(player_city_index_map[saved_city_index])
					if normalized_city_index >= 0 and normalized_city_index < player_cities.size():
						var player_city: Dictionary = player_cities[normalized_city_index]
						target_cell = World.array_to_cell(player_city.get("cell", []), Vector2i(9999, 9999))
						target_valid = World.is_inside_world(target_cell)
		elif war_target_id >= 0 and war_target_id < kingdoms.size() and war_target_id != kingdom_id:
			var defender: Dictionary = kingdoms[war_target_id]
			var relation_to_defender := DiplomacyCatalog.get_record(diplomacy_relations, kingdom_id, war_target_id)
			if bool(defender.get("alive", true)) and str(relation_to_defender.get("treaty", "peace")) == "war":
				if target_kind == "army":
					var target_army_value: Variant = defender.get("army", [])
					target_cell = World.array_to_cell(defender.get("army_cell", []), Vector2i(9999, 9999))
					target_valid = target_army_value is Array and not target_army_value.is_empty() and World.is_inside_world(target_cell)
				elif target_kind == "city" and war_target_id < kingdom_city_index_remaps.size():
					var target_city_remap: Dictionary = kingdom_city_index_remaps[war_target_id]
					if target_city_remap.has(saved_city_index):
						normalized_city_index = int(target_city_remap[saved_city_index])
						var defender_cities_value: Variant = defender.get("cities", [])
						if defender_cities_value is Array and normalized_city_index >= 0 and normalized_city_index < defender_cities_value.size() and defender_cities_value[normalized_city_index] is Dictionary:
							var defender_city: Dictionary = defender_cities_value[normalized_city_index]
							target_cell = World.array_to_cell(defender_city.get("cell", []), Vector2i(9999, 9999))
							target_valid = World.is_inside_world(target_cell)

		if target_valid and target_kind == "city":
			var previous_city_cell := World.array_to_cell(kingdom.get("war_target_cell", []), Vector2i(9999, 9999))
			if World.is_inside_world(previous_city_cell) and previous_city_cell != target_cell:
				target_valid = false

		if not target_valid:
			_clear_loaded_war_target(kingdom)
		else:
			var target_city_index := normalized_city_index if target_kind == "city" else -1
			var target_key := "%d:%s:%d" % [war_target_id, target_kind, target_city_index]
			var previous_target_key := str(kingdom.get("war_target_key", ""))
			if previous_target_key != target_key:
				kingdom["war_target_lock_until_turn"] = 0
				kingdom["army_route_detour_active"] = false
				kingdom["army_route_path"] = []
				kingdom["army_route_path_target_cell"] = []
			kingdom["army_route_target_key"] = target_key
			var cached_route_value: Variant = kingdom.get("army_route_path", [])
			if cached_route_value is Array and not cached_route_value.is_empty():
				var cached_route_target := World.array_to_cell(kingdom.get("army_route_path_target_cell", []), Vector2i(9999, 9999))
				if cached_route_target != target_cell:
					# Army targets can move between saves. Keep pathfinding mode active,
					# but discard a route whose endpoint belongs to the old target position.
					kingdom["army_route_path"] = []
					kingdom["army_route_path_target_cell"] = []
			kingdom["war_stall_count"] = 0
			kingdom["war_movement_reason"] = ""
			kingdom["war_target_key"] = target_key
			kingdom["war_target_city_index"] = target_city_index
			kingdom["war_target_cell"] = World.cell_to_array(target_cell)
			kingdom["target_kingdom_id"] = war_target_id

		var pending_siege_value: Variant = kingdom.get("pending_player_siege", {})
		if pending_siege_value is Dictionary and not pending_siege_value.is_empty():
			var pending_valid := false
			var pending_city_index_value: Variant = pending_siege_value.get("city_index", -1)
			if target_valid and war_target_id == DiplomacyCatalog.PLAYER_ID and target_kind == "city" and SaveDataValidatorScript.is_integer_number(pending_city_index_value):
				var source_pending_city_index := int(pending_city_index_value)
				if player_city_index_map.has(source_pending_city_index):
					var remapped_pending_city_index := int(player_city_index_map[source_pending_city_index])
					var pending_cell := World.array_to_cell(pending_siege_value.get("cell", []), Vector2i(9999, 9999))
					if remapped_pending_city_index == normalized_city_index and World.is_inside_world(pending_cell) and pending_cell == target_cell:
						var pending_siege: Dictionary = pending_siege_value.duplicate(true)
						pending_siege["city_index"] = remapped_pending_city_index
						pending_siege["cell"] = World.cell_to_array(target_cell)
						kingdom["pending_player_siege"] = pending_siege
						pending_valid = true
			if not pending_valid:
				kingdom.erase("pending_player_siege")
		kingdoms[source_index] = kingdom

	# Siege records also carry a kingdom reference. Discard only states whose
	# attacker is no longer a living opponent at the recorded siege cell.
	for player_city_index in range(player_cities.size()):
		var player_city: Dictionary = player_cities[player_city_index]
		_normalize_loaded_city_siege_state(player_city, DiplomacyCatalog.PLAYER_ID, kingdoms, diplomacy_relations, player_army_cell, player_armies)
		player_cities[player_city_index] = player_city
	for defender_index in range(kingdoms.size()):
		var defender_kingdom: Dictionary = kingdoms[defender_index]
		var defender_cities_value: Variant = defender_kingdom.get("cities", [])
		if not defender_cities_value is Array:
			continue
		var defender_cities: Array = defender_cities_value
		if not bool(defender_kingdom.get("alive", true)):
			for eliminated_city_index in range(defender_cities.size()):
				if defender_cities[eliminated_city_index] is Dictionary:
					var eliminated_city: Dictionary = defender_cities[eliminated_city_index]
					eliminated_city["siege_state"] = {}
					defender_cities[eliminated_city_index] = eliminated_city
			defender_kingdom["cities"] = defender_cities
			kingdoms[defender_index] = defender_kingdom
			continue
		for city_index in range(defender_cities.size()):
			if not defender_cities[city_index] is Dictionary:
				continue
			var defender_city: Dictionary = defender_cities[city_index]
			_normalize_loaded_city_siege_state(defender_city, defender_index, kingdoms, diplomacy_relations, player_army_cell, player_armies)
			defender_cities[city_index] = defender_city
		defender_kingdom["cities"] = defender_cities
		kingdoms[defender_index] = defender_kingdom


static func _is_city_capture_action(action: String) -> bool:
	var normalized := action.to_lower()
	return normalized.contains("захват") and normalized.contains("город")


static func process_turns(
		kingdoms: Array[Dictionary],
		turn_number: int,
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		world_seed: int,
		world_generation_version: int = World.WORLD_GENERATION_VERSION,
		neutral_location_cells: Array[Vector2i] = [],
		diplomacy_relations: Dictionary = {},
		neutral_locations: Array[Dictionary] = [],
		player_outpost_cells: Array[Vector2i] = [],
		player_cities: Array[Dictionary] = [],
		player_city_defense_mode: String = "auto",
		difficulty_id: String = CampaignSetupCatalog.DEFAULT_DIFFICULTY_ID,
		battle_reports: Array[Dictionary] = []
) -> Array[String]:
	var events: Array[String] = []
	var siege_feed_entries: int = 0
	var ai_income_multiplier: float = CampaignSetupCatalog.get_ai_income_multiplier(difficulty_id)
	var ai_upkeep_multiplier: float = CampaignSetupCatalog.get_ai_upkeep_multiplier(difficulty_id)
	for index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[index]
		if not bool(kingdom.get("alive", true)):
			continue
		var action_parts: Array[String] = []
		var cities: Array = kingdom.get("cities", [])
		var outposts: Array = kingdom.get("outposts", [])
		var army: Array = kingdom.get("army", [])
		# A realm without cities has lost its last seat of power. Eliminate it
		# immediately so its wars, vassal ties, claims and coalitions cannot linger.
		if cities.is_empty():
			kingdom["alive"] = false
			kingdom["army"] = []
			kingdom["outposts"] = []
			kingdom["arcane_victory_progress"] = 0
			kingdom["last_action"] = "Королевство уничтожено"
			clear_eliminated_kingdom_orders(kingdom)
			kingdoms[index] = kingdom
			DiplomacyCatalog.eliminate_kingdom(diplomacy_relations, index, kingdoms.size(), turn_number)
			clear_war_orders_targeting_kingdom(kingdoms, index)
			continue
		_apply_ai_mine_income(kingdom, neutral_locations)
		var kingdom_treasury_gold := 0
		for treasury_city_value in cities:
			if treasury_city_value is Dictionary:
				kingdom_treasury_gold += maxi(0, int(treasury_city_value.get("gold", 0)))
		for treasury_outpost_value in outposts:
			if treasury_outpost_value is Dictionary:
				kingdom_treasury_gold += maxi(0, int(treasury_outpost_value.get("gold", 0)))
		for outpost_index in range(outposts.size()):
			var outpost: Dictionary = outposts[outpost_index]
			var outpost_improvements_value: Variant = outpost.get("province_improvements", [])
			var outpost_improvements: Array = outpost_improvements_value if outpost_improvements_value is Array else []
			var outpost_income := SettlementCatalog.get_outpost_income(outpost_improvements)
			outpost["food"] = maxi(0, int(outpost.get("food", 0))) + floori(float(outpost_income.get("food", 0)) * ai_income_multiplier)
			var requested_outpost_gold := floori(float(outpost_income.get("gold", 0)) * ai_income_multiplier)
			var applied_outpost_gold := CityDevelopment.get_ai_kingdom_treasury_income(kingdom_treasury_gold, requested_outpost_gold)
			outpost["gold"] = maxi(0, int(outpost.get("gold", 0))) + applied_outpost_gold
			kingdom_treasury_gold += applied_outpost_gold
			outpost["production_bank"] = maxi(0, int(outpost.get("production_bank", 0))) + floori(float(outpost_income.get("production", 0)) * ai_income_multiplier)
			var outpost_upkeep := SettlementCatalog.OUTPOST_UPKEEP_PER_TURN
			var upkeep_payment := mini(outpost_upkeep, int(outpost.get("gold", 0)))
			outpost["gold"] = int(outpost.get("gold", 0)) - upkeep_payment
			kingdom_treasury_gold = maxi(0, kingdom_treasury_gold - upkeep_payment)
			if upkeep_payment < outpost_upkeep and not cities.is_empty():
				var sponsor: Dictionary = cities[0]
				var sponsor_gold := maxi(0, int(sponsor.get("gold", 0)))
				var sponsor_payment := mini(sponsor_gold, outpost_upkeep - upkeep_payment)
				sponsor["gold"] = sponsor_gold - sponsor_payment
				kingdom_treasury_gold = maxi(0, kingdom_treasury_gold - sponsor_payment)
				cities[0] = sponsor
			outposts[outpost_index] = outpost
		var faction_value: Variant = kingdom.get("faction", {})
		var kingdom_faction: Dictionary = faction_value if faction_value is Dictionary else {}
		for city_index in range(cities.size()):
			var city: Dictionary = cities[city_index]
			var buildings: Array = city.get("buildings", [])
			var base_income := CityDevelopment.get_city_income(buildings, city.get("building_levels", {}), city.get("province_improvements", []), str(city.get("specialization", "")))
			var income := FactionCatalog.apply_income_modifiers(base_income, buildings, kingdom_faction)
			var siege_state_value: Variant = city.get("siege_state", {})
			var city_is_besieged: bool = siege_state_value is Dictionary and not siege_state_value.is_empty()
			var siege_food_multiplier := CitySiegeCatalog.SIEGE_FOOD_INCOME_MULTIPLIER if city_is_besieged else 1.0
			var siege_gold_multiplier := CitySiegeCatalog.SIEGE_GOLD_INCOME_MULTIPLIER if city_is_besieged else 1.0
			var siege_production_multiplier := CitySiegeCatalog.SIEGE_PRODUCTION_INCOME_MULTIPLIER if city_is_besieged else 1.0
			city["food"] = int(city.get("food", 0)) + floori(float(income.get("food", 2)) * ai_income_multiplier * siege_food_multiplier)
			var requested_city_gold := floori(float(income.get("gold", 4)) * ai_income_multiplier * siege_gold_multiplier)
			var requested_hero_gold_bonus := 0
			city["production_bank"] = int(city.get("production_bank", 0)) + floori(float(income.get("production", 4)) * ai_income_multiplier * siege_production_multiplier)
			# Live World hero income is an additional modifier layered on top of
			# the existing economy calculation. The base formula above is unchanged.
			var city_hero_value: Variant = kingdom.get("hero", {})
			if city_hero_value is Dictionary:
				var hero_income_bonus := LiveWorldHeroProgressionCatalogScript.apply_economic_income_bonus(
					city_hero_value,
					city_index,
					float(income.get("gold", 4)) * ai_income_multiplier * siege_gold_multiplier,
					float(income.get("production", 4)) * ai_income_multiplier * siege_production_multiplier
				)
				kingdom["hero"] = hero_income_bonus.get("hero", city_hero_value)
				requested_hero_gold_bonus = int(hero_income_bonus.get("gold_bonus", 0))
				city["production_bank"] = int(city.get("production_bank", 0)) + int(hero_income_bonus.get("production_bonus", 0))
			var requested_total_city_gold := maxi(0, requested_city_gold + requested_hero_gold_bonus)
			var applied_city_gold := CityDevelopment.get_ai_kingdom_treasury_income(kingdom_treasury_gold, requested_total_city_gold)
			city["gold"] = int(city.get("gold", 0)) + applied_city_gold
			kingdom_treasury_gold += applied_city_gold
			if city_is_besieged:
				city["food"] = maxi(0, int(city.get("food", 0)) - CitySiegeCatalog.SIEGE_FOOD_COST_PER_TURN)
			if not city_is_besieged and int(city.get("population", 1)) < 20 and int(city["food"]) >= 12:
				city["food"] = int(city["food"]) - 12
				city["population"] = int(city.get("population", 1)) + 1
			if CityDevelopment.get_city_level(int(city.get("population", 1))) >= 2 and str(city.get("specialization", "")).is_empty():
				var choices := ["agriculture", "commerce", "industry", "military"]
				city["specialization"] = choices[posmod(int(kingdom.get("id", index)) + city_index + int(kingdom.get("military_doctrine", 0)), choices.size())]
			var queue: Array = city.get("build_queue", [])
			if not queue.is_empty():
				var order: Dictionary = queue[0]
				var required := maxi(1, int(order.get("production_cost", 1)))
				if int(city["production_bank"]) >= required:
					city["production_bank"] = int(city["production_bank"]) - required
					queue.pop_front()
					var order_id := str(order.get("id", ""))
					var order_kind := str(order.get("kind", ""))
					if order_kind == "building" and BUILDING_COSTS.has(order_id):
						if not buildings.has(order_id):
							buildings.append(order_id)
							var levels: Dictionary = city.get("building_levels", {})
							levels[order_id] = 1
							city["building_levels"] = levels
							action_parts.append("%s построили %s" % [str(city.get("name", "Город")), str(BUILDING_COSTS[order_id]["name"])])
					elif order_kind == "building_upgrade" and CityDevelopment.BUILDING_UPGRADES.has(order_id):
						var upgrade_levels: Dictionary = city.get("building_levels", {})
						var target_level := clampi(int(order.get("target_level", 1)), 2, 3)
						if buildings.has(order_id) and target_level == int(upgrade_levels.get(order_id, 1)) + 1 and CityDevelopment.get_city_level(int(city.get("population", 1))) >= target_level:
							upgrade_levels[order_id] = target_level
							city["building_levels"] = upgrade_levels
							action_parts.append("%s улучшили до уровня %d" % [str(BUILDING_COSTS.get(order_id, {}).get("name", order_id)), target_level])
					elif order_kind == "province_improvement" and CityDevelopment.PROVINCE_IMPROVEMENTS.has(order_id):
						var raw_cell: Variant = order.get("cell", [])
						if raw_cell is Array and raw_cell.size() >= 2:
							var xy: Vector2i = World.array_to_cell(raw_cell)
							var center: Vector2i = World.array_to_cell(city.get("cell", []))
							var improvements: Array = city.get("province_improvements", [])
							var item := CityDevelopment.get_improvement_data(order_id)
							var terrain := World.terrain_at(xy, world_seed, world_generation_version)
							var valid_terrain: Array = item.get("terrain", [])
							var faction_effects := FactionCatalog.get_effects(kingdom_faction)
							var province_slots := mini(6, CityDevelopment.get_province_slots(CityDevelopment.get_city_level(int(city.get("population", 1)))) + int(faction_effects.get("province_slot_bonus", 0)))
							if World.is_inside_world(xy) and World.hex_distance(xy, center) == 1 and improvements.size() < province_slots and valid_terrain.has(terrain):
								var duplicate_cell := false
								for existing in improvements:
									if World.array_to_cell(existing.get("cell", [])) == xy:
										duplicate_cell = true
								if not duplicate_cell:
									improvements.append({"id": order_id, "cell": [xy.x, xy.y]})
									city["province_improvements"] = improvements
					elif order_kind == "recruit" and UnitCatalog.is_valid_role(order_id) and army.size() < 24:
						army.append({"role": order_id, "health": UnitCatalog.get_max_health(order_id), "experience": 0})
						action_parts.append("%s нанял: %s" % [str(city.get("name", "Город")), str(UnitCatalog.get_data(order_id).get("name", "отряд"))])
			city["buildings"] = buildings
			city["build_queue"] = queue
			cities[city_index] = city

		kingdom["cities"] = cities
		kingdom["outposts"] = outposts
		kingdom["army"] = army
		var strategic_plan := StrategicAI.evaluate_kingdom(kingdom, kingdoms, diplomacy_relations, turn_number, player_cell, player_city_cells)
		# Resolve a due settlement foundation before purchasing upgrades or recruits.
		# Otherwise _queue_next_order could spend the very gold the planner reserved
		# for a city, making expansion permanently unreachable in a stable economy.
		var next_expansion := int(kingdom.get("next_expansion_turn", 8))
		if turn_number >= next_expansion and bool(strategic_plan.get("expansion_allowed", false)):
			var expansion := _try_found_ai_city(kingdom, kingdoms, player_cell, player_city_cells, world_seed, world_generation_version, neutral_location_cells, player_outpost_cells)
			if expansion.is_empty():
				expansion = _try_found_ai_outpost(kingdom, kingdoms, player_cell, player_city_cells, player_outpost_cells, world_seed, world_generation_version, neutral_location_cells, bool(strategic_plan.get("threatened", false)), int(strategic_plan.get("nearest_threat_distance", 999999)))
			if not expansion.is_empty():
				action_parts.append(expansion)
			if expansion.is_empty():
				var annex_event := _try_annex_ai_outpost(kingdom)
				if not annex_event.is_empty():
					action_parts.append(annex_event)
			kingdom["next_expansion_turn"] = turn_number + 8 + (index % 4)
			cities = kingdom.get("cities", [])
			outposts = kingdom.get("outposts", [])
			army = kingdom.get("army", [])
		for city_index in range(cities.size()):
			var city: Dictionary = cities[city_index]
			var order_event := _queue_next_order(city, kingdom, army, turn_number, city_index, world_seed, world_generation_version, strategic_plan)
			if not order_event.is_empty():
				action_parts.append(order_event)
			cities[city_index] = city

		var upkeep_total := 0.0
		for army_unit in army:
			var upkeep_role := str(army_unit.get("role", UnitCatalog.ROLE_MELEE))
			var upkeep_data := UnitCatalog.get_data(upkeep_role)
			upkeep_total += float(upkeep_data.get("upkeep", 0.0)) * FactionCatalog.get_upkeep_multiplier(upkeep_role, kingdom_faction)
		for garrison_city in cities:
			var garrison_value: Variant = garrison_city.get("garrison", [])
			if not garrison_value is Array:
				continue
			for garrison_unit in garrison_value:
				if not garrison_unit is Dictionary:
					continue
				var garrison_role := str(garrison_unit.get("role", UnitCatalog.ROLE_MELEE))
				var garrison_data := UnitCatalog.get_data(garrison_role)
				upkeep_total += float(garrison_data.get("upkeep", 0.0)) * FactionCatalog.get_upkeep_multiplier(garrison_role, kingdom_faction) * ConquestCatalog.GARRISON_UPKEEP_MULTIPLIER
		for location in neutral_locations:
			if str(location.get("type", "")) != "leyline_nexus" or not bool(location.get("cleared", false)) or int(location.get("cleared_by", -2)) != index:
				continue
			for garrison_unit in ConquestCatalog.normalize_leyline_garrison(location.get("garrison", [])):
				var garrison_role := str(garrison_unit.get("role", UnitCatalog.ROLE_MELEE))
				var garrison_data := UnitCatalog.get_data(garrison_role)
				upkeep_total += float(garrison_data.get("upkeep", 0.0)) * FactionCatalog.get_upkeep_multiplier(garrison_role, kingdom_faction) * ConquestCatalog.LEYLINE_GARRISON_UPKEEP_MULTIPLIER
		upkeep_total *= ai_upkeep_multiplier
		var upkeep_due := ceili(upkeep_total)
		var upkeep_remaining := upkeep_due
		for city_index in range(cities.size()):
			if upkeep_remaining <= 0:
				break
			var upkeep_city: Dictionary = cities[city_index]
			var available_gold := maxi(0, int(upkeep_city.get("gold", 0)))
			var payment := mini(available_gold, upkeep_remaining)
			upkeep_city["gold"] = available_gold - payment
			upkeep_remaining -= payment
			cities[city_index] = upkeep_city
		kingdom["cities"] = cities
		kingdom["army"] = army
		# Store this turn's economy, construction and roster changes before the
		# war handler mutates the kingdoms array to transfer cities or armies.
		kingdoms[index] = kingdom
		var next_move := int(kingdom.get("next_move_turn", 2))
		var held_siege_cell := World.array_to_cell(kingdom.get("war_target_cell", []), Vector2i(9999, 9999))
		var is_adjacent_to_held_siege := str(kingdom.get("war_target_kind", "")) == "city" and World.is_inside_world(held_siege_cell) and World.hex_distance(World.array_to_cell(kingdom.get("army_cell", [])), held_siege_cell) <= 1
		if turn_number >= next_move or is_adjacent_to_held_siege:
			var player_city_count_before_movement := player_cities.size()
			var movement := _move_army(kingdom, kingdoms, player_cell, player_city_cells, world_seed, world_generation_version, neutral_location_cells, diplomacy_relations, neutral_locations, turn_number, player_cities, player_city_defense_mode, battle_reports, player_outpost_cells)
			# City captures reindex player_cities. Refresh the parallel cell snapshot
			# before processing the next AI realm in this same turn.
			if player_cities.size() != player_city_count_before_movement:
				player_city_cells = _build_player_city_cells(player_cities)
			if not movement.is_empty():
				# A successful capture is strategically important and must survive
				# the two-entry action summary even when construction/recruitment
				# also produced events earlier in this turn.
				if _is_city_capture_action(movement):
					action_parts.push_front(movement)
				else:
					action_parts.append(movement)
			# Siege resolution may have transferred a city to this realm or eliminated
			# the target realm. Re-read the live record before writing the turn snapshot.
			kingdom = kingdoms[index]
			var siege_target_after := World.array_to_cell(kingdom.get("war_target_cell", []), Vector2i(9999, 9999))
			var still_adjacent_to_siege := str(kingdom.get("war_target_kind", "")) == "city" and World.is_inside_world(siege_target_after) and World.hex_distance(World.array_to_cell(kingdom.get("army_cell", [])), siege_target_after) <= 1
			if not still_adjacent_to_siege:
				var base_move_delay := 2 + (index % 3)
				var event_speed_modifier := RandomEventDirectorScript.get_kingdom_army_speed_modifier(kingdom)
				var event_move_delay := RandomEventDirectorScript.apply_army_speed_modifier(base_move_delay, event_speed_modifier)
				var movement_hero_value: Variant = kingdom.get("hero", {})
				if movement_hero_value is Dictionary:
					var hero_delay_reduction := LiveWorldHeroProgressionCatalogScript.get_intelligence_move_delay_reduction(movement_hero_value)
					event_move_delay = maxi(LiveWorldHeroProgressionCatalogScript.MIN_ARMY_MOVE_DELAY, event_move_delay - hero_delay_reduction)
				kingdom["next_move_turn"] = turn_number + event_move_delay

		if action_parts.is_empty():
			action_parts.append("содержит войска и пополняет казну")
		kingdom["last_action"] = "; ".join(action_parts.slice(0, 2))
		kingdoms[index] = kingdom
		var action_text := str(kingdom["last_action"])
		var action_lower := action_text.to_lower()
		var is_siege_feed_entry := action_lower.contains("осад") or action_lower.contains("капитулировал") or action_lower.contains("дань")
		if not is_siege_feed_entry or siege_feed_entries < CitySiegeCatalog.MAX_SIEGE_FEED_ENTRIES_PER_TURN:
			events.append("%s: %s" % [str(kingdom.get("name", "Королевство")), action_text])
			if is_siege_feed_entry:
				siege_feed_entries += 1
		var pending_siege_value: Variant = kingdom.get("pending_player_siege", {})
		if pending_siege_value is Dictionary and not pending_siege_value.is_empty():
			# A manual player defense pauses the remaining AI turns. Still run the
			# global siege cleanup before returning so an army eliminated earlier
			# in this same turn cannot leave a stale siege lock on another realm.
			_cleanup_orphaned_sieges(kingdoms, player_cities, player_cell)
			return events
	_cleanup_orphaned_sieges(kingdoms, player_cities, player_cell)
	return events


static func _queue_next_order(
		city: Dictionary,
		kingdom: Dictionary,
		army: Array,
		turn_number: int,
		city_index: int,
		world_seed: int,
		world_generation_version: int,
		strategic_plan: Dictionary = {}
) -> String:
	var queue: Array = city.get("build_queue", [])
	if not queue.is_empty():
		return ""
	var buildings: Array = city.get("buildings", [])
	var gold := int(city.get("gold", 0))
	var city_name := str(city.get("name", "Город"))
	var order_id := ""
	var order_kind := "building"
	var order_name := ""
	var cost_gold := 0
	var cost_production := 0
	var target_level := 0
	var province_cell := Vector2i(9999, 9999)
	var levels: Dictionary = city.get("building_levels", {})
	var economy_focus := str(strategic_plan.get("economy_focus", "balanced"))
	var upgrade_id := _get_ai_building_upgrade_id(city, economy_focus)
	var upgrade_data: Dictionary = {}
	if not upgrade_id.is_empty():
		target_level = int(levels.get(upgrade_id, 1)) + 1
		upgrade_data = CityDevelopment.get_building_upgrade_data(upgrade_id, target_level)
	var faction_value: Variant = kingdom.get("faction", {})
	var kingdom_faction: Dictionary = faction_value if faction_value is Dictionary else {}
	var province_order := _get_ai_province_build_order(city, kingdom_faction, world_seed, world_generation_version, bool(strategic_plan.get("threatened", false)))
	var kingdom_cities_value: Variant = kingdom.get("cities", [])
	var kingdom_city_records: Array = kingdom_cities_value if kingdom_cities_value is Array else []
	var arcane_conduit_target := 0
	var arcane_progress := int(kingdom.get("arcane_victory_progress", 0))
	if arcane_progress >= 12:
		arcane_conduit_target = clampi(1 + floori(float(arcane_progress - 12) / 40.0), 1, 3)
	if ArcaneVictory.count_arcane_conduits(kingdom_city_records) < arcane_conduit_target:
		var arcane_order := _get_ai_arcane_conduit_order(city, kingdom_faction, world_seed, world_generation_version)
		if not arcane_order.is_empty():
			province_order = arcane_order
	var desired_army_size := clampi(int(strategic_plan.get("desired_army_size", 10)), 0, 24)
	var can_recruit := bool(strategic_plan.get("can_recruit", false))
	var recruit_role := str(strategic_plan.get("recruit_role", UnitCatalog.ROLE_MELEE))
	if not UnitCatalog.is_valid_role(recruit_role):
		recruit_role = UnitCatalog.ROLE_MELEE
	var recruit_data := UnitCatalog.get_data(recruit_role)
	var recruit_unlock := str(recruit_data.get("unlock_building", "barracks"))
	var should_recruit := city_index == 0 and can_recruit and army.size() < desired_army_size

	if not buildings.has("barracks") and gold >= 50:
		order_id = "barracks"
	elif city_index == 0 and not buildings.has("market") and gold >= 35:
		order_id = "market"
	elif city_index > 0 and not buildings.has("farm") and gold >= 25:
		order_id = "farm"
	elif economy_focus == "gold" and not buildings.has("market") and gold >= 35:
		order_id = "market"
	elif economy_focus == "food" and not buildings.has("farm") and gold >= 25:
		order_id = "farm"
	elif should_recruit and not buildings.has(recruit_unlock) and BUILDING_COSTS.has(recruit_unlock) and gold >= int(BUILDING_COSTS[recruit_unlock].get("gold", 999999)):
		order_id = recruit_unlock
	elif should_recruit and buildings.has(recruit_unlock):
		order_kind = "recruit"
		order_id = recruit_role
	elif CityDevelopment.get_city_level(int(city.get("population", 1))) >= CitySiegeCatalog.WALL_UNLOCK_CITY_LEVEL and not buildings.has(CitySiegeCatalog.WALL_BUILDING_ID) and gold >= CitySiegeCatalog.WALL_GOLD_COST:
		order_id = CitySiegeCatalog.WALL_BUILDING_ID
	elif economy_focus == "production" and not buildings.has("workshop") and gold >= 45:
		order_id = "workshop"
	elif not buildings.has("farm") and gold >= 25:
		order_id = "farm"
	elif not buildings.has("market") and gold >= 35:
		order_id = "market"
	elif not buildings.has("workshop") and gold >= 45:
		order_id = "workshop"
	elif not upgrade_data.is_empty() and gold >= int(upgrade_data.get("gold_cost", 999999)):
		order_kind = "building_upgrade"
		order_id = upgrade_id
		cost_gold = int(upgrade_data.get("gold_cost", 0))
		cost_production = int(upgrade_data.get("production_cost", 1))
		order_name = "%s · уровень %d" % [str(upgrade_data.get("building_name", "Здание")), target_level]
	elif not province_order.is_empty() and gold >= int(province_order.get("gold_cost", 999999)):
		order_kind = "province_improvement"
		order_id = str(province_order.get("id", ""))
		cost_gold = int(province_order.get("gold_cost", 0))
		cost_production = int(province_order.get("production_cost", 1))
		order_name = str(province_order.get("name", "Улучшение провинции"))
		province_cell = World.array_to_cell(province_order.get("cell", []))
	elif should_recruit and buildings.has(recruit_unlock):
		order_kind = "recruit"
		order_id = recruit_role
	else:
		return ""

	if order_kind == "recruit":
		if not UnitCatalog.is_valid_role(order_id):
			return ""
		var unit_data := UnitCatalog.get_data(order_id)
		var building_id := str(unit_data.get("unlock_building", "barracks"))
		var recruit_multiplier := CityDevelopment.get_recruit_gold_multiplier(str(city.get("specialization", "")), building_id, levels)
		recruit_multiplier *= FactionCatalog.get_recruit_multiplier(order_id, kingdom_faction)
		cost_gold = maxi(1, roundi(float(unit_data.get("gold_cost", 20)) * recruit_multiplier))
		cost_production = int(unit_data.get("production_cost", 3))
		order_name = str(unit_data.get("name", "отряд"))
	elif order_kind == "building":
		if order_id.is_empty() or not BUILDING_COSTS.has(order_id):
			return ""
		var building: Dictionary = BUILDING_COSTS[order_id]
		cost_gold = int(building["gold"])
		cost_production = int(building["production"])
		order_name = str(building["name"])
	elif order_kind == "province_improvement":
		if order_id.is_empty() or province_cell == Vector2i(9999, 9999):
			return ""
	else:
		if order_id.is_empty() or upgrade_data.is_empty():
			return ""
	if gold < cost_gold:
		return ""
	city["gold"] = gold - cost_gold
	var order_record := {
		"kind": order_kind,
		"id": order_id,
		"name": order_name,
		"production_cost": cost_production,
	}
	if order_kind == "building_upgrade":
		order_record["target_level"] = target_level
	if order_kind == "province_improvement":
		order_record["cell"] = [province_cell.x, province_cell.y]
	queue.append(order_record)
	city["build_queue"] = queue
	return "%s заказал: %s" % [city_name, order_name]


static func _get_ai_building_upgrade_id(city: Dictionary, economy_focus: String = "balanced") -> String:
	if not city.get("build_queue", []).is_empty():
		return ""
	var city_level := CityDevelopment.get_city_level(int(city.get("population", 1)))
	var buildings: Array = city.get("buildings", [])
	var levels: Dictionary = city.get("building_levels", {})
	var priorities: Array[String] = ["market", "farm", "workshop", "barracks", "archery_range", "stable", "walls"]
	match economy_focus:
		"food":
			priorities = ["farm", "market", "workshop", "barracks", "archery_range", "stable", "walls"]
		"production":
			priorities = ["workshop", "market", "farm", "barracks", "archery_range", "stable", "walls"]
		"military":
			priorities = ["barracks", "archery_range", "stable", "walls", "market", "farm", "workshop"]
	for building_id in priorities:
		if buildings.has(building_id):
			var next_level := int(levels.get(building_id, 1)) + 1
			if next_level <= city_level and not CityDevelopment.get_building_upgrade_data(building_id, next_level).is_empty():
				return building_id
	return ""



static func _get_ai_arcane_conduit_order(
		city: Dictionary,
		kingdom_faction: Dictionary,
		world_seed: int,
		world_generation_version: int
) -> Dictionary:
	var improvements_value: Variant = city.get("province_improvements", [])
	var improvements: Array = improvements_value if improvements_value is Array else []
	var faction_effects := FactionCatalog.get_effects(kingdom_faction)
	var province_slots := mini(6, CityDevelopment.get_province_slots(CityDevelopment.get_city_level(int(city.get("population", 1)))) + int(faction_effects.get("province_slot_bonus", 0)))
	if improvements.size() >= province_slots:
		return {}
	var used: Dictionary = {}
	for item in improvements:
		if not item is Dictionary:
			continue
		var used_cell := World.array_to_cell(item.get("cell", []))
		used["%d:%d" % [used_cell.x, used_cell.y]] = true
	var center := World.array_to_cell(city.get("cell", []))
	var data := CityDevelopment.get_improvement_data(ArcaneVictory.CONDUIT_IMPROVEMENT_ID)
	var valid_terrain: Array = data.get("terrain", [])
	for offset in World.neighbors():
		var cell := center + offset
		var key := "%d:%d" % [cell.x, cell.y]
		if used.has(key) or not World.is_inside_world(cell):
			continue
		var terrain := World.terrain_at(cell, world_seed, world_generation_version)
		if not valid_terrain.has(terrain):
			continue
		return {
			"id": ArcaneVictory.CONDUIT_IMPROVEMENT_ID,
			"cell": [cell.x, cell.y],
			"name": data.get("name", "Арканный обелиск"),
			"gold_cost": int(data.get("gold_cost", 0)),
			"production_cost": int(data.get("production_cost", 1)),
		}
	return {}


static func _get_ai_province_build_order(city: Dictionary, kingdom_faction: Dictionary, world_seed: int, world_generation_version: int, prefer_fortification: bool = false) -> Dictionary:
	var improvements: Array = city.get("province_improvements", [])
	var has_watchtower := false
	for existing in improvements:
		if existing is Dictionary and str(existing.get("id", "")) == "watchtower":
			has_watchtower = true
	var city_level := CityDevelopment.get_city_level(int(city.get("population", 1)))
	var faction_effects := FactionCatalog.get_effects(kingdom_faction)
	var province_slots := mini(6, CityDevelopment.get_province_slots(city_level) + int(faction_effects.get("province_slot_bonus", 0)))
	if improvements.size() >= province_slots:
		return {}
	var center := World.array_to_cell(city.get("cell", []))
	var used: Dictionary = {}
	for item in improvements:
		var cell := World.array_to_cell(item.get("cell", []))
		used["%d:%d" % [cell.x, cell.y]] = true
	for offset in World.neighbors():
		var cell := center + offset
		var key := "%d:%d" % [cell.x, cell.y]
		if used.has(key) or not World.is_inside_world(cell):
			continue
		var terrain := World.terrain_at(cell, world_seed, world_generation_version)
		var improvement_id := CityDevelopment.get_next_improvement_for_terrain(terrain)
		if prefer_fortification and not has_watchtower and terrain in ["forest", "hills"]:
			improvement_id = "watchtower"
		if terrain in ["plain", "farmland"] and str(city.get("specialization", "")) == "commerce":
			improvement_id = "trade_post"
		if not improvement_id.is_empty():
			var data := CityDevelopment.get_improvement_data(improvement_id)
			return {"id": improvement_id, "cell": [cell.x, cell.y], "name": data.get("name", "Улучшение"), "gold_cost": int(data.get("gold_cost", 0)), "production_cost": int(data.get("production_cost", 1))}
	return {}


static func _role_is_unlocked(role_id: String, buildings: Array) -> bool:
	var unit_data := UnitCatalog.get_data(role_id)
	var unlock := str(unit_data.get("unlock_building", "barracks"))
	return buildings.has(unlock)


static func _try_found_ai_city(
		kingdom: Dictionary,
		all_kingdoms: Array[Dictionary],
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		world_seed: int,
		world_generation_version: int,
		neutral_location_cells: Array[Vector2i] = [],
		player_outpost_cells: Array[Vector2i] = []
) -> String:
	var cities: Array = kingdom.get("cities", [])
	var outposts: Array = kingdom.get("outposts", [])
	if not SettlementCatalog.can_found_ai_city(cities.size(), outposts.size()):
		return ""
	var capital: Dictionary = cities[0]
	if int(capital.get("population", 1)) < SettlementCatalog.AI_CITY_FOUND_MIN_POPULATION or int(capital.get("gold", 0)) < SettlementCatalog.AI_CITY_FOUND_GOLD_COST:
		return ""
	var capital_cell := World.array_to_cell(capital.get("cell", []))
	var candidate := _find_expansion_cell(capital_cell, all_kingdoms, player_cell, player_city_cells, world_seed, world_generation_version, neutral_location_cells, cities, int(kingdom.get("id", -1)), player_outpost_cells, outposts)
	if candidate == Vector2i(9999, 9999):
		return ""
	capital["gold"] = int(capital.get("gold", 0)) - SettlementCatalog.AI_CITY_FOUND_GOLD_COST
	cities[0] = capital
	var new_city_id := cities.size()
	var new_name := "Новый посад %d" % new_city_id
	cities.append(_make_city_record(new_city_id, new_name, candidate, 3, 5, 40))
	kingdom["cities"] = cities
	return "%s основал %s" % [str(kingdom.get("name", "Король")), new_name]


static func _try_found_ai_outpost(
		kingdom: Dictionary,
		all_kingdoms: Array[Dictionary],
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		player_outpost_cells: Array[Vector2i],
		world_seed: int,
		world_generation_version: int,
		neutral_location_cells: Array[Vector2i],
		threatened: bool,
		nearest_threat_distance: int
) -> String:
	var cities: Array = kingdom.get("cities", [])
	var outposts: Array = kingdom.get("outposts", [])
	if cities.is_empty() or cities.size() + outposts.size() >= SettlementCatalog.MAX_AI_SETTLEMENTS:
		return ""
	if threatened and nearest_threat_distance <= SettlementCatalog.AI_OUTPOST_THREAT_DISTANCE:
		return ""
	var capital: Dictionary = cities[0]
	var capital_gold := maxi(0, int(capital.get("gold", 0)))
	var foundation_cost := SettlementCatalog.get_foundation_cost(SettlementCatalog.TYPE_OUTPOST)
	if capital_gold - int(foundation_cost.get("gold", 0)) < SettlementCatalog.AI_OUTPOST_MIN_GOLD_RESERVE:
		return ""
	if int(capital.get("production_bank", 0)) < int(foundation_cost.get("production", 0)):
		return ""
	var own_settlement_records: Array = []
	own_settlement_records.append_array(cities)
	own_settlement_records.append_array(outposts)
	var own_settlement_cells: Array[Vector2i] = []
	for own_settlement in own_settlement_records:
		if own_settlement is Dictionary:
			own_settlement_cells.append(World.array_to_cell(own_settlement.get("cell", [])))
	var own_outpost_cells: Array[Vector2i] = []
	for own_outpost in outposts:
		if own_outpost is Dictionary:
			own_outpost_cells.append(World.array_to_cell(own_outpost.get("cell", [])))
	var occupied_lookup := _build_occupied_cell_lookup(all_kingdoms, player_cell, player_city_cells, player_outpost_cells)
	var expansion_scoring_context := StrategicAI.build_expansion_scoring_context(
		cities,
		all_kingdoms,
		int(kingdom.get("id", -1)),
		player_city_cells,
		player_outpost_cells,
		own_outpost_cells
	)
	var other_city_cells: Array[Vector2i] = expansion_scoring_context.get("other_city_cells", [])
	var other_outpost_cells: Array[Vector2i] = expansion_scoring_context.get("other_outpost_cells", [])
	var candidate := Vector2i(9999, 9999)
	var best_score := -999999.0
	for city_value in cities:
		if not city_value is Dictionary:
			continue
		var city_cell := World.array_to_cell(city_value.get("cell", []))
		for q in range(-5, 6):
			for r in range(-5, 6):
				var offset := Vector2i(q, r)
				var distance := World.hex_distance(Vector2i.ZERO, offset)
				if distance < 2 or distance > 4:
					continue
				var cell := city_cell + offset
				if not World.is_inside_world(cell) or World.terrain_at(cell, world_seed, world_generation_version) == "water":
					continue
				if neutral_location_cells.has(cell) or occupied_lookup.has(cell):
					continue
				var valid := true
				for other_city_cell in other_city_cells:
					if World.hex_distance(cell, other_city_cell) < SettlementCatalog.OUTPOST_MIN_CITY_DISTANCE:
						valid = false
						break
				if valid:
					for other_outpost_cell in other_outpost_cells:
						if World.hex_distance(cell, other_outpost_cell) < SettlementCatalog.OUTPOST_MIN_OUTPOST_DISTANCE:
							valid = false
							break
				if not valid:
					continue
				for own_cell in own_settlement_cells:
					if World.hex_distance(cell, own_cell) < SettlementCatalog.OUTPOST_MIN_OUTPOST_DISTANCE:
						valid = false
						break
				if not valid:
					continue
				var score := StrategicAI.score_expansion_cell_with_context(
					cell,
					city_cell,
					expansion_scoring_context,
					player_cell,
					world_seed,
					world_generation_version,
					neutral_location_cells
				)
				score -= float(distance) * 0.5
				if score > best_score:
					best_score = score
					candidate = cell
	if candidate == Vector2i(9999, 9999) or best_score < SettlementCatalog.AI_OUTPOST_MIN_SCORE:
		return ""
	capital["gold"] = capital_gold - int(foundation_cost.get("gold", 0))
	capital["production_bank"] = maxi(0, int(capital.get("production_bank", 0))) - int(foundation_cost.get("production", 0))
	cities[0] = capital
	var outpost_name := "Пограничный пост %d" % (outposts.size() + 1)
	outposts.append({
		"id": outposts.size(),
		"name": outpost_name,
		"cell": World.cell_to_array(candidate),
		"food": 0,
		"gold": 0,
		"production_bank": 0,
		"province_improvements": [],
	})
	kingdom["cities"] = cities
	kingdom["outposts"] = outposts
	return "%s основал заставу «%s»" % [str(kingdom.get("name", "Король")), outpost_name]


static func _try_annex_ai_outpost(kingdom: Dictionary) -> String:
	var cities: Array = kingdom.get("cities", [])
	var outposts: Array = kingdom.get("outposts", [])
	if cities.is_empty() or outposts.is_empty():
		return ""
	for outpost_index in range(outposts.size()):
		var outpost: Dictionary = outposts[outpost_index]
		var outpost_cell := World.array_to_cell(outpost.get("cell", []))
		var target_index := -1
		var nearest_distance := SettlementCatalog.OUTPOST_MERGE_MAX_DISTANCE + 1
		for city_index in range(cities.size()):
			var city_cell := World.array_to_cell(cities[city_index].get("cell", []))
			var distance := World.hex_distance(outpost_cell, city_cell)
			if distance < nearest_distance:
				nearest_distance = distance
				target_index = city_index
		if target_index < 0 or nearest_distance > SettlementCatalog.OUTPOST_MERGE_MAX_DISTANCE:
			continue
		var target_city: Dictionary = cities[target_index]
		var gold_cost := SettlementCatalog.ANNEX_MERGE_GOLD_COST
		var production_cost := SettlementCatalog.ANNEX_MERGE_PRODUCTION_COST
		var current_gold := maxi(0, int(target_city.get("gold", 0)))
		var current_production := maxi(0, int(target_city.get("production_bank", 0)))
		if current_gold - gold_cost < SettlementCatalog.AI_ANNEX_MIN_GOLD_RESERVE or current_production < production_cost:
			continue
		target_city["gold"] = current_gold - gold_cost + maxi(0, int(outpost.get("gold", 0)))
		target_city["food"] = maxi(0, int(target_city.get("food", 0))) + maxi(0, int(outpost.get("food", 0)))
		target_city["production_bank"] = current_production - production_cost + maxi(0, int(outpost.get("production_bank", 0)))
		var target_improvements: Array = target_city.get("province_improvements", []).duplicate(true)
		var occupied: Dictionary = {}
		for item in target_improvements:
			if item is Dictionary:
				var item_cell := World.array_to_cell(item.get("cell", []))
				occupied["%d:%d" % [item_cell.x, item_cell.y]] = true
		var target_level := CityDevelopment.get_city_level(int(target_city.get("population", 1)))
		var faction_value: Variant = kingdom.get("faction", {})
		var faction_record: Dictionary = faction_value if faction_value is Dictionary else {}
		var faction_effects := FactionCatalog.get_effects(faction_record)
		var target_capacity := mini(SettlementCatalog.MAX_CITY_PROVINCE_SLOTS, CityDevelopment.get_province_slots(target_level) + int(faction_effects.get("province_slot_bonus", 0)))
		for item in outpost.get("province_improvements", []):
			if target_improvements.size() >= target_capacity or not item is Dictionary:
				continue
			var item_cell := World.array_to_cell(item.get("cell", []))
			var key := "%d:%d" % [item_cell.x, item_cell.y]
			if not occupied.has(key):
				target_improvements.append(item.duplicate(true))
				occupied[key] = true
		target_city["province_improvements"] = CityDevelopment.normalize_province_improvements(target_improvements)
		cities[target_index] = target_city
		var outpost_name := str(outpost.get("name", "Застава"))
		outposts.remove_at(outpost_index)
		for index in range(outposts.size()):
			outposts[index]["id"] = index
		kingdom["cities"] = cities
		kingdom["outposts"] = outposts
		return "%s присоединил заставу «%s»" % [str(kingdom.get("name", "Король")), outpost_name]
	return ""


static func _find_expansion_cell(
		capital_cell: Vector2i,
		kingdoms: Array[Dictionary],
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		world_seed: int,
		world_generation_version: int,
		neutral_location_cells: Array[Vector2i] = [],
		own_city_records: Array = [],
		current_kingdom_id: int = -1,
		player_outpost_cells: Array[Vector2i] = [],
		own_outpost_records: Array = []
) -> Vector2i:
	var best_cell := Vector2i(9999, 9999)
	var best_score := -999999.0
	var occupied_lookup := _build_occupied_cell_lookup(kingdoms, player_cell, player_city_cells, player_outpost_cells)
	var own_city_cells: Array[Vector2i] = []
	for own_city_value in own_city_records:
		if own_city_value is Dictionary:
			own_city_cells.append(World.array_to_cell(own_city_value.get("cell", [])))
	var own_outpost_cells: Array[Vector2i] = _to_outpost_cells(own_outpost_records)
	var expansion_scoring_context := StrategicAI.build_expansion_scoring_context(
		own_city_records,
		kingdoms,
		current_kingdom_id,
		player_city_cells,
		player_outpost_cells,
		own_outpost_cells
	)
	for q in range(-8, 9):
		for r in range(-8, 9):
			var offset := Vector2i(q, r)
			var distance := World.hex_distance(Vector2i.ZERO, offset)
			if distance < 4 or distance > 7:
				continue
			var candidate := capital_cell + offset
			if not World.is_inside_world(candidate) or World.terrain_at(candidate, world_seed, world_generation_version) == "water":
				continue
			if neutral_location_cells.has(candidate) or occupied_lookup.has(candidate):
				continue
			var valid_spacing := true
			for own_city_cell in own_city_cells:
				if own_city_cell != capital_cell and World.hex_distance(candidate, own_city_cell) < SettlementCatalog.CITY_MIN_CITY_DISTANCE:
					valid_spacing = false
					break
			for own_outpost_cell in own_outpost_cells:
				if World.hex_distance(candidate, own_outpost_cell) < SettlementCatalog.CITY_MIN_OUTPOST_DISTANCE:
					valid_spacing = false
					break
			if not valid_spacing:
				continue
			var candidate_score := StrategicAI.score_expansion_cell_with_context(
				candidate,
				capital_cell,
				expansion_scoring_context,
				player_cell,
				world_seed,
				world_generation_version,
				neutral_location_cells
			)
			if candidate_score > best_score:
				best_score = candidate_score
				best_cell = candidate
	return best_cell


static func _to_outpost_cells(outpost_records: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for outpost_value in outpost_records:
		if outpost_value is Dictionary:
			result.append(World.array_to_cell(outpost_value.get("cell", [])))
	return result


static func _has_resolved_field_battle_this_turn(kingdom: Dictionary, turn_number: int) -> bool:
	return int(kingdom.get("last_field_battle_turn", -1)) == turn_number


static func _build_player_city_cells(player_cities: Array[Dictionary]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for city in player_cities:
		var city_cell := World.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
		if World.is_inside_world(city_cell):
			cells.append(city_cell)
	return cells


static func _mark_field_battle_for_turn(attacker: Dictionary, defender: Dictionary, turn_number: int) -> void:
	var safe_turn := clampi(turn_number, 1, 100000000)
	attacker["last_field_battle_turn"] = safe_turn
	defender["last_field_battle_turn"] = safe_turn


static func _try_swap_peaceful_ai_armies(
		kingdom: Dictionary,
		moving_index: int,
		kingdoms: Array[Dictionary],
		current_cell: Vector2i,
		current_target_cell: Vector2i,
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		diplomacy_relations: Dictionary,
		neutral_locations: Array[Dictionary],
		turn_number: int,
		player_cities: Array[Dictionary] = []
) -> Dictionary:
	if not World.is_inside_world(current_cell) or not World.is_inside_world(current_target_cell):
		return {}
	var moving_kingdom_id := int(kingdom.get("id", moving_index))
	if _has_resolved_field_battle_this_turn(kingdom, turn_number):
		return {}
	for other_index in range(kingdoms.size()):
		if other_index == moving_index:
			continue
		var other: Dictionary = kingdoms[other_index]
		if not bool(other.get("alive", true)):
			continue
		var other_army_value: Variant = other.get("army", [])
		if not other_army_value is Array or other_army_value.is_empty() or _has_resolved_field_battle_this_turn(other, turn_number):
			continue
		var other_kingdom_id := int(other.get("id", other_index))
		if other_kingdom_id == moving_kingdom_id:
			continue
		var relation := DiplomacyCatalog.get_record(diplomacy_relations, moving_kingdom_id, other_kingdom_id)
		if str(relation.get("treaty", "peace")) == "war":
			continue
		var other_cell := World.array_to_cell(other.get("army_cell", []), Vector2i(9999, 9999))
		if not World.is_inside_world(other_cell) or World.hex_distance(current_cell, other_cell) != 1:
			continue
		var other_target_cell := Vector2i(9999, 9999)
		var other_war_plan := StrategicAI.resolve_existing_war_target(other, kingdoms, diplomacy_relations, player_cell, player_city_cells, player_cities)
		if not other_war_plan.is_empty():
			var war_target_value: Variant = other_war_plan.get("cell", Vector2i(9999, 9999))
			if war_target_value is Vector2i:
				other_target_cell = war_target_value
		else:
			var other_neutral_target_id := str(other.get("neutral_target_id", ""))
			if not other_neutral_target_id.is_empty():
				for location in neutral_locations:
					if str(location.get("id", "")) != other_neutral_target_id or bool(location.get("cleared", false)):
						continue
					other_target_cell = World.array_to_cell(location.get("cell", []), Vector2i(9999, 9999))
					break
		if not World.is_inside_world(other_target_cell) or other_target_cell == current_target_cell:
			continue
		# Swap only when each army's immediate intended step is the other's
		# current cell. This is a simultaneous peaceful crossing, not stacking.
		if World.hex_distance(other_cell, current_target_cell) >= World.hex_distance(current_cell, current_target_cell):
			continue
		if World.hex_distance(current_cell, other_target_cell) >= World.hex_distance(other_cell, other_target_cell):
			continue
		kingdom["army_cell"] = World.cell_to_array(other_cell)
		kingdom["army_route_detour_active"] = false
		kingdom["army_route_path"] = []
		kingdom["army_route_path_target_cell"] = []
		kingdoms[moving_index] = kingdom
		other["army_cell"] = World.cell_to_array(current_cell)
		other["army_route_detour_active"] = false
		other["army_route_path"] = []
		other["army_route_path_target_cell"] = []
		var base_move_delay := 2 + (other_index % 3)
		var event_speed_modifier := RandomEventDirectorScript.get_kingdom_army_speed_modifier(other)
		var event_move_delay := RandomEventDirectorScript.apply_army_speed_modifier(base_move_delay, event_speed_modifier)
		var other_hero_value: Variant = other.get("hero", {})
		if other_hero_value is Dictionary:
			var hero_delay_reduction := LiveWorldHeroProgressionCatalogScript.get_intelligence_move_delay_reduction(other_hero_value)
			event_move_delay = maxi(LiveWorldHeroProgressionCatalogScript.MIN_ARMY_MOVE_DELAY, event_move_delay - hero_delay_reduction)
		other["next_move_turn"] = turn_number + event_move_delay
		if str(other.get("war_target_kind", "")) != "":
			other["war_movement_status"] = "marching"
			other["war_stall_count"] = 0
			other["war_movement_reason"] = "Армии разошлись в узком проходе"
		kingdoms[other_index] = other
		return {"swapped": true, "cell": other_cell, "other_index": other_index}
	return {}


static func _move_army(
		kingdom: Dictionary,
		kingdoms: Array[Dictionary],
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		world_seed: int,
		world_generation_version: int,
		neutral_location_cells: Array[Vector2i] = [],
		diplomacy_relations: Dictionary = {},
		neutral_locations: Array[Dictionary] = [],
		turn_number: int = 1,
		player_cities: Array[Dictionary] = [],
		player_city_defense_mode: String = "auto",
		battle_reports: Array[Dictionary] = [],
		player_outpost_cells: Array[Vector2i] = []
) -> String:
	var index := int(kingdom.get("id", 0))
	var army := _copy_ai_force(kingdom.get("army", []))
	if army.is_empty():
		_clear_owned_siege_state(kingdom.get("war_target_kingdom_id", -99), int(kingdom.get("war_target_city_index", -1)), index, kingdoms, player_cities)
		# A defeated army cannot continue marching or maintain a siege order.
		# Clear the destination now so later recruitment starts from a fresh plan.
		kingdom["war_target_kingdom_id"] = -99
		kingdom["war_target_kind"] = ""
		kingdom["war_target_city_index"] = -1
		kingdom["war_target_cell"] = []
		kingdom["war_target_key"] = ""
		kingdom["war_target_lock_until_turn"] = 0
		kingdom["war_movement_status"] = "idle"
		kingdom["war_stall_count"] = 0
		kingdom["war_movement_reason"] = ""
		kingdom["army_route_target_key"] = ""
		kingdom["army_route_detour_active"] = false
		kingdom["army_route_path"] = []
		kingdom["army_route_path_target_cell"] = []
		kingdom["target_kingdom_id"] = -99
		kingdom["neutral_target_id"] = ""
		kingdom["siege_retry_target_key"] = ""
		kingdom["siege_retry_after_turn"] = 0
		kingdom.erase("pending_player_siege")
		kingdoms[index] = kingdom
		return ""
	# A field battle resolves losses for both armies at once. The defender may be
	# processed later in this same kingdom loop, so prevent a second engagement
	# before that side gets its movement opportunity. Empty-army cleanup above
	# deliberately runs first so a defeated besieger releases its siege immediately.
	# The marker expires naturally when the next turn number arrives.
	if _has_resolved_field_battle_this_turn(kingdom, turn_number):
		kingdom["war_movement_status"] = "engaging"
		kingdom["war_movement_reason"] = "Армия уже участвовала в полевом бою в этом ходу"
		kingdoms[index] = kingdom
		return ""
	var current := World.array_to_cell(kingdom.get("army_cell", []))
	var target := Vector2i(9999, 9999)
	var nearest_distance := 999999
	var pursuing_neutral := false
	var war_plan := StrategicAI.select_war_target(kingdom, kingdoms, diplomacy_relations, player_cell, player_city_cells, player_cities)
	var retained_war_plan := StrategicAI.resolve_existing_war_target(kingdom, kingdoms, diplomacy_relations, player_cell, player_city_cells, player_cities)
	var target_lock_until_turn := int(kingdom.get("war_target_lock_until_turn", 0))
	if not retained_war_plan.is_empty() and turn_number <= target_lock_until_turn:
		war_plan = retained_war_plan
	var war_active := bool(war_plan.get("war_active", false))
	var war_target_id := int(war_plan.get("kingdom_id", -99))
	var war_target_kind := str(war_plan.get("target_kind", "none"))
	var war_city_index := int(war_plan.get("city_index", -1))
	var retry_key := str(kingdom.get("siege_retry_target_key", ""))
	var retry_after_turn := int(kingdom.get("siege_retry_after_turn", 0))
	var selected_city_key := "%d:%d" % [war_target_id, war_city_index]
	if war_active and war_target_kind == "city" and selected_city_key == retry_key and turn_number < retry_after_turn:
		war_active = false
	var planned_target_value: Variant = war_plan.get("cell", Vector2i(9999, 9999))
	var planned_target_cell: Vector2i = planned_target_value if planned_target_value is Vector2i else Vector2i(9999, 9999)
	if war_active:
		target = planned_target_cell
		nearest_distance = World.hex_distance(current, target) if World.is_inside_world(target) else 999999
		var target_key := "%d:%s:%d" % [war_target_id, war_target_kind, war_city_index]
		var previous_target_key := str(kingdom.get("war_target_key", ""))
		var previous_target_cell := World.array_to_cell(kingdom.get("war_target_cell", []), Vector2i(9999, 9999))
		var target_key_changed := previous_target_key != target_key
		var city_destination_changed := war_target_kind == "city" and World.is_inside_world(previous_target_cell) and previous_target_cell != target
		var route_target_changed := str(kingdom.get("army_route_target_key", "")) != target_key
		if target_key_changed or city_destination_changed or route_target_changed:
			kingdom["army_route_target_key"] = target_key
			kingdom["army_route_detour_active"] = false
			kingdom["army_route_path"] = []
			kingdom["army_route_path_target_cell"] = []
			_clear_owned_siege_state(kingdom.get("war_target_kingdom_id", -99), int(kingdom.get("war_target_city_index", -1)), index, kingdoms, player_cities)
			kingdom["war_stall_count"] = 0
			kingdom["war_movement_reason"] = ""
		if target_key_changed or city_destination_changed or turn_number > target_lock_until_turn:
			kingdom["war_target_lock_until_turn"] = turn_number + StrategicAI.WAR_TARGET_LOCK_TURNS
		kingdom["war_target_key"] = target_key
		kingdom["war_target_kingdom_id"] = war_target_id
		kingdom["war_target_kind"] = war_target_kind
		kingdom["war_target_city_index"] = war_city_index
		kingdom["war_target_cell"] = World.cell_to_array(target) if World.is_inside_world(target) else []
		kingdom["war_movement_status"] = "marching" if World.is_inside_world(target) else "no_target"
		kingdom["target_kingdom_id"] = war_target_id
		kingdom["neutral_target_id"] = ""
		if not World.is_inside_world(target):
			kingdom["war_movement_reason"] = "Военная цель не найдена или больше недоступна"
			kingdom["war_movement_status"] = "no_target"
			kingdoms[index] = kingdom
			return "армия удерживает оборону: военная цель не найдена"
	else:
		_clear_owned_siege_state(kingdom.get("war_target_kingdom_id", -99), int(kingdom.get("war_target_city_index", -1)), index, kingdoms, player_cities)
		kingdom["war_target_kingdom_id"] = -99
		kingdom["war_target_kind"] = ""
		kingdom["war_target_city_index"] = -1
		kingdom["war_target_cell"] = []
		kingdom["war_target_key"] = ""
		kingdom["war_target_lock_until_turn"] = 0
		kingdom["war_movement_status"] = "idle"
		kingdom["war_stall_count"] = 0
		kingdom["war_movement_reason"] = ""
		kingdom["target_kingdom_id"] = -99
		var location_index := _choose_neutral_expedition_target(kingdom, kingdoms, current, neutral_locations)
		if location_index < 0:
			kingdom["neutral_target_id"] = ""
			kingdom["army_route_target_key"] = ""
			kingdom["army_route_detour_active"] = false
			kingdom["army_route_path"] = []
			kingdom["army_route_path_target_cell"] = []
			kingdoms[index] = kingdom
			return ""
		var location: Dictionary = neutral_locations[location_index]
		var location_cell := World.array_to_cell(location.get("cell", []))
		var neutral_route_key := "neutral:%s" % str(location.get("id", ""))
		if str(kingdom.get("army_route_target_key", "")) != neutral_route_key:
			kingdom["army_route_target_key"] = neutral_route_key
			kingdom["army_route_detour_active"] = false
			kingdom["army_route_path"] = []
			kingdom["army_route_path_target_cell"] = []
		var location_distance := World.hex_distance(current, location_cell)
		kingdom["neutral_target_id"] = str(location.get("id", ""))
		pursuing_neutral = true
		if location_distance <= 1:
			kingdom["army_route_detour_active"] = false
			kingdom["army_route_path"] = []
			kingdom["army_route_path_target_cell"] = []
			var attacker_force_before := _copy_ai_force(army)
			var defender_force_before := _copy_ai_force(location.get("guards", []))
			var attacker_before := attacker_force_before.size()
			var defenders_before := defender_force_before.size()
			var guardian_health_before := maxf(0.0, float(location.get("guardian_health", 95.0)))
			var location_type := str(location.get("type", "ancient_ruins"))
			var attacker_leader_value: Variant = kingdom.get("hero", {})
			var attacker_leader: Dictionary = attacker_leader_value.duplicate(true) if attacker_leader_value is Dictionary else {}
			var attacker_upgrades_value: Variant = kingdom.get("army_upgrades", {})
			var attacker_upgrades: Dictionary = attacker_upgrades_value.duplicate(true) if attacker_upgrades_value is Dictionary else {}
			var result := _resolve_ai_neutral_battle(army, location, turn_number)
			army = result.get("army", [])
			_append_ai_battle_report(
				battle_reports, turn_number, "neutral", str(kingdom.get("name", "Держава")),
				WorldLocationCatalog.get_display_name(location_type),
				bool(result.get("victory", false)), attacker_before, army.size(), defenders_before,
				_copy_ai_force(result.get("guards", [])).size(),
				attacker_force_before, defender_force_before, attacker_leader, {},
				attacker_upgrades, {}, location_type, guardian_health_before,
				turn_number * 7919 + index * 101,
				index, DiplomacyCatalog.PLAYER_ID
			)
			kingdom["army"] = army
			location["guards"] = result.get("guards", [])
			location["guardian_health"] = float(result.get("guardian_health", location.get("guardian_health", 0.0)))
			if bool(result.get("victory", false)):
				location["cleared"] = true
				location["cleared_by"] = index
				location["cleared_turn"] = turn_number
				location["guards"] = []
				location["guardian_health"] = 0.0
				if str(location.get("type", "")) == "leyline_nexus":
					var nexus_capture := capture_leyline_nexus_garrison(location, army)
					if bool(nexus_capture.get("success", false)):
						army = _copy_ai_force(nexus_capture.get("army", []))
						kingdom["army"] = army
				_grant_ai_location_reward(kingdom, location, army)
				kingdom["army"] = army
				kingdom["last_action"] = "Экспедиция очистила %s" % WorldLocationCatalog.get_display_name(str(location.get("type", "ancient_ruins")))
				kingdom["neutral_target_id"] = ""
				neutral_locations[location_index] = location
				kingdoms[index] = kingdom
				return str(kingdom["last_action"])
			kingdom["neutral_target_id"] = ""
			neutral_locations[location_index] = location
			return "экспедиция потерпела поражение у %s; охрана ослаблена" % WorldLocationCatalog.get_display_name(str(location.get("type", "ancient_ruins")))
		target = location_cell
		nearest_distance = location_distance

	# A war target that is already adjacent is engaged immediately rather than
	# allowing armies to idle beside a city or another realm's field force.
	if war_active and nearest_distance <= 1 and war_target_kind == "city" and war_target_id >= DiplomacyCatalog.PLAYER_ID:
		kingdom["army_route_detour_active"] = false
		kingdom["army_route_path"] = []
		kingdom["army_route_path_target_cell"] = []
		kingdoms[index] = kingdom
		return _advance_city_siege(kingdom, kingdoms, war_target_id, war_city_index, current, turn_number, world_seed, world_generation_version, diplomacy_relations, player_cities, player_city_defense_mode, battle_reports)
	if war_active and nearest_distance <= 1:
		kingdom["army_route_detour_active"] = false
		kingdom["army_route_path"] = []
		kingdom["army_route_path_target_cell"] = []
		kingdom["war_movement_status"] = "engaging"
		kingdom["war_movement_reason"] = "Армия вступает в бой с выбранной целью"
		if war_target_kind == "army" and war_target_id >= 0 and war_target_id < kingdoms.size():
			var defender: Dictionary = kingdoms[war_target_id]
			var defender_army := _copy_ai_force(defender.get("army", []))
			if defender_army.is_empty():
				clear_war_orders_targeting_kingdom(kingdoms, war_target_id, "army")
				return "путь к вражескому городу открыт"
			# A field-battle marker applies to both sides, not only to the kingdom
			# whose turn is currently being processed. Another attacker may target
			# this defender later in the same kingdom loop; wait until the next turn
			# rather than applying a second set of casualties to the same army.
			if _has_resolved_field_battle_this_turn(defender, turn_number):
				kingdom["war_movement_status"] = "engaging"
				kingdom["war_movement_reason"] = "Вражеская армия уже участвовала в полевом бою в этом ходу"
				kingdoms[index] = kingdom
				return "ожидает следующего хода: вражеская армия уже участвовала в полевом бою"
			var attacker_force_before := _copy_ai_force(army)
			var defender_force_before := _copy_ai_force(defender_army)
			var attacker_before := attacker_force_before.size()
			var defenders_before := defender_force_before.size()
			var attacker_leader_value: Variant = kingdom.get("hero", {})
			var attacker_leader: Dictionary = attacker_leader_value.duplicate(true) if attacker_leader_value is Dictionary else {}
			var defender_leader_value: Variant = defender.get("hero", {})
			var defender_leader: Dictionary = defender_leader_value.duplicate(true) if defender_leader_value is Dictionary else {}
			var attacker_upgrades_value: Variant = kingdom.get("army_upgrades", {})
			var attacker_upgrades: Dictionary = attacker_upgrades_value.duplicate(true) if attacker_upgrades_value is Dictionary else {}
			var defender_upgrades_value: Variant = defender.get("army_upgrades", {})
			var defender_upgrades: Dictionary = defender_upgrades_value.duplicate(true) if defender_upgrades_value is Dictionary else {}
			var field_result := _resolve_ai_siege_battle(
				army,
				defender_army,
				turn_number,
				index * 17 + war_target_id,
				0,
				_get_hero_military_damage_bonus(kingdom, "army"),
				_get_hero_military_damage_bonus(defender, "army")
			)
			army = field_result.get("attackers", [])
			defender_army = field_result.get("defenders", [])
			_append_ai_battle_report(
				battle_reports, turn_number, "field", str(kingdom.get("name", "Держава")),
				str(defender.get("name", "Противник")), bool(field_result.get("victory", false)),
				attacker_before, army.size(), defenders_before, defender_army.size(),
				attacker_force_before, defender_force_before, attacker_leader, defender_leader,
				attacker_upgrades, defender_upgrades, "", 0.0,
				turn_number * 7919 + index * 101 + war_target_id,
				index, war_target_id
			)
			kingdom["army"] = army
			defender["army"] = defender_army
			_mark_field_battle_for_turn(kingdom, defender, turn_number)
			if bool(field_result.get("victory", false)):
				kingdom["army_cell"] = World.cell_to_array(World.array_to_cell(defender.get("army_cell", [])))
				kingdom["last_action"] = "Разбил полевую армию державы «%s»" % str(defender.get("name", "противника"))
				defender["last_action"] = "Полевая армия разбита"
			else:
				kingdom["army_cell"] = World.cell_to_array(current)
				kingdom["last_action"] = "Не смог прорвать полевую армию державы «%s»" % str(defender.get("name", "противника"))
				defender["last_action"] = "Отразил атаку полевой армии"
			kingdoms[war_target_id] = defender
			kingdoms[index] = kingdom
			if defender_army.is_empty():
				clear_war_orders_targeting_kingdom(kingdoms, war_target_id, "army")
			return str(kingdoms[index].get("last_action", kingdom["last_action"]))

		if war_target_kind == "city" and war_city_index >= 0:
			if war_target_id == DiplomacyCatalog.PLAYER_ID:
				if war_city_index >= player_cities.size():
					return "осада отменена: город больше не существует"
				var player_city: Dictionary = player_cities[war_city_index]
				var city_name := str(player_city.get("name", "город"))
				var defenders := ConquestCatalog.normalize_garrison(player_city.get("garrison", []))
				if defenders.is_empty():
					_capture_city_for_kingdom(kingdoms, index, DiplomacyCatalog.PLAYER_ID, war_city_index, player_cities, army, turn_number, diplomacy_relations)
					return "захватил незащищённый город «%s»" % city_name
				if player_city_defense_mode == "manual":
					kingdom["pending_player_siege"] = {
						"city_index": war_city_index,
						"turn": turn_number,
						"cell": player_city.get("cell", []),
					}
					kingdoms[index] = kingdom
					return "осадил город «%s» — ожидает ручную оборону" % city_name
				var attacker_force_before := _copy_ai_force(army)
				var defender_force_before := _copy_ai_force(defenders)
				var attacker_before := attacker_force_before.size()
				var defenders_before := defender_force_before.size()
				var attacker_leader_value: Variant = kingdom.get("hero", {})
				var attacker_leader: Dictionary = attacker_leader_value.duplicate(true) if attacker_leader_value is Dictionary else {}
				var attacker_upgrades_value: Variant = kingdom.get("army_upgrades", {})
				var attacker_upgrades: Dictionary = attacker_upgrades_value.duplicate(true) if attacker_upgrades_value is Dictionary else {}
				var player_result := _resolve_ai_siege_battle(
					army,
					defenders,
					turn_number,
					index * 31 + war_city_index,
					0,
					_get_hero_military_damage_bonus(kingdom, "army"),
					0.0
				)
				army = player_result.get("attackers", [])
				defenders = player_result.get("defenders", [])
				_append_ai_battle_report(
					battle_reports, turn_number, "siege", str(kingdom.get("name", "Держава")),
					"Гарнизон %s" % city_name, bool(player_result.get("victory", false)),
					attacker_before, army.size(), defenders_before, defenders.size(),
					attacker_force_before, defender_force_before, attacker_leader, {},
					attacker_upgrades, {}, "", 0.0,
					turn_number * 7919 + index * 101 + war_city_index,
					index, DiplomacyCatalog.PLAYER_ID
				)
				if bool(player_result.get("victory", false)):
					_capture_city_for_kingdom(kingdoms, index, DiplomacyCatalog.PLAYER_ID, war_city_index, player_cities, army, turn_number, diplomacy_relations)
					return "захватил город игрока «%s»" % city_name
				player_city["garrison"] = defenders
				player_cities[war_city_index] = player_city
				kingdom["army"] = army
				kingdom["army_cell"] = World.cell_to_array(current)
				kingdom["last_action"] = "Осада города «%s» отбита" % city_name
				kingdoms[index] = kingdom
				return "не смог взять город «%s»; защитники удержали стены" % city_name

			if war_target_id < 0 or war_target_id >= kingdoms.size():
				return "осада отменена: цель больше не существует"
			var city_owner: Dictionary = kingdoms[war_target_id]
			var enemy_cities: Array = city_owner.get("cities", [])
			if war_city_index >= enemy_cities.size():
				return "осада отменена: город больше не существует"
			var enemy_city: Dictionary = enemy_cities[war_city_index]
			var enemy_city_name := str(enemy_city.get("name", "город"))
			var city_defenders := ConquestCatalog.normalize_garrison(enemy_city.get("garrison", []))
			if city_defenders.is_empty():
				_capture_city_for_kingdom(kingdoms, index, war_target_id, war_city_index, player_cities, army, turn_number, diplomacy_relations)
				return "захватил город «%s» державы «%s»" % [enemy_city_name, str(city_owner.get("name", "соперника"))]
			var attacker_force_before := _copy_ai_force(army)
			var defender_force_before := _copy_ai_force(city_defenders)
			var attacker_before := attacker_force_before.size()
			var defenders_before := defender_force_before.size()
			var attacker_leader_value: Variant = kingdom.get("hero", {})
			var attacker_leader: Dictionary = attacker_leader_value.duplicate(true) if attacker_leader_value is Dictionary else {}
			var defender_leader_value: Variant = city_owner.get("hero", {})
			var defender_leader: Dictionary = defender_leader_value.duplicate(true) if defender_leader_value is Dictionary else {}
			var attacker_upgrades_value: Variant = kingdom.get("army_upgrades", {})
			var attacker_upgrades: Dictionary = attacker_upgrades_value.duplicate(true) if attacker_upgrades_value is Dictionary else {}
			var defender_upgrades_value: Variant = city_owner.get("army_upgrades", {})
			var defender_upgrades: Dictionary = defender_upgrades_value.duplicate(true) if defender_upgrades_value is Dictionary else {}
			var siege_result := _resolve_ai_siege_battle(
				army,
				city_defenders,
				turn_number,
				index * 37 + war_target_id * 7 + war_city_index,
				0,
				_get_hero_military_damage_bonus(kingdom, "army"),
				_get_hero_military_damage_bonus(city_owner, "city")
			)
			army = siege_result.get("attackers", [])
			city_defenders = siege_result.get("defenders", [])
			_append_ai_battle_report(
				battle_reports, turn_number, "siege", str(kingdom.get("name", "Держава")),
				"Гарнизон %s · %s" % [enemy_city_name, str(city_owner.get("name", "держава"))],
				bool(siege_result.get("victory", false)), attacker_before, army.size(),
				defenders_before, city_defenders.size(),
				attacker_force_before, defender_force_before, attacker_leader, defender_leader,
				attacker_upgrades, defender_upgrades, "", 0.0,
				turn_number * 7919 + index * 101 + war_target_id * 7 + war_city_index,
				index, war_target_id
			)
			if bool(siege_result.get("victory", false)):
				_capture_city_for_kingdom(kingdoms, index, war_target_id, war_city_index, player_cities, army, turn_number, diplomacy_relations)
				return "захватил город «%s» державы «%s»" % [enemy_city_name, str(city_owner.get("name", "соперника"))]
			enemy_city["garrison"] = city_defenders
			enemy_cities[war_city_index] = enemy_city
			city_owner["cities"] = enemy_cities
			kingdoms[war_target_id] = city_owner
			kingdom["army"] = army
			kingdom["army_cell"] = World.cell_to_array(current)
			kingdoms[index] = kingdom
			return "штурм города «%s» не удался; гарнизон удержал оборону" % enemy_city_name
		return ""

	if nearest_distance <= 1:
		return ""
	var cached_route_path: Array[int] = []
	var cached_route_path_value: Variant = kingdom.get("army_route_path", [])
	if cached_route_path_value is Array:
		for cached_route_cell_value in cached_route_path_value:
			if not SaveDataValidatorScript.is_integer_number(cached_route_cell_value):
				break
			cached_route_path.append(int(cached_route_cell_value))
	var cached_route_target_cell := World.array_to_cell(kingdom.get("army_route_path_target_cell", []), Vector2i(9999, 9999))
	var movement_step := _select_next_land_movement_step(
		current, target, kingdoms, player_cell, player_city_cells,
		player_outpost_cells, neutral_location_cells, world_seed, world_generation_version,
		bool(kingdom.get("army_route_detour_active", false)), cached_route_path, cached_route_target_cell
	)
	var best: Vector2i = movement_step.get("cell", Vector2i(9999, 9999))
	if not World.is_inside_world(best):
		var swap_result := _try_swap_peaceful_ai_armies(
			kingdom, index, kingdoms, current, target, player_cell, player_city_cells,
			diplomacy_relations, neutral_locations, turn_number, player_cities
		)
		if bool(swap_result.get("swapped", false)):
			best = swap_result.get("cell", Vector2i(9999, 9999))
			movement_step = {"cell": best, "pathfinding_active": false, "route_path": []}
	kingdom["army_route_detour_active"] = bool(movement_step.get("pathfinding_active", false))
	var remaining_route_path: Array[int] = []
	var remaining_route_value: Variant = movement_step.get("route_path", [])
	if remaining_route_value is Array:
		for remaining_route_cell_value in remaining_route_value:
			if SaveDataValidatorScript.is_integer_number(remaining_route_cell_value):
				remaining_route_path.append(int(remaining_route_cell_value))
	kingdom["army_route_path"] = remaining_route_path
	kingdom["army_route_path_target_cell"] = World.cell_to_array(target) if bool(kingdom["army_route_detour_active"]) and not remaining_route_path.is_empty() else []
	if best == current or best == Vector2i(9999, 9999):
		if war_active:
			var stall_count := clampi(int(kingdom.get("war_stall_count", 0)) + 1, 0, 999)
			kingdom["war_stall_count"] = stall_count
			kingdom["war_movement_status"] = "blocked"
			kingdom["war_movement_reason"] = "Не найден свободный сухопутный маршрут к цели; проверены соседние клетки и обходной путь"
			kingdom["last_action"] = "Армия остановлена: маршрут к военной цели заблокирован (%d)" % stall_count
			kingdoms[index] = kingdom
			if stall_count == 1 or posmod(stall_count, 3) == 0:
				return str(kingdom["last_action"])
		kingdoms[index] = kingdom
		return ""
	kingdom["army_cell"] = World.cell_to_array(best)
	if war_active:
		kingdom["war_movement_status"] = "marching"
		kingdom["war_stall_count"] = 0
		kingdom["war_movement_reason"] = ""
		kingdom["war_last_move_turn"] = turn_number
	kingdoms[index] = kingdom
	if pursuing_neutral:
		return "экспедиция движется к нейтральной точке"
	return "армия движется к военной цели"


static func _select_next_land_movement_step(
		start: Vector2i,
		target: Vector2i,
		kingdoms: Array[Dictionary],
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		player_outpost_cells: Array[Vector2i],
		neutral_location_cells: Array[Vector2i],
		world_seed: int,
		world_generation_version: int,
		force_pathfinding: bool = false,
		cached_route_path: Array[int] = [],
		cached_route_target_cell: Vector2i = Vector2i(9999, 9999)
) -> Dictionary:
	if not World.is_inside_world(start) or not World.is_inside_world(target):
		return {"cell": Vector2i(9999, 9999), "pathfinding_active": force_pathfinding, "route_path": []}
	if force_pathfinding and cached_route_target_cell == target and not cached_route_path.is_empty():
		var cached_next_cell := World.decode_cell(cached_route_path[0])
		var cached_step_is_valid := World.is_inside_world(cached_next_cell) and World.hex_distance(start, cached_next_cell) == 1
		if cached_step_is_valid:
			cached_step_is_valid = World.terrain_at(cached_next_cell, world_seed, world_generation_version) != "water"
		if cached_step_is_valid:
			cached_step_is_valid = not neutral_location_cells.has(cached_next_cell)
		if cached_step_is_valid:
			cached_step_is_valid = not _cell_occupied(cached_next_cell, kingdoms, player_cell, player_city_cells, player_outpost_cells)
		if cached_step_is_valid:
			var remaining_cached_path: Array[int] = []
			for path_index in range(1, cached_route_path.size()):
				remaining_cached_path.append(cached_route_path[path_index])
			return {
				"cell": cached_next_cell,
				"pathfinding_active": true,
				"route_path": remaining_cached_path,
				"used_cached_route": true,
			}
	if force_pathfinding:
		var forced_path := _find_land_path_cell_ids(
			start, target, kingdoms, player_cell, player_city_cells,
			player_outpost_cells, neutral_location_cells, world_seed, world_generation_version
		)
		var forced_next_cell := World.decode_cell(forced_path[0]) if not forced_path.is_empty() else Vector2i(9999, 9999)
		var forced_remaining_path: Array[int] = []
		for path_index in range(1, forced_path.size()):
			forced_remaining_path.append(forced_path[path_index])
		return {
			"cell": forced_next_cell,
			"pathfinding_active": true,
			"route_path": forced_remaining_path,
			"used_cached_route": false,
		}
	var current_distance := World.hex_distance(start, target)
	var best := start
	var best_distance := current_distance
	for offset in World.neighbors():
		var candidate := start + offset
		if not World.is_inside_world(candidate) or World.terrain_at(candidate, world_seed, world_generation_version) == "water":
			continue
		if neutral_location_cells.has(candidate):
			continue
		if _cell_occupied(candidate, kingdoms, player_cell, player_city_cells, player_outpost_cells):
			continue
		var distance := World.hex_distance(candidate, target)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	if best != start:
		return {"cell": best, "pathfinding_active": false, "route_path": [], "used_cached_route": false}
	# Once greedy movement reaches a local minimum, compute a route once and cache
	# the remaining cell IDs. Later turns reuse the next valid cell instead of rerunning BFS.
	var route_path := _find_land_path_cell_ids(
		start, target, kingdoms, player_cell, player_city_cells,
		player_outpost_cells, neutral_location_cells, world_seed, world_generation_version
	)
	var next_cell := World.decode_cell(route_path[0]) if not route_path.is_empty() else Vector2i(9999, 9999)
	var remaining_path: Array[int] = []
	for path_index in range(1, route_path.size()):
		remaining_path.append(route_path[path_index])
	return {
		"cell": next_cell,
		"pathfinding_active": true,
		"route_path": remaining_path,
		"used_cached_route": false,
	}


static func _find_land_path_cell_ids(
		start: Vector2i,
		target: Vector2i,
		kingdoms: Array[Dictionary],
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		player_outpost_cells: Array[Vector2i],
		neutral_location_cells: Array[Vector2i],
		world_seed: int,
		world_generation_version: int
) -> Array[int]:
	var route_path: Array[int] = []
	if not World.is_inside_world(start) or not World.is_inside_world(target):
		return route_path
	var start_id := World.encode_cell(start)
	if start_id < 0:
		return route_path
	var queue: Array[int] = [start_id]
	var parents: Dictionary = {start_id: -1}
	var neutral_blocked: Dictionary = {}
	for neutral_cell in neutral_location_cells:
		var neutral_id := World.encode_cell(neutral_cell)
		if neutral_id >= 0:
			neutral_blocked[neutral_id] = true
	var queue_index := 0
	var goal_id := -1
	var visited_count := 0
	var max_search_cells := 1 + 3 * World.WORLD_RADIUS * (World.WORLD_RADIUS + 1)
	var neighbor_offsets := World.neighbors()
	while queue_index < queue.size() and visited_count < max_search_cells:
		var current_id := queue[queue_index]
		queue_index += 1
		visited_count += 1
		var current_cell := World.decode_cell(current_id)
		if current_id != start_id and World.hex_distance(current_cell, target) <= 1:
			goal_id = current_id
			break
		for offset in neighbor_offsets:
			var candidate := current_cell + offset
			if not World.is_inside_world(candidate) or World.terrain_at(candidate, world_seed, world_generation_version) == "water":
				continue
			var candidate_id := World.encode_cell(candidate)
			if candidate_id < 0 or parents.has(candidate_id) or neutral_blocked.has(candidate_id):
				continue
			if _cell_occupied(candidate, kingdoms, player_cell, player_city_cells, player_outpost_cells):
				continue
			parents[candidate_id] = current_id
			queue.append(candidate_id)
	if goal_id < 0:
		return route_path
	var reversed_path: Array[int] = []
	var cursor_id := goal_id
	while cursor_id != start_id:
		if cursor_id < 0:
			return []
		reversed_path.append(cursor_id)
		cursor_id = int(parents.get(cursor_id, -1))
	if reversed_path.is_empty():
		return route_path
	reversed_path.reverse()
	return reversed_path


static func _find_next_land_path_step(
		start: Vector2i,
		target: Vector2i,
		kingdoms: Array[Dictionary],
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		player_outpost_cells: Array[Vector2i],
		neutral_location_cells: Array[Vector2i],
		world_seed: int,
		world_generation_version: int
) -> Vector2i:
	var route_path := _find_land_path_cell_ids(
		start, target, kingdoms, player_cell, player_city_cells,
		player_outpost_cells, neutral_location_cells, world_seed, world_generation_version
	)
	return World.decode_cell(route_path[0]) if not route_path.is_empty() else Vector2i(9999, 9999)


static func _copy_ai_force(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for unit_value in value:
			if not unit_value is Dictionary:
				continue
			var role := str(unit_value.get("role", UnitCatalog.ROLE_MELEE))
			if not UnitCatalog.is_valid_role(role):
				continue
			var maximum := UnitCatalog.get_max_health(role)
			var health := clampf(float(unit_value.get("health", maximum)), 0.0, maximum)
			if health <= 0.0:
				continue
			result.append({
				"role": role,
				"health": health,
				"experience": clampi(int(unit_value.get("experience", 0)), 0, 999999),
			})
	return result


static func _append_ai_battle_report(
		reports: Array[Dictionary],
		turn_number: int,
		battle_type: String,
		attacker_name: String,
		defender_name: String,
		attacker_won: bool,
		attacker_before: int,
		attacker_after: int,
		defender_before: int,
		defender_after: int,
		attacker_force: Array = [],
		defender_force: Array = [],
		attacker_leader: Dictionary = {},
		defender_leader: Dictionary = {},
		attacker_upgrades: Dictionary = {},
		defender_upgrades: Dictionary = {},
		location_type: String = "",
		guardian_health: float = 0.0,
		battle_seed: int = 0,
		attacker_kingdom_id: int = -1,
		defender_kingdom_id: int = -1
) -> void:
	reports.append({
		"turn": maxi(1, turn_number),
		"battle_type": battle_type,
		"attacker_name": attacker_name,
		"defender_name": defender_name,
		"attacker_won": attacker_won,
		"attacker_before": maxi(0, attacker_before),
		"attacker_after": maxi(0, attacker_after),
		"defender_before": maxi(0, defender_before),
		"defender_after": maxi(0, defender_after),
		"attacker_losses": maxi(0, attacker_before - attacker_after),
		"defender_losses": maxi(0, defender_before - defender_after),
		# Exact pre-contact records make it possible to play the same forces
		# through the production 3D tactical scene without mutating the world.
		"attacker_force": attacker_force.duplicate(true),
		"defender_force": defender_force.duplicate(true),
		"attacker_leader": attacker_leader.duplicate(true),
		"defender_leader": defender_leader.duplicate(true),
		"attacker_upgrades": attacker_upgrades.duplicate(true),
		"defender_upgrades": defender_upgrades.duplicate(true),
		"location_type": location_type,
		"guardian_health": maxf(0.0, guardian_health),
		"battle_seed": battle_seed,
		# Stable identity is authoritative; names are display-only and can collide.
		"attacker_kingdom_id": attacker_kingdom_id,
		"defender_kingdom_id": defender_kingdom_id,
	})


static func _get_wall_siege_damage_multiplier(wall_level: int) -> float:
	var reduction := clampf(float(clampi(wall_level, 0, CitySiegeCatalog.MAX_WALL_LEVEL)) * CitySiegeCatalog.WALL_DAMAGE_REDUCTION_PER_LEVEL, 0.0, CitySiegeCatalog.WALL_MAX_DAMAGE_REDUCTION)
	return 1.0 - reduction


static func _resolve_ai_siege_battle(
		attacker_source: Array,
		defender_source: Array,
		turn_number: int,
		seed_offset: int,
		defender_wall_level: int = 0,
		attacker_hero_damage_bonus: float = 0.0,
		defender_hero_damage_bonus: float = 0.0
) -> Dictionary:
	var attackers := _copy_ai_force(attacker_source)
	var defenders := _copy_ai_force(defender_source)
	for round_index in range(28):
		if attackers.is_empty() or defenders.is_empty():
			break
		var attackers_first := posmod(round_index + turn_number + seed_offset, 2) == 0
		if attackers_first:
			for unit in attackers:
				if defenders.is_empty():
					break
				_damage_weakest_unit(defenders, _get_strategic_unit_damage(unit) * (1.0 + attacker_hero_damage_bonus) * _get_wall_siege_damage_multiplier(defender_wall_level))
			_cleanup_dead_units(defenders)
			for unit in defenders:
				if attackers.is_empty():
					break
				_damage_weakest_unit(attackers, _get_strategic_unit_damage(unit) * (1.0 + defender_hero_damage_bonus))
			_cleanup_dead_units(attackers)
		else:
			for unit in defenders:
				if attackers.is_empty():
					break
				_damage_weakest_unit(attackers, _get_strategic_unit_damage(unit) * (1.0 + defender_hero_damage_bonus))
			_cleanup_dead_units(attackers)
			for unit in attackers:
				if defenders.is_empty():
					break
				_damage_weakest_unit(defenders, _get_strategic_unit_damage(unit) * (1.0 + attacker_hero_damage_bonus) * _get_wall_siege_damage_multiplier(defender_wall_level))
			_cleanup_dead_units(defenders)
	return {
		"attackers": attackers,
		"defenders": defenders,
		"victory": not attackers.is_empty() and defenders.is_empty(),
	}


static func _capture_city_for_kingdom(
		kingdoms: Array[Dictionary],
		attacker_id: int,
		defender_id: int,
		city_index: int,
		player_cities: Array[Dictionary],
		attacker_survivors: Array[Dictionary],
		turn_number: int,
		diplomacy_relations: Dictionary
) -> void:
	if attacker_id < 0 or attacker_id >= kingdoms.size():
		return
	var source_city: Dictionary = {}
	if defender_id == DiplomacyCatalog.PLAYER_ID:
		if city_index < 0 or city_index >= player_cities.size():
			return
		source_city = player_cities[city_index].duplicate(true)
		player_cities.remove_at(city_index)
		for city_id in range(player_cities.size()):
			player_cities[city_id]["id"] = city_id
	else:
		if defender_id < 0 or defender_id >= kingdoms.size():
			return
		var defender: Dictionary = kingdoms[defender_id]
		var defender_cities: Array = defender.get("cities", [])
		if city_index < 0 or city_index >= defender_cities.size():
			return
		source_city = defender_cities[city_index].duplicate(true)
		defender_cities.remove_at(city_index)
		for city_id in range(defender_cities.size()):
			defender_cities[city_id]["id"] = city_id
		defender["cities"] = defender_cities
		defender["last_action"] = "Потерял город: %s" % str(source_city.get("name", "город"))
		if defender_cities.is_empty():
			defender["alive"] = false
			defender["army"] = []
			defender["outposts"] = []
			defender["arcane_victory_progress"] = 0
			defender["last_action"] = "Королевство уничтожено"
			clear_eliminated_kingdom_orders(defender)
			DiplomacyCatalog.eliminate_kingdom(diplomacy_relations, defender_id, kingdoms.size(), turn_number)
		kingdoms[defender_id] = defender

	var removed_city_cell := World.array_to_cell(source_city.get("cell", []), Vector2i(9999, 9999))
	remap_war_city_orders_after_city_removal(kingdoms, defender_id, city_index, removed_city_cell)
	if defender_id != DiplomacyCatalog.PLAYER_ID and not bool(kingdoms[defender_id].get("alive", true)):
		# A defeated realm no longer owns any strategic objective. Clear every
		# remaining order that still refers to its army or cities.
		clear_war_orders_targeting_kingdom(kingdoms, defender_id)

	var attacker: Dictionary = kingdoms[attacker_id]
	var attacker_cities: Array = attacker.get("cities", [])
	var captured_city := source_city.duplicate(true)
	captured_city["id"] = attacker_cities.size()
	# Siege progress belongs to the former owner/war context and cannot transfer with the settlement.
	captured_city["siege_state"] = {}
	# Capital identity belongs to the owning realm; a captured city is a capital only if it occupies the attacker's saved capital cell.
	var attacker_capital_cell := World.array_to_cell(attacker.get("capital_cell", []), Vector2i(9999, 9999))
	var captured_city_cell := World.array_to_cell(source_city.get("cell", []), Vector2i(9999, 9999))
	captured_city["is_capital"] = World.is_inside_world(attacker_capital_cell) and captured_city_cell == attacker_capital_cell
	var garrison: Array[Dictionary] = []
	var remaining_army: Array[Dictionary] = []
	for unit_index in range(attacker_survivors.size()):
		if unit_index < ConquestCatalog.GARRISON_CAPACITY:
			garrison.append(attacker_survivors[unit_index].duplicate(true))
		else:
			remaining_army.append(attacker_survivors[unit_index].duplicate(true))
	captured_city["garrison"] = garrison
	attacker_cities.append(captured_city)
	attacker["cities"] = attacker_cities
	attacker["army"] = remaining_army
	attacker["army_cell"] = source_city.get("cell", attacker.get("army_cell", []))
	attacker["last_action"] = "Захватил город %s" % str(captured_city.get("name", "соперника"))
	kingdoms[attacker_id] = attacker




static func _advance_city_siege(
		attacker_kingdom: Dictionary,
		kingdoms: Array[Dictionary],
		defender_id: int,
		city_index: int,
		attacker_cell: Vector2i,
		turn_number: int,
		world_seed: int,
		world_generation_version: int,
		diplomacy_relations: Dictionary,
		player_cities: Array[Dictionary],
		player_city_defense_mode: String = "auto",
		battle_reports: Array[Dictionary] = []
) -> String:
	var attacker_id := int(attacker_kingdom.get("id", -1))
	var defender_is_player := defender_id == DiplomacyCatalog.PLAYER_ID
	if (not defender_is_player and (defender_id < 0 or defender_id >= kingdoms.size())) or city_index < 0:
		return "осада отменена: город больше не существует"
	var defender_kingdom: Dictionary = {}
	var defender_cities: Array = []
	if defender_is_player:
		defender_cities = player_cities
	else:
		defender_kingdom = kingdoms[defender_id]
		var defender_cities_value: Variant = defender_kingdom.get("cities", [])
		if not defender_cities_value is Array:
			return "осада отменена: город больше не существует"
		defender_cities = defender_cities_value
	if city_index >= defender_cities.size():
		return "осада отменена: город больше не существует"
	var city_value: Variant = defender_cities[city_index]
	if not city_value is Dictionary:
		return "осада отменена: запись города повреждена"
	var city: Dictionary = city_value
	var city_name := str(city.get("name", "город"))
	var existing_siege_state := CitySiegeCatalog.normalize_siege_state(city.get("siege_state", {}))
	if not existing_siege_state.is_empty() and int(existing_siege_state.get("attacker_id", -99)) != attacker_id:
		var existing_owner_is_active := StrategicAI._is_city_sieged_by_other(
			city, defender_id, attacker_id, kingdoms, diplomacy_relations
		)
		if not existing_owner_is_active:
			# A siege whose army was destroyed, left the city, or made peace no longer
			# reserves this settlement. Clear it before a later front tries to advance.
			city["siege_state"] = {}
			defender_cities[city_index] = city
			if defender_is_player:
				player_cities[city_index] = city
			else:
				defender_kingdom["cities"] = defender_cities
				kingdoms[defender_id] = defender_kingdom
	var attacker_force_value: Variant = attacker_kingdom.get("army", [])
	var defender_force_value: Variant = city.get("garrison", [])
	var attacker_strength := CitySiegeCatalog.get_force_strength(attacker_force_value)
	var defender_strength := CitySiegeCatalog.get_force_strength(defender_force_value)
	var wall_level := CitySiegeCatalog.get_wall_level(city)
	if _should_recall_siege_for_rear_threat(attacker_kingdom, kingdoms, diplomacy_relations, turn_number):
		city["siege_state"] = {}
		defender_cities[city_index] = city
		if defender_is_player:
			player_cities[city_index] = city
		else:
			defender_kingdom["cities"] = defender_cities
			kingdoms[defender_id] = defender_kingdom
		attacker_kingdom["war_target_kingdom_id"] = -99
		attacker_kingdom["war_target_kind"] = ""
		attacker_kingdom["war_target_city_index"] = -1
		attacker_kingdom["war_target_cell"] = []
		attacker_kingdom["war_target_key"] = ""
		attacker_kingdom["war_target_lock_until_turn"] = 0
		var retreat_anchor := _get_siege_retreat_anchor(attacker_kingdom, attacker_cell)
		var retreat_cell := attacker_cell
		var retreat_distance := World.hex_distance(attacker_cell, retreat_anchor)
		for offset in World.neighbors():
			var candidate := attacker_cell + offset
			if not World.is_inside_world(candidate) or World.terrain_at(candidate, world_seed, world_generation_version) == "water":
				continue
			var distance := World.hex_distance(candidate, retreat_anchor)
			if distance < retreat_distance and not _cell_occupied(candidate, kingdoms, Vector2i(9999, 9999), [], []):
				retreat_cell = candidate
				retreat_distance = distance
		attacker_kingdom["army_cell"] = World.cell_to_array(retreat_cell)
		attacker_kingdom["last_action"] = "Снял осаду %s из-за угрозы в тылу" % city_name
		kingdoms[attacker_id] = attacker_kingdom
		return str(attacker_kingdom["last_action"])

	var relief_strength := _get_player_siege_relief_strength(city, attacker_id, kingdoms, diplomacy_relations, turn_number) if defender_is_player else _get_siege_relief_strength(defender_id, attacker_id, city, kingdoms, diplomacy_relations, turn_number)
	var protected_defender_strength := defender_strength * (1.0 + float(wall_level) * CitySiegeCatalog.WALL_DEFENSE_PER_LEVEL)
	var siege_result := CitySiegeCatalog.advance_siege(city, attacker_id, turn_number, attacker_strength, protected_defender_strength, wall_level, relief_strength)
	var outcome := str(siege_result.get("outcome", "active"))
	var progress := float(siege_result.get("progress", 0.0))
	var ticks := int(siege_result.get("ticks", 0))
	if outcome == "contested":
		if defender_is_player:
			player_cities[city_index] = city
		else:
			defender_kingdom["cities"] = defender_cities
			kingdoms[defender_id] = defender_kingdom
		attacker_kingdom["war_movement_status"] = "blocked"
		attacker_kingdom["war_movement_reason"] = "Подступы к городу заняты другой осаждающей армией"
		attacker_kingdom["last_action"] = "Ожидает освобождения подступов к городу «%s» другой армией" % city_name
		kingdoms[attacker_id] = attacker_kingdom
		return str(attacker_kingdom["last_action"])
	if outcome == "relieved":
		attacker_kingdom["siege_retry_target_key"] = "%d:%d" % [defender_id, city_index]
		attacker_kingdom["siege_retry_after_turn"] = turn_number + CitySiegeCatalog.SIEGE_RETRY_COOLDOWN_TURNS
		attacker_kingdom["war_target_lock_until_turn"] = 0
		attacker_kingdom["war_target_kind"] = ""
		attacker_kingdom["war_target_kingdom_id"] = -99
		attacker_kingdom["war_target_city_index"] = -1
		attacker_kingdom["war_target_cell"] = []
		attacker_kingdom["war_target_key"] = ""
		defender_cities[city_index] = city
		if defender_is_player:
			player_cities[city_index] = city
		else:
			defender_kingdom["cities"] = defender_cities
			kingdoms[defender_id] = defender_kingdom
		attacker_kingdom["army_cell"] = World.cell_to_array(attacker_cell)
		attacker_kingdom["last_action"] = "Союзники сняли осаду города «%s»" % city_name
		kingdoms[attacker_id] = attacker_kingdom
		return str(attacker_kingdom["last_action"])

	if outcome != "relief" and CitySiegeCatalog.can_accept_tribute(city, attacker_strength, protected_defender_strength, ticks, wall_level):
		var tribute := CitySiegeCatalog.get_tribute_amount(city, wall_level)
		if tribute > 0:
			city["gold"] = maxi(0, int(city.get("gold", 0)) - tribute)
			var attacker_cities_value: Variant = attacker_kingdom.get("cities", [])
			if attacker_cities_value is Array and not attacker_cities_value.is_empty() and attacker_cities_value[0] is Dictionary:
				var attacker_cities: Array = attacker_cities_value
				attacker_cities[0]["gold"] = maxi(0, int(attacker_cities[0].get("gold", 0))) + tribute
				attacker_kingdom["cities"] = attacker_cities
			DiplomacyCatalog.set_treaty(diplomacy_relations, defender_id, attacker_id, "tribute", turn_number, CitySiegeCatalog.SIEGE_TRIBUTE_TREATY_TURNS, attacker_id)
			attacker_kingdom["siege_retry_target_key"] = "%d:%d" % [defender_id, city_index]
			attacker_kingdom["siege_retry_after_turn"] = turn_number + CitySiegeCatalog.SIEGE_TRIBUTE_TREATY_TURNS
			attacker_kingdom["war_target_lock_until_turn"] = 0
			attacker_kingdom["war_target_kind"] = ""
			attacker_kingdom["war_target_kingdom_id"] = -99
			attacker_kingdom["war_target_city_index"] = -1
			attacker_kingdom["war_target_cell"] = []
			attacker_kingdom["war_target_key"] = ""
			city["siege_state"] = {}
			defender_cities[city_index] = city
			if defender_is_player:
				player_cities[city_index] = city
			else:
				defender_kingdom["cities"] = defender_cities
				defender_kingdom["last_action"] = "Откупился данью %d золота от осады «%s»" % [tribute, city_name]
			attacker_kingdom["army_cell"] = World.cell_to_array(attacker_cell)
			var payer_name := str(defender_kingdom.get("name", "игрока")) if not defender_is_player else "игрока"
			attacker_kingdom["last_action"] = "Получил дань %d золота от державы «%s»" % [tribute, payer_name]
			if not defender_is_player:
				kingdoms[defender_id] = defender_kingdom
			kingdoms[attacker_id] = attacker_kingdom
			return str(attacker_kingdom["last_action"])

	if outcome == "surrender":
		city["siege_state"] = {}
		var final_defenders := ConquestCatalog.normalize_garrison(city.get("garrison", []))
		if defender_is_player and player_city_defense_mode == "manual" and not final_defenders.is_empty():
			player_cities[city_index] = city
			attacker_kingdom["pending_player_siege"] = {
				"city_index": city_index,
				"turn": turn_number,
				"cell": city.get("cell", []),
			}
			attacker_kingdom["last_action"] = "Осада города «%s» завершена; ожидается ручной штурм" % city_name
			kingdoms[attacker_id] = attacker_kingdom
			return str(attacker_kingdom["last_action"])
		if final_defenders.is_empty():
			defender_cities[city_index] = city
			if defender_is_player:
				player_cities[city_index] = city
			else:
				defender_kingdom["cities"] = defender_cities
				kingdoms[defender_id] = defender_kingdom
			_capture_city_for_kingdom(kingdoms, attacker_id, defender_id, city_index, player_cities, _copy_ai_force(attacker_force_value), turn_number, diplomacy_relations)
			return "Захватил город «%s»: капитуляция после %d ходов осады" % [city_name, ticks]

		var attacker_force_before := _copy_ai_force(attacker_force_value)
		var defender_force_before := _copy_ai_force(final_defenders)
		var attacker_leader_value: Variant = attacker_kingdom.get("hero", {})
		var attacker_leader: Dictionary = attacker_leader_value.duplicate(true) if attacker_leader_value is Dictionary else {}
		var defender_leader_value: Variant = defender_kingdom.get("hero", {}) if not defender_is_player else {}
		var defender_leader: Dictionary = defender_leader_value.duplicate(true) if defender_leader_value is Dictionary else {}
		var attacker_upgrades_value: Variant = attacker_kingdom.get("army_upgrades", {})
		var attacker_upgrades: Dictionary = attacker_upgrades_value.duplicate(true) if attacker_upgrades_value is Dictionary else {}
		var defender_upgrades_value: Variant = defender_kingdom.get("army_upgrades", {}) if not defender_is_player else {}
		var defender_upgrades: Dictionary = defender_upgrades_value.duplicate(true) if defender_upgrades_value is Dictionary else {}
		var siege_seed_offset := attacker_id * 31 + city_index if defender_is_player else attacker_id * 37 + defender_id * 7 + city_index
		var assault_result := _resolve_ai_siege_battle(
			attacker_force_before,
			defender_force_before,
			turn_number,
			siege_seed_offset,
			wall_level,
			_get_hero_military_damage_bonus(attacker_kingdom, "army"),
			_get_hero_military_damage_bonus(defender_kingdom, "city") if not defender_is_player else 0.0
		)
		var surviving_attackers: Array[Dictionary] = assault_result.get("attackers", [])
		var surviving_defenders: Array[Dictionary] = assault_result.get("defenders", [])
		_append_ai_battle_report(
			battle_reports, turn_number, "siege", str(attacker_kingdom.get("name", "Держава")),
			("Гарнизон %s" % city_name) if defender_is_player else ("Гарнизон %s · %s" % [city_name, str(defender_kingdom.get("name", "держава"))]),
			bool(assault_result.get("victory", false)), attacker_force_before.size(), surviving_attackers.size(),
			defender_force_before.size(), surviving_defenders.size(), attacker_force_before, defender_force_before,
			attacker_leader, defender_leader, attacker_upgrades, defender_upgrades, "", 0.0,
			turn_number * 7919 + attacker_id * 101 + siege_seed_offset,
			attacker_id, DiplomacyCatalog.PLAYER_ID if defender_is_player else defender_id
		)
		city["garrison"] = surviving_defenders
		defender_cities[city_index] = city
		if defender_is_player:
			player_cities[city_index] = city
		else:
			defender_kingdom["cities"] = defender_cities
			kingdoms[defender_id] = defender_kingdom
		if bool(assault_result.get("victory", false)):
			_capture_city_for_kingdom(kingdoms, attacker_id, defender_id, city_index, player_cities, surviving_attackers, turn_number, diplomacy_relations)
			return "Захватил город «%s» после %d ходов осады и штурма" % [city_name, ticks]
		attacker_kingdom["army"] = surviving_attackers
		attacker_kingdom["army_cell"] = World.cell_to_array(attacker_cell)
		attacker_kingdom["siege_retry_target_key"] = "%d:%d" % [defender_id, city_index]
		attacker_kingdom["siege_retry_after_turn"] = turn_number + CitySiegeCatalog.SIEGE_RETRY_COOLDOWN_TURNS
		attacker_kingdom["war_target_kind"] = ""
		attacker_kingdom["war_target_kingdom_id"] = -99
		attacker_kingdom["war_target_city_index"] = -1
		attacker_kingdom["war_target_cell"] = []
		attacker_kingdom["war_target_key"] = ""
		attacker_kingdom["war_target_lock_until_turn"] = 0
		attacker_kingdom["last_action"] = "Штурм города «%s» отражён; осада прекращена" % city_name
		kingdoms[attacker_id] = attacker_kingdom
		return str(attacker_kingdom["last_action"])

	defender_cities[city_index] = city
	if defender_is_player:
		player_cities[city_index] = city
	else:
		defender_kingdom["cities"] = defender_cities
		defender_kingdom["last_action"] = "Обороняет «%s»: осада %d%% · стены %d/3" % [city_name, roundi(progress), wall_level]
	attacker_kingdom["army_cell"] = World.cell_to_array(attacker_cell)
	attacker_kingdom["last_action"] = ("Начал осаду города «%s»" if bool(siege_result.get("started", false)) else "Продолжает осаду «%s»: %d%%") % ([city_name] if bool(siege_result.get("started", false)) else [city_name, roundi(progress)])
	if not defender_is_player:
		kingdoms[defender_id] = defender_kingdom
	kingdoms[attacker_id] = attacker_kingdom
	return str(attacker_kingdom["last_action"])


@warning_ignore("unused_parameter")
static func _cleanup_orphaned_sieges(kingdoms: Array[Dictionary], player_cities: Array[Dictionary], player_cell: Vector2i) -> void:
	for defender_id in range(-1, kingdoms.size()):
		var cities: Array = []
		if defender_id == DiplomacyCatalog.PLAYER_ID:
			cities = player_cities
		else:
			var city_values: Variant = kingdoms[defender_id].get("cities", [])
			if not city_values is Array:
				continue
			cities = city_values
		for city_index in range(cities.size()):
			if not cities[city_index] is Dictionary:
				continue
			var city: Dictionary = cities[city_index]
			var city_cell := World.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
			var state := CitySiegeCatalog.normalize_siege_state(city.get("siege_state", {}))
			if state.is_empty():
				continue
			var attacker_id := int(state.get("attacker_id", -1))
			if attacker_id == CitySiegeCatalog.PLAYER_ATTACKER_ID:
				# Player siege ownership is tied to a player_armies record. CampaignState
				# validates that roster after the AI turn; player_cell is only the selected army.
				continue
			if attacker_id < 0 or attacker_id >= kingdoms.size():
				city["siege_state"] = {}
				cities[city_index] = city
				continue
			var attacker: Dictionary = kingdoms[attacker_id]
			var attacker_cell := World.array_to_cell(attacker.get("army_cell", []), Vector2i(9999, 9999))
			var attacker_army: Variant = attacker.get("army", [])
			var invalid_attacker: bool = not bool(attacker.get("alive", true)) or not attacker_army is Array or attacker_army.is_empty()
			var army_left_siege := not World.is_inside_world(attacker_cell) or not World.is_inside_world(city_cell) or World.hex_distance(attacker_cell, city_cell) > 1
			if invalid_attacker or army_left_siege:
				city["siege_state"] = {}
				cities[city_index] = city
		if defender_id != DiplomacyCatalog.PLAYER_ID:
			var defender: Dictionary = kingdoms[defender_id]
			defender["cities"] = cities
			kingdoms[defender_id] = defender


static func _clear_owned_siege_state(
		defender_id_value: Variant,
		city_index: int,
		attacker_id: int,
		kingdoms: Array[Dictionary],
		player_cities: Array[Dictionary] = []
) -> void:
	var defender_id := int(defender_id_value)
	if city_index < 0:
		return
	var cities: Array = []
	var defender: Dictionary = {}
	var is_player_defender := defender_id == DiplomacyCatalog.PLAYER_ID
	if is_player_defender:
		cities = player_cities
	else:
		if defender_id < 0 or defender_id >= kingdoms.size():
			return
		defender = kingdoms[defender_id]
		var cities_value: Variant = defender.get("cities", [])
		if not cities_value is Array:
			return
		cities = cities_value
	if city_index >= cities.size() or not cities[city_index] is Dictionary:
		return
	var city: Dictionary = cities[city_index]
	var state := CitySiegeCatalog.normalize_siege_state(city.get("siege_state", {}))
	if int(state.get("attacker_id", -1)) != attacker_id:
		return
	city["siege_state"] = {}
	cities[city_index] = city
	if is_player_defender:
		player_cities[city_index] = city
	else:
		defender["cities"] = cities
		kingdoms[defender_id] = defender


static func _get_player_siege_relief_strength(
		city: Dictionary,
		attacker_id: int,
		kingdoms: Array[Dictionary],
		diplomacy_relations: Dictionary,
		turn_number: int
) -> float:
	var city_cell := World.array_to_cell(city.get("cell", []))
	var relief := 0.0
	for ally_index in range(kingdoms.size()):
		if ally_index == attacker_id:
			continue
		var relation := DiplomacyCatalog.get_record(diplomacy_relations, DiplomacyCatalog.PLAYER_ID, ally_index)
		if str(relation.get("treaty", "peace")) != "alliance" or not DiplomacyCatalog.treaty_is_active(relation, turn_number):
			continue
		var ally: Dictionary = kingdoms[ally_index]
		if not bool(ally.get("alive", true)):
			continue
		var ally_cell := World.array_to_cell(ally.get("army_cell", []), Vector2i(9999, 9999))
		if World.is_inside_world(ally_cell) and World.hex_distance(ally_cell, city_cell) <= CitySiegeCatalog.SIEGE_RELIEF_RANGE:
			relief += CitySiegeCatalog.get_force_strength(ally.get("army", []))
	return relief


static func _get_siege_relief_strength(
		defender_id: int,
		attacker_id: int,
		city: Dictionary,
		kingdoms: Array[Dictionary],
		diplomacy_relations: Dictionary,
		turn_number: int
) -> float:
	var city_cell := World.array_to_cell(city.get("cell", []))
	var relief := 0.0
	for ally_index in range(kingdoms.size()):
		if ally_index == defender_id or ally_index == attacker_id:
			continue
		var relation := DiplomacyCatalog.get_record(diplomacy_relations, defender_id, ally_index)
		if str(relation.get("treaty", "peace")) != "alliance" or not DiplomacyCatalog.treaty_is_active(relation, turn_number):
			continue
		var ally: Dictionary = kingdoms[ally_index]
		if not bool(ally.get("alive", true)):
			continue
		var ally_cell := World.array_to_cell(ally.get("army_cell", []), Vector2i(9999, 9999))
		if World.is_inside_world(ally_cell) and World.hex_distance(ally_cell, city_cell) <= CitySiegeCatalog.SIEGE_RELIEF_RANGE:
			relief += CitySiegeCatalog.get_force_strength(ally.get("army", []))
	return relief


static func _get_siege_rear_threat_cells(attacker: Dictionary) -> Array[Vector2i]:
	var capital := World.array_to_cell(attacker.get("capital_cell", []), Vector2i(9999, 9999))
	var owned_city_cells: Array[Vector2i] = []
	var capital_is_owned := false
	var cities_value: Variant = attacker.get("cities", [])
	if cities_value is Array:
		for city_value in cities_value:
			if not city_value is Dictionary:
				continue
			var city_cell := World.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
			if not World.is_inside_world(city_cell):
				continue
			if not owned_city_cells.has(city_cell):
				owned_city_cells.append(city_cell)
			if city_cell == capital:
				capital_is_owned = true
	if capital_is_owned:
		return [capital]
	# Once the historic capital has been lost, the remaining settlements become
	# the realm's actual defensive anchors. Do not recall toward a city that is
	# no longer owned, and do not leave the last surviving city exposed.
	if not owned_city_cells.is_empty():
		return owned_city_cells
	if World.is_inside_world(capital):
		return [capital]
	return []


static func _has_owned_siege_capital(attacker: Dictionary) -> bool:
	var capital := World.array_to_cell(attacker.get("capital_cell", []), Vector2i(9999, 9999))
	var cities_value: Variant = attacker.get("cities", [])
	if not cities_value is Array or not World.is_inside_world(capital):
		return false
	for city_value in cities_value:
		if not city_value is Dictionary:
			continue
		if World.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999)) == capital:
			return true
	return false


static func _get_siege_retreat_anchor(attacker: Dictionary, attacker_cell: Vector2i) -> Vector2i:
	var protected_cells := _get_siege_rear_threat_cells(attacker)
	if protected_cells.is_empty():
		return attacker_cell
	var best_cell := protected_cells[0]
	var best_distance := World.hex_distance(attacker_cell, best_cell)
	for city_cell in protected_cells:
		var distance := World.hex_distance(attacker_cell, city_cell)
		if distance < best_distance:
			best_distance = distance
			best_cell = city_cell
	return best_cell


@warning_ignore("unused_parameter")
static func _should_recall_siege_for_rear_threat(attacker: Dictionary, kingdoms: Array[Dictionary], diplomacy_relations: Dictionary, turn_number: int) -> bool:
	var attacker_id := int(attacker.get("id", -1))
	var protected_cells := _get_siege_rear_threat_cells(attacker)
	if protected_cells.is_empty():
		return false
	var own_strength := maxf(CitySiegeCatalog.SIEGE_MIN_FORCE_STRENGTH, CitySiegeCatalog.get_force_strength(attacker.get("army", [])))
	var capital_is_owned := _has_owned_siege_capital(attacker)
	var combined_rear_threat_strength := 0.0
	for enemy_index in range(kingdoms.size()):
		if enemy_index == attacker_id:
			continue
		var enemy: Dictionary = kingdoms[enemy_index]
		if not bool(enemy.get("alive", true)):
			continue
		var relation := DiplomacyCatalog.get_record(diplomacy_relations, attacker_id, enemy_index)
		if str(relation.get("treaty", "peace")) != "war":
			continue
		var enemy_strength := CitySiegeCatalog.get_force_strength(enemy.get("army", []))
		if enemy_strength <= 0.0:
			continue
		var enemy_cell := World.array_to_cell(enemy.get("army_cell", []), Vector2i(9999, 9999))
		if not World.is_inside_world(enemy_cell):
			continue
		var threatens_owned_anchor := false
		for protected_cell in protected_cells:
			if World.hex_distance(enemy_cell, protected_cell) <= CitySiegeCatalog.SIEGE_REAR_THREAT_RANGE:
				threatens_owned_anchor = true
				break
		if not threatens_owned_anchor:
			continue
		if capital_is_owned:
			# Preserve the legacy capital-defense threshold while the capital is held.
			if enemy_strength >= own_strength * CitySiegeCatalog.SIEGE_REAR_THREAT_RATIO:
				return true
		else:
			# After capital loss, combine forces converging on the remaining realm.
			combined_rear_threat_strength += enemy_strength
	return not capital_is_owned and combined_rear_threat_strength >= own_strength * CitySiegeCatalog.SIEGE_REAR_THREAT_RATIO


static func _choose_neutral_expedition_target(
		kingdom: Dictionary,
		kingdoms: Array[Dictionary],
		current: Vector2i,
		neutral_locations: Array[Dictionary]
) -> int:
	if neutral_locations.is_empty():
		return -1
	var kingdom_id := int(kingdom.get("id", -1))
	var army: Array = kingdom.get("army", [])
	var reserved_ids: Dictionary = {}
	for other in kingdoms:
		var other_army_value: Variant = other.get("army", [])
		if int(other.get("id", -1)) == kingdom_id or not bool(other.get("alive", true)):
			continue
		if not other_army_value is Array or other_army_value.is_empty():
			continue
		var reserved_id := str(other.get("neutral_target_id", ""))
		if not reserved_id.is_empty():
			reserved_ids[reserved_id] = true
	var current_target_id := str(kingdom.get("neutral_target_id", ""))
	var best_index := -1
	var best_score := 999999
	for location_index in range(neutral_locations.size()):
		var location: Dictionary = neutral_locations[location_index]
		if bool(location.get("cleared", false)):
			continue
		var location_id := str(location.get("id", ""))
		if reserved_ids.has(location_id):
			continue
		var location_cell := World.array_to_cell(location.get("cell", []))
		var distance := World.hex_distance(current, location_cell)
		if distance < 1 or distance > 24:
			continue
		var guard_tier := clampi(int(location.get("guard_tier", 1)), 1, 3)
		var required_units := 2 + guard_tier
		if army.size() < required_units:
			continue
		var attack_strength := _estimate_force_strength(army)
		var defense_strength := _estimate_location_strength(location)
		if defense_strength > 0.0 and attack_strength < defense_strength * 0.72:
			continue
		var reward: Dictionary = location.get("reward", {})
		var reward_value := int(reward.get("gold", 0)) + int(reward.get("production", 0)) * 2 + int(reward.get("food", 0))
		var score := distance + guard_tier * 3 - mini(4, floori(float(reward_value) / 35.0))
		if str(location.get("type", "")) == ArcaneVictory.NEXUS_LOCATION_ID:
			score -= 7
		if location_id == current_target_id:
			score -= 5
		if score < best_score:
			best_score = score
			best_index = location_index
	return best_index


static func _estimate_force_strength(units: Array) -> float:
	var total := 0.0
	for unit_value in units:
		if not unit_value is Dictionary:
			continue
		var role_id := str(unit_value.get("role", UnitCatalog.ROLE_MELEE))
		var data := UnitCatalog.get_data(role_id)
		var max_health := maxf(1.0, float(data.get("max_health", 125.0)))
		var health_ratio := clampf(float(unit_value.get("health", max_health)) / max_health, 0.0, 1.0)
		var experience := int(unit_value.get("experience", 0))
		var veterancy: Dictionary = UnitCatalog.get_veterancy_data(experience)
		total += (float(data.get("damage", 19.0)) * 1.35 + max_health * 0.055) * health_ratio * float(veterancy.get("damage_multiplier", 1.0))
	return total


static func _estimate_location_strength(location: Dictionary) -> float:
	var guards_value: Variant = location.get("guards", [])
	var guards: Array = guards_value if guards_value is Array else []
	var total := _estimate_force_strength(guards)
	if str(location.get("type", "")) == "leyline_nexus":
		total += ConquestCatalog.get_leyline_garrison_defense_strength(location.get("garrison", []))
	var tier := clampi(int(location.get("guard_tier", 1)), 1, 3)
	total += maxf(0.0, float(location.get("guardian_health", 95.0))) * 0.12 + float(16 + tier * 3)
	return total


static func capture_leyline_nexus_garrison(location: Dictionary, surviving_units: Array) -> Dictionary:
	if str(location.get("type", "")) != "leyline_nexus":
		return {
			"success": false,
			"army": surviving_units.duplicate(true),
			"garrison": [],
		}
	var transfer := ConquestCatalog.assign_leyline_garrison_from_survivors(surviving_units)
	if not bool(transfer.get("success", false)):
		return {
			"success": false,
			"army": surviving_units.duplicate(true),
			"garrison": ConquestCatalog.normalize_leyline_garrison(location.get("garrison", [])),
		}
	var garrison := ConquestCatalog.normalize_leyline_garrison(transfer.get("destination_units", []))
	location["garrison"] = garrison
	return {
		"success": true,
		"army": _copy_ai_force(transfer.get("source_units", [])),
		"garrison": garrison,
	}


static func _resolve_ai_neutral_battle(army_source: Array, location: Dictionary, turn_number: int) -> Dictionary:
	var army: Array[Dictionary] = []
	for unit in army_source:
		if unit is Dictionary:
			army.append(unit.duplicate(true))
	var guards: Array[Dictionary] = []
	var raw_guards: Variant = location.get("guards", [])
	if raw_guards is Array:
		for unit in raw_guards:
			if unit is Dictionary:
				guards.append(unit.duplicate(true))
	var guardian_health := clampf(float(location.get("guardian_health", 95.0)), 0.0, 210.0)
	var tier := clampi(int(location.get("guard_tier", 1)), 1, 3)
	for round_index in range(24):
		if army.is_empty() or (guards.is_empty() and guardian_health <= 0.0):
			break
		# The first strike alternates by turn to avoid giving every expedition
		# an unconditional initiative advantage.
		if posmod(round_index + turn_number, 2) == 0:
			for unit in army:
				if guards.is_empty() and guardian_health <= 0.0:
					break
				var damage := _get_strategic_unit_damage(unit)
				if not guards.is_empty():
					_damage_weakest_unit(guards, damage)
				else:
					guardian_health = maxf(0.0, guardian_health - damage)
			_cleanup_dead_units(guards)
			for unit in guards:
				if army.is_empty():
					break
				_damage_weakest_unit(army, _get_strategic_unit_damage(unit))
			_cleanup_dead_units(army)
			if guardian_health > 0.0 and not army.is_empty():
				_damage_weakest_unit(army, 17.0 + float(tier * 3))
			_cleanup_dead_units(army)
		else:
			for unit in guards:
				if army.is_empty():
					break
				_damage_weakest_unit(army, _get_strategic_unit_damage(unit))
			_cleanup_dead_units(army)
			if guardian_health > 0.0 and not army.is_empty():
				_damage_weakest_unit(army, 17.0 + float(tier * 3))
			_cleanup_dead_units(army)
			for unit in army:
				if guards.is_empty() and guardian_health <= 0.0:
					break
				var damage := _get_strategic_unit_damage(unit)
				if not guards.is_empty():
					_damage_weakest_unit(guards, damage)
				else:
					guardian_health = maxf(0.0, guardian_health - damage)
			_cleanup_dead_units(guards)
	var victory := not army.is_empty() and guards.is_empty() and guardian_health <= 0.0
	return {
		"army": army,
		"guards": guards,
		"guardian_health": guardian_health,
		"victory": victory,
	}


static func _get_hero_military_damage_bonus(kingdom: Dictionary, target_location: String) -> float:
	var hero_value: Variant = kingdom.get("hero", {})
	if not hero_value is Dictionary:
		return 0.0
	return LiveWorldHeroProgressionCatalogScript.get_military_damage_bonus(hero_value, target_location)


static func _get_strategic_unit_damage(unit: Dictionary) -> float:
	var role_id := str(unit.get("role", UnitCatalog.ROLE_MELEE))
	var data := UnitCatalog.get_data(role_id)
	var veterancy: Dictionary = UnitCatalog.get_veterancy_data(int(unit.get("experience", 0)))
	return float(data.get("damage", 19.0)) * float(veterancy.get("damage_multiplier", 1.0))


static func _damage_weakest_unit(units: Array[Dictionary], raw_damage: float) -> void:
	if units.is_empty():
		return
	var target_index := 0
	var lowest_ratio := 2.0
	for unit_index in range(units.size()):
		var unit: Dictionary = units[unit_index]
		var max_health := maxf(1.0, UnitCatalog.get_max_health(str(unit.get("role", UnitCatalog.ROLE_MELEE))))
		var ratio := float(unit.get("health", max_health)) / max_health
		if ratio < lowest_ratio:
			lowest_ratio = ratio
			target_index = unit_index
	var target: Dictionary = units[target_index]
	var armor := float(UnitCatalog.get_data(str(target.get("role", UnitCatalog.ROLE_MELEE))).get("armor", 0.0))
	target["health"] = maxf(0.0, float(target.get("health", 1.0)) - maxf(1.0, raw_damage - armor * 0.35))
	if float(target["health"]) <= 0.0:
		units.remove_at(target_index)
	else:
		units[target_index] = target


static func _cleanup_dead_units(units: Array[Dictionary]) -> void:
	for unit_index in range(units.size() - 1, -1, -1):
		if float(units[unit_index].get("health", 0.0)) <= 0.0:
			units.remove_at(unit_index)


static func _grant_ai_location_reward(kingdom: Dictionary, location: Dictionary, army: Array) -> void:
	var location_cell := World.array_to_cell(location.get("cell", []))
	var cities: Array = kingdom.get("cities", [])
	if cities.is_empty():
		return
	var best_city_index := 0
	var best_distance := 999999
	for city_index in range(cities.size()):
		var city: Dictionary = cities[city_index]
		var distance := World.hex_distance(location_cell, World.array_to_cell(city.get("cell", [])))
		if distance < best_distance:
			best_distance = distance
			best_city_index = city_index
	var best_city_record: Dictionary = cities[best_city_index]
	var reward: Dictionary = location.get("reward", {})
	best_city_record["gold"] = maxi(0, int(best_city_record.get("gold", 0))) + maxi(0, int(reward.get("gold", 0)))
	best_city_record["food"] = maxi(0, int(best_city_record.get("food", 0))) + maxi(0, int(reward.get("food", 0)))
	best_city_record["production_bank"] = maxi(0, int(best_city_record.get("production_bank", 0))) + maxi(0, int(reward.get("production", 0)))
	cities[best_city_index] = best_city_record
	kingdom["cities"] = cities
	var type_id := str(location.get("type", ""))
	if type_id == "monster_lair":
		for unit in army:
			unit["experience"] = clampi(int(unit.get("experience", 0)) + 12, 0, 999999)
	elif type_id == "abandoned_mine":
		pass # The mine's persistent +2 production is applied each AI turn.
	elif type_id == "forgotten_shrine":
		for unit in army:
			unit["health"] = UnitCatalog.get_max_health(str(unit.get("role", UnitCatalog.ROLE_MELEE)))
	elif type_id == "mercenary_camp":
		if army.size() < 24:
			army.append({"role": UnitCatalog.ROLE_MELEE, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE), "experience": 0})
		else:
			best_city_record["gold"] = int(best_city_record.get("gold", 0)) + 25
			cities[best_city_index] = best_city_record
		kingdom["army"] = army
		kingdom["cities"] = cities


static func _apply_ai_mine_income(kingdom: Dictionary, neutral_locations: Array[Dictionary]) -> void:
	var kingdom_id := int(kingdom.get("id", -1))
	var cities: Array = kingdom.get("cities", [])
	if cities.is_empty():
		return
	var changed := false
	for location in neutral_locations:
		if not bool(location.get("cleared", false)) or int(location.get("cleared_by", -2)) != kingdom_id or str(location.get("type", "")) != "abandoned_mine":
			continue
		var location_cell := World.array_to_cell(location.get("cell", []))
		var best_city_index := 0
		var best_distance := 999999
		for city_index in range(cities.size()):
			var city: Dictionary = cities[city_index]
			var distance := World.hex_distance(location_cell, World.array_to_cell(city.get("cell", [])))
			if distance < best_distance:
				best_distance = distance
				best_city_index = city_index
		var target_city: Dictionary = cities[best_city_index]
		target_city["production_bank"] = maxi(0, int(target_city.get("production_bank", 0))) + 2
		cities[best_city_index] = target_city
		changed = true
	if changed:
		kingdom["cities"] = cities

static func _build_occupied_cell_lookup(
		kingdoms: Array[Dictionary],
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		player_outpost_cells: Array[Vector2i] = []
) -> Dictionary:
	var occupied: Dictionary = {}
	occupied[player_cell] = true
	for cell in player_city_cells:
		occupied[cell] = true
	for cell in player_outpost_cells:
		occupied[cell] = true
	for kingdom in kingdoms:
		if not bool(kingdom.get("alive", true)):
			continue
		occupied[World.array_to_cell(kingdom.get("capital_cell", []))] = true
		var army_value: Variant = kingdom.get("army", [])
		if army_value is Array and not army_value.is_empty():
			var army_cell := World.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
			if World.is_inside_world(army_cell):
				occupied[army_cell] = true
		for city in kingdom.get("cities", []):
			var city_cell := World.array_to_cell(city.get("cell", []))
			occupied[city_cell] = true
		for outpost in kingdom.get("outposts", []):
			var outpost_cell := World.array_to_cell(outpost.get("cell", []))
			occupied[outpost_cell] = true
	return occupied


static func _cell_occupied(
		cell: Vector2i,
		kingdoms: Array[Dictionary],
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		player_outpost_cells: Array[Vector2i] = []
) -> bool:
	if cell == player_cell or player_city_cells.has(cell) or player_outpost_cells.has(cell):
		return true
	for kingdom in kingdoms:
		if not bool(kingdom.get("alive", true)):
			continue
		var capital := World.array_to_cell(kingdom.get("capital_cell", []))
		if capital == cell:
			return true
		var army_value: Variant = kingdom.get("army", [])
		if army_value is Array and not army_value.is_empty():
			var army_cell := World.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
			if World.is_inside_world(army_cell) and army_cell == cell:
				return true
		for city in kingdom.get("cities", []):
			var city_cell := World.array_to_cell(city.get("cell", []))
			if city_cell == cell:
				return true
		for outpost in kingdom.get("outposts", []):
			var outpost_cell := World.array_to_cell(outpost.get("cell", []))
			if outpost_cell == cell:
				return true
	return false


static func _make_city_record(id: int, city_name: String, cell: Vector2i, population: int, food: int, gold: int) -> Dictionary:
	return {
		"id": id,
		"name": city_name,
		"cell": World.cell_to_array(cell),
		"population": population,
		"food": food,
		"gold": gold,
		"production_bank": 0,
		"buildings": [],
		"build_queue": [],
		"specialization": "",
		"building_levels": {},
		"province_improvements": [],
		"is_capital": id == 0,
		"garrison": [
			{"role": UnitCatalog.ROLE_MELEE, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE), "experience": 0},
		] if id > 0 else [
			{"role": UnitCatalog.ROLE_MELEE, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE), "experience": 0},
			{"role": UnitCatalog.ROLE_SPEAR, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_SPEAR), "experience": 0},
		],
		"last_event": "",
		"loyalty": RandomEventCatalogScript.DEFAULT_CITY_LOYALTY,
		"event_growth_progress": 0.0,
		"event_loyalty_progress": 0.0,
		"active_random_events": [],
		"siege_state": {},
	}


static func _make_starting_army(index: int) -> Array[Dictionary]:
	var army: Array[Dictionary] = []
	for _i in range(3):
		army.append({"role": UnitCatalog.ROLE_MELEE, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE), "experience": 0})
	if index == 0:
		for _i in range(2):
			army.append({"role": UnitCatalog.ROLE_RANGED, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_RANGED), "experience": 0})
	else:
		army.append({"role": UnitCatalog.ROLE_RANGED, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_RANGED), "experience": 0})
	if index % 2 == 0 and index != 0:
		army.append({"role": UnitCatalog.ROLE_SPEAR, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_SPEAR), "experience": 0})
	return army


static func _make_hero_record(hero_name: String, hero_title: String) -> Dictionary:
	var hero := {
		"name": hero_name,
		"title": hero_title,
		"level": 1,
		"experience": 0,
		"skill_points": 0,
		"skills": {"leadership": 0, "tactics": 0, "might": 0},
		"health": 210.0,
		"wounded_turns": 0,
	}
	hero["live_world_progression"] = LiveWorldHeroProgressionCatalogScript.create_initial_progression_state()
	return hero
