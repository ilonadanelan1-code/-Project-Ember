extends RefCounted
class_name LiveWorldSimulator

const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const ArcaneVictoryCatalogScript = preload("res://scripts/arcane_victory_catalog.gd")

const OBSERVER_KINGDOM_ID := WorldGeneratorScript.KINGDOM_COUNT
const NO_PLAYER_CELL := Vector2i(9999, 9999)
const OBSERVER_CONFLICT_TURNS := [12, 42, 78]
const OBSERVER_MAX_ACTIVE_WARS := 3


static func _campaign_value(campaign: Node, property_name: String, fallback: Variant) -> Variant:
	var value: Variant = campaign.get(property_name)
	return fallback if value == null else value


static func create_observer_kingdom(campaign: Node) -> Dictionary:
	var faction_value: Variant = campaign.get("player_faction")
	var faction: Dictionary = faction_value.duplicate(true) if faction_value is Dictionary else {}
	var seed := int(_campaign_value(campaign, "world_seed", WorldGeneratorScript.DEFAULT_SEED))
	var profile := DiplomacyCatalogScript.create_leader_profile(OBSERVER_KINGDOM_ID, faction, 2, seed)
	var hero_value: Variant = campaign.get("player_hero")
	var hero: Dictionary = hero_value.duplicate(true) if hero_value is Dictionary else {}
	var city_name := str(_campaign_value(campaign, "city_name", "Каменный Брод"))
	var capital_cell: Vector2i = _campaign_value(campaign, "player_capital_cell", Vector2i(-3, 1))
	var army_cell: Vector2i = _campaign_value(campaign, "player_cell", Vector2i(-2, 0))
	var city_records := _copy_dictionary_array(_campaign_value(campaign, "cities", []))
	var army_records := _copy_dictionary_array(_campaign_value(campaign, "player_units", []))
	var outpost_records := _copy_dictionary_array(_campaign_value(campaign, "outposts", []))
	var upgrades_value: Variant = campaign.get("army_upgrades")
	var upgrades: Dictionary = upgrades_value.duplicate(true) if upgrades_value is Dictionary else {}
	return {
		"id": OBSERVER_KINGDOM_ID,
		"name": "Держава " + city_name,
		"faction": faction,
		"diplomacy_profile": profile,
		"ruler": str(hero.get("name", "Эдрик")),
		"capital_name": city_name,
		"capital_cell": WorldGeneratorScript.cell_to_array(capital_cell),
		"army_cell": WorldGeneratorScript.cell_to_array(army_cell),
		"army": army_records,
		"cities": city_records,
		"outposts": outpost_records,
		"hero": hero,
		"alive": not city_records.is_empty(),
		"last_action": "Вступает в борьбу за земли",
		"next_move_turn": 2,
		"next_expansion_turn": 7,
		"target_kingdom_id": 0,
		"military_doctrine": 2,
		"army_upgrades": upgrades,
		"arcane_victory_progress": 0,
		"magic_ascension_announced": false,
		"neutral_target_id": "",
	}


static func build_combined_kingdoms(campaign: Node, observer_kingdom: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = _copy_dictionary_array(_campaign_value(campaign, "kingdoms", []))
	result.append(observer_kingdom.duplicate(true))
	return result


static func initialize_diplomacy(campaign: Node, observer_kingdom: Dictionary) -> void:
	var combined := build_combined_kingdoms(campaign, observer_kingdom)
	var relations := DiplomacyCatalogScript.create_initial_relations(
		combined.size(),
		int(_campaign_value(campaign, "world_seed", WorldGeneratorScript.DEFAULT_SEED)),
		combined,
		{}
	)
	campaign.set("diplomacy_relations", relations)


static func advance_turn(campaign: Node, observer_kingdom: Dictionary) -> Dictionary:
	var combined := build_combined_kingdoms(campaign, observer_kingdom)
	if combined.size() != OBSERVER_KINGDOM_ID + 1:
		return {"success": false, "message": "Симуляция должна содержать ровно десять держав."}
	var turn := int(_campaign_value(campaign, "turn_number", 1)) + 1
	var seed := int(_campaign_value(campaign, "world_seed", WorldGeneratorScript.DEFAULT_SEED))
	var generation := int(_campaign_value(campaign, "world_generation_version", WorldGeneratorScript.WORLD_GENERATION_VERSION))
	var difficulty := str(_campaign_value(campaign, "difficulty_id", "standard"))
	var relations_value: Variant = campaign.get("diplomacy_relations")
	var relations: Dictionary = relations_value.duplicate(true) if relations_value is Dictionary else {}
	var locations := _copy_dictionary_array(_campaign_value(campaign, "neutral_locations", []))
	var neutral_cells: Array[Vector2i] = []
	for location in locations:
		neutral_cells.append(WorldGeneratorScript.array_to_cell(location.get("cell", [])))
	var no_player_cells: Array[Vector2i] = []
	var no_player_cities: Array[Dictionary] = []
	var no_pending_offers: Array[Dictionary] = []

	# The regular diplomacy processor already evaluates every AI-vs-AI pair.
	# Its legacy human-player slot is neutralized below because all ten realms
	# in this scene are autonomous.
	var diplomacy_result := DiplomacyCatalogScript.process_turn(
		relations,
		combined,
		turn,
		seed,
		0.0,
		no_pending_offers,
		no_player_cells,
		{},
		no_player_cells
	)
	var diplomacy_events := _copy_string_array(diplomacy_result.get("events", []))
	_reset_unused_player_relations(relations, combined.size(), turn)
	var conflict_events := _ensure_observer_conflicts(combined, relations, turn)

	var kingdom_events: Array[String] = KingdomAIScript.process_turns(
		combined,
		turn,
		NO_PLAYER_CELL,
		no_player_cells,
		seed,
		generation,
		neutral_cells,
		relations,
		locations,
		no_player_cells,
		no_player_cities,
		"auto",
		difficulty,
		true
	)
	# Observer wars use a faster strategic march than a player campaign:
	# one field-hex per world turn keeps distant rivalries from remaining
	# invisible for hundreds of turns.
	_accelerate_wartime_movement(combined, relations, turn)
	var battle_events := _extract_battle_events(combined, turn)
	var ascension_events := _advance_arcane_progress(combined, locations)

	campaign.set("turn_number", turn)
	campaign.set("neutral_locations", locations)
	campaign.set("diplomacy_relations", relations)
	campaign.set("kingdoms", combined)
	campaign.set("arcane_victory_progress", 0)
	campaign.set("last_diplomacy_events", _filter_autonomous_events(diplomacy_events))
	campaign.set("last_kingdom_events", kingdom_events)
	campaign.call("_apply_arcane_containment_pressure")

	var updated_relations_value: Variant = campaign.get("diplomacy_relations")
	var updated_relations: Dictionary = updated_relations_value if updated_relations_value is Dictionary else {}
	_reset_unused_player_relations(updated_relations, combined.size(), turn)
	campaign.set("diplomacy_relations", updated_relations)
	var updated_kingdoms := _copy_dictionary_array(campaign.get("kingdoms"))
	if updated_kingdoms.size() != OBSERVER_KINGDOM_ID + 1:
		return {"success": false, "message": "Потеряна запись одной из держав во время хода."}

	var next_observer := updated_kingdoms[OBSERVER_KINGDOM_ID].duplicate(true)
	var ai_kingdoms: Array[Dictionary] = []
	for index in range(OBSERVER_KINGDOM_ID):
		ai_kingdoms.append(updated_kingdoms[index].duplicate(true))
	campaign.set("kingdoms", ai_kingdoms)
	campaign.call("_sync_primary_kingdom")
	sync_observer_to_campaign(campaign, next_observer)

	var all_events: Array[String] = []
	all_events.append_array(_filter_autonomous_events(_campaign_value(campaign, "last_diplomacy_events", [])))
	all_events.append_array(conflict_events)
	all_events.append_array(kingdom_events)
	all_events.append_array(ascension_events)
	for battle in battle_events:
		all_events.append("СРАЖЕНИЕ: %s против %s — %s" % [
			str(battle.get("attacker_name", "Держава")),
			str(battle.get("defender_name", "Держава")),
			str(battle.get("result", "бой завершён")),
		])
	return {
		"success": true,
		"turn_number": turn,
		"observer_kingdom": next_observer,
		"events": all_events,
		"battles": battle_events,
		"conflict_events": conflict_events,
	}


static func sync_observer_to_campaign(campaign: Node, observer_kingdom: Dictionary) -> void:
	var cities := _copy_dictionary_array(observer_kingdom.get("cities", []))
	var outposts := _copy_dictionary_array(observer_kingdom.get("outposts", []))
	var army := _copy_dictionary_array(observer_kingdom.get("army", []))
	var hero_value: Variant = observer_kingdom.get("hero", {})
	var hero: Dictionary = hero_value.duplicate(true) if hero_value is Dictionary else {}
	var faction_value: Variant = observer_kingdom.get("faction", {})
	var faction: Dictionary = faction_value.duplicate(true) if faction_value is Dictionary else {}
	var army_upgrades_value: Variant = observer_kingdom.get("army_upgrades", {})
	var army_upgrades: Dictionary = army_upgrades_value.duplicate(true) if army_upgrades_value is Dictionary else {}
	var army_cell := WorldGeneratorScript.array_to_cell(observer_kingdom.get("army_cell", []), NO_PLAYER_CELL)
	var capital_cell := WorldGeneratorScript.array_to_cell(observer_kingdom.get("capital_cell", []), Vector2i(-3, 1))
	var army_id := "player_primary"
	var hero_id := str(hero.get("id", "hero_ruler"))
	var armies: Array[Dictionary] = [{
		"id": army_id,
		"name": "Первая армия",
		"cell": WorldGeneratorScript.cell_to_array(army_cell),
		"units": army.duplicate(true),
		"hero_id": hero_id,
		"upgrades": army_upgrades.duplicate(true),
		"moves_left": 1,
	}]
	campaign.set("cities", cities)
	campaign.set("outposts", outposts)
	campaign.set("player_units", army)
	campaign.set("player_cell", army_cell)
	campaign.set("player_armies", armies)
	campaign.set("selected_player_army_id", army_id)
	campaign.set("player_moves_left", 1)
	campaign.set("army_upgrades", army_upgrades)
	campaign.set("player_faction", faction)
	campaign.set("player_diplomacy_profile", observer_kingdom.get("diplomacy_profile", {}).duplicate(true))
	campaign.set("player_hero", hero)
	campaign.set("hero_roster", [hero.duplicate(true)] if not hero.is_empty() else [])
	campaign.set("active_hero_id", hero_id)
	campaign.set("player_capital_cell", capital_cell)
	campaign.set("player_capital_lost", not _contains_capital(cities, capital_cell))
	campaign.set("city_founded", not cities.is_empty())
	campaign.set("active_city_id", 0 if not cities.is_empty() else -1)
	if not cities.is_empty():
		var city: Dictionary = cities[0]
		var city_cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), capital_cell)
		campaign.set("city_name", str(city.get("name", "Поселение")))
		campaign.set("city_cell", city_cell)
		campaign.set("city_population", int(city.get("population", 1)))
		campaign.set("city_food", int(city.get("food", 0)))
		campaign.set("city_gold", int(city.get("gold", 0)))
		campaign.set("city_production_bank", int(city.get("production_bank", 0)))
		campaign.set("city_buildings", _copy_string_array(city.get("buildings", [])))
		campaign.set("city_build_queue", _copy_dictionary_array(city.get("build_queue", [])))
		campaign.set("city_building_levels", city.get("building_levels", {}).duplicate(true))
		campaign.set("city_province_improvements", _copy_dictionary_array(city.get("province_improvements", [])))
		campaign.set("city_garrison", _copy_dictionary_array(city.get("garrison", [])))
	else:
		campaign.set("city_name", str(observer_kingdom.get("capital_name", "Павшая держава")))
		campaign.set("city_cell", capital_cell)
		campaign.set("city_buildings", [])
		campaign.set("city_build_queue", [])
		campaign.set("city_building_levels", {})
		campaign.set("city_province_improvements", [])
		campaign.set("city_garrison", [])
	campaign.set("live_world_observer_mode", true)


static func _ensure_observer_conflicts(
		kingdoms: Array[Dictionary],
		relations: Dictionary,
		turn_number: int
) -> Array[String]:
	var desired_wars := 0
	for conflict_turn in OBSERVER_CONFLICT_TURNS:
		if turn_number >= int(conflict_turn):
			desired_wars += 1
	var current_wars := _count_active_ai_wars(kingdoms, relations)
	var events: Array[String] = []
	while current_wars < desired_wars and current_wars < OBSERVER_MAX_ACTIVE_WARS:
		var pair := _find_nearest_unengaged_pair(kingdoms, relations)
		if pair.size() < 2:
			break
		var attacker_id := int(pair[0])
		var defender_id := int(pair[1])
		DiplomacyCatalogScript.create_casus_belli(
			relations, attacker_id, defender_id, "border_encroachment", turn_number, 2
		)
		DiplomacyCatalogScript.set_treaty(relations, attacker_id, defender_id, "war", turn_number)
		var record := DiplomacyCatalogScript.get_record(relations, attacker_id, defender_id)
		record["relation"] = -72
		record["war_reason"] = "border_encroachment"
		record["war_initiator_id"] = attacker_id
		record["war_target_id"] = defender_id
		record["last_change_turn"] = turn_number
		DiplomacyCatalogScript.set_record(relations, attacker_id, defender_id, record)
		var attacker_name := str(kingdoms[attacker_id].get("name", "Держава"))
		var defender_name := str(kingdoms[defender_id].get("name", "Держава"))
		events.append("ВОЙНА: %s объявляет войну державе «%s»." % [attacker_name, defender_name])
		current_wars += 1
	return events


static func _count_active_ai_wars(kingdoms: Array[Dictionary], relations: Dictionary) -> int:
	var result := 0
	for first_id in range(kingdoms.size()):
		for second_id in range(first_id + 1, kingdoms.size()):
			var relation := DiplomacyCatalogScript.get_record(relations, first_id, second_id)
			if str(relation.get("treaty", "peace")) == "war":
				result += 1
	return result


static func _find_nearest_unengaged_pair(
		kingdoms: Array[Dictionary],
		relations: Dictionary
) -> Array[int]:
	var engaged: Dictionary = {}
	for first_id in range(kingdoms.size()):
		for second_id in range(first_id + 1, kingdoms.size()):
			var relation := DiplomacyCatalogScript.get_record(relations, first_id, second_id)
			if str(relation.get("treaty", "peace")) == "war":
				engaged[first_id] = true
				engaged[second_id] = true
	var best_pair: Array[int] = []
	var best_distance := 999999
	for first_id in range(kingdoms.size()):
		if engaged.has(first_id) or not bool(kingdoms[first_id].get("alive", true)):
			continue
		var first_cities := _copy_dictionary_array(kingdoms[first_id].get("cities", []))
		if first_cities.is_empty():
			continue
		var first_cell := WorldGeneratorScript.array_to_cell(kingdoms[first_id].get("army_cell", first_cities[0].get("cell", [])), NO_PLAYER_CELL)
		for second_id in range(first_id + 1, kingdoms.size()):
			if engaged.has(second_id) or not bool(kingdoms[second_id].get("alive", true)):
				continue
			var second_cities := _copy_dictionary_array(kingdoms[second_id].get("cities", []))
			if second_cities.is_empty():
				continue
			var second_cell := WorldGeneratorScript.array_to_cell(kingdoms[second_id].get("army_cell", second_cities[0].get("cell", [])), NO_PLAYER_CELL)
			var distance := WorldGeneratorScript.hex_distance(first_cell, second_cell)
			if distance < best_distance:
				best_distance = distance
				best_pair = [first_id, second_id]
	return best_pair


static func _accelerate_wartime_movement(
		kingdoms: Array[Dictionary],
		relations: Dictionary,
		turn_number: int
) -> void:
	for kingdom_id in range(kingdoms.size()):
		var at_war := false
		for other_id in range(kingdoms.size()):
			if other_id == kingdom_id:
				continue
			var relation := DiplomacyCatalogScript.get_record(relations, kingdom_id, other_id)
			if str(relation.get("treaty", "peace")) == "war":
				at_war = true
				break
		if not at_war:
			continue
		var kingdom: Dictionary = kingdoms[kingdom_id]
		if not bool(kingdom.get("alive", true)) or _copy_dictionary_array(kingdom.get("army", [])).is_empty():
			continue
		kingdom["next_move_turn"] = mini(int(kingdom.get("next_move_turn", turn_number + 1)), turn_number + 1)
		kingdoms[kingdom_id] = kingdom


static func _extract_battle_events(kingdoms: Array[Dictionary], turn_number: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for attacker_id in range(kingdoms.size()):
		var attacker: Dictionary = kingdoms[attacker_id]
		if not bool(attacker.get("alive", true)):
			continue
		var event_value: Variant = attacker.get("live_world_battle_event", {})
		if event_value is Dictionary and not event_value.is_empty() and int(event_value.get("turn", -1)) == turn_number:
			result.append(event_value.duplicate(true))
			continue
		# Fallback for older saved simulations created before structured battle
		# events were introduced.
		var action := str(attacker.get("last_action", ""))
		var is_field_battle := action.contains("Разбил полевую армию") or action.contains("Не смог прорвать полевую армию")
		var is_siege_battle := action.contains("штурм города") or action.contains("не смог взять город") or action.contains("захватил город")
		if not is_field_battle and not is_siege_battle:
			continue
		var defender_id := int(attacker.get("target_kingdom_id", -1))
		if defender_id < 0 or defender_id >= kingdoms.size() or defender_id == attacker_id:
			continue
		var defender: Dictionary = kingdoms[defender_id]
		result.append({
			"turn": turn_number,
			"attacker_id": attacker_id,
			"attacker_name": str(attacker.get("name", "Держава")),
			"defender_id": defender_id,
			"defender_name": str(defender.get("name", "Держава")),
			"battle_type": "field" if is_field_battle else "siege",
			"result": action,
		})
	return result


static func _advance_arcane_progress(kingdoms: Array[Dictionary], locations: Array[Dictionary]) -> Array[String]:
	var events: Array[String] = []
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		if not bool(kingdom.get("alive", true)):
			continue
		var profile_value: Variant = kingdom.get("diplomacy_profile", {})
		var profile: Dictionary = profile_value if profile_value is Dictionary else {}
		var power_gain := ArcaneVictoryCatalogScript.calculate_turn_power(
			locations,
			kingdom.get("cities", []),
			profile,
			kingdom_index,
			kingdom.get("outposts", [])
		)
		var previous_progress := int(kingdom.get("arcane_victory_progress", 0))
		var next_progress := ArcaneVictoryCatalogScript.advance_progress(previous_progress, power_gain)
		kingdom["arcane_victory_progress"] = next_progress
		if next_progress >= ArcaneVictoryCatalogScript.VICTORY_THRESHOLD and not bool(kingdom.get("magic_ascension_announced", false)):
			kingdom["magic_ascension_announced"] = true
			events.append("МАГИЧЕСКОЕ ВОСХОЖДЕНИЕ: %s достигло порога победы." % str(kingdom.get("name", "Королевство")))
		kingdoms[kingdom_index] = kingdom
	return events


static func _reset_unused_player_relations(relations: Dictionary, kingdom_count: int, turn_number: int) -> void:
	for kingdom_id in range(kingdom_count):
		var record := DiplomacyCatalogScript.get_record(relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_id)
		record["treaty"] = "peace"
		record["treaty_until"] = 0
		record["overlord_id"] = -99
		record["war_reason"] = "none"
		record["war_initiator_id"] = -99
		record["war_target_id"] = -99
		record["casus_belli"] = []
		record["containment_coalition"] = {}
		record["last_change_turn"] = turn_number
		DiplomacyCatalogScript.set_record(relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_id, record)


static func _contains_capital(cities: Array[Dictionary], capital_cell: Vector2i) -> bool:
	for city in cities:
		if bool(city.get("is_capital", false)) or WorldGeneratorScript.array_to_cell(city.get("cell", [])) == capital_cell:
			return true
	return false


static func _copy_dictionary_array(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for item in value:
			if item is Dictionary:
				result.append(item.duplicate(true))
	return result


static func _copy_string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item in value:
			result.append(str(item))
	return result


static func _filter_autonomous_events(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if not value is Array:
		return result
	for item in value:
		var message := str(item)
		# The simulated world has no human player slot. Remove narration aimed
		# at the legacy PLAYER_ID; autonomous AI-vs-AI events remain in the feed.
		if message.contains("тебе") or message.contains("тебя") or message.contains("твоей державой") or message.contains("твою державу") or message.begins_with("Ты "):
			continue
		result.append(message)
	return result
