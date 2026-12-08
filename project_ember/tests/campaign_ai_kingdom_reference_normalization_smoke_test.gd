extends SceneTree

const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const World = preload("res://scripts/world_generator.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const CitySiege = preload("res://scripts/city_siege_catalog.gd")
const SettlementCatalog = preload("res://scripts/settlement_catalog.gd")
const CampaignState = preload("res://scripts/campaign_state.gd")

const TEST_SEED := 918274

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


func _find_cells(count: int, excluded: Dictionary = {}, world_seed: int = TEST_SEED) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for q in range(-World.WORLD_RADIUS, World.WORLD_RADIUS + 1):
		for r in range(-World.WORLD_RADIUS, World.WORLD_RADIUS + 1):
			var cell := Vector2i(q, r)
			if not World.is_inside_world(cell):
				continue
			var key := "%d:%d" % [q, r]
			if excluded.has(key):
				continue
			if World.terrain_at(cell, world_seed, World.WORLD_GENERATION_VERSION) in ["water", "void"]:
				continue
			result.append(cell)
			if result.size() >= count:
				return result
	return result


func _find_water_cell(excluded: Dictionary = {}, world_seed: int = TEST_SEED) -> Vector2i:
	for q in range(-World.WORLD_RADIUS, World.WORLD_RADIUS + 1):
		for r in range(-World.WORLD_RADIUS, World.WORLD_RADIUS + 1):
			var cell := Vector2i(q, r)
			if not World.is_inside_world(cell):
				continue
			if excluded.has("%d:%d" % [q, r]):
				continue
			if World.terrain_at(cell, world_seed, World.WORLD_GENERATION_VERSION) == "water":
				return cell
	return Vector2i(9999, 9999)


func _build_player_cities(cells: Array[Vector2i]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in range(mini(cells.size(), SettlementCatalog.MAX_PLAYER_SETTLEMENTS)):
		result.append(KingdomAI._make_city_record(index, "Игрок %d" % index, cells[index], 3, 5, 20))
	return result


func _identity_city_remap(kingdom: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var cities_value: Variant = kingdom.get("cities", [])
	if cities_value is Array:
		for index in range(cities_value.size()):
			result[index] = index
	return result


func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED)
	var kingdom_fallback: Dictionary = kingdoms[1].duplicate(true)
	var capital_city: Dictionary = kingdom_fallback["cities"][0].duplicate(true)
	var capital_cell := World.array_to_cell(capital_city.get("cell", []), Vector2i(9999, 9999))
	var excluded := {"%d:%d" % [capital_cell.x, capital_cell.y]: true}
	var extra_cells := _find_cells(15, excluded)
	var water_cell := _find_water_cell(excluded)
	_check(extra_cells.size() >= 12 and World.is_inside_world(water_cell), "fixture finds enough legal land cells and a water cell")

	var duplicate_raw: Dictionary = kingdom_fallback.duplicate(true)
	var duplicate_city := KingdomAI._make_city_record(1, "Дубликат", capital_cell, 3, 4, 10)
	duplicate_raw["cities"] = [capital_city, duplicate_city]
	var duplicate_city_map: Dictionary = {}
	var duplicate_normalized := KingdomAI.normalize_kingdom(
		duplicate_raw, kingdom_fallback, TEST_SEED, World.WORLD_GENERATION_VERSION, duplicate_city_map
	)
	_check(duplicate_normalized["cities"].size() == 1 and duplicate_city_map == {0: 0}, "AI kingdom city normalization rejects duplicate cells and preserves the source-index remap")

	var water_raw: Dictionary = kingdom_fallback.duplicate(true)
	var water_city := KingdomAI._make_city_record(1, "Водное поселение", water_cell, 3, 4, 10)
	water_raw["cities"] = [capital_city, water_city]
	var water_normalized := KingdomAI.normalize_kingdom(water_raw, kingdom_fallback, TEST_SEED, World.WORLD_GENERATION_VERSION)
	_check(water_normalized["cities"].size() == 1, "AI city normalization rejects cities on water")

	var water_capital_raw: Dictionary = kingdom_fallback.duplicate(true)
	water_capital_raw["capital_cell"] = World.cell_to_array(water_cell)
	var water_capital_normalized := KingdomAI.normalize_kingdom(water_capital_raw, kingdom_fallback, TEST_SEED, World.WORLD_GENERATION_VERSION)
	_check(World.array_to_cell(water_capital_normalized.get("capital_cell", []), Vector2i(9999, 9999)) == capital_cell, "an invalid saved AI capital falls back to the validated template capital")

	var fraction_raw: Dictionary = kingdom_fallback.duplicate(true)
	var fractional_city := KingdomAI._make_city_record(1, "Дробная клетка", capital_cell + Vector2i(2, 0), 3, 4, 10)
	fractional_city["cell"] = [capital_cell.x + 2.5, capital_cell.y]
	fraction_raw["cities"] = [capital_city, fractional_city]
	var fractional_normalized := KingdomAI.normalize_kingdom(fraction_raw, kingdom_fallback, TEST_SEED, World.WORLD_GENERATION_VERSION)
	_check(fractional_normalized["cities"].size() == 1, "AI city normalization rejects fractional cell coordinates")

	var player_cells := extra_cells.slice(0, SettlementCatalog.MAX_PLAYER_SETTLEMENTS)
	var player_cities := _build_player_cities(player_cells)
	var player_cell: Vector2i = extra_cells[SettlementCatalog.MAX_PLAYER_SETTLEMENTS]
	_check(player_cities.size() == SettlementCatalog.MAX_PLAYER_SETTLEMENTS, "player city fixture covers the full supported city-index range")

	# The defender's first old city is dropped (water), so its former index one
	# must be remapped to normalized index zero for every attacking kingdom.
	var defender_raw: Dictionary = kingdom_fallback.duplicate(true)
	var invalid_old_city := KingdomAI._make_city_record(0, "Отвергнутый город", water_cell, 2, 1, 1)
	defender_raw["cities"] = [invalid_old_city, capital_city]
	var defender_city_remap: Dictionary = {}
	var defender_normalized := KingdomAI.normalize_kingdom(
		defender_raw, kingdom_fallback, TEST_SEED, World.WORLD_GENERATION_VERSION, defender_city_remap
	)
	kingdoms[1] = defender_normalized
	var source_raw: Dictionary = kingdoms[0].duplicate(true)
	source_raw["war_target_kingdom_id"] = 1
	source_raw["war_target_kind"] = "city"
	source_raw["war_target_city_index"] = 1
	source_raw["war_target_cell"] = capital_city.get("cell", [])
	source_raw["target_kingdom_id"] = 1
	var source_city_remap: Dictionary = {}
	kingdoms[0] = KingdomAI.normalize_kingdom(
		source_raw, kingdoms[0], TEST_SEED, World.WORLD_GENERATION_VERSION, source_city_remap
	)
	var kingdom_city_remaps: Array[Dictionary] = []
	for index in range(kingdoms.size()):
		if index == 0:
			kingdom_city_remaps.append(source_city_remap)
		elif index == 1:
			kingdom_city_remaps.append(defender_city_remap)
		else:
			kingdom_city_remaps.append(_identity_city_remap(kingdoms[index]))
	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms)
	Diplomacy.set_treaty(relations, 0, 1, "war", 5)
	var player_index_map: Dictionary = {}
	for index in range(player_cities.size()):
		player_index_map[index] = index
	KingdomAI.normalize_loaded_kingdom_references(
		kingdoms, player_cell, player_cities, player_index_map, kingdom_city_remaps, relations
	)
	var remapped_attacker: Dictionary = kingdoms[0]
	_check(int(remapped_attacker.get("war_target_city_index", -1)) == 0, "war target city index follows the defender's city filtering remap")
	_check(remapped_attacker.get("war_target_key", "") == "1:city:0", "war-target key is rebuilt from the normalized kingdom and city indexes")
	_check(World.array_to_cell(remapped_attacker.get("war_target_cell", []), Vector2i(9999, 9999)) == capital_cell, "remapped war target retains the same physical city, not a different array entry")

	# An index for a rejected city must not silently point to a later surviving city.
	var dropped_target_raw: Dictionary = kingdoms[0].duplicate(true)
	dropped_target_raw["war_target_city_index"] = 0
	var dropped_target_remap: Dictionary = source_city_remap.duplicate(true)
	kingdoms[0] = KingdomAI.normalize_kingdom(
		dropped_target_raw, kingdoms[0], TEST_SEED, World.WORLD_GENERATION_VERSION, dropped_target_remap
	)
	KingdomAI.normalize_loaded_kingdom_references(
		kingdoms, player_cell, player_cities, player_index_map, kingdom_city_remaps, relations
	)
	_check(int(kingdoms[0].get("war_target_kingdom_id", -99)) == -99, "a war target referencing a discarded defender city is cleared instead of redirected")

	# Player city references use the same old-to-new mapping as trade routes and active city IDs.
	var player_city_index_map := {0: 0, 2: 1}
	var remapped_player_cities: Array[Dictionary] = [player_cities[0], player_cities[2]]
	var player_target_raw: Dictionary = kingdoms[0].duplicate(true)
	player_target_raw["war_target_kingdom_id"] = Diplomacy.PLAYER_ID
	player_target_raw["war_target_kind"] = "city"
	player_target_raw["war_target_city_index"] = 2
	player_target_raw["war_target_cell"] = player_cities[2].get("cell", [])
	player_target_raw["pending_player_siege"] = {"city_index": 2, "turn": 8, "cell": player_cities[2].get("cell", [])}
	kingdoms[0] = KingdomAI.normalize_kingdom(player_target_raw, kingdoms[0], TEST_SEED)
	Diplomacy.set_treaty(relations, 0, Diplomacy.PLAYER_ID, "war", 5)
	KingdomAI.normalize_loaded_kingdom_references(
		kingdoms, player_cell, remapped_player_cities, player_city_index_map, kingdom_city_remaps, relations
	)
	_check(int(kingdoms[0].get("war_target_city_index", -1)) == 1, "AI war target against the player is remapped after player city filtering")
	_check(int(kingdoms[0].get("pending_player_siege", {}).get("city_index", -1)) == 1, "pending manual player-city siege index is remapped with its target city")

	# Out-of-range and fractional indexes are rejected, not clamped to a real city.
	var out_of_range_raw: Dictionary = kingdoms[0].duplicate(true)
	out_of_range_raw["war_target_city_index"] = 99
	var out_of_range_normalized := KingdomAI.normalize_kingdom(out_of_range_raw, kingdoms[0], TEST_SEED)
	_check(int(out_of_range_normalized.get("war_target_city_index", -2)) == -1, "an out-of-range war target city index is discarded instead of clamped")
	var fractional_index_raw: Dictionary = kingdoms[0].duplicate(true)
	fractional_index_raw["war_target_city_index"] = 1.5
	var fractional_index_normalized := KingdomAI.normalize_kingdom(fractional_index_raw, kingdoms[0], TEST_SEED)
	_check(int(fractional_index_normalized.get("war_target_city_index", -2)) == -1, "a fractional war target city index is rejected without integer coercion")

	# A full 12-city player realm keeps legitimate index 11 while rejecting 99.
	var full_player_target_raw: Dictionary = kingdoms[0].duplicate(true)
	full_player_target_raw["war_target_kingdom_id"] = Diplomacy.PLAYER_ID
	full_player_target_raw["war_target_kind"] = "city"
	full_player_target_raw["war_target_city_index"] = SettlementCatalog.MAX_PLAYER_SETTLEMENTS - 1
	full_player_target_raw["war_target_cell"] = player_cities.back().get("cell", [])
	kingdoms[0] = KingdomAI.normalize_kingdom(full_player_target_raw, kingdoms[0], TEST_SEED)
	KingdomAI.normalize_loaded_kingdom_references(
		kingdoms, player_cell, player_cities, player_index_map, kingdom_city_remaps, relations
	)
	_check(int(kingdoms[0].get("war_target_city_index", -1)) == SettlementCatalog.MAX_PLAYER_SETTLEMENTS - 1, "the highest legitimate player-city target index remains valid")

	var no_war_relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED + 1, kingdoms)
	var no_war_source: Dictionary = kingdoms[0].duplicate(true)
	no_war_source["war_target_kingdom_id"] = 1
	no_war_source["war_target_kind"] = "city"
	no_war_source["war_target_city_index"] = 0
	no_war_source["war_target_cell"] = defender_normalized["cities"][0].get("cell", [])
	kingdoms[0] = no_war_source
	KingdomAI.normalize_loaded_kingdom_references(
		kingdoms, player_cell, player_cities, player_index_map, kingdom_city_remaps, no_war_relations
	)
	_check(int(kingdoms[0].get("war_target_kingdom_id", -99)) == -99, "a saved military target without a matching war treaty is cleared")

	var dead_target_relations := relations.duplicate(true)
	var dead_target: Dictionary = defender_normalized.duplicate(true)
	dead_target["alive"] = false
	kingdoms[1] = dead_target
	var dead_source: Dictionary = kingdoms[0].duplicate(true)
	dead_source["war_target_kingdom_id"] = 1
	dead_source["war_target_kind"] = "city"
	dead_source["war_target_city_index"] = 0
	dead_source["war_target_cell"] = capital_city.get("cell", [])
	dead_source["target_kingdom_id"] = 1
	kingdoms[0] = dead_source
	KingdomAI.normalize_loaded_kingdom_references(
		kingdoms, player_cell, player_cities, player_index_map, kingdom_city_remaps, dead_target_relations
	)
	_check(int(kingdoms[0].get("war_target_kingdom_id", -99)) == -99 and int(kingdoms[0].get("target_kingdom_id", -99)) == -99, "dead kingdoms are removed from both strategic and active war targets")

	var active_siege_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED + 7)
	var siege_city: Dictionary = active_siege_kingdoms[1]["cities"][0].duplicate(true)
	var siege_cell := World.array_to_cell(siege_city.get("cell", []))
	var adjacent_cell := siege_cell + Vector2i(1, 0)
	active_siege_kingdoms[0]["army_cell"] = World.cell_to_array(adjacent_cell)
	var siege_state := CitySiege.create_siege_state(0, 2, 0)
	siege_state["progress"] = 35.0
	siege_state["ticks"] = 1
	siege_state["last_progress_turn"] = 2
	siege_city["siege_state"] = siege_state
	active_siege_kingdoms[1]["cities"][0] = siege_city
	var active_siege_relations := Diplomacy.create_initial_relations(active_siege_kingdoms.size(), TEST_SEED + 7, active_siege_kingdoms)
	Diplomacy.set_treaty(active_siege_relations, 0, 1, "war", 2)
	var siege_remaps: Array[Dictionary] = []
	for active_kingdom in active_siege_kingdoms:
		siege_remaps.append(_identity_city_remap(active_kingdom))
	KingdomAI.normalize_loaded_kingdom_references(
		active_siege_kingdoms, player_cell, player_cities, player_index_map, siege_remaps, active_siege_relations
	)
	_check(not active_siege_kingdoms[1]["cities"][0].get("siege_state", {}).is_empty(), "a siege with a living adjacent attacker and an active war treaty is preserved")

	var orphaned_siege_city: Dictionary = active_siege_kingdoms[1]["cities"][0].duplicate(true)
	orphaned_siege_city["siege_state"] = siege_state.duplicate(true)
	active_siege_kingdoms[1]["cities"][0] = orphaned_siege_city
	var peace_relations := Diplomacy.create_initial_relations(active_siege_kingdoms.size(), TEST_SEED + 8, active_siege_kingdoms)
	KingdomAI.normalize_loaded_kingdom_references(
		active_siege_kingdoms, player_cell, player_cities, player_index_map, siege_remaps, peace_relations
	)
	_check(active_siege_kingdoms[1]["cities"][0].get("siege_state", {}).is_empty(), "an orphaned siege without a matching war treaty is cleared")

	var player_siege_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED + 9)
	var player_siege_city: Dictionary = player_siege_kingdoms[1]["cities"][0].duplicate(true)
	var player_siege_cell := World.array_to_cell(player_siege_city.get("cell", []))
	var adjacent_player_army_cell := player_siege_cell + Vector2i(1, 0)
	var distant_player_army_cell := player_siege_cell + Vector2i(3, 0)
	player_siege_city["siege_state"] = CitySiege.create_siege_state(Diplomacy.PLAYER_ID, 3, 0)
	player_siege_kingdoms[1]["cities"][0] = player_siege_city
	var player_siege_relations := Diplomacy.create_initial_relations(player_siege_kingdoms.size(), TEST_SEED + 9, player_siege_kingdoms)
	Diplomacy.set_treaty(player_siege_relations, Diplomacy.PLAYER_ID, 1, "war", 3)
	var player_siege_remaps: Array[Dictionary] = []
	for player_siege_kingdom in player_siege_kingdoms:
		player_siege_remaps.append(_identity_city_remap(player_siege_kingdom))
	KingdomAI.normalize_loaded_kingdom_references(
		player_siege_kingdoms, adjacent_player_army_cell, player_cities, player_index_map, player_siege_remaps, player_siege_relations
	)
	_check(not player_siege_kingdoms[1]["cities"][0].get("siege_state", {}).is_empty(), "a player siege remains active when the player army is adjacent and war is active")
	KingdomAI.normalize_loaded_kingdom_references(
		player_siege_kingdoms, distant_player_army_cell, player_cities, player_index_map, player_siege_remaps, player_siege_relations
	)
	_check(player_siege_kingdoms[1]["cities"][0].get("siege_state", {}).is_empty(), "a player siege is cleared when the player army is no longer adjacent")

	# A multi-army save must validate the exact army recorded as the besieger,
	# not the currently selected army mirrored by the legacy player_cell field.
	var multi_army_siege_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED + 10)
	var multi_army_siege_city: Dictionary = multi_army_siege_kingdoms[1]["cities"][0].duplicate(true)
	var multi_army_siege_cell := World.array_to_cell(multi_army_siege_city.get("cell", []), Vector2i(9999, 9999))
	var multi_army_besieger_cell := multi_army_siege_cell + World.neighbors()[0]
	var selected_other_army_cell := multi_army_siege_cell + World.neighbors()[0] * 3
	var multi_army_state := CitySiege.create_siege_state(Diplomacy.PLAYER_ID, 4, 0)
	multi_army_state["attacker_army_id"] = "army_siege"
	multi_army_state["progress"] = 42.0
	multi_army_state["ticks"] = 2
	multi_army_siege_city["siege_state"] = multi_army_state
	multi_army_siege_kingdoms[1]["cities"][0] = multi_army_siege_city
	var multi_army_relations := Diplomacy.create_initial_relations(multi_army_siege_kingdoms.size(), TEST_SEED + 10, multi_army_siege_kingdoms)
	Diplomacy.set_treaty(multi_army_relations, Diplomacy.PLAYER_ID, 1, "war", 4)
	var multi_army_remaps: Array[Dictionary] = []
	for multi_army_kingdom in multi_army_siege_kingdoms:
		multi_army_remaps.append(_identity_city_remap(multi_army_kingdom))
	var multi_army_records: Array[Dictionary] = [
		{
			"id": "army_primary",
			"cell": World.cell_to_array(selected_other_army_cell),
			"units": [{"role": "melee", "health": 100.0}],
		},
		{
			"id": "army_siege",
			"cell": World.cell_to_array(multi_army_besieger_cell),
			"units": [{"role": "melee", "health": 100.0}],
		},
	]
	KingdomAI.normalize_loaded_kingdom_references(
		multi_army_siege_kingdoms, selected_other_army_cell, player_cities, player_index_map, multi_army_remaps, multi_army_relations, multi_army_records
	)
	var retained_multi_army_state: Dictionary = multi_army_siege_kingdoms[1]["cities"][0].get("siege_state", {})
	_check(
		str(retained_multi_army_state.get("attacker_army_id", "")) == "army_siege" and is_equal_approx(float(retained_multi_army_state.get("progress", 0.0)), 42.0),
		"a saved player siege remains bound to its adjacent army when another army is selected"
	)

	# Explicit army IDs are authoritative: a missing roster entry or an army
	# without a viable force invalidates the siege rather than falling back.
	multi_army_siege_kingdoms[1]["cities"][0]["siege_state"] = multi_army_state.duplicate(true)
	var missing_besieger_records: Array[Dictionary] = [multi_army_records[0].duplicate(true)]
	KingdomAI.normalize_loaded_kingdom_references(
		multi_army_siege_kingdoms, selected_other_army_cell, player_cities, player_index_map, multi_army_remaps, multi_army_relations, missing_besieger_records
	)
	_check(multi_army_siege_kingdoms[1]["cities"][0].get("siege_state", {}).is_empty(), "a player siege is cleared when its explicitly identified army is absent from the saved roster")

	multi_army_siege_kingdoms[1]["cities"][0]["siege_state"] = multi_army_state.duplicate(true)
	var exhausted_besieger_records: Array[Dictionary] = [
		multi_army_records[0].duplicate(true),
		{
			"id": "army_siege",
			"cell": World.cell_to_array(multi_army_besieger_cell),
			"units": [],
		},
	]
	KingdomAI.normalize_loaded_kingdom_references(
		multi_army_siege_kingdoms, selected_other_army_cell, player_cities, player_index_map, multi_army_remaps, multi_army_relations, exhausted_besieger_records
	)
	_check(multi_army_siege_kingdoms[1]["cities"][0].get("siege_state", {}).is_empty(), "a player siege is cleared when its saved besieger has no surviving units")

	_check(CampaignState.SAVE_VERSION == 1, "AI kingdom-reference normalization keeps campaign save version one")
	await _test_campaign_load_remaps_ai_references()
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures > 0:
		printerr("AI kingdom-reference normalization failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All AI kingdom-reference normalization checks passed: %d checks." % _checks)
		quit(0)


func _read_campaign_save() -> Dictionary:
	var file := FileAccess.open(CampaignState.SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parser := JSON.new()
	var parse_error: Error = parser.parse(file.get_as_text())
	file.close()
	return parser.data if parse_error == OK and parser.data is Dictionary else {}


func _write_campaign_save(data: Dictionary) -> bool:
	var file := FileAccess.open(CampaignState.SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	return write_error == OK


func _remove_campaign_save_files() -> void:
	for save_path in [CampaignState.SAVE_PATH, CampaignState.SAVE_PATH + ".tmp", CampaignState.SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func _test_campaign_load_remaps_ai_references() -> void:
	_remove_campaign_save_files()
	var state = CampaignState.new()
	root.add_child(state)
	state.new_campaign(true, TEST_SEED + 10)
	_check(state.save_campaign(), "AI reference integration fixture writes a valid campaign save")
	var saved_data := _read_campaign_save()
	if saved_data.is_empty():
		_check(false, "AI reference integration fixture can read its campaign save")
		state.free()
		_remove_campaign_save_files()
		return
	var saved_kingdoms_value: Variant = saved_data.get("kingdoms", [])
	if not saved_kingdoms_value is Array or saved_kingdoms_value.size() <= 1:
		_check(false, "AI reference integration fixture contains the expected kingdoms")
		state.free()
		_remove_campaign_save_files()
		return
	var saved_kingdoms: Array = saved_kingdoms_value.duplicate(true)
	var defender: Dictionary = saved_kingdoms[1].duplicate(true)
	var defender_cities_value: Variant = defender.get("cities", [])
	if not defender_cities_value is Array or defender_cities_value.is_empty() or not defender_cities_value[0] is Dictionary:
		_check(false, "AI reference integration fixture has an original defender capital")
		state.free()
		_remove_campaign_save_files()
		return
	var original_city: Dictionary = defender_cities_value[0].duplicate(true)
	var original_city_cell := World.array_to_cell(original_city.get("cell", []), Vector2i(9999, 9999))
	var excluded_cells := {"%d:%d" % [original_city_cell.x, original_city_cell.y]: true}
	var valid_new_cells := _find_cells(1, excluded_cells, state.world_seed)
	var integration_water_cell := _find_water_cell(excluded_cells, state.world_seed)
	if valid_new_cells.is_empty() or not World.is_inside_world(integration_water_cell):
		_check(false, "AI reference integration fixture finds a water cell and a distinct legal land cell")
		state.free()
		_remove_campaign_save_files()
		return
	var rejected_city: Dictionary = original_city.duplicate(true)
	rejected_city["name"] = "Invalid water city"
	rejected_city["cell"] = World.cell_to_array(integration_water_cell)
	var surviving_city: Dictionary = original_city.duplicate(true)
	surviving_city["id"] = 1
	surviving_city["name"] = "Surviving target city"
	surviving_city["cell"] = World.cell_to_array(valid_new_cells[0])
	surviving_city["is_capital"] = false
	var siege_direction := Vector2i.ZERO
	for direction in World.neighbors():
		if World.is_inside_world(valid_new_cells[0] + direction) and World.is_inside_world(valid_new_cells[0] + direction * 3):
			siege_direction = direction
			break
	var saved_siege_army_cell := valid_new_cells[0] + siege_direction
	var saved_selected_army_cell := valid_new_cells[0] + siege_direction * 3
	var saved_player_siege := CitySiege.create_siege_state(Diplomacy.PLAYER_ID, int(saved_data.get("turn_number", 1)), 0)
	saved_player_siege["attacker_army_id"] = "army_siege_pass51"
	saved_player_siege["progress"] = 37.0
	saved_player_siege["ticks"] = 2
	surviving_city["siege_state"] = saved_player_siege
	defender["cities"] = [rejected_city, surviving_city]
	saved_kingdoms[1] = defender
	var attacker: Dictionary = saved_kingdoms[0].duplicate(true)
	attacker["target_kingdom_id"] = 1
	attacker["war_target_kingdom_id"] = 1
	attacker["war_target_kind"] = "city"
	attacker["war_target_city_index"] = 1
	attacker["war_target_cell"] = World.cell_to_array(valid_new_cells[0])
	attacker["war_target_key"] = "1:city:1"
	saved_kingdoms[0] = attacker
	saved_data["kingdoms"] = saved_kingdoms
	var relation_data_value: Variant = saved_data.get("diplomacy_relations", {})
	var relation_data: Dictionary = relation_data_value.duplicate(true) if relation_data_value is Dictionary else {}
	Diplomacy.set_treaty(relation_data, 0, 1, "war", int(saved_data.get("turn_number", 1)))
	Diplomacy.set_treaty(relation_data, Diplomacy.PLAYER_ID, 1, "war", int(saved_data.get("turn_number", 1)))
	saved_data["diplomacy_relations"] = relation_data
	var saved_player_armies_value: Variant = saved_data.get("player_armies", [])
	var integration_selected_army_id := ""
	if not saved_player_armies_value is Array or saved_player_armies_value.is_empty() or not saved_player_armies_value[0] is Dictionary:
		_check(false, "multi-army siege integration fixture has a saved primary army")
	else:
		var saved_player_armies: Array = saved_player_armies_value.duplicate(true)
		var primary_army: Dictionary = saved_player_armies[0].duplicate(true)
		integration_selected_army_id = str(primary_army.get("id", "army_primary"))
		primary_army["cell"] = World.cell_to_array(saved_selected_army_cell)
		saved_player_armies[0] = primary_army
		var siege_army: Dictionary = primary_army.duplicate(true)
		siege_army["id"] = "army_siege_pass51"
		siege_army["name"] = "Siege integration army"
		siege_army["cell"] = World.cell_to_array(saved_siege_army_cell)
		saved_player_armies.append(siege_army)
		saved_data["player_armies"] = saved_player_armies
		saved_data["selected_player_army_id"] = integration_selected_army_id
		saved_data["player_cell"] = World.cell_to_array(saved_selected_army_cell)
	_check(_write_campaign_save(saved_data), "multi-army siege and corrupt AI city fixture is written")
	_check(state.load_campaign(), "CampaignState loads and normalizes AI city references through the real save loader")
	var restored_attacker: Dictionary = state.kingdoms[0]
	var restored_defender: Dictionary = state.kingdoms[1]
	var restored_cities: Array = restored_defender.get("cities", [])
	_check(restored_cities.size() == 1 and str(restored_cities[0].get("name", "")) == "Surviving target city", "CampaignState filters the water city and retains the surviving city")
	_check(
		int(restored_attacker.get("war_target_city_index", -1)) == 0
		and restored_attacker.get("war_target_key", "") == "1:city:0"
		and World.array_to_cell(restored_attacker.get("war_target_cell", []), Vector2i(9999, 9999)) == valid_new_cells[0],
		"CampaignState remaps the cross-kingdom war target to the same surviving city after load"
	)
	var restored_player_siege: Dictionary = state.kingdoms[1]["cities"][0].get("siege_state", {})
	var restored_siege_army := state._get_player_army_index("army_siege_pass51")
	_check(
		str(restored_player_siege.get("attacker_army_id", "")) == "army_siege_pass51"
		and is_equal_approx(float(restored_player_siege.get("progress", 0.0)), 37.0)
		and restored_siege_army >= 0
		and World.hex_distance(World.array_to_cell(state.player_armies[restored_siege_army].get("cell", [])), valid_new_cells[0]) == 1,
		"real campaign load preserves the siege army and progress when the different primary army is selected"
	)
	_check(
		state.selected_player_army_id == integration_selected_army_id and World.hex_distance(state.player_cell, valid_new_cells[0]) == 3,
		"real campaign load keeps the selected army separate from the army maintaining the siege"
	)
	var dangling_target_data := saved_data.duplicate(true)
	var dangling_kingdoms: Array = dangling_target_data.get("kingdoms", []).duplicate(true)
	var dangling_attacker: Dictionary = dangling_kingdoms[0].duplicate(true)
	dangling_attacker["war_target_city_index"] = 0
	dangling_attacker["war_target_cell"] = World.cell_to_array(valid_new_cells[0])
	dangling_attacker["war_target_key"] = "1:city:0"
	dangling_kingdoms[0] = dangling_attacker
	dangling_target_data["kingdoms"] = dangling_kingdoms
	_check(_write_campaign_save(dangling_target_data), "discarded AI city reference fixture is written")
	_check(state.load_campaign(), "CampaignState safely loads a dangling AI target reference")
	var cleared_attacker: Dictionary = state.kingdoms[0]
	_check(
		int(cleared_attacker.get("war_target_kingdom_id", -99)) == -99
		and int(cleared_attacker.get("war_target_city_index", -1)) == -1
		and str(cleared_attacker.get("war_target_key", "")).is_empty(),
		"CampaignState clears a target to a discarded city instead of redirecting it to the surviving city"
	)
	state.free()
	await process_frame
	_remove_campaign_save_files()
