extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const CampaignState = preload("res://scripts/campaign_state.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")

const TEST_SEED := 590059
const INVALID_CELL := Vector2i(9999, 9999)

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("TEST FAILED: " + label)

func _set_hero_city_assignment(kingdom: Dictionary, city_index: int, city_name: String) -> Dictionary:
	var hero: Dictionary = (kingdom.get("hero", {}) as Dictionary).duplicate(true)
	var progression: Dictionary = hero.get("live_world_progression", {}).duplicate(true)
	progression["status"] = "active"
	progression["location_type"] = "city"
	progression["location_id"] = str(city_index)
	progression["location_name"] = city_name
	hero["live_world_progression"] = progression
	kingdom["hero"] = hero
	return kingdom

func _hero_progression(kingdom: Dictionary) -> Dictionary:
	var hero_value: Variant = kingdom.get("hero", {})
	if not hero_value is Dictionary:
		return {}
	var progression_value: Variant = (hero_value as Dictionary).get("live_world_progression", {})
	return progression_value.duplicate(true) if progression_value is Dictionary else {}

func _make_extra_city(city_id: int, cell: Vector2i, city_name: String) -> Dictionary:
	return KingdomAI._make_city_record(city_id, city_name, cell, 5, 20, 20)

func _find_extra_land_cells(excluded: Array[Vector2i], count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for radius in range(2, 20):
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var cell := Vector2i(q, r)
				if World.hex_distance(Vector2i.ZERO, cell) != radius or not World.is_inside_world(cell):
					continue
				if World.terrain_at(cell, TEST_SEED, World.WORLD_GENERATION_VERSION) == "water" or excluded.has(cell) or result.has(cell):
					continue
				result.append(cell)
				if result.size() >= count:
					return result
	return result

func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED, "standard")
	var defender: Dictionary = kingdoms[1].duplicate(true)
	var original_cities: Array = defender.get("cities", []).duplicate(true)
	var capital_cell := World.array_to_cell(original_cities[0].get("cell", []), INVALID_CELL)
	var occupied: Array[Vector2i] = [capital_cell]
	for other_id in range(kingdoms.size()):
		for city_value in (kingdoms[other_id].get("cities", []) as Array):
			occupied.append(World.array_to_cell(city_value.get("cell", []), INVALID_CELL))
	var extra_cells := _find_extra_land_cells(occupied, 2)
	_check(extra_cells.size() == 2, "AI fixture finds two additional valid city cells")
	if extra_cells.size() != 2:
		quit(1)
		return
	var defender_cities: Array[Dictionary] = [
		original_cities[0].duplicate(true),
		_make_extra_city(1, extra_cells[0], "Северный город"),
		_make_extra_city(2, extra_cells[1], "Южный город"),
	]
	defender["cities"] = defender_cities
	defender["army"] = []
	defender = _set_hero_city_assignment(defender, 2, "Южный город")
	kingdoms[1] = defender
	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	var survivors: Array[Dictionary] = [{"role": "melee", "health": 100.0, "experience": 0}]
	KingdomAI._capture_city_for_kingdom(kingdoms, 0, 1, 0, [], survivors, 10, relations)
	var remapped_progression := _hero_progression(kingdoms[1])
	_check(str(remapped_progression.get("location_type", "")) == "city" and str(remapped_progression.get("location_id", "")) == "1", "AI capture decrements the assigned city index when an earlier city is removed")
	_check(str(remapped_progression.get("location_name", "")) == "Южный город", "AI capture preserves the hero's assigned surviving city identity")

	var removed_assignment_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED + 1, "standard")
	var removed_assignment_defender: Dictionary = removed_assignment_kingdoms[1].duplicate(true)
	var removed_assignment_cities: Array[Dictionary] = [
		(removed_assignment_defender.get("cities", []) as Array)[0].duplicate(true),
		_make_extra_city(1, extra_cells[0], "Оставшийся город"),
	]
	removed_assignment_defender["cities"] = removed_assignment_cities
	removed_assignment_defender["army"] = [{"role": "melee", "health": 100.0, "experience": 0}]
	removed_assignment_defender = _set_hero_city_assignment(removed_assignment_defender, 0, str(removed_assignment_cities[0].get("name", "Столица")))
	removed_assignment_kingdoms[1] = removed_assignment_defender
	var removed_relations := Diplomacy.create_initial_relations(removed_assignment_kingdoms.size(), TEST_SEED + 1, removed_assignment_kingdoms, {})
	KingdomAI._capture_city_for_kingdom(removed_assignment_kingdoms, 0, 1, 0, [], survivors, 11, removed_relations)
	var reassigned_progression := _hero_progression(removed_assignment_kingdoms[1])
	_check(str(reassigned_progression.get("location_type", "")) == "army" and str(reassigned_progression.get("location_id", "")) == "field_army", "hero assigned to the captured city moves to the surviving field army")

	var eliminated_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED + 3, "standard")
	var eliminated_defender: Dictionary = eliminated_kingdoms[1].duplicate(true)
	eliminated_defender["cities"] = [(eliminated_defender.get("cities", []) as Array)[0].duplicate(true)]
	eliminated_defender["army"] = []
	eliminated_defender = _set_hero_city_assignment(eliminated_defender, 0, "Последний город")
	eliminated_kingdoms[1] = eliminated_defender
	var eliminated_relations := Diplomacy.create_initial_relations(eliminated_kingdoms.size(), TEST_SEED + 3, eliminated_kingdoms, {})
	KingdomAI._capture_city_for_kingdom(eliminated_kingdoms, 0, 1, 0, [], survivors, 12, eliminated_relations)
	var eliminated_progression := _hero_progression(eliminated_kingdoms[1])
	_check(not bool(eliminated_kingdoms[1].get("alive", true)), "capturing the final city eliminates the defending AI realm")
	_check(str(eliminated_progression.get("location_type", "")) == "city" and str(eliminated_progression.get("location_id", "")) == "-1", "an eliminated realm's active hero no longer points to a nonexistent city")
	_check(str(eliminated_progression.get("location_name", "")) == "Без постоянного гарнизона", "an eliminated realm hero receives the canonical no-garrison location")

	var state := CampaignState.new()
	state.new_campaign(false, TEST_SEED + 2)
	state.battle_in_progress = true
	var target_cell := INVALID_CELL
	for offset in World.neighbors():
		var candidate: Vector2i = state.player_cell + offset
		if World.is_inside_world(candidate) and World.terrain_at(candidate, state.world_seed, state.world_generation_version) != "water":
			target_cell = candidate
			break
	_check(World.is_inside_world(target_cell), "CampaignState fixture finds an adjacent land cell")
	if World.is_inside_world(target_cell):
		var campaign_defender: Dictionary = state.kingdoms[1].duplicate(true)
		var campaign_city_zero: Dictionary = (campaign_defender.get("cities", []) as Array)[0].duplicate(true)
		campaign_city_zero["cell"] = World.cell_to_array(target_cell)
		var campaign_extra_cells := _find_extra_land_cells([target_cell], 2)
		var campaign_cities: Array[Dictionary] = [
			campaign_city_zero,
			_make_extra_city(1, campaign_extra_cells[0], "Западный город"),
			_make_extra_city(2, campaign_extra_cells[1], "Восточный город"),
		]
		campaign_defender["cities"] = campaign_cities
		campaign_defender["army"] = []
		campaign_defender = _set_hero_city_assignment(campaign_defender, 2, "Восточный город")
		state.kingdoms[1] = campaign_defender
		var player_capture_ok: bool = state.capture_kingdom_city(1, 0)
		var campaign_progression := _hero_progression(state.kingdoms[1])
		_check(player_capture_ok, "CampaignState city capture succeeds with a living multi-city defender")
		_check(str(campaign_progression.get("location_type", "")) == "city" and str(campaign_progression.get("location_id", "")) == "1", "player capture remaps the AI hero's surviving city index")
		_check(str(campaign_progression.get("location_name", "")) == "Восточный город", "player capture keeps the hero attached to the same surviving city")
	state.free()
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout

	print("Pass59 hero city assignment capture checks: %d PASS / %d FAIL" % [checks - failures, failures])
	quit(0 if failures == 0 else 1)
