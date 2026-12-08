extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _set_war_order(
		kingdoms: Array[Dictionary],
		attacker_id: int,
		target_id: int,
		target_kind: String,
		city_index: int,
		target_cell: Vector2i
) -> void:
	var kingdom: Dictionary = kingdoms[attacker_id]
	var target_key := "%d:%s:%d" % [target_id, target_kind, city_index]
	kingdom["war_target_kingdom_id"] = target_id
	kingdom["war_target_kind"] = target_kind
	kingdom["war_target_city_index"] = city_index
	kingdom["war_target_cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	kingdom["war_target_key"] = target_key
	kingdom["war_target_lock_until_turn"] = 22
	kingdom["war_movement_status"] = "marching"
	kingdom["war_stall_count"] = 3
	kingdom["war_movement_reason"] = "cached order"
	kingdom["army_route_target_key"] = target_key
	kingdom["army_route_detour_active"] = true
	kingdom["army_route_path"] = [WorldGeneratorScript.encode_cell(target_cell)]
	kingdom["army_route_path_target_cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	kingdom["target_kingdom_id"] = target_id
	kingdoms[attacker_id] = kingdom


func _find_free_land_cell(world_seed: int, used_cells: Array[Vector2i]) -> Vector2i:
	for q in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
		for r in range(-WorldGeneratorScript.WORLD_RADIUS, WorldGeneratorScript.WORLD_RADIUS + 1):
			var candidate := Vector2i(q, r)
			if not WorldGeneratorScript.is_inside_world(candidate) or used_cells.has(candidate):
				continue
			if WorldGeneratorScript.terrain_at(candidate, world_seed, WorldGeneratorScript.WORLD_GENERATION_VERSION) == "water":
				continue
			return candidate
	return Vector2i(9999, 9999)


func _make_survivors(kingdom: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var army_value: Variant = kingdom.get("army", [])
	if army_value is Array:
		for unit_value in army_value:
			if unit_value is Dictionary:
				result.append(unit_value.duplicate(true))
	return result


func _check_order_cleared(kingdom: Dictionary, description: String) -> void:
	_check(int(kingdom.get("war_target_kingdom_id", -99)) == -99, description + " — target kingdom cleared")
	_check(str(kingdom.get("war_target_kind", "")).is_empty(), description + " — target kind cleared")
	_check(int(kingdom.get("war_target_city_index", -1)) == -1, description + " — city index cleared")
	_check(str(kingdom.get("war_target_key", "")).is_empty(), description + " — war key cleared")
	_check(str(kingdom.get("army_route_target_key", "")).is_empty(), description + " — route key cleared")
	_check(not bool(kingdom.get("army_route_detour_active", false)), description + " — pathfinding cache deactivated")
	_check((kingdom.get("army_route_path", []) as Array).is_empty(), description + " — route cells cleared")
	_check((kingdom.get("army_route_path_target_cell", []) as Array).is_empty(), description + " — route target cell cleared")
	_check(int(kingdom.get("target_kingdom_id", -99)) == -99, description + " — strategic kingdom target cleared")


func _run() -> void:
	var world_seed := 480047
	var initial := KingdomAIScript.create_initial_kingdoms(world_seed)
	_check(initial.size() >= 4, "test fixture has four AI kingdoms")
	if initial.size() < 4:
		quit(1)
		return

	# AI city capture: remove city 0, clear orders to that city, and decrement
	# every other order pointing beyond the removed index.
	var city_kingdoms: Array[Dictionary] = initial.duplicate(true)
	var defender: Dictionary = city_kingdoms[1]
	var defender_cities: Array = defender.get("cities", [])
	var used_cells: Array[Vector2i] = []
	for city_value in defender_cities:
		if city_value is Dictionary:
			used_cells.append(WorldGeneratorScript.array_to_cell(city_value.get("cell", [])))
	var added_city_cell := _find_free_land_cell(world_seed, used_cells)
	_check(WorldGeneratorScript.is_inside_world(added_city_cell), "AI capture fixture finds an additional land cell")
	if not WorldGeneratorScript.is_inside_world(added_city_cell):
		quit(1)
		return
	var original_defender_city_count := defender_cities.size()
	defender_cities.append({
		"id": defender_cities.size(),
		"name": "Тестовый второй город",
		"cell": WorldGeneratorScript.cell_to_array(added_city_cell),
		"garrison": [],
		"siege_state": {},
		"gold": 10,
	})
	defender["cities"] = defender_cities
	city_kingdoms[1] = defender
	var captured_city: Dictionary = defender_cities[0]
	var captured_cell := WorldGeneratorScript.array_to_cell(captured_city.get("cell", []))
	_set_war_order(city_kingdoms, 0, 1, "city", 0, captured_cell)
	_set_war_order(city_kingdoms, 2, 1, "city", 1, added_city_cell)
	_set_war_order(city_kingdoms, 3, 1, "city", 0, captured_cell)
	var empty_player_cities: Array[Dictionary] = []
	KingdomAIScript._capture_city_for_kingdom(
		city_kingdoms, 0, 1, 0, empty_player_cities,
		_make_survivors(city_kingdoms[0]), 8,
		DiplomacyCatalogScript.create_initial_relations(city_kingdoms.size(), world_seed, city_kingdoms)
	)
	_check(city_kingdoms[1].get("cities", []).size() == original_defender_city_count, "captured city is removed from its former owner")
	_check_order_cleared(city_kingdoms[0], "capturing army releases its captured-city order")
	_check_order_cleared(city_kingdoms[3], "another army targeting the captured city is released")
	_check(int(city_kingdoms[2].get("war_target_city_index", -1)) == 0, "orders to a later surviving city are decremented after removal")
	_check(WorldGeneratorScript.array_to_cell(city_kingdoms[2].get("war_target_cell", [])) == added_city_cell, "remapped city order keeps the same destination cell")
	_check((city_kingdoms[2].get("army_route_path", []) as Array).is_empty(), "remapped city order drops route cached under the old index")
	_check(str(city_kingdoms[2].get("war_target_key", "")) == "1:city:0", "remapped city order receives the canonical new key")

	# Player city capture also shifts pending manual-siege references.
	var player_kingdoms: Array[Dictionary] = initial.duplicate(true)
	var player_cities: Array[Dictionary] = []
	var player_used_cells: Array[Vector2i] = []
	for _city_index in range(3):
		var player_city_cell := _find_free_land_cell(world_seed, player_used_cells)
		player_used_cells.append(player_city_cell)
		player_cities.append({
			"id": player_cities.size(),
			"name": "Город игрока %d" % player_cities.size(),
			"cell": WorldGeneratorScript.cell_to_array(player_city_cell),
			"garrison": [],
			"siege_state": {},
		})
	var removed_player_cell := WorldGeneratorScript.array_to_cell(player_cities[0].get("cell", []))
	var retained_player_cell := WorldGeneratorScript.array_to_cell(player_cities[2].get("cell", []))
	_set_war_order(player_kingdoms, 0, DiplomacyCatalogScript.PLAYER_ID, "city", 0, removed_player_cell)
	_set_war_order(player_kingdoms, 2, DiplomacyCatalogScript.PLAYER_ID, "city", 2, retained_player_cell)
	var pending_siege: Dictionary = {
		"city_index": 2,
		"turn": 8,
		"cell": WorldGeneratorScript.cell_to_array(retained_player_cell),
	}
	player_kingdoms[2]["pending_player_siege"] = pending_siege
	player_kingdoms[0]["pending_player_siege"] = {
		"city_index": 0,
		"turn": 8,
		"cell": WorldGeneratorScript.cell_to_array(removed_player_cell),
	}
	KingdomAIScript._capture_city_for_kingdom(
		player_kingdoms, 1, DiplomacyCatalogScript.PLAYER_ID, 0, player_cities,
		_make_survivors(player_kingdoms[1]), 9,
		DiplomacyCatalogScript.create_initial_relations(player_kingdoms.size(), world_seed, player_kingdoms)
	)
	_check(player_cities.size() == 2, "captured player city is removed from player city list")
	_check_order_cleared(player_kingdoms[0], "AI releases an order targeting the captured player city")
	_check(int(player_kingdoms[2].get("war_target_city_index", -1)) == 1, "AI target index follows player city compaction")
	_check(int(player_kingdoms[2].get("pending_player_siege", {}).get("city_index", -1)) == 1, "pending manual siege index follows player city compaction")
	_check(WorldGeneratorScript.array_to_cell(player_kingdoms[2].get("pending_player_siege", {}).get("cell", [])) == retained_player_cell, "pending siege keeps the same surviving city cell")
	_check(not player_kingdoms[0].has("pending_player_siege"), "pending siege against the captured city is removed")

	# Field-army destruction releases only army-target orders; city orders survive.
	var army_target_kingdoms: Array[Dictionary] = initial.duplicate(true)
	var army_target_cell := WorldGeneratorScript.array_to_cell(army_target_kingdoms[1].get("army_cell", []))
	_set_war_order(army_target_kingdoms, 0, 1, "army", -1, army_target_cell)
	_set_war_order(army_target_kingdoms, 2, 1, "army", -1, army_target_cell)
	var still_valid_city_cell := WorldGeneratorScript.array_to_cell(army_target_kingdoms[1].get("cities", [])[0].get("cell", []))
	_set_war_order(army_target_kingdoms, 3, 1, "city", 0, still_valid_city_cell)
	KingdomAIScript.clear_war_orders_targeting_kingdom(army_target_kingdoms, 1, "army")
	_check_order_cleared(army_target_kingdoms[0], "destroyed field army order is cleared")
	_check_order_cleared(army_target_kingdoms[2], "other army pursuit of the destroyed force is cleared")
	_check(str(army_target_kingdoms[3].get("war_target_kind", "")) == "city", "destroying a field army preserves a still-valid city objective")

	# Pair peace clears both sides and all cached movement state.
	var peace_kingdoms: Array[Dictionary] = initial.duplicate(true)
	var peace_cell_0 := WorldGeneratorScript.array_to_cell(peace_kingdoms[1].get("capital_cell", []))
	var peace_cell_1 := WorldGeneratorScript.array_to_cell(peace_kingdoms[0].get("capital_cell", []))
	_set_war_order(peace_kingdoms, 0, 1, "city", 0, peace_cell_0)
	_set_war_order(peace_kingdoms, 1, 0, "city", 0, peace_cell_1)
	peace_kingdoms[0]["pending_player_siege"] = {"city_index": 1, "turn": 9, "cell": []}
	DiplomacyCatalogScript._clear_pair_war_state(peace_kingdoms, 0, 1)
	_check_order_cleared(peace_kingdoms[0], "AI pair peace clears first side's war order")
	_check_order_cleared(peace_kingdoms[1], "AI pair peace clears second side's war order")

	# The player accepting peace with one realm must not clear a different war.
	var player_peace_kingdoms: Array[Dictionary] = initial.duplicate(true)
	var player_target_cell := WorldGeneratorScript.array_to_cell(player_peace_kingdoms[0].get("capital_cell", []))
	var other_target_cell := WorldGeneratorScript.array_to_cell(player_peace_kingdoms[2].get("capital_cell", []))
	_set_war_order(player_peace_kingdoms, 1, DiplomacyCatalogScript.PLAYER_ID, "city", 0, player_target_cell)
	_set_war_order(player_peace_kingdoms, 2, DiplomacyCatalogScript.PLAYER_ID, "city", 0, player_target_cell)
	_set_war_order(player_peace_kingdoms, 3, 0, "city", 0, other_target_cell)
	KingdomAIScript.clear_war_order_for_pair(player_peace_kingdoms, 1, DiplomacyCatalogScript.PLAYER_ID)
	_check_order_cleared(player_peace_kingdoms[1], "accepted peace clears only that AI realm's order against player")
	player_peace_kingdoms[3]["target_kingdom_id"] = DiplomacyCatalogScript.PLAYER_ID
	KingdomAIScript.clear_war_order_for_pair(player_peace_kingdoms, 3, DiplomacyCatalogScript.PLAYER_ID)
	_check(int(player_peace_kingdoms[3].get("target_kingdom_id", -99)) == -99, "accepted peace clears a stale strategic pointer without a detailed war order")
	_check(int(player_peace_kingdoms[3].get("war_target_kingdom_id", -99)) == 0, "clearing a stale player pointer preserves an unrelated active war order")
	_check(str(player_peace_kingdoms[2].get("war_target_kind", "")) == "city", "peace with one AI preserves another active player's war")
	_check(int(player_peace_kingdoms[3].get("war_target_kingdom_id", -99)) == 0, "peace with player does not clear unrelated AI-versus-AI orders")

	# Realm elimination clears every remaining order that referenced the extinct realm.
	var eliminated_kingdoms: Array[Dictionary] = initial.duplicate(true)
	var eliminated_target_cell := WorldGeneratorScript.array_to_cell(eliminated_kingdoms[1].get("capital_cell", []))
	_set_war_order(eliminated_kingdoms, 0, 1, "army", -1, eliminated_target_cell)
	_set_war_order(eliminated_kingdoms, 2, 1, "city", 0, eliminated_target_cell)
	_set_war_order(eliminated_kingdoms, 3, 0, "city", 0, eliminated_target_cell)
	eliminated_kingdoms[3]["target_kingdom_id"] = 1
	KingdomAIScript.clear_war_orders_targeting_kingdom(eliminated_kingdoms, 1)
	_check_order_cleared(eliminated_kingdoms[0], "eliminated realm clears field-army references")
	_check_order_cleared(eliminated_kingdoms[2], "eliminated realm clears city references")
	_check(int(eliminated_kingdoms[3].get("war_target_kingdom_id", -99)) == 0, "clearing a stale eliminated-realm pointer preserves an unrelated live war order")
	_check(int(eliminated_kingdoms[3].get("target_kingdom_id", -99)) == -99, "eliminated realm clears stale strategic target pointers without an active war order")

	var audio_manager := root.get_node_or_null("AudioManager")
	if audio_manager != null:
		audio_manager.call("_shutdown_audio")
	if _failures > 0:
		printerr("AI army war order lifecycle tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All AI army war order lifecycle tests passed: %d checks." % _checks)
		quit(0)
