extends RefCounted
class_name LiveWorldSimulator

const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const ArcaneVictoryCatalogScript = preload("res://scripts/arcane_victory_catalog.gd")
const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const CampaignSetupCatalogScript = preload("res://scripts/campaign_setup_catalog.gd")
const CityDevelopmentCatalogScript = preload("res://scripts/city_development_catalog.gd")
const RandomEventDirectorScript = preload("res://scripts/world_random_event_director.gd")
const LiveWorldHeroProgressionCatalogScript = preload("res://scripts/live_world_hero_progression_catalog.gd")
const SaveDataValidatorScript = preload("res://scripts/save_data_validator.gd")

const SAVE_VERSION := 1

const THREAD_STATE_PROPERTIES: Array[String] = [
	"world_seed", "world_generation_version", "difficulty_id", "turn_number",
	"kingdoms", "diplomacy_relations", "neutral_locations", "arcane_victory_progress",
	"last_diplomacy_events", "last_kingdom_events", "player_diplomacy_profile",
	"player_units", "army_upgrades", "enemy_cell", "enemy_units", "enemy_present", "enemy_hero",
	"cities", "outposts", "player_cell", "player_armies", "selected_player_army_id",
	"player_moves_left", "player_faction", "player_hero", "hero_roster", "active_hero_id",
	"player_capital_cell", "player_capital_lost", "city_founded", "active_city_id",
	"city_name", "city_cell", "city_population", "city_food", "city_gold",
	"city_production_bank", "city_buildings", "city_build_queue", "city_building_levels",
	"city_province_improvements", "city_garrison", "live_world_observer_mode",
	"campaign_winner_id", "campaign_end_reason", "last_world_event_text",
	"live_world_random_event_state",
]
const THREAD_RESULT_PROPERTIES: Array[String] = [
	"turn_number", "kingdoms", "diplomacy_relations", "neutral_locations",
	"arcane_victory_progress", "last_diplomacy_events", "last_kingdom_events",
	"enemy_cell", "enemy_units", "enemy_present", "enemy_hero",
	"cities", "outposts", "player_units", "player_cell", "player_armies",
	"selected_player_army_id", "player_moves_left", "army_upgrades", "player_faction",
	"player_diplomacy_profile", "player_hero", "hero_roster", "active_hero_id",
	"player_capital_cell", "player_capital_lost", "city_founded", "active_city_id",
	"city_name", "city_cell", "city_population", "city_food", "city_gold",
	"city_production_bank", "city_buildings", "city_build_queue", "city_building_levels",
	"city_province_improvements", "city_garrison", "live_world_observer_mode",
	"campaign_winner_id", "campaign_end_reason", "last_world_event_text",
	"live_world_random_event_state",
]

const OBSERVER_KINGDOM_ID := WorldGeneratorScript.KINGDOM_COUNT
const NO_PLAYER_CELL := Vector2i(9999, 9999)


static func is_valid_save_data(
		data: Dictionary,
		expected_version: int,
		kingdom_count: int,
		observer_id: int
) -> bool:
	if not SaveDataValidatorScript.is_safe_json_tree(data):
		return false
	if not SaveDataValidatorScript.has_expected_optional_field_types(
		data,
		["kingdoms", "neutral_locations", "event_history", "event_records", "kingdom_history", "pending_battles", "navigation_bookmarks"],
		["observer_kingdom", "diplomacy_relations", "live_world_random_event_state", "live_world_notification_settings"],
		[],
		["world_size_id", "difficulty_id"],
		["version", "world_seed", "world_generation_version", "turn_number", "last_save_unix_time"]
	):
		return false
	var version_value: Variant = data.get("version", -1)
	if not SaveDataValidatorScript.is_integer_number(version_value) or int(version_value) != expected_version:
		return false
	for integer_field in ["world_seed", "world_generation_version", "turn_number", "last_save_unix_time"]:
		if data.has(integer_field) and not SaveDataValidatorScript.is_integer_number(data[integer_field]):
			return false
	if data.has("turn_number"):
		var saved_turn_value: Variant = data["turn_number"]
		if float(saved_turn_value) < 1.0 or float(saved_turn_value) > float(SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER):
			return false
	var saved_world_size_id := CampaignSetupCatalogScript.normalize_world_size_id(
		data.get("world_size_id", CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID)
	)
	var saved_world_radius := CampaignSetupCatalogScript.get_world_radius(saved_world_size_id)
	var kingdoms_value: Variant = data.get("kingdoms", [])
	var observer_value: Variant = data.get("observer_kingdom", {})
	var relations_value: Variant = data.get("diplomacy_relations", {})
	if not kingdoms_value is Array or kingdoms_value.size() != kingdom_count:
		return false
	if not observer_value is Dictionary:
		return false
	var observer_id_value: Variant = observer_value.get("id", -1)
	if not SaveDataValidatorScript.is_integer_number(observer_id_value) or int(observer_id_value) != observer_id:
		return false
	if not relations_value is Dictionary:
		return false
	var relation_records: Dictionary = relations_value
	for relation_value in relation_records.values():
		if not _has_valid_relation_record_shape(relation_value):
			return false
	var kingdom_records: Array = kingdoms_value
	for kingdom_index in range(kingdom_records.size()):
		var kingdom_item: Variant = kingdom_records[kingdom_index]
		if not kingdom_item is Dictionary:
			return false
		var kingdom_record: Dictionary = kingdom_item
		var kingdom_id_value: Variant = kingdom_record.get("id", -1)
		if not SaveDataValidatorScript.is_integer_number(kingdom_id_value) or int(kingdom_id_value) != kingdom_index:
			return false
		if not _has_valid_kingdom_record_shape(kingdom_record, saved_world_radius):
			return false
		var target_id_value: Variant = kingdom_record.get("target_kingdom_id", kingdom_index)
		if not SaveDataValidatorScript.is_integer_number(target_id_value):
			return false
		var target_id := int(target_id_value)
		if target_id not in [-99, DiplomacyCatalogScript.PLAYER_ID] and (target_id < 0 or target_id > observer_id):
			return false
		var war_target_value: Variant = kingdom_record.get("war_target_kingdom_id", -99)
		if not SaveDataValidatorScript.is_integer_number(war_target_value):
			return false
		var war_target_id := int(war_target_value)
		if war_target_id not in [-99, DiplomacyCatalogScript.PLAYER_ID] and (war_target_id < 0 or war_target_id > observer_id):
			return false
	var observer_record: Dictionary = observer_value
	if not _has_valid_kingdom_record_shape(observer_record, saved_world_radius):
		return false
	var locations_value: Variant = data.get("neutral_locations", [])
	if not _has_dictionary_array_shape(locations_value):
		return false
	var location_records: Array = locations_value
	for location_item in location_records:
		var location_value: Dictionary = location_item
		if location_value.has("cell") and not _is_valid_optional_saved_world_cell(location_value, "cell", saved_world_radius):
			return false
		if location_value.has("guards") and not _has_dictionary_array_shape(location_value.get("guards", [])):
			return false
		if location_value.has("reward") and not location_value.get("reward") is Dictionary:
			return false
	var event_history_value: Variant = data.get("event_history", [])
	if not SaveDataValidatorScript.is_string_array(event_history_value):
		return false
	for dictionary_array_field in ["event_records", "kingdom_history", "pending_battles", "navigation_bookmarks"]:
		if data.has(dictionary_array_field) and not _has_dictionary_array_shape(data[dictionary_array_field]):
			return false
	var pending_battles_value: Variant = data.get("pending_battles", [])
	if not _has_dictionary_array_shape(pending_battles_value):
		return false
	var history_points: Array = data.get("kingdom_history", [])
	for history_point_value in history_points:
		if not history_point_value is Dictionary:
			return false
		var history_point: Dictionary = history_point_value
		if not SaveDataValidatorScript.is_integer_number(history_point.get("turn", -1)):
			return false
		if not SaveDataValidatorScript.is_integer_number_array(history_point.get("population", [])):
			return false
		if not SaveDataValidatorScript.is_integer_number_array(history_point.get("cities", [])):
			return false
	return true


static func _has_valid_relation_record_shape(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var record: Dictionary = value
	for field_name in ["opinion_modifiers", "containment_coalition", "public_statement"]:
		if record.has(field_name) and not record.get(field_name) is Dictionary:
			return false
	for field_name in ["casus_belli", "relationship_history"]:
		if record.has(field_name) and not _has_dictionary_array_shape(record.get(field_name, [])):
			return false
	var coalition_value: Variant = record.get("containment_coalition", {})
	if coalition_value is Dictionary and coalition_value.has("ally_ids") and not coalition_value.get("ally_ids") is Array:
		return false
	return true


static func _has_valid_kingdom_record_shape(kingdom: Dictionary, world_radius: int) -> bool:
	for cell_field in ["capital_cell", "army_cell"]:
		if not _is_valid_optional_saved_world_cell(kingdom, cell_field, world_radius):
			return false
	if not _is_valid_optional_saved_world_cell(kingdom, "war_target_cell", world_radius, true):
		return false
	for field_name in ["faction", "diplomacy_profile", "hero", "army_upgrades"]:
		if kingdom.has(field_name) and not kingdom.get(field_name) is Dictionary:
			return false
	if kingdom.has("army_route_target_key") and typeof(kingdom.get("army_route_target_key")) != TYPE_STRING:
		return false
	if kingdom.has("army_route_detour_active") and typeof(kingdom.get("army_route_detour_active")) != TYPE_BOOL:
		return false
	var route_path: Array = []
	if kingdom.has("army_route_path"):
		var route_path_value: Variant = kingdom.get("army_route_path")
		if not route_path_value is Array or not SaveDataValidatorScript.is_integer_number_array(route_path_value):
			return false
		route_path = route_path_value
		var maximum_route_cells := 1 + 3 * WorldGeneratorScript.WORLD_RADIUS * (WorldGeneratorScript.WORLD_RADIUS + 1)
		if route_path.size() > maximum_route_cells:
			return false
		var previous_route_cell := NO_PLAYER_CELL
		for route_cell_value in route_path:
			var route_cell := _decode_saved_world_cell(int(route_cell_value), world_radius)
			if not _is_inside_saved_world(route_cell, world_radius):
				return false
			if _is_inside_saved_world(previous_route_cell, world_radius) and WorldGeneratorScript.hex_distance(previous_route_cell, route_cell) != 1:
				return false
			previous_route_cell = route_cell
		if not route_path.is_empty():
			var saved_army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), NO_PLAYER_CELL)
			var first_cached_cell := _decode_saved_world_cell(int(route_path[0]), world_radius)
			if not _is_inside_saved_world(saved_army_cell, world_radius) or WorldGeneratorScript.hex_distance(saved_army_cell, first_cached_cell) != 1:
				return false
	var route_target_cell_array: Array = []
	if kingdom.has("army_route_path_target_cell"):
		var route_target_cell_value: Variant = kingdom.get("army_route_path_target_cell")
		if not route_target_cell_value is Array:
			return false
		route_target_cell_array = route_target_cell_value
		if not route_target_cell_array.is_empty():
			if not SaveDataValidatorScript.is_valid_cell_array(route_target_cell_array):
				return false
			var route_target_cell := WorldGeneratorScript.array_to_cell(route_target_cell_array, NO_PLAYER_CELL)
			if not _is_inside_saved_world(route_target_cell, world_radius):
				return false
	if not route_path.is_empty():
		if not bool(kingdom.get("army_route_detour_active", false)) or route_target_cell_array.is_empty() or str(kingdom.get("army_route_target_key", "")).is_empty():
			return false
	elif not route_target_cell_array.is_empty():
		return false
	for field_name in ["army", "cities", "outposts"]:
		var records_value: Variant = kingdom.get(field_name, [])
		if not _has_dictionary_array_shape(records_value):
			return false
	var cities_value: Array = kingdom.get("cities", [])
	for city_item in cities_value:
		if not city_item is Dictionary:
			return false
		var city_value: Dictionary = city_item
		if not _is_valid_optional_saved_world_cell(city_value, "cell", world_radius):
			return false
		for field_name in ["building_levels", "siege_state"]:
			if city_value.has(field_name) and not city_value.get(field_name) is Dictionary:
				return false
		if city_value.has("buildings") and not city_value.get("buildings") is Array:
			return false
		for field_name in ["build_queue", "province_improvements", "active_random_events", "garrison"]:
			if city_value.has(field_name) and not _has_dictionary_array_shape(city_value.get(field_name, [])):
				return false
	var outposts_value: Array = kingdom.get("outposts", [])
	for outpost_item in outposts_value:
		if not outpost_item is Dictionary:
			return false
		var outpost_value: Dictionary = outpost_item
		if not _is_valid_optional_saved_world_cell(outpost_value, "cell", world_radius):
			return false
		if outpost_value.has("province_improvements") and not _has_dictionary_array_shape(outpost_value.get("province_improvements", [])):
			return false
	return true


static func _is_inside_saved_world(cell: Vector2i, world_radius: int) -> bool:
	return WorldGeneratorScript.hex_distance(Vector2i.ZERO, cell) <= world_radius


static func _decode_saved_world_cell(encoded: int, world_radius: int) -> Vector2i:
	var width := WorldGeneratorScript.WORLD_RADIUS * 2 + 1
	if encoded < 0 or encoded >= width * width:
		return NO_PLAYER_CELL
	var q := floori(float(encoded) / float(width)) - WorldGeneratorScript.WORLD_RADIUS
	var r := posmod(encoded, width) - WorldGeneratorScript.WORLD_RADIUS
	var cell := Vector2i(q, r)
	return cell if _is_inside_saved_world(cell, world_radius) else NO_PLAYER_CELL


static func _is_valid_optional_saved_world_cell(
		record: Dictionary,
		field_name: String,
		world_radius: int,
		allow_empty_sentinel: bool = false
) -> bool:
	if not record.has(field_name):
		return true
	var cell_value: Variant = record[field_name]
	# Only target cells may use [] as the legacy-safe "no target" sentinel.
	if allow_empty_sentinel and cell_value is Array and cell_value.is_empty():
		return true
	if not SaveDataValidatorScript.is_valid_cell_array(cell_value):
		return false
	var cell := WorldGeneratorScript.array_to_cell(cell_value, NO_PLAYER_CELL)
	return WorldGeneratorScript.hex_distance(Vector2i.ZERO, cell) <= world_radius


static func _has_dictionary_array_shape(value: Variant) -> bool:
	if not value is Array:
		return false
	var records: Array = value
	for item in records:
		if not item is Dictionary:
			return false
	return true


static func _campaign_value(campaign: Node, property_name: String, fallback: Variant) -> Variant:
	var value: Variant = campaign.get(property_name)
	return fallback if value == null else value


static func create_observer_kingdom(campaign: Node) -> Dictionary:
	var faction_value: Variant = campaign.get("player_faction")
	var faction: Dictionary = faction_value.duplicate(true) if faction_value is Dictionary else {}
	var world_seed := int(_campaign_value(campaign, "world_seed", WorldGeneratorScript.DEFAULT_SEED))
	var profile := DiplomacyCatalogScript.create_leader_profile(OBSERVER_KINGDOM_ID, faction, 2, world_seed)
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




static func capture_turn_state(campaign: Node, observer_kingdom: Dictionary = {}) -> Dictionary:
	# Main-thread capture is a reference-only manifest. Live World is read-only
	# while a turn is in flight; the worker makes its private deep copy before
	# touching any campaign field. This removes the O(world-state) copy from a frame.
	var snapshot: Dictionary = {}
	for property_name in THREAD_STATE_PROPERTIES:
		snapshot[property_name] = campaign.get(property_name)
	snapshot["__observer_kingdom"] = observer_kingdom
	return snapshot


static func capture_turn_result_state(campaign: Node) -> Dictionary:
	# The worker owns this detached campaign. After publish it never mutates the
	# arrays/dictionaries again, so the main thread can take these references
	# without a second full deep-copy of the campaign.
	var result_state: Dictionary = {}
	for property_name in THREAD_RESULT_PROPERTIES:
		result_state[property_name] = campaign.get(property_name)
	return result_state


static func apply_turn_state(campaign: Node, state_values: Dictionary) -> void:
	# Called on the main thread after the worker has completed. Update map-layer
	# revisions immediately before transferring the detached state, while the
	# previous campaign values are still available for comparison.
	if campaign.has_method("update_live_world_revisions_from_turn_state"):
		campaign.call("update_live_world_revisions_from_turn_state", state_values)
	# Ref-counted containers are transferred by reference; the detached worker
	# is freed only after CampaignState owns the new references.
	for property_name in state_values:
		campaign.set(str(property_name), state_values[property_name])


static func create_isolated_turn_campaign(state_snapshot: Dictionary) -> Node:
	# This Node is only a detached property container at this point. Its values
	# still reference the read-only Live World state until the worker detaches them.
	var isolated_campaign: Node = CampaignStateScript.new()
	for property_name in state_snapshot:
		isolated_campaign.set(str(property_name), state_snapshot[property_name])
	return isolated_campaign


static func _copy_worker_value(value: Variant) -> Variant:
	if value is Array or value is Dictionary:
		return value.duplicate(true)
	return value


static func _detach_turn_snapshot_on_worker(isolated_campaign: Node, observer_kingdom: Dictionary) -> Dictionary:
	# WorkerThreadPool owns this detached Node. No live SceneTree node, singleton
	# scene service or AudioManager is accessed while the private state is copied.
	for property_name in THREAD_STATE_PROPERTIES:
		isolated_campaign.set(property_name, _copy_worker_value(isolated_campaign.get(property_name)))
	return observer_kingdom.duplicate(true)


func advance_turn_on_snapshot(
		isolated_campaign: Node,
		observer_kingdom: Dictionary,
		result_slot: RefCounted
	) -> void:
	# This method runs on WorkerThreadPool. First detach every mutable container
	# from the live campaign references, then mutate only the private snapshot.
	# Results cross threads via a Mutex; no scene nodes or AudioManager are touched.
	var worker_started_usec := Time.get_ticks_usec()
	var detached_observer := _detach_turn_snapshot_on_worker(isolated_campaign, observer_kingdom)
	var simulation_result := advance_turn(isolated_campaign, detached_observer)
	var updated_state: Dictionary = capture_turn_result_state(isolated_campaign)
	var worker_usec := Time.get_ticks_usec() - worker_started_usec
	result_slot.call("publish", {
		"simulation_result": simulation_result,
		"campaign_state": updated_state,
		"worker_usec": worker_usec,
	})

static func _shallow_dictionary_array(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for item in value:
			if item is Dictionary:
				result.append(item)
	return result


static func _build_owned_turn_kingdoms(campaign: Node, observer_kingdom: Dictionary) -> Array[Dictionary]:
	# The campaign passed here is the worker-owned snapshot, not the live singleton.
	# Reuse its detached kingdom dictionaries and build only a new array container.
	var result := _shallow_dictionary_array(_campaign_value(campaign, "kingdoms", []))
	result.append(observer_kingdom)
	return result


static func advance_turn(campaign: Node, observer_kingdom: Dictionary) -> Dictionary:
	var combined: Array[Dictionary] = _build_owned_turn_kingdoms(campaign, observer_kingdom)
	if combined.size() != OBSERVER_KINGDOM_ID + 1:
		return {"success": false, "message": "Симуляция должна содержать ровно десять держав."}
	var current_turn: int = int(_campaign_value(campaign, "turn_number", 1))
	if current_turn < 1 or current_turn >= SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER:
		return {"success": false, "message": "Достигнут допустимый предел номера хода живого мира."}
	var turn: int = current_turn + 1
	var world_seed: int = int(_campaign_value(campaign, "world_seed", WorldGeneratorScript.DEFAULT_SEED))
	var generation: int = int(_campaign_value(campaign, "world_generation_version", WorldGeneratorScript.WORLD_GENERATION_VERSION))
	var difficulty: String = str(_campaign_value(campaign, "difficulty_id", "standard"))
	var previous_construction: Dictionary = _capture_construction_markers(combined)
	var previous_sieges: Dictionary = _capture_siege_markers(combined)
	var relations_value: Variant = campaign.get("diplomacy_relations")
	var relations: Dictionary = relations_value if relations_value is Dictionary else {}
	var locations: Array[Dictionary] = _shallow_dictionary_array(_campaign_value(campaign, "neutral_locations", []))
	var neutral_cells: Array[Vector2i] = []
	for location in locations:
		neutral_cells.append(WorldGeneratorScript.array_to_cell(location.get("cell", [])))
	var no_player_cells: Array[Vector2i] = []
	var no_player_cities: Array[Dictionary] = []
	var no_pending_offers: Array[Dictionary] = []

	# The regular diplomacy processor already evaluates every AI-vs-AI pair.
	# Its legacy human-player slot is neutralized below because all ten realms
	# in this scene are autonomous.
	var diplomacy_started_usec: int = Time.get_ticks_usec()
	var diplomacy_result: Dictionary = DiplomacyCatalogScript.process_turn(
		relations,
		combined,
		turn,
		world_seed,
		0.0,
		no_pending_offers,
		no_player_cells,
		{},
		no_player_cells,
		true
	)
	var diplomacy_events: Array[String] = _copy_string_array(diplomacy_result.get("events", []))
	var diplomacy_usec: int = Time.get_ticks_usec() - diplomacy_started_usec
	_reset_unused_player_relations(relations, combined.size(), turn)
	_prepare_live_world_heroes(combined, relations, turn)
	_apply_diplomacy_hero_bonuses(combined, relations, turn)

	var event_state_value: Variant = campaign.get("live_world_random_event_state")
	var random_event_result: Dictionary = RandomEventDirectorScript.prepare_turn(
		combined,
		relations,
		event_state_value,
		world_seed,
		generation,
		turn
	)
	var random_event_state: Dictionary = random_event_result.get("state", RandomEventDirectorScript.create_state(world_seed))
	var random_event_records: Array[Dictionary] = random_event_result.get("events", [])

	var previous_city_levels: Dictionary = _capture_city_development_levels(combined)
	var kingdom_ai_started_usec: int = Time.get_ticks_usec()
	var battle_reports: Array[Dictionary] = []
	var kingdom_events: Array[String] = KingdomAIScript.process_turns(
		combined,
		turn,
		NO_PLAYER_CELL,
		no_player_cells,
		world_seed,
		generation,
		neutral_cells,
		relations,
		locations,
		no_player_cells,
		no_player_cities,
		"auto",
		difficulty,
		battle_reports
	)
	RandomEventDirectorScript.apply_turn_effects(combined)
	kingdom_events.append_array(_collect_city_development_events(combined, previous_city_levels))
	var hero_feed_events: Array[String] = []
	_award_battle_experience(combined, battle_reports, relations, world_seed, turn, hero_feed_events)
	_award_siege_experience(combined, previous_sieges, relations, world_seed, turn, hero_feed_events)
	_award_construction_experience(combined, previous_construction, relations, world_seed, turn, hero_feed_events)
	_award_diplomacy_experience(combined, diplomacy_events, relations, world_seed, turn, hero_feed_events)
	var ransom_events: Array[String] = LiveWorldHeroProgressionCatalogScript.process_ransoms(combined, world_seed, turn)
	for ransom_event in ransom_events:
		_add_hero_feed_event(hero_feed_events, ransom_event)
	var kingdom_ai_usec: int = Time.get_ticks_usec() - kingdom_ai_started_usec
	var finalization_started_usec: int = Time.get_ticks_usec()
	var ascension_events: Array[String] = _advance_arcane_progress(combined, locations)

	campaign.set("turn_number", turn)
	campaign.set("neutral_locations", locations)
	campaign.set("diplomacy_relations", relations)
	campaign.set("kingdoms", combined)
	campaign.set("arcane_victory_progress", 0)
	campaign.set("last_diplomacy_events", _filter_autonomous_events(diplomacy_events))
	campaign.set("last_kingdom_events", kingdom_events)
	campaign.set("live_world_random_event_state", random_event_state)
	campaign.call("_apply_arcane_containment_pressure")

	var updated_relations_value: Variant = campaign.get("diplomacy_relations")
	var updated_relations: Dictionary = updated_relations_value if updated_relations_value is Dictionary else {}
	_reset_unused_player_relations(updated_relations, combined.size(), turn)
	campaign.set("diplomacy_relations", updated_relations)
	var updated_kingdoms: Array[Dictionary] = combined
	if updated_kingdoms.size() != OBSERVER_KINGDOM_ID + 1:
		return {"success": false, "message": "Потеряна запись одной из держав во время хода."}

	var next_observer: Dictionary = updated_kingdoms[OBSERVER_KINGDOM_ID]
	var kingdom_history_point := _build_kingdom_history_point(updated_kingdoms, turn)
	var ai_kingdoms: Array[Dictionary] = []
	for index in range(OBSERVER_KINGDOM_ID):
		ai_kingdoms.append(updated_kingdoms[index])
	campaign.set("kingdoms", ai_kingdoms)
	campaign.call("_sync_primary_kingdom")
	sync_observer_to_campaign(campaign, next_observer, false)
	var army_positions := _build_army_position_snapshot(campaign)

	var all_events: Array[String] = []
	all_events.append_array(_filter_autonomous_events(_campaign_value(campaign, "last_diplomacy_events", [])))
	all_events.append_array(kingdom_events)
	all_events.append_array(ascension_events)
	var finalization_usec: int = Time.get_ticks_usec() - finalization_started_usec
	return {
		"success": true,
		"turn_number": turn,
		"observer_kingdom": next_observer,
		"events": all_events,
		"hero_events": hero_feed_events,
		"random_events": random_event_records,
		"battles": battle_reports,
		"kingdom_history_point": kingdom_history_point,
		"army_positions": army_positions,
		"phase_usec": {
			"diplomacy": diplomacy_usec,
			"kingdom_ai": kingdom_ai_usec,
			"finalization": finalization_usec,
		},
	}


static func _build_army_position_snapshot(campaign: Node) -> Dictionary:
	# The worker prepares this tiny visual transition manifest while it already
	# owns the detached campaign. Main-thread commit only swaps the Dictionary.
	var positions: Dictionary = {}
	var kingdoms_value: Variant = campaign.get("kingdoms")
	if kingdoms_value is Array:
		var kingdoms: Array = kingdoms_value
		for kingdom_index in range(kingdoms.size()):
			var kingdom_value: Variant = kingdoms[kingdom_index]
			if not kingdom_value is Dictionary:
				continue
			var kingdom: Dictionary = kingdom_value
			var army_value: Variant = kingdom.get("army", [])
			if not bool(kingdom.get("alive", true)) or not army_value is Array or (army_value as Array).is_empty():
				continue
			positions["kingdom:%d" % kingdom_index] = WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
	var player_armies_value: Variant = campaign.get("player_armies")
	if player_armies_value is Array:
		var player_armies: Array = player_armies_value
		for army_index in range(player_armies.size()):
			var army_value: Variant = player_armies[army_index]
			if not army_value is Dictionary:
				continue
			var army_record: Dictionary = army_value
			var units_value: Variant = army_record.get("units", [])
			if not units_value is Array or (units_value as Array).is_empty():
				continue
			var army_id := str(army_record.get("id", "player_%d" % army_index))
			positions["player:%s" % army_id] = WorldGeneratorScript.array_to_cell(army_record.get("cell", []), Vector2i(9999, 9999))
	return positions


static func _build_kingdom_history_point(kingdoms: Array[Dictionary], turn_number: int) -> Dictionary:
	# History only needs city count and population. Calculate it on the worker
	# while the detached turn state is already resident, instead of rescanning
	# every settlement during the main-thread commit.
	var populations: Array[int] = []
	var city_counts: Array[int] = []
	for kingdom in kingdoms:
		var cities_value: Variant = kingdom.get("cities", [])
		var cities: Array = cities_value if cities_value is Array else []
		var population := 0
		for city_value in cities:
			if city_value is Dictionary:
				population += int(city_value.get("population", 0))
		populations.append(population)
		city_counts.append(cities.size())
	return {"turn": turn_number, "population": populations, "cities": city_counts}


static func _prepare_live_world_heroes(kingdoms: Array[Dictionary], relations: Dictionary, turn_number: int) -> void:
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var kingdom_id := int(kingdom.get("id", kingdom_index))
		var hero_value: Variant = kingdom.get("hero", {})
		var hero := LiveWorldHeroProgressionCatalogScript.normalize_hero_record(hero_value, kingdom, kingdom_id, turn_number)
		var situation := _build_hero_situation(kingdom, kingdoms, relations, kingdom_id)
		hero = LiveWorldHeroProgressionCatalogScript.update_ai_assignment(hero, kingdom, situation)
		kingdom["hero"] = hero
		kingdoms[kingdom_index] = kingdom


static func _build_hero_situation(kingdom: Dictionary, kingdoms: Array[Dictionary], relations: Dictionary, kingdom_id: int) -> Dictionary:
	var army_value: Variant = kingdom.get("army", [])
	var army: Array = army_value if army_value is Array else []
	var cities_value: Variant = kingdom.get("cities", [])
	var cities: Array = cities_value if cities_value is Array else []
	var total_gold := 0
	var total_food := 0
	var population := 0
	for city_value in cities:
		if not city_value is Dictionary:
			continue
		total_gold += maxi(0, int(city_value.get("gold", 0)))
		total_food += maxi(0, int(city_value.get("food", 0)))
		population += maxi(0, int(city_value.get("population", 0)))
	var war_count := 0
	var negative_relations := 0
	for other_id in range(kingdoms.size()):
		if other_id == kingdom_id:
			continue
		var relation := DiplomacyCatalogScript.get_record(relations, kingdom_id, other_id)
		var treaty := str(relation.get("treaty", "peace"))
		if treaty == "war":
			war_count += 1
		if int(relation.get("relation", 0)) <= LiveWorldHeroProgressionCatalogScript.AI_NEGATIVE_RELATION_THRESHOLD:
			negative_relations += 1
	var movement_status := str(kingdom.get("war_movement_status", "idle"))
	var stall_count := int(kingdom.get("war_stall_count", 0))
	var has_war_target := not str(kingdom.get("war_target_kind", "")).is_empty()
	var at_war := war_count > 0 or has_war_target
	if relations.is_empty() and has_war_target and war_count == 0:
		war_count = 1
	return {
		"at_war": at_war,
		"war_count": war_count,
		"negative_relations": negative_relations,
		"army_size": army.size(),
		"city_count": cities.size(),
		"gold": total_gold,
		"food": total_food,
		"population": population,
		"war_stall_count": stall_count,
		"border_pressure": at_war or movement_status in ["blocked", "no_target"] or stall_count >= 2,
	}


static func _apply_diplomacy_hero_bonuses(kingdoms: Array[Dictionary], relations: Dictionary, turn_number: int) -> void:
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var kingdom_id := int(kingdom.get("id", kingdom_index))
		var hero_value: Variant = kingdom.get("hero", {})
		if not hero_value is Dictionary:
			continue
		var bonus := LiveWorldHeroProgressionCatalogScript.get_diplomacy_relation_bonus(hero_value, kingdom_id, turn_number)
		if bonus <= 0:
			continue
		for other_id in range(kingdoms.size()):
			if other_id == kingdom_id:
				continue
			var relation := DiplomacyCatalogScript.get_record(relations, kingdom_id, other_id)
			if str(relation.get("treaty", "peace")) == "war":
				continue
			var current_relation := int(relation.get("relation", 0))
			var next_relation := clampi(current_relation + bonus, -100, 100)
			if next_relation == current_relation:
				continue
			relation["relation"] = next_relation
			DiplomacyCatalogScript.set_record(relations, kingdom_id, other_id, relation)


static func _capture_construction_markers(kingdoms: Array[Dictionary]) -> Dictionary:
	var markers: Dictionary = {}
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var kingdom_id := int(kingdom.get("id", kingdom_index))
		var cities_value: Variant = kingdom.get("cities", [])
		if not cities_value is Array:
			continue
		for city_value in cities_value:
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			var cell_value: Variant = city.get("cell", [])
			if not cell_value is Array or cell_value.size() < 2:
				continue
			var cell_key := "%d:%d" % [int(cell_value[0]), int(cell_value[1])]
			var buildings: Dictionary = {}
			var levels_value: Variant = city.get("building_levels", {})
			var levels: Dictionary = levels_value if levels_value is Dictionary else {}
			var building_values: Variant = city.get("buildings", [])
			if building_values is Array:
				for building_value in building_values:
					var building_id := str(building_value)
					buildings[building_id] = maxi(1, int(levels.get(building_id, 1)))
			var improvements_value: Variant = city.get("province_improvements", [])
			var improvements: Array = improvements_value if improvements_value is Array else []
			var improvement_keys: Array[String] = []
			for improvement_value in improvements:
				if improvement_value is Dictionary:
					var improvement_cell: Variant = improvement_value.get("cell", [])
					var improvement_cell_key := ""
					if improvement_cell is Array and improvement_cell.size() >= 2:
						improvement_cell_key = "%d:%d" % [int(improvement_cell[0]), int(improvement_cell[1])]
					improvement_keys.append("%s:%s" % [str(improvement_value.get("id", "")), improvement_cell_key])
			markers[cell_key] = {
				"kingdom_id": kingdom_id,
				"city_name": str(city.get("name", "Поселение")),
				"buildings": buildings,
				"improvements": improvement_keys,
			}
	return markers


static func _capture_siege_markers(kingdoms: Array[Dictionary]) -> Dictionary:
	var markers: Dictionary = {}
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var owner_id := int(kingdom.get("id", kingdom_index))
		var cities_value: Variant = kingdom.get("cities", [])
		if not cities_value is Array:
			continue
		for city_value in cities_value:
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			var siege_value: Variant = city.get("siege_state", {})
			if not siege_value is Dictionary or siege_value.is_empty():
				continue
			var cell_value: Variant = city.get("cell", [])
			if not cell_value is Array or cell_value.size() < 2:
				continue
			var key := "%d:%d" % [int(cell_value[0]), int(cell_value[1])]
			markers[key] = {
				"owner_id": owner_id,
				"attacker_id": int(siege_value.get("attacker_id", -1)),
				"ticks": clampi(int(siege_value.get("ticks", 0)), 0, 1000),
				"city_name": str(city.get("name", "город")),
			}
	return markers


static func _award_battle_experience(
		kingdoms: Array[Dictionary],
		battles: Array[Dictionary],
		relations: Dictionary,
		world_seed: int,
		turn_number: int,
		hero_events: Array[String]
) -> void:
	for battle_index in range(battles.size()):
		var battle: Dictionary = battles[battle_index]
		var attacker_leader_value: Variant = battle.get("attacker_leader", {})
		var defender_leader_value: Variant = battle.get("defender_leader", {})
		# The IDs written by KingdomAI are authoritative. Only fall back to leader/name
		# matching for legacy or externally supplied reports that predate stable IDs.
		var attacker_id := -1
		if battle.has("attacker_kingdom_id"):
			var attacker_id_value: Variant = battle.get("attacker_kingdom_id", -1)
			if SaveDataValidatorScript.is_integer_number(attacker_id_value):
				var candidate_attacker_id := int(attacker_id_value)
				if candidate_attacker_id >= 0 and candidate_attacker_id < kingdoms.size():
					attacker_id = candidate_attacker_id
		else:
			attacker_id = _find_battle_hero_id(kingdoms, attacker_leader_value, str(battle.get("attacker_name", "")))
		var defender_id := -1
		if battle.has("defender_kingdom_id"):
			var defender_id_value: Variant = battle.get("defender_kingdom_id", -1)
			if SaveDataValidatorScript.is_integer_number(defender_id_value):
				var candidate_defender_id := int(defender_id_value)
				if candidate_defender_id >= 0 and candidate_defender_id < kingdoms.size():
					defender_id = candidate_defender_id
		else:
			defender_id = _find_battle_hero_id(kingdoms, defender_leader_value, str(battle.get("defender_name", "")))
		var attacker_won := bool(battle.get("attacker_won", false))
		var battle_type := str(battle.get("battle_type", "field"))
		var battle_context := "осадном штурме" if battle_type == "siege" else "полевом бою"
		var attacker_result := "Победа" if attacker_won else "Поражение"
		var defender_result := "Поражение" if attacker_won else "Победа"
		var seed_offset := int(battle.get("battle_seed", battle_index))
		if attacker_id >= 0:
			var attacker_xp := LiveWorldHeroProgressionCatalogScript.XP_BATTLE_VICTORY if attacker_won else LiveWorldHeroProgressionCatalogScript.XP_BATTLE_DEFEAT
			if battle_type == "siege":
				attacker_xp += LiveWorldHeroProgressionCatalogScript.XP_SIEGE_ASSAULT
			_grant_hero_experience(kingdoms, attacker_id, attacker_xp, "battle", "%s в %s" % [attacker_result, battle_context], relations, world_seed, turn_number, hero_events)
		if defender_id >= 0:
			var defender_xp := LiveWorldHeroProgressionCatalogScript.XP_BATTLE_DEFEAT if attacker_won else LiveWorldHeroProgressionCatalogScript.XP_BATTLE_VICTORY
			if battle_type == "siege":
				defender_xp += LiveWorldHeroProgressionCatalogScript.XP_SIEGE_ASSAULT
			_grant_hero_experience(kingdoms, defender_id, defender_xp, "battle", "%s в %s" % [defender_result, battle_context], relations, world_seed, turn_number, hero_events)
		if battle_type not in ["field", "siege"]:
			continue
		var loser_id := attacker_id if not attacker_won else defender_id
		var captor_id := defender_id if not attacker_won else attacker_id
		if loser_id < 0:
			continue
		var before_count := int(battle.get("attacker_before", 0)) if not attacker_won else int(battle.get("defender_before", 0))
		var after_count := int(battle.get("attacker_after", 0)) if not attacker_won else int(battle.get("defender_after", 0))
		var loss_ratio := float(maxi(0, before_count - after_count)) / float(maxi(1, before_count))
		var losing_kingdom: Dictionary = kingdoms[loser_id]
		var losing_hero_value: Variant = losing_kingdom.get("hero", {})
		if not losing_hero_value is Dictionary:
			continue
		var fate_result := LiveWorldHeroProgressionCatalogScript.resolve_battle_fate(
			losing_hero_value,
			true,
			captor_id,
			loss_ratio,
			world_seed,
			turn_number,
			loser_id,
			seed_offset
		)
		losing_kingdom["hero"] = fate_result.get("hero", losing_hero_value)
		kingdoms[loser_id] = losing_kingdom
		_add_hero_feed_event(hero_events, str(fate_result.get("event", "")))


static func _find_battle_hero_id(kingdoms: Array[Dictionary], leader_value: Variant, participant_name: String) -> int:
	if leader_value is Dictionary:
		var leader_name := str(leader_value.get("name", "")).strip_edges()
		if not leader_name.is_empty():
			for kingdom_index in range(kingdoms.size()):
				var hero_value: Variant = kingdoms[kingdom_index].get("hero", {})
				if hero_value is Dictionary and str(hero_value.get("name", "")).strip_edges() == leader_name:
					return kingdom_index
	var normalized_participant := participant_name.strip_edges()
	for kingdom_index in range(kingdoms.size()):
		var kingdom_name := str(kingdoms[kingdom_index].get("name", "")).strip_edges()
		if not kingdom_name.is_empty() and normalized_participant == kingdom_name:
			return kingdom_index
	return -1


static func _award_siege_experience(
		kingdoms: Array[Dictionary],
		previous_sieges: Dictionary,
		relations: Dictionary,
		world_seed: int,
		turn_number: int,
		hero_events: Array[String]
) -> void:
	var current_sieges := _capture_siege_markers(kingdoms)
	for cell_key in current_sieges:
		var current: Dictionary = current_sieges[cell_key]
		var previous_value: Variant = previous_sieges.get(cell_key, {})
		var previous: Dictionary = previous_value if previous_value is Dictionary else {}
		var previous_ticks := int(previous.get("ticks", 0)) if int(previous.get("attacker_id", -2)) == int(current.get("attacker_id", -1)) else 0
		var tick_delta := clampi(int(current.get("ticks", 0)) - previous_ticks, 0, LiveWorldHeroProgressionCatalogScript.MAX_SIEGE_XP_TICKS_PER_TURN)
		if tick_delta <= 0:
			continue
		var attacker_id := int(current.get("attacker_id", -1))
		var defender_id := int(current.get("owner_id", -1))
		var city_name := str(current.get("city_name", "город"))
		if attacker_id >= 0 and attacker_id < kingdoms.size():
			_grant_hero_experience(kingdoms, attacker_id, tick_delta * LiveWorldHeroProgressionCatalogScript.XP_SIEGE_PER_TICK, "siege", "Продолжил осаду %s" % city_name, relations, world_seed, turn_number, hero_events)
		if defender_id >= 0 and defender_id < kingdoms.size():
			_grant_hero_experience(kingdoms, defender_id, tick_delta * LiveWorldHeroProgressionCatalogScript.XP_SIEGE_DEFENCE_PER_TICK, "siege_defence", "Удерживал оборону %s" % city_name, relations, world_seed, turn_number, hero_events)


static func _award_construction_experience(
		kingdoms: Array[Dictionary],
		previous_construction: Dictionary,
		relations: Dictionary,
		world_seed: int,
		turn_number: int,
		hero_events: Array[String]
) -> void:
	var current_markers := _capture_construction_markers(kingdoms)
	for cell_key in current_markers:
		if not previous_construction.has(cell_key):
			continue
		var current: Dictionary = current_markers[cell_key]
		var previous: Dictionary = previous_construction[cell_key]
		var current_buildings: Dictionary = current.get("buildings", {})
		var previous_buildings: Dictionary = previous.get("buildings", {})
		var current_improvements: Array = current.get("improvements", [])
		var previous_improvements: Array = previous.get("improvements", [])
		var completed_count := 0
		var completed_names: Array[String] = []
		for building_id in current_buildings:
			var current_level := int(current_buildings[building_id])
			var previous_level := int(previous_buildings.get(building_id, 0))
			if current_level > previous_level:
				completed_count += 1
				completed_names.append(str(building_id))
		if current_improvements.size() > previous_improvements.size():
			completed_count += current_improvements.size() - previous_improvements.size()
			completed_names.append("улучшение провинции")
		if completed_count <= 0:
			continue
		var kingdom_id := int(current.get("kingdom_id", -1))
		if kingdom_id < 0 or kingdom_id >= kingdoms.size():
			continue
		var amount := completed_count * LiveWorldHeroProgressionCatalogScript.XP_CONSTRUCTION
		var city_name := str(current.get("city_name", "поселение"))
		var detail := "Завершено строительство в %s: %s" % [city_name, ", ".join(completed_names)]
		_grant_hero_experience(kingdoms, kingdom_id, amount, "construction", detail, relations, world_seed, turn_number, hero_events)


static func _award_diplomacy_experience(
		kingdoms: Array[Dictionary],
		diplomacy_events: Array[String],
		relations: Dictionary,
		world_seed: int,
		turn_number: int,
		hero_events: Array[String]
) -> void:
	var awarded: Dictionary = {}
	for message in diplomacy_events:
		var normalized_message := message.to_lower()
		for kingdom_index in range(kingdoms.size()):
			if awarded.has(kingdom_index):
				continue
			var kingdom: Dictionary = kingdoms[kingdom_index]
			var kingdom_name := str(kingdom.get("name", "")).strip_edges().to_lower()
			if kingdom_name.is_empty() or not normalized_message.contains(kingdom_name):
				continue
			_grant_hero_experience(
				kingdoms,
				kingdom_index,
				LiveWorldHeroProgressionCatalogScript.XP_DIPLOMACY_ACTION,
				"diplomacy",
				"Дипломатическое событие: %s" % message,
				relations,
				world_seed,
				turn_number,
				hero_events
			)
			awarded[kingdom_index] = true


static func _grant_hero_experience(
		kingdoms: Array[Dictionary],
		kingdom_id: int,
		amount: int,
		source_id: String,
		feat_text: String,
		relations: Dictionary,
		world_seed: int,
		turn_number: int,
		hero_events: Array[String]
) -> void:
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return
	var kingdom: Dictionary = kingdoms[kingdom_id]
	var hero_value: Variant = kingdom.get("hero", {})
	if not hero_value is Dictionary:
		return
	var situation := _build_hero_situation(kingdom, kingdoms, relations, kingdom_id)
	var xp_result := LiveWorldHeroProgressionCatalogScript.grant_experience(
		hero_value,
		amount,
		source_id,
		feat_text,
		world_seed,
		turn_number,
		kingdom_id,
		kingdom,
		situation
	)
	kingdom["hero"] = xp_result.get("hero", hero_value)
	kingdoms[kingdom_id] = kingdom
	var events_value: Variant = xp_result.get("events", [])
	if events_value is Array:
		for event_value in events_value:
			_add_hero_feed_event(hero_events, str(event_value))


static func _add_hero_feed_event(events: Array[String], message: String) -> void:
	var clean_message := message.strip_edges()
	if clean_message.is_empty() or events.size() >= LiveWorldHeroProgressionCatalogScript.MAX_HERO_FEED_EVENTS_PER_TURN:
		return
	events.append(clean_message)


static func _capture_city_development_levels(kingdoms: Array[Dictionary]) -> Dictionary:
	var levels: Dictionary = {}
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var kingdom_id := int(kingdom.get("id", kingdom_index))
		var cities_value: Variant = kingdom.get("cities", [])
		if not cities_value is Array:
			continue
		for city_index in range(cities_value.size()):
			var city_value: Variant = cities_value[city_index]
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			var population := int(city.get("population", 1))
			levels["%d:%d" % [kingdom_id, city_index]] = CityDevelopmentCatalogScript.get_city_level(population)
	return levels


static func _collect_city_development_events(kingdoms: Array[Dictionary], previous_levels: Dictionary) -> Array[String]:
	var events: Array[String] = []
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var kingdom_id := int(kingdom.get("id", kingdom_index))
		var kingdom_name := str(kingdom.get("name", "Неизвестная держава"))
		var cities_value: Variant = kingdom.get("cities", [])
		if not cities_value is Array:
			continue
		for city_index in range(cities_value.size()):
			var city_value: Variant = cities_value[city_index]
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			var key := "%d:%d" % [kingdom_id, city_index]
			var previous_level := int(previous_levels.get(key, 1))
			var next_level := CityDevelopmentCatalogScript.get_city_level(int(city.get("population", 1)))
			if next_level <= previous_level:
				continue
			var level_data: Dictionary = CityDevelopmentCatalogScript.CITY_LEVELS.get(next_level, CityDevelopmentCatalogScript.CITY_LEVELS[1])
			var level_name := str(level_data.get("name", "новый уровень"))
			events.append("Поселение «%s» державы «%s» выросло до уровня «%s»." % [str(city.get("name", "Безымянное поселение")), kingdom_name, level_name])
			if events.size() >= 4:
				return events
	return events


static func sync_observer_to_campaign(campaign: Node, observer_kingdom: Dictionary, duplicate_data: bool = true) -> void:
	var cities := _copy_dictionary_array(observer_kingdom.get("cities", [])) if duplicate_data else _shallow_dictionary_array(observer_kingdom.get("cities", []))
	var outposts := _copy_dictionary_array(observer_kingdom.get("outposts", [])) if duplicate_data else _shallow_dictionary_array(observer_kingdom.get("outposts", []))
	var army := _copy_dictionary_array(observer_kingdom.get("army", [])) if duplicate_data else _shallow_dictionary_array(observer_kingdom.get("army", []))
	var hero_value: Variant = observer_kingdom.get("hero", {})
	var hero: Dictionary = hero_value.duplicate(true) if duplicate_data and hero_value is Dictionary else (hero_value if hero_value is Dictionary else {})
	var faction_value: Variant = observer_kingdom.get("faction", {})
	var faction: Dictionary = faction_value.duplicate(true) if duplicate_data and faction_value is Dictionary else (faction_value if faction_value is Dictionary else {})
	var army_upgrades_value: Variant = observer_kingdom.get("army_upgrades", {})
	var army_upgrades: Dictionary = army_upgrades_value.duplicate(true) if duplicate_data and army_upgrades_value is Dictionary else (army_upgrades_value if army_upgrades_value is Dictionary else {})
	var army_cell := WorldGeneratorScript.array_to_cell(observer_kingdom.get("army_cell", []), NO_PLAYER_CELL)
	var capital_cell := WorldGeneratorScript.array_to_cell(observer_kingdom.get("capital_cell", []), Vector2i(-3, 1))
	var army_id := "player_primary"
	var hero_id := str(hero.get("id", "hero_ruler"))
	var armies: Array[Dictionary] = [{
		"id": army_id,
		"name": "Первая армия",
		"cell": WorldGeneratorScript.cell_to_array(army_cell),
		"units": army.duplicate(true) if duplicate_data else army,
		"hero_id": hero_id,
		"upgrades": army_upgrades.duplicate(true) if duplicate_data else army_upgrades,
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
	var diplomacy_profile_value: Variant = observer_kingdom.get("diplomacy_profile", {})
	campaign.set("player_diplomacy_profile", diplomacy_profile_value.duplicate(true) if duplicate_data and diplomacy_profile_value is Dictionary else diplomacy_profile_value)
	campaign.set("player_hero", hero)
	campaign.set("hero_roster", [hero.duplicate(true) if duplicate_data else hero] if not hero.is_empty() else [])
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
		campaign.set("city_build_queue", _copy_dictionary_array(city.get("build_queue", [])) if duplicate_data else _shallow_dictionary_array(city.get("build_queue", [])))
		var building_levels_value: Variant = city.get("building_levels", {})
		campaign.set("city_building_levels", building_levels_value.duplicate(true) if duplicate_data and building_levels_value is Dictionary else building_levels_value)
		campaign.set("city_province_improvements", _copy_dictionary_array(city.get("province_improvements", [])) if duplicate_data else _shallow_dictionary_array(city.get("province_improvements", [])))
		campaign.set("city_garrison", _copy_dictionary_array(city.get("garrison", [])) if duplicate_data else _shallow_dictionary_array(city.get("garrison", [])))
	else:
		campaign.set("city_name", str(observer_kingdom.get("capital_name", "Павшая держава")))
		campaign.set("city_cell", capital_cell)
		campaign.set("city_buildings", [])
		campaign.set("city_build_queue", [])
		campaign.set("city_building_levels", {})
		campaign.set("city_province_improvements", [])
		campaign.set("city_garrison", [])
	campaign.set("live_world_observer_mode", true)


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
	if not WorldGeneratorScript.is_inside_world(capital_cell):
		return false
	for city in cities:
		if WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999)) == capital_cell:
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
