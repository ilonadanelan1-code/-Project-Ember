extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const SiegeCatalog = preload("res://scripts/city_siege_catalog.gd")

const TEST_SEED := 620056
const INVALID_CELL := Vector2i(9999, 9999)

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("TEST FAILED: " + message)


func _make_force(count: int, experience_offset: int = 0) -> Array[Dictionary]:
	var force: Array[Dictionary] = []
	for index in range(count):
		force.append({
			"role": UnitCatalog.ROLE_MELEE,
			"health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE),
			"experience": experience_offset + index,
		})
	return force


func _find_adjacent_land_pair() -> Dictionary:
	for q in range(-24, 25):
		for r in range(-24, 25):
			var city_cell := Vector2i(q, r)
			if not World.is_inside_world(city_cell) or World.terrain_at(city_cell, TEST_SEED, World.WORLD_GENERATION_VERSION) in ["water", "void"]:
				continue
			for offset in World.neighbors():
				var army_cell := city_cell + offset
				if World.is_inside_world(army_cell) and World.terrain_at(army_cell, TEST_SEED, World.WORLD_GENERATION_VERSION) not in ["water", "void"]:
					return {"city": city_cell, "army": army_cell}
	return {}


func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var pair := _find_adjacent_land_pair()
	_check(not pair.is_empty(), "fixture finds adjacent land cells for a city and besieger")
	if pair.is_empty():
		await _finish()
		return
	var city_cell: Vector2i = pair["city"]
	var attacker_cell: Vector2i = pair["army"]
	var dead_ally_cell := city_cell + World.neighbors()[0]
	var live_ally_cell := city_cell + World.neighbors()[1]
	var far_ally_cell := city_cell + Vector2i(7, 0)
	var stale_force := _make_force(8, 100)
	var live_force := _make_force(2, 200)
	var far_force := _make_force(8, 300)

	var kingdoms: Array[Dictionary] = [
		{"id": 0, "alive": true, "name": "Осаждающий", "army": _make_force(5), "army_cell": World.cell_to_array(attacker_cell), "cities": []},
		{"id": 1, "alive": true, "name": "Защитник", "army": [], "army_cell": World.cell_to_array(city_cell + Vector2i(5, 0)), "cities": []},
		{"id": 2, "alive": false, "name": "Уничтоженный союзник", "army": stale_force.duplicate(true), "army_cell": World.cell_to_array(dead_ally_cell), "cities": []},
		{"id": 3, "alive": true, "name": "Живой союзник", "army": live_force.duplicate(true), "army_cell": World.cell_to_array(live_ally_cell), "cities": []},
		{"id": 4, "alive": true, "name": "Дальний союзник", "army": far_force.duplicate(true), "army_cell": World.cell_to_array(far_ally_cell), "cities": []},
	]
	# A malformed/legacy save can retain an army payload on an eliminated record.
	# Preserve that normalization behavior; siege relief must independently reject it.
	var kingdom_templates := KingdomAI.create_initial_kingdoms(TEST_SEED)
	var dead_ally_raw: Dictionary = kingdom_templates[2].duplicate(true)
	dead_ally_raw["alive"] = false
	dead_ally_raw["army"] = stale_force.duplicate(true)
	dead_ally_raw["army_cell"] = World.cell_to_array(attacker_cell)
	dead_ally_raw["cities"] = []
	var normalized_dead_ally := KingdomAI.normalize_kingdom(dead_ally_raw, kingdom_templates[2], TEST_SEED)
	_check(not bool(normalized_dead_ally.get("alive", true)) and (normalized_dead_ally.get("army", []) as Array).size() == stale_force.size(), "test fixture recreates an eliminated saved kingdom with stale army data")
	kingdoms[2] = normalized_dead_ally
	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	Diplomacy.set_treaty(relations, 0, 1, "war", 1)
	Diplomacy.set_treaty(relations, 1, 2, "alliance", 1, 20)
	Diplomacy.set_treaty(relations, 1, 3, "alliance", 1, 20)
	Diplomacy.set_treaty(relations, 1, 4, "alliance", 1, 20)

	var city := {"name": "Город под осадой", "cell": World.cell_to_array(city_cell), "garrison": _make_force(3), "siege_state": {}}
	var expected_live_relief := SiegeCatalog.get_force_strength(live_force)
	var ai_relief := KingdomAI._get_siege_relief_strength(1, 0, city, kingdoms, relations, 2)
	_check(is_equal_approx(ai_relief, expected_live_relief), "AI siege relief counts only living, in-range allies and ignores dead/far forces")

	var player_relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED + 1, kingdoms, {})
	Diplomacy.set_treaty(player_relations, Diplomacy.PLAYER_ID, 2, "alliance", 1, 20)
	Diplomacy.set_treaty(player_relations, Diplomacy.PLAYER_ID, 3, "alliance", 1, 20)
	Diplomacy.set_treaty(player_relations, Diplomacy.PLAYER_ID, 4, "alliance", 1, 20)
	var player_relief := KingdomAI._get_player_siege_relief_strength(city, 0, kingdoms, player_relations, 2)
	_check(is_equal_approx(player_relief, expected_live_relief), "player siege relief applies the same living-ally rule")

	var alive_dead_ally: Dictionary = kingdoms[2].duplicate(true)
	alive_dead_ally["alive"] = true
	var kingdoms_with_reactivated_ally: Array[Dictionary] = kingdoms.duplicate(true)
	kingdoms_with_reactivated_ally[2] = alive_dead_ally
	var expected_with_both_live := expected_live_relief + SiegeCatalog.get_force_strength(stale_force)
	var both_live_relief := KingdomAI._get_siege_relief_strength(1, 0, city, kingdoms_with_reactivated_ally, relations, 2)
	_check(is_equal_approx(both_live_relief, expected_with_both_live), "living allied forces still combine when both are eligible")
	var legacy_live_ally: Dictionary = kingdoms[3].duplicate(true)
	legacy_live_ally.erase("alive")
	var kingdoms_with_legacy_ally: Array[Dictionary] = kingdoms.duplicate(true)
	kingdoms_with_legacy_ally[3] = legacy_live_ally
	var legacy_live_relief := KingdomAI._get_siege_relief_strength(1, 0, city, kingdoms_with_legacy_ally, relations, 2)
	_check(is_equal_approx(legacy_live_relief, expected_live_relief), "legacy ally records without an alive flag retain the existing default-alive behavior")

	var expired_relations: Dictionary = relations.duplicate(true)
	Diplomacy.set_treaty(expired_relations, 1, 3, "alliance", 1, 1)
	var expired_relief := KingdomAI._get_siege_relief_strength(1, 0, city, kingdoms, expired_relations, 5)
	_check(is_zero_approx(expired_relief), "expired alliance contributes no siege relief")

	# Full AI siege advancement: a stale army on an eliminated allied record must
	# not cancel real siege progress or clear the active siege state.
	var siege_city := {
		"id": 0,
		"name": "Город под проверкой",
		"cell": World.cell_to_array(city_cell),
		"population": 8,
		"food": 30,
		"gold": 0,
		"buildings": [],
		"garrison": _make_force(3, 500),
		"siege_state": {
			"attacker_id": 0,
			"started_turn": 1,
			"last_progress_turn": 1,
			"progress": 20.0,
			"ticks": 1,
			"wall_level": 0,
		},
	}
	var siege_defender: Dictionary = kingdoms[1].duplicate(true)
	siege_defender["cities"] = [siege_city]
	kingdoms[1] = siege_defender
	var attacker: Dictionary = kingdoms[0].duplicate(true)
	attacker["war_target_kingdom_id"] = 1
	attacker["war_target_kind"] = "city"
	attacker["war_target_city_index"] = 0
	attacker["war_target_cell"] = World.cell_to_array(city_cell)
	kingdoms[0] = attacker
	var original_garrison: Array = siege_city["garrison"].duplicate(true)
	var siege_message := KingdomAI._advance_city_siege(
		kingdoms[0], kingdoms, 1, 0, attacker_cell, 2, TEST_SEED,
		World.WORLD_GENERATION_VERSION, relations, [], "auto", []
	)
	var updated_siege_city: Dictionary = (kingdoms[1].get("cities", []) as Array)[0]
	var updated_siege_state: Dictionary = updated_siege_city.get("siege_state", {})
	_check(not siege_message.contains("Союзники сняли осаду"), "dead allied force cannot trigger automatic siege relief")
	_check(not updated_siege_state.is_empty() and float(updated_siege_state.get("progress", 0.0)) > 20.0, "siege continues progressing when the only apparent relief force is dead")
	_check(updated_siege_city.get("garrison", []) == original_garrison, "siege relief validation does not alter the city's garrison")

	await _finish()


func _finish() -> void:
	var audio := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio) and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	print("AI_SIEGE_RELIEF_LIVE_ALLIES_SUMMARY checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
