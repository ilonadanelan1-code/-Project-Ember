extends SceneTree

const Planner = preload("res://scripts/strategic_ai_planner.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const World = preload("res://scripts/world_generator.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const CampaignStateScript = preload("res://scripts/campaign_state.gd")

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


func _run() -> void:
	var world_seed := 531902
	var kingdoms := KingdomAI.create_initial_kingdoms(world_seed)
	var relations := Diplomacy.create_initial_relations(kingdoms.size(), world_seed)
	var first: Dictionary = kingdoms[0]
	var first_cities: Array = first.get("cities", [])
	var capital: Dictionary = first_cities[0]
	capital["gold"] = 0
	capital["food"] = 6
	first_cities[0] = capital
	first["cities"] = first_cities
	first["military_doctrine"] = 2
	kingdoms[0] = first

	var plan := Planner.evaluate_kingdom(first, kingdoms, relations, 4, Vector2i(-2, 0), [])
	_check(str(plan.get("economy_focus", "")) == "gold", "low treasury and negative net income trigger a gold-first plan")
	_check(int(plan.get("desired_army_size", 0)) >= first.get("army", []).size(), "army target accounts for the existing troops")
	_check(not bool(plan.get("expansion_allowed", true)), "a kingdom without an expansion reserve does not found another city")
	var recruit_role := str(plan.get("recruit_role", ""))
	_check(UnitCatalog.is_valid_role(recruit_role), "strategic recruitment selects a valid stable unit role")
	_check(
		recruit_role == Planner.select_recruitment_role(first, kingdoms, relations, int(plan.get("desired_army_size", 8))),
		"recruitment choice is deterministic for identical kingdom state"
	)

	Diplomacy.set_treaty(relations, Diplomacy.PLAYER_ID, 0, "war", 4)
	var player_war_plan := Planner.select_war_target(first, kingdoms, relations, Vector2i(4, 0), [])
	_check(bool(player_war_plan.get("war_active", false)), "planner detects an active war against the player")
	_check(int(player_war_plan.get("kingdom_id", -99)) == Diplomacy.PLAYER_ID, "player remains a valid strategic war target")
	_check(player_war_plan.get("cell", Planner.INVALID_CELL) == Vector2i(4, 0), "war target selection returns the player army position")

	Diplomacy.set_treaty(relations, 0, 1, "war", 5)
	var ai_war_plan := Planner.select_war_target(first, kingdoms, relations, Vector2i(4, 0), [])
	_check(bool(ai_war_plan.get("war_active", false)), "planner detects AI-versus-AI war treaties")
	_check(int(ai_war_plan.get("kingdom_id", -99)) in [Diplomacy.PLAYER_ID, 1], "war planner chooses only an active treaty opponent")

	# A numerically weak field army must not repeatedly feed single units into
	# a much stronger hostile army when a settlement remains available.
	var weak_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(world_seed + 11)
	var weak_attacker: Dictionary = weak_kingdoms[0]
	var strong_defender: Dictionary = weak_kingdoms[1]
	var weak_unit := {"role": UnitCatalog.ROLE_MELEE, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE), "experience": 0}
	var weak_army: Array[Dictionary] = [weak_unit]
	var strong_army: Array[Dictionary] = []
	for _unit_index in range(7):
		strong_army.append(weak_unit.duplicate(true))
	var strong_city_cell := World.array_to_cell(strong_defender["cities"][0].get("cell", []))
	weak_attacker["army"] = weak_army
	weak_attacker["army_cell"] = World.cell_to_array(strong_city_cell + Vector2i(-5, 0))
	strong_defender["army"] = strong_army
	strong_defender["army_cell"] = World.cell_to_array(strong_city_cell + Vector2i(0, 1))
	weak_kingdoms[0] = weak_attacker
	weak_kingdoms[1] = strong_defender
	var weak_war_relations := Diplomacy.create_initial_relations(weak_kingdoms.size(), world_seed + 11)
	Diplomacy.set_treaty(weak_war_relations, 0, 1, "war", 1)
	var weak_force_plan := Planner.select_war_target(weak_attacker, weak_kingdoms, weak_war_relations, Vector2i(9999, 9999), [])
	_check(str(weak_force_plan.get("target_kind", "")) == "city" and int(weak_force_plan.get("city_index", -1)) == 0, "one-unit AI avoids an outmatched seven-unit field army and selects the enemy city instead")
	weak_attacker["war_target_kingdom_id"] = 1
	weak_attacker["war_target_kind"] = "city"
	weak_attacker["war_target_city_index"] = 0
	weak_attacker["war_target_lock_until_turn"] = 20
	var weak_target_cell_value: Variant = weak_force_plan.get("cell", Vector2i(9999, 9999))
	var weak_target_cell: Vector2i = weak_target_cell_value if weak_target_cell_value is Vector2i else Vector2i(9999, 9999)
	weak_attacker["war_target_cell"] = World.cell_to_array(weak_target_cell)
	var retained_city_plan := Planner.resolve_existing_war_target(weak_attacker, weak_kingdoms, weak_war_relations, Vector2i(9999, 9999), [])
	_check(bool(retained_city_plan.get("retained", false)) and retained_city_plan.get("cell", Planner.INVALID_CELL) == weak_force_plan.get("cell", Planner.INVALID_CELL), "a valid city destination can be retained during a march")
	var stale_city_kingdoms: Array[Dictionary] = weak_kingdoms.duplicate(true)
	var stale_city_defender: Dictionary = stale_city_kingdoms[1]
	var stale_city_records_value: Variant = stale_city_defender.get("cities", [])
	var stale_city_records: Array = stale_city_records_value.duplicate(true) if stale_city_records_value is Array else []
	stale_city_records[0]["cell"] = World.cell_to_array(weak_target_cell + Vector2i(2, 0))
	stale_city_defender["cities"] = stale_city_records
	stale_city_kingdoms[1] = stale_city_defender
	var stale_city_plan := Planner.resolve_existing_war_target(weak_attacker, stale_city_kingdoms, weak_war_relations, Vector2i(9999, 9999), [])
	_check(stale_city_plan.is_empty(), "a captured or replaced city invalidates the previous destination instead of silently retargeting its array index")
	var weak_movement_kingdoms: Array[Dictionary] = weak_kingdoms.duplicate(true)
	var weak_mover: Dictionary = weak_movement_kingdoms[0]
	var weak_movement_start := Vector2i(9999, 9999)
	var weak_enemy_army_cell := World.array_to_cell(weak_movement_kingdoms[1].get("army_cell", []))
	for q in range(-8, 9):
		for r in range(-8, 9):
			var candidate := strong_city_cell + Vector2i(q, r)
			var candidate_distance := World.hex_distance(candidate, strong_city_cell)
			if candidate_distance < 3 or candidate_distance > 7 or not World.is_inside_world(candidate):
				continue
			if World.terrain_at(candidate, world_seed + 11, World.WORLD_GENERATION_VERSION) in ["water", "void"]:
				continue
			if World.hex_distance(candidate, weak_enemy_army_cell) <= 1:
				continue
			if KingdomAI._cell_occupied(candidate, weak_movement_kingdoms, Vector2i(9999, 9999), [], []):
				continue
			weak_movement_start = candidate
			break
		if weak_movement_start != Vector2i(9999, 9999):
			break
	_check(weak_movement_start != Vector2i(9999, 9999), "weak-force march fixture finds a traversable land start away from the hostile army")
	if weak_movement_start != Vector2i(9999, 9999):
		weak_mover["army_cell"] = World.cell_to_array(weak_movement_start)
		weak_movement_kingdoms[0] = weak_mover
		var weak_battle_reports: Array[Dictionary] = []
		KingdomAI._move_army(
			weak_mover, weak_movement_kingdoms, Vector2i(9999, 9999), [],
			world_seed + 11, World.WORLD_GENERATION_VERSION, [], weak_war_relations, [], 12,
			[], "auto", weak_battle_reports, []
		)
		var weak_move_record: Dictionary = weak_movement_kingdoms[0]
		_check(str(weak_move_record.get("war_target_kind", "")) == "city" and weak_battle_reports.is_empty() and str(weak_move_record.get("war_movement_status", "")) != "engaging", "a one-unit AI does not initiate a repeated one-versus-seven field battle when a city objective is available")

	# A superior field army remains a valid military target; the safety gate must
	# not disable ordinary engagements when the attacker has a clear advantage.
	var strong_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(world_seed + 12)
	var strong_attacker: Dictionary = strong_kingdoms[0]
	var weaker_defender: Dictionary = strong_kingdoms[1]
	var strong_force: Array[Dictionary] = []
	var weak_defense_force: Array[Dictionary] = []
	for _strong_unit_index in range(8):
		strong_force.append(weak_unit.duplicate(true))
	for _weak_defender_index in range(2):
		weak_defense_force.append(weak_unit.duplicate(true))
	var stronger_city_cell := World.array_to_cell(weaker_defender["cities"][0].get("cell", []))
	strong_attacker["army"] = strong_force
	strong_attacker["army_cell"] = World.cell_to_array(stronger_city_cell + Vector2i(4, 0))
	weaker_defender["army"] = weak_defense_force
	weaker_defender["army_cell"] = World.cell_to_array(stronger_city_cell + Vector2i(5, 0))
	strong_kingdoms[0] = strong_attacker
	strong_kingdoms[1] = weaker_defender
	var strong_war_relations := Diplomacy.create_initial_relations(strong_kingdoms.size(), world_seed + 12)
	Diplomacy.set_treaty(strong_war_relations, 0, 1, "war", 1)
	var strong_force_plan := Planner.select_war_target(strong_attacker, strong_kingdoms, strong_war_relations, Vector2i(9999, 9999), [])
	_check(str(strong_force_plan.get("target_kind", "")) == "army", "numerically superior AI still selects an enemy field army for engagement")
	strong_attacker["war_target_kingdom_id"] = 1
	strong_attacker["war_target_kind"] = "army"
	strong_attacker["war_target_city_index"] = -1
	var moved_defender_cell := stronger_city_cell + Vector2i(6, 0)
	weaker_defender["army_cell"] = World.cell_to_array(moved_defender_cell)
	strong_kingdoms[0] = strong_attacker
	strong_kingdoms[1] = weaker_defender
	var retained_army_plan := Planner.resolve_existing_war_target(strong_attacker, strong_kingdoms, strong_war_relations, Vector2i(9999, 9999), [])
	_check(bool(retained_army_plan.get("retained", false)) and retained_army_plan.get("cell", Planner.INVALID_CELL) == moved_defender_cell, "a retained field-army target follows that army's current position")

	var peaceful_relations := Diplomacy.create_initial_relations(kingdoms.size(), world_seed)
	var peaceful_plan := Planner.select_war_target(first, kingdoms, peaceful_relations, Vector2i(4, 0), [])
	_check(not bool(peaceful_plan.get("war_active", false)), "planner never invents a war target during peace")
	_check(not bool(peaceful_plan.get("has_target", false)), "peaceful kingdoms have no strategic war destination")

	# A hostile peace-time neighbor should trigger defensive readiness without
	# being treated as an active war or an automatic movement target.
	var threat_kingdoms := KingdomAI.create_initial_kingdoms(world_seed)
	var defender: Dictionary = threat_kingdoms[0].duplicate(true)
	var rival: Dictionary = threat_kingdoms[1].duplicate(true)
	var defender_cities: Array = defender.get("cities", [])
	var defender_capital: Dictionary = defender_cities[0].duplicate(true)
	var defender_cell := World.array_to_cell(defender_capital.get("cell", []))
	defender_capital["gold"] = 500
	defender_cities[0] = defender_capital
	defender["cities"] = defender_cities
	defender["army"] = []
	rival["army_cell"] = World.cell_to_array(defender_cell + Vector2i(3, 0))
	threat_kingdoms[0] = defender
	threat_kingdoms[1] = rival

	var hostile_relations := Diplomacy.create_initial_relations(threat_kingdoms.size(), world_seed)
	var hostile_record: Dictionary = Diplomacy.get_record(hostile_relations, 0, 1)
	hostile_record["relation"] = -75
	hostile_record["treaty"] = "peace"
	Diplomacy.set_record(hostile_relations, 0, 1, hostile_record)
	var hostile_plan := Planner.evaluate_kingdom(defender, threat_kingdoms, hostile_relations, 12, Vector2i(28, 28), [])
	_check(bool(hostile_plan.get("threatened", false)), "nearby hostile neighbor triggers defensive readiness before war")
	_check(int(hostile_plan.get("threat_score", 0)) >= 55, "hostile border threat crosses the deterministic alert threshold")
	_check(int(hostile_plan.get("threat_source_id", -99)) == 1, "defensive alert identifies the hostile neighboring kingdom")
	_check(bool(hostile_plan.get("can_recruit", false)), "a threatened but peaceful kingdom may recruit from sufficient reserves")
	_check(not bool(hostile_plan.get("expansion_allowed", true)), "a threatened weaker kingdom delays expansion until it can defend itself")
	_check(str(hostile_plan.get("defensive_posture", "")) == "alert", "peace-time threat is exposed as an alert posture")

	var hostile_war_target := Planner.select_war_target(defender, threat_kingdoms, hostile_relations, Vector2i(28, 28), [])
	_check(not bool(hostile_war_target.get("war_active", false)), "hostile relations alone do not start a war")
	_check(not bool(hostile_war_target.get("has_target", false)), "pre-war defensive alert does not create an attack destination")

	var claim_relations := Diplomacy.create_initial_relations(threat_kingdoms.size(), world_seed)
	var claim_record: Dictionary = Diplomacy.get_record(claim_relations, 0, 1)
	claim_record["relation"] = 0
	claim_record["treaty"] = "peace"
	Diplomacy.set_record(claim_relations, 0, 1, claim_record)
	var incoming_claim := Diplomacy.create_casus_belli(claim_relations, 1, 0, "border_encroachment", 12, 2)
	_check(not incoming_claim.is_empty(), "rival can hold a formal claim during peace")
	var claim_plan := Planner.evaluate_kingdom(defender, threat_kingdoms, claim_relations, 12, Vector2i(28, 28), [])
	_check(bool(claim_plan.get("threatened", false)), "nearby incoming casus belli raises a defensive alert even before relations collapse")

	var allied_relations := Diplomacy.create_initial_relations(threat_kingdoms.size(), world_seed)
	var allied_record: Dictionary = Diplomacy.get_record(allied_relations, 0, 1)
	allied_record["relation"] = -90
	allied_record["treaty"] = "alliance"
	Diplomacy.set_record(allied_relations, 0, 1, allied_record)
	Diplomacy.create_casus_belli(allied_relations, 1, 0, "border_encroachment", 12, 2)
	var allied_plan := Planner.evaluate_kingdom(defender, threat_kingdoms, allied_relations, 12, Vector2i(28, 28), [])
	_check(not bool(allied_plan.get("threatened", false)), "an allied neighbor is excluded from peace-time threat warnings")
	_check(int(allied_plan.get("threat_score", 0)) == 0, "an alliance suppresses hostile-neighbor scoring even with an old claim record")

	var neutral_relations := Diplomacy.create_initial_relations(threat_kingdoms.size(), world_seed)
	var neutral_record: Dictionary = Diplomacy.get_record(neutral_relations, 0, 1)
	neutral_record["relation"] = 0
	neutral_record["treaty"] = "peace"
	Diplomacy.set_record(neutral_relations, 0, 1, neutral_record)
	var neutral_neighbor_plan := Planner.evaluate_kingdom(defender, threat_kingdoms, neutral_relations, 12, Vector2i(28, 28), [])
	_check(not bool(neutral_neighbor_plan.get("threatened", false)), "a strong nearby neutral neighbor does not trigger a false defensive alert")
	_check(not bool(Planner.select_war_target(defender, threat_kingdoms, neutral_relations, Vector2i(28, 28), []).get("war_active", false)), "peace-time threat assessment never creates a war target")

	var test_capital := World.array_to_cell(first.get("capital_cell", []))
	var candidate := test_capital + Vector2i(5, 0)
	var score_a := Planner.score_expansion_cell(candidate, test_capital, first_cities, kingdoms, 0, Vector2i(-2, 0), [], world_seed, World.WORLD_GENERATION_VERSION, [])
	var score_b := Planner.score_expansion_cell(candidate, test_capital, first_cities, kingdoms, 0, Vector2i(-2, 0), [], world_seed, World.WORLD_GENERATION_VERSION, [])
	_check(is_finite(score_a) and score_a == score_b, "expansion scoring is deterministic and returns a finite value")
	var outpost_kingdom: Dictionary = first.duplicate(true)
	outpost_kingdom["outposts"] = [{"cell": [test_capital.x + 2, test_capital.y], "gold": 30, "food": 0, "production_bank": 0, "province_improvements": []}]
	var outpost_kingdoms: Array[Dictionary] = [outpost_kingdom]
	var outpost_plan := Planner.evaluate_kingdom(outpost_kingdom, outpost_kingdoms, peaceful_relations, 9, Vector2i(28, 28), [])
	_check(int(outpost_plan.get("outpost_count", 0)) == 1 and int(outpost_plan.get("settlement_upkeep", 0)) == 1, "strategic planner counts outpost upkeep as part of the realm economy")
	_check(int(outpost_plan.get("gold_reserve", 0)) >= 30, "strategic planner includes outpost stores in the kingdom reserve")
	var outpost_blocked_score := Planner.score_expansion_cell(
		candidate, test_capital, [], [], -1, Vector2i(28, 28), [], world_seed,
		World.WORLD_GENERATION_VERSION, [], [candidate + Vector2i(1, 0)], []
	)
	_check(outpost_blocked_score <= -999999.0, "strategic expansion avoids founding cities beside player outposts")
	var navigation_fallback: Dictionary = KingdomAI.create_initial_kingdoms(world_seed + 13)[0]
	var navigation_raw: Dictionary = navigation_fallback.duplicate(true)
	navigation_raw["war_target_kingdom_id"] = 1
	navigation_raw["war_target_kind"] = "city"
	navigation_raw["war_target_city_index"] = 0
	navigation_raw["war_target_cell"] = navigation_raw["cities"][0].get("cell", [])
	navigation_raw["war_movement_status"] = "blocked"
	navigation_raw["war_stall_count"] = 2
	navigation_raw["war_movement_reason"] = "тестовая блокировка"
	var normalized_navigation := KingdomAI.normalize_kingdom(navigation_raw, navigation_fallback, world_seed + 13)
	_check(str(normalized_navigation.get("war_target_kind", "")) == "city" and str(normalized_navigation.get("war_movement_status", "")) == "blocked", "war target kind and movement status survive kingdom normalization")
	_check(int(normalized_navigation.get("war_stall_count", 0)) == 2 and str(normalized_navigation.get("war_movement_reason", "")) == "тестовая блокировка", "route diagnostics survive kingdom normalization")
	var no_target_raw: Dictionary = navigation_fallback.duplicate(true)
	no_target_raw["target_kingdom_id"] = -99
	var no_target_navigation := KingdomAI.normalize_kingdom(no_target_raw, navigation_fallback, world_seed + 13)
	_check(int(no_target_navigation.get("target_kingdom_id", 0)) == -99, "kingdom normalization preserves the explicit no-target sentinel")
	_check(int(no_target_navigation.get("war_target_kingdom_id", -1)) == -99 and str(no_target_navigation.get("war_target_kind", "")) == "", "legacy kingdoms preserve the explicit no-war-target sentinel instead of treating it as the player")
	var player_target_raw: Dictionary = navigation_fallback.duplicate(true)
	player_target_raw["target_kingdom_id"] = Diplomacy.PLAYER_ID
	player_target_raw["war_target_kingdom_id"] = Diplomacy.PLAYER_ID
	var player_target_navigation := KingdomAI.normalize_kingdom(player_target_raw, navigation_fallback, world_seed + 13)
	_check(int(player_target_navigation.get("target_kingdom_id", 0)) == Diplomacy.PLAYER_ID, "kingdom normalization preserves the player as a strategic target")
	_check(int(player_target_navigation.get("war_target_kingdom_id", 0)) == Diplomacy.PLAYER_ID, "kingdom normalization preserves the player as a war target")
	var invalid_target_raw: Dictionary = navigation_fallback.duplicate(true)
	invalid_target_raw["target_kingdom_id"] = World.KINGDOM_COUNT + 100
	var invalid_target_navigation := KingdomAI.normalize_kingdom(invalid_target_raw, navigation_fallback, world_seed + 13)
	_check(int(invalid_target_navigation.get("target_kingdom_id", 0)) == -99, "invalid strategic kingdom references are cleared instead of redirected to another realm")
	var invalid_war_target_raw: Dictionary = navigation_fallback.duplicate(true)
	invalid_war_target_raw["war_target_kingdom_id"] = World.KINGDOM_COUNT
	invalid_war_target_raw["war_target_kind"] = "city"
	var invalid_war_target_navigation := KingdomAI.normalize_kingdom(invalid_war_target_raw, navigation_fallback, world_seed + 13)
	_check(int(invalid_war_target_navigation.get("war_target_kingdom_id", 0)) == -99 and str(invalid_war_target_navigation.get("war_target_kind", "")) == "", "campaign war targets reject the exclusive upper kingdom-count boundary")
	var malformed_target_raw: Dictionary = navigation_fallback.duplicate(true)
	malformed_target_raw["target_kingdom_id"] = "1"
	malformed_target_raw["war_target_kingdom_id"] = 1.5
	var malformed_targets := KingdomAI.normalize_kingdom(malformed_target_raw, navigation_fallback, world_seed + 13)
	_check(int(malformed_targets.get("target_kingdom_id", 0)) == -99 and int(malformed_targets.get("war_target_kingdom_id", 0)) == -99, "campaign kingdom target references reject string and fractional IDs without coercion")
	var self_target_raw: Dictionary = navigation_fallback.duplicate(true)
	self_target_raw["target_kingdom_id"] = 0
	self_target_raw["war_target_kingdom_id"] = 0
	self_target_raw["war_target_kind"] = "city"
	var self_target_navigation := KingdomAI.normalize_kingdom(self_target_raw, navigation_fallback, world_seed + 13)
	_check(int(self_target_navigation.get("target_kingdom_id", 0)) == -99 and int(self_target_navigation.get("war_target_kingdom_id", 0)) == -99 and str(self_target_navigation.get("war_target_kind", "")) == "", "campaign AI clears self-referential strategic and war targets")
	_check(CampaignStateScript.SAVE_VERSION == 1, "the strategic planner keeps legacy campaign save schema version one")

	# Regression: a peaceful AI realm must actually found cities over a long campaign.
	# Previously the desired army size rose to 10 before the first expansion, so
	# maintenance consumed almost all market income and expansion funds never grew.
	var growth_seed := 842173
	var growth_kingdoms := KingdomAI.create_initial_kingdoms(growth_seed)
	var growth_relations: Dictionary = {}
	var initial_city_count := 0
	for growth_kingdom in growth_kingdoms:
		initial_city_count += (growth_kingdom.get("cities", []) as Array).size()
	for growth_turn in range(1, 181):
		KingdomAI.process_turns(
			growth_kingdoms, growth_turn, Vector2i(-2, 0), [], growth_seed,
			World.WORLD_GENERATION_VERSION, [], growth_relations, [], []
		)
	var grown_city_count := 0
	var grown_outpost_count := 0
	var expanded_kingdom_count := 0
	for growth_kingdom in growth_kingdoms:
		var kingdom_cities: Array = growth_kingdom.get("cities", [])
		var kingdom_outposts: Array = growth_kingdom.get("outposts", [])
		grown_city_count += kingdom_cities.size()
		grown_outpost_count += kingdom_outposts.size()
		if kingdom_cities.size() > 1 or not kingdom_outposts.is_empty():
			expanded_kingdom_count += 1
	_check(grown_city_count > initial_city_count, "AI kingdoms found additional cities within 180 peaceful turns")
	_check(expanded_kingdom_count >= 3, "AI expansion is distributed across several kingdoms, not just one")
	_check(grown_outpost_count > 0 or grown_city_count >= initial_city_count + 4, "AI uses outposts or additional cities to extend its frontier")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures == 0:
		print("All %d strategic AI checks passed." % _checks)
		quit(0)
	else:
		push_error("Strategic AI smoke test failed: %d/%d checks." % [_failures, _checks])
		quit(1)
