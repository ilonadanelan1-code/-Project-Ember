extends RefCounted
class_name EmberStrategicAIPlanner

const World = preload("res://scripts/world_generator.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const CityDevelopment = preload("res://scripts/city_development_catalog.gd")
const FactionCatalog = preload("res://scripts/faction_catalog.gd")
const DiplomacyCatalog = preload("res://scripts/diplomacy_catalog.gd")
const SettlementCatalog = preload("res://scripts/settlement_catalog.gd")
const ConquestCatalog = preload("res://scripts/conquest_catalog.gd")
const CitySiegeCatalog = preload("res://scripts/city_siege_catalog.gd")

const INVALID_CELL := Vector2i(9999, 9999)
const PEACEFUL_THREAT_MAX_DISTANCE := 8
const PEACEFUL_THREAT_SCORE_THRESHOLD := 55.0
const FIELD_ARMY_TARGET_MIN_STRENGTH_RATIO := 0.72
const FIELD_ARMY_DEFENSIVE_MIN_STRENGTH_RATIO := 0.45
const FIELD_ARMY_DEFENSIVE_DISTANCE := 3
const WAR_TARGET_LOCK_TURNS := 6
const ROLE_ORDER := [
	UnitCatalog.ROLE_MELEE,
	UnitCatalog.ROLE_RANGED,
	UnitCatalog.ROLE_SPEAR,
	UnitCatalog.ROLE_CAVALRY,
]


static func evaluate_kingdom(
		kingdom: Dictionary,
		kingdoms: Array[Dictionary],
		diplomacy_relations: Dictionary,
		turn_number: int,
		player_cell: Vector2i,
		_player_city_cells: Array[Vector2i]
) -> Dictionary:
	var cities_value: Variant = kingdom.get("cities", [])
	var cities: Array = cities_value if cities_value is Array else []
	var outposts_value: Variant = kingdom.get("outposts", [])
	var outposts: Array = outposts_value if outposts_value is Array else []
	var army_value: Variant = kingdom.get("army", [])
	var army: Array = army_value if army_value is Array else []
	var faction_value: Variant = kingdom.get("faction", {})
	var faction: Dictionary = faction_value if faction_value is Dictionary else {}
	var gold_reserve := 0
	var food_reserve := 0
	var production_reserve := 0
	var gold_income := 0
	var food_income := 0
	var production_income := 0
	var population_total := 0

	for city_value in cities:
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		var buildings_value: Variant = city.get("buildings", [])
		var buildings: Array = buildings_value if buildings_value is Array else []
		var levels_value: Variant = city.get("building_levels", {})
		var levels: Dictionary = levels_value if levels_value is Dictionary else {}
		var improvements_value: Variant = city.get("province_improvements", [])
		var improvements: Array = improvements_value if improvements_value is Array else []
		var income := CityDevelopment.get_city_income(
			buildings, levels, improvements, str(city.get("specialization", ""))
		)
		income = FactionCatalog.apply_income_modifiers(income, buildings, faction)
		gold_reserve += maxi(0, int(city.get("gold", 0)))
		food_reserve += maxi(0, int(city.get("food", 0)))
		production_reserve += maxi(0, int(city.get("production_bank", 0)))
		gold_income += int(income.get("gold", 0))
		food_income += int(income.get("food", 0))
		production_income += int(income.get("production", 0))
		population_total += maxi(1, int(city.get("population", 1)))

	for outpost_value in outposts:
		if not outpost_value is Dictionary:
			continue
		var outpost: Dictionary = outpost_value
		var improvements_value: Variant = outpost.get("province_improvements", [])
		var improvements: Array = improvements_value if improvements_value is Array else []
		var outpost_income := SettlementCatalog.get_outpost_income(improvements)
		gold_reserve += maxi(0, int(outpost.get("gold", 0)))
		food_reserve += maxi(0, int(outpost.get("food", 0)))
		production_reserve += maxi(0, int(outpost.get("production_bank", 0)))
		gold_income += int(outpost_income.get("gold", 0))
		food_income += int(outpost_income.get("food", 0))
		production_income += int(outpost_income.get("production", 0))

	var upkeep := 0.0
	for unit_value in army:
		if not unit_value is Dictionary:
			continue
		var role_id: String = str(unit_value.get("role", UnitCatalog.ROLE_MELEE))
		var unit_data := UnitCatalog.get_data(role_id)
		upkeep += float(unit_data.get("upkeep", 0.8)) * FactionCatalog.get_upkeep_multiplier(role_id, faction)
	for city_value in cities:
		if not city_value is Dictionary:
			continue
		var city_garrison: Variant = city_value.get("garrison", [])
		if not city_garrison is Array:
			continue
		for garrison_unit in city_garrison:
			if not garrison_unit is Dictionary:
				continue
			var garrison_role := str(garrison_unit.get("role", UnitCatalog.ROLE_MELEE))
			var garrison_data := UnitCatalog.get_data(garrison_role)
			upkeep += float(garrison_data.get("upkeep", 0.8)) * FactionCatalog.get_upkeep_multiplier(garrison_role, faction) * ConquestCatalog.GARRISON_UPKEEP_MULTIPLIER
	var army_upkeep_due := ceili(upkeep)
	var settlement_upkeep_data := SettlementCatalog.get_upkeep(cities.size(), outposts.size())
	var settlement_upkeep_due := int(settlement_upkeep_data.get("total", 0))
	var upkeep_due := army_upkeep_due + settlement_upkeep_due
	var army_strength := estimate_force_strength(army)
	var active_war := false
	var threatened := false
	var nearest_threat_distance := 999999
	var nearest_threat_strength := 0.0
	var strongest_threat_strength := 0.0
	var threat_score := 0.0
	var threat_source_id := -99
	var kingdom_id := int(kingdom.get("id", -1))
	var own_city_cells: Array[Vector2i] = []
	for city_value in cities:
		if city_value is Dictionary:
			own_city_cells.append(World.array_to_cell(city_value.get("cell", [])))
	for outpost_value in outposts:
		if outpost_value is Dictionary:
			own_city_cells.append(World.array_to_cell(outpost_value.get("cell", [])))

	var player_record := DiplomacyCatalog.get_record(diplomacy_relations, DiplomacyCatalog.PLAYER_ID, kingdom_id)
	if str(player_record.get("treaty", "peace")) == "war":
		active_war = true
		var player_distance := _nearest_distance_to_cells(player_cell, own_city_cells)
		nearest_threat_distance = mini(nearest_threat_distance, player_distance)
		if player_distance <= 6:
			threatened = true
			threat_score = 100.0
			threat_source_id = DiplomacyCatalog.PLAYER_ID

	for other_id in range(kingdoms.size()):
		if other_id == kingdom_id or not bool(kingdoms[other_id].get("alive", true)):
			continue
		var relation := DiplomacyCatalog.get_record(diplomacy_relations, kingdom_id, other_id)
		var treaty := str(relation.get("treaty", "peace"))
		var enemy: Dictionary = kingdoms[other_id]
		var enemy_army_value: Variant = enemy.get("army", [])
		var enemy_has_field_army: bool = enemy_army_value is Array and not (enemy_army_value as Array).is_empty()
		var enemy_cell := World.array_to_cell(enemy.get("army_cell", enemy.get("capital_cell", [])))
		var city_distance := _nearest_distance_to_cells(enemy_cell, own_city_cells)
		var enemy_strength := estimate_force_strength(enemy_army_value)

		if treaty == "war":
			active_war = true
			if enemy_has_field_army and enemy_strength > 0.0 and city_distance < nearest_threat_distance:
				nearest_threat_distance = city_distance
				nearest_threat_strength = enemy_strength
			if enemy_has_field_army and enemy_strength > 0.0 and city_distance <= 6 and enemy_strength >= army_strength * 0.55:
				threatened = true
				strongest_threat_strength = maxf(strongest_threat_strength, enemy_strength)
				if threat_score < 100.0:
					threat_score = 100.0
					threat_source_id = other_id
			continue

		# A hostile neighbor can be a real strategic risk before a treaty turns
		# into war. Incoming formal claims raise the warning even when relations
		# have not yet collapsed. Alliances, trade and vassal treaties stay safe.
		if treaty != "peace":
			continue
		var relation_value := int(relation.get("relation", 0))
		var hostile_relation := relation_value <= -45
		var incoming_claim := DiplomacyCatalog.has_active_casus_belli(relation, turn_number, other_id)
		if not hostile_relation and not incoming_claim:
			continue
		if city_distance > PEACEFUL_THREAT_MAX_DISTANCE:
			continue

		var hostility_pressure := clampf(-float(relation_value) / 100.0, 0.0, 1.0)
		var proximity_pressure := clampf(
			(float(PEACEFUL_THREAT_MAX_DISTANCE + 1) - float(city_distance)) / 7.0,
			0.0,
			1.0
		)
		var relative_strength := enemy_strength / maxf(1.0, army_strength)
		var force_pressure := clampf(relative_strength - 0.5, 0.0, 1.0)
		var candidate_threat_score := hostility_pressure * 35.0 + proximity_pressure * 35.0 + force_pressure * 20.0
		if incoming_claim:
			candidate_threat_score += 25.0
		candidate_threat_score = clampf(candidate_threat_score, 0.0, 100.0)
		if candidate_threat_score > threat_score:
			threat_score = candidate_threat_score
			threat_source_id = other_id
		if candidate_threat_score >= PEACEFUL_THREAT_SCORE_THRESHOLD:
			threatened = true
			if city_distance < nearest_threat_distance:
				nearest_threat_distance = city_distance
				nearest_threat_strength = enemy_strength
			if enemy_has_field_army and enemy_strength > 0.0:
				strongest_threat_strength = maxf(strongest_threat_strength, enemy_strength)

	var net_gold_per_turn := gold_income - upkeep_due
	var reserve_threshold := maxi(35, upkeep_due * 5 + 25)
	var economy_focus := "balanced"
	if net_gold_per_turn < 1 or gold_reserve < reserve_threshold:
		economy_focus = "gold"
	elif food_reserve < 12 or food_income < 3:
		economy_focus = "food"
	elif production_income < 6 and production_reserve < 12:
		economy_focus = "production"
	elif active_war or threatened:
		economy_focus = "military"

	# Early kingdoms must not recruit themselves into a maintenance deadlock.
	# The initial force already contains 4–5 units; reserve expansion funds first,
	# then grow the army as the realm gains additional cities and income.
	var desired_army_size := clampi(5 + maxi(0, cities.size() - 1) * 2 + floori(float(population_total) / 14.0), 5, 18)
	if active_war:
		desired_army_size += 3
	if threatened:
		desired_army_size += 2
	desired_army_size = clampi(desired_army_size, 5, 24)
	var can_recruit := gold_reserve >= reserve_threshold and net_gold_per_turn >= -1
	if threatened and gold_reserve >= 25:
		can_recruit = true
	if not can_recruit and not threatened:
		desired_army_size = mini(desired_army_size, army.size())

	# Expansion is a strategic priority, not a reward for having a full army.
	# A small temporary deficit is acceptable when the treasury can pay for a
	# foundation and several turns of upkeep. Requiring a non-negative net every
	# turn caused the old AI to maintain a full army and never save for a city.
	var expansion_reserve_required := SettlementCatalog.AI_CITY_FOUND_GOLD_COST + upkeep_due * 3 + 15
	var capital_gold := maxi(0, int(cities[0].get("gold", 0))) if not cities.is_empty() and cities[0] is Dictionary else 0
	var expansion_allowed := cities.size() + outposts.size() < SettlementCatalog.MAX_AI_SETTLEMENTS
	expansion_allowed = expansion_allowed and gold_reserve >= expansion_reserve_required
	expansion_allowed = expansion_allowed and capital_gold >= SettlementCatalog.AI_CITY_FOUND_GOLD_COST
	expansion_allowed = expansion_allowed and net_gold_per_turn >= -1
	var expansion_threat_strength := strongest_threat_strength if strongest_threat_strength > 0.0 else nearest_threat_strength
	if threatened and army_strength < maxf(1.0, expansion_threat_strength) * 0.90:
		expansion_allowed = false

	var recruit_role := select_recruitment_role(kingdom, kingdoms, diplomacy_relations, desired_army_size)
	var recruit_data := UnitCatalog.get_data(recruit_role)
	var defensive_posture := "normal"
	if active_war:
		defensive_posture = "war"
	elif threatened:
		defensive_posture = "alert"
	elif threat_score >= 30.0:
		defensive_posture = "watch"
	return {
		"turn": turn_number,
		"economy_focus": economy_focus,
		"war_active": active_war,
		"threatened": threatened,
		"threat_score": roundi(threat_score),
		"threat_source_id": threat_source_id,
		"defensive_posture": defensive_posture,
		"nearest_threat_distance": nearest_threat_distance,
		"army_strength": army_strength,
		"threat_strength": nearest_threat_strength,
		"strongest_threat_strength": strongest_threat_strength,
		"gold_reserve": gold_reserve,
		"capital_gold": capital_gold,
		"expansion_reserve_required": expansion_reserve_required,
		"food_reserve": food_reserve,
		"production_reserve": production_reserve,
		"gold_income": gold_income,
		"food_income": food_income,
		"production_income": production_income,
		"upkeep": upkeep_due,
		"army_upkeep": army_upkeep_due,
		"settlement_upkeep": settlement_upkeep_due,
		"outpost_count": outposts.size(),
		"settlement_count": cities.size() + outposts.size(),
		"net_gold_per_turn": net_gold_per_turn,
		"desired_army_size": desired_army_size,
		"can_recruit": can_recruit,
		"recruit_role": recruit_role,
		"recruit_unlock_building": str(recruit_data.get("unlock_building", "barracks")),
		"expansion_allowed": expansion_allowed,
	}


static func estimate_force_strength(army_value: Variant) -> float:
	if not army_value is Array:
		return 0.0
	var total := 0.0
	for unit_value in army_value:
		if not unit_value is Dictionary:
			continue
		var role_id: String = str(unit_value.get("role", UnitCatalog.ROLE_MELEE))
		var data := UnitCatalog.get_data(role_id)
		var max_health := maxf(1.0, float(data.get("max_health", 125.0)))
		var health_ratio := clampf(float(unit_value.get("health", max_health)) / max_health, 0.0, 1.0)
		var veterancy := UnitCatalog.get_veterancy_data(int(unit_value.get("experience", 0)))
		total += (
			float(data.get("damage", 19.0)) * 1.35
			+ max_health * 0.055
			+ float(data.get("armor", 0.0)) * 0.65
		) * health_ratio * float(veterancy.get("damage_multiplier", 1.0))
	return total


static func select_recruitment_role(
		kingdom: Dictionary,
		kingdoms: Array[Dictionary],
		diplomacy_relations: Dictionary,
		desired_army_size: int
) -> String:
	var doctrine := clampi(int(kingdom.get("military_doctrine", 0)), 0, 3)
	var shares := {
		UnitCatalog.ROLE_MELEE: 0.38,
		UnitCatalog.ROLE_RANGED: 0.25,
		UnitCatalog.ROLE_SPEAR: 0.22,
		UnitCatalog.ROLE_CAVALRY: 0.15,
	}
	match doctrine:
		1:
			shares = {
				UnitCatalog.ROLE_MELEE: 0.34, UnitCatalog.ROLE_RANGED: 0.18,
				UnitCatalog.ROLE_SPEAR: 0.34, UnitCatalog.ROLE_CAVALRY: 0.14,
			}
		2:
			shares = {
				UnitCatalog.ROLE_MELEE: 0.28, UnitCatalog.ROLE_RANGED: 0.38,
				UnitCatalog.ROLE_SPEAR: 0.20, UnitCatalog.ROLE_CAVALRY: 0.14,
			}
		3:
			shares = {
				UnitCatalog.ROLE_MELEE: 0.30, UnitCatalog.ROLE_RANGED: 0.20,
				UnitCatalog.ROLE_SPEAR: 0.16, UnitCatalog.ROLE_CAVALRY: 0.34,
			}

	var enemy_cavalry := 0
	var enemy_ranged := 0
	var enemy_total := 0
	var kingdom_id := int(kingdom.get("id", -1))
	for other_id in range(kingdoms.size()):
		if other_id == kingdom_id or not bool(kingdoms[other_id].get("alive", true)):
			continue
		var relation := DiplomacyCatalog.get_record(diplomacy_relations, kingdom_id, other_id)
		if str(relation.get("treaty", "peace")) != "war":
			continue
		var enemy_army_value: Variant = kingdoms[other_id].get("army", [])
		if not enemy_army_value is Array:
			continue
		for enemy_unit in enemy_army_value:
			if not enemy_unit is Dictionary:
				continue
			enemy_total += 1
			var enemy_role: String = str(enemy_unit.get("role", UnitCatalog.ROLE_MELEE))
			if enemy_role == UnitCatalog.ROLE_CAVALRY:
				enemy_cavalry += 1
			elif enemy_role == UnitCatalog.ROLE_RANGED:
				enemy_ranged += 1
	if enemy_total > 0:
		var cavalry_ratio := float(enemy_cavalry) / float(enemy_total)
		var ranged_ratio := float(enemy_ranged) / float(enemy_total)
		if cavalry_ratio >= 0.20:
			shares[UnitCatalog.ROLE_SPEAR] = float(shares[UnitCatalog.ROLE_SPEAR]) + 0.12
			shares[UnitCatalog.ROLE_MELEE] = maxf(0.10, float(shares[UnitCatalog.ROLE_MELEE]) - 0.06)
			shares[UnitCatalog.ROLE_RANGED] = maxf(0.08, float(shares[UnitCatalog.ROLE_RANGED]) - 0.06)
		if ranged_ratio >= 0.35:
			shares[UnitCatalog.ROLE_CAVALRY] = float(shares[UnitCatalog.ROLE_CAVALRY]) + 0.10
			shares[UnitCatalog.ROLE_MELEE] = maxf(0.10, float(shares[UnitCatalog.ROLE_MELEE]) - 0.05)
			shares[UnitCatalog.ROLE_SPEAR] = maxf(0.08, float(shares[UnitCatalog.ROLE_SPEAR]) - 0.05)

	var army_value: Variant = kingdom.get("army", [])
	var army: Array = army_value if army_value is Array else []
	var counts := {
		UnitCatalog.ROLE_MELEE: 0, UnitCatalog.ROLE_RANGED: 0,
		UnitCatalog.ROLE_SPEAR: 0, UnitCatalog.ROLE_CAVALRY: 0,
	}
	for unit_value in army:
		if unit_value is Dictionary:
			var role_id: String = str(unit_value.get("role", UnitCatalog.ROLE_MELEE))
			if counts.has(role_id):
				counts[role_id] = int(counts[role_id]) + 1
	var share_total := 0.0
	for role_id in ROLE_ORDER:
		share_total += float(shares.get(role_id, 0.0))
	var best_role := UnitCatalog.ROLE_MELEE
	var best_deficit := -999999.0
	for role_index in range(ROLE_ORDER.size()):
		var role_id: String = str(ROLE_ORDER[role_index])
		var desired_count := float(desired_army_size) * float(shares.get(role_id, 0.0)) / maxf(0.01, share_total)
		var deficit := desired_count - float(counts.get(role_id, 0))
		deficit += float(posmod(kingdom_id + doctrine + role_index, 4)) * 0.001
		if deficit > best_deficit:
			best_deficit = deficit
			best_role = role_id
	return best_role


static func select_war_target(
		kingdom: Dictionary,
		kingdoms: Array[Dictionary],
		diplomacy_relations: Dictionary,
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		player_cities: Array[Dictionary] = []
) -> Dictionary:
	var kingdom_id := int(kingdom.get("id", -1))
	var current := World.array_to_cell(kingdom.get("army_cell", []))
	var cities_value: Variant = kingdom.get("cities", [])
	var own_city_cells: Array[Vector2i] = []
	if cities_value is Array:
		for city_value in cities_value:
			if city_value is Dictionary:
				own_city_cells.append(World.array_to_cell(city_value.get("cell", [])))
	var own_strength := estimate_force_strength(kingdom.get("army", []))
	var war_active := false
	var best_score := -999999.0
	var best_cell := INVALID_CELL
	var best_target_id := -99
	var best_target_kind := "none"
	var best_city_index := -1

	# A player war targets a real settlement whenever one exists. If all cities
	# have fallen, the army marker remains the last-resort strategic target.
	var player_record := DiplomacyCatalog.get_record(diplomacy_relations, DiplomacyCatalog.PLAYER_ID, kingdom_id)
	if str(player_record.get("treaty", "peace")) == "war":
		war_active = true
		var player_target := INVALID_CELL
		var player_target_kind := "player"
		var player_city_index := -1
		var player_distance := 999999
		if player_city_cells.is_empty():
			# The army marker is only a fallback after the player's settlements have
			# fallen. A city held in another attacker's active siege is not a free
			# second front for this army.
			player_target = player_cell
			player_distance = World.hex_distance(current, player_cell)
		else:
			for city_index in range(player_city_cells.size()):
				if city_index < player_cities.size() and _is_city_sieged_by_other(
						player_cities[city_index], DiplomacyCatalog.PLAYER_ID, kingdom_id, kingdoms, diplomacy_relations
					):
					continue
				var candidate_city := player_city_cells[city_index]
				var city_distance := World.hex_distance(current, candidate_city)
				if player_city_index < 0 or city_distance < player_distance:
					player_target = candidate_city
					player_distance = city_distance
					player_city_index = city_index
					player_target_kind = "city"
		if player_target != INVALID_CELL:
			var pressure_distance := _nearest_distance_to_cells(player_target, own_city_cells)
			var score := 84.0 - float(player_distance) * 1.7
			if pressure_distance <= 6:
				score += 36.0 + float(6 - pressure_distance) * 1.5
			score += minf(12.0, own_strength * 0.02)
			best_score = score
			best_cell = player_target
			best_target_id = DiplomacyCatalog.PLAYER_ID
			best_target_kind = player_target_kind
			best_city_index = player_city_index

	for other_id in range(kingdoms.size()):
		if other_id == kingdom_id or not bool(kingdoms[other_id].get("alive", true)):
			continue
		var relation := DiplomacyCatalog.get_record(diplomacy_relations, kingdom_id, other_id)
		if str(relation.get("treaty", "peace")) != "war":
			continue
		war_active = true
		var enemy: Dictionary = kingdoms[other_id]
		var enemy_army_value: Variant = enemy.get("army", [])
		var enemy_has_army := false
		if enemy_army_value is Array:
			enemy_has_army = not enemy_army_value.is_empty()
		var enemy_army_cell := INVALID_CELL
		if enemy_has_army:
			enemy_army_cell = World.array_to_cell(
				enemy.get("army_cell", enemy.get("capital_cell", [])),
				World.array_to_cell(enemy.get("capital_cell", []), INVALID_CELL)
			)
			enemy_has_army = World.is_inside_world(enemy_army_cell)
		var enemy_strength := estimate_force_strength(enemy_army_value)
		enemy_has_army = enemy_has_army and enemy_strength > 0.0
		var power_ratio := own_strength / maxf(1.0, enemy_strength)

		# A field army is a valid offensive target only when the attack is not a
		# near-certain sacrifice. A very nearby hostile force can still be engaged
		# defensively, but the threshold remains lower than for an offensive chase.
		var nearest_own_city_distance := 999999
		if enemy_has_army:
			nearest_own_city_distance = _nearest_distance_to_cells(enemy_army_cell, own_city_cells)
		var minimum_army_ratio := FIELD_ARMY_TARGET_MIN_STRENGTH_RATIO
		if nearest_own_city_distance <= FIELD_ARMY_DEFENSIVE_DISTANCE:
			minimum_army_ratio = FIELD_ARMY_DEFENSIVE_MIN_STRENGTH_RATIO
		var may_engage_field_army := enemy_has_army and power_ratio >= minimum_army_ratio

		if may_engage_field_army:
			var army_distance := World.hex_distance(current, enemy_army_cell)
			var army_score := 80.0 - float(army_distance) * 1.7
			if nearest_own_city_distance <= 6:
				army_score += 36.0 + float(6 - nearest_own_city_distance) * 1.5
			army_score += clampf((power_ratio - 1.0) * 24.0, -30.0, 22.0)
			if army_score > best_score:
				best_score = army_score
				best_cell = enemy_army_cell
				best_target_id = other_id
				best_target_kind = "army"
				best_city_index = -1

		# Always evaluate a settlement independently of the field army. This is
		# important when the hostile army is much stronger: the AI can route around
		# it and pursue a strategic objective instead of feeding units into it.
		var enemy_cities_value: Variant = enemy.get("cities", [])
		var nearest_city_cell := INVALID_CELL
		var nearest_city_index := -1
		var nearest_city_distance := 999999
		if enemy_cities_value is Array:
			for city_index in range(enemy_cities_value.size()):
				var city_value: Variant = enemy_cities_value[city_index]
				if not city_value is Dictionary:
					continue
				if _is_city_sieged_by_other(city_value, other_id, kingdom_id, kingdoms, diplomacy_relations):
					continue
				var city_cell := World.array_to_cell(city_value.get("cell", []), INVALID_CELL)
				if not World.is_inside_world(city_cell):
					continue
				var city_distance := World.hex_distance(current, city_cell)
				if city_distance < nearest_city_distance:
					nearest_city_distance = city_distance
					nearest_city_cell = city_cell
					nearest_city_index = city_index
		if nearest_city_index >= 0:
			var city_pressure_distance := _nearest_distance_to_cells(nearest_city_cell, own_city_cells)
			var city_score := 80.0 - float(nearest_city_distance) * 1.7
			if city_pressure_distance <= 6:
				city_score += 36.0 + float(6 - city_pressure_distance) * 1.5
			city_score += 8.0
			city_score += minf(12.0, own_strength * 0.02)
			if enemy_has_army and not may_engage_field_army:
				city_score += 12.0
			if city_score > best_score:
				best_score = city_score
				best_cell = nearest_city_cell
				best_target_id = other_id
				best_target_kind = "city"
				best_city_index = nearest_city_index

	return {
		"war_active": war_active,
		"has_target": best_cell != INVALID_CELL,
		"cell": best_cell,
		"kingdom_id": best_target_id,
		"target_kind": best_target_kind,
		"city_index": best_city_index,
		"score": best_score,
	}


static func _is_city_sieged_by_other(
		city_value: Variant,
		defender_id: int,
		current_kingdom_id: int,
		kingdoms: Array[Dictionary],
		diplomacy_relations: Dictionary
) -> bool:
	if not city_value is Dictionary:
		return false
	var city: Dictionary = city_value
	var siege_state := CitySiegeCatalog.normalize_siege_state(city.get("siege_state", {}))
	if siege_state.is_empty():
		return false
	var siege_attacker_id := int(siege_state.get("attacker_id", -99))
	if siege_attacker_id == current_kingdom_id:
		return false
	if siege_attacker_id == CitySiegeCatalog.PLAYER_ATTACKER_ID:
		if defender_id == DiplomacyCatalog.PLAYER_ID:
			return false
		var player_relation := DiplomacyCatalog.get_record(diplomacy_relations, defender_id, DiplomacyCatalog.PLAYER_ID)
		return str(player_relation.get("treaty", "peace")) == "war"
	if siege_attacker_id < 0 or siege_attacker_id >= kingdoms.size() or siege_attacker_id == defender_id:
		return false
	var siege_owner: Dictionary = kingdoms[siege_attacker_id]
	var siege_army_value: Variant = siege_owner.get("army", [])
	if not bool(siege_owner.get("alive", true)) or not siege_army_value is Array or siege_army_value.is_empty():
		return false
	if estimate_force_strength(siege_army_value) <= 0.0:
		return false
	var siege_owner_cell := World.array_to_cell(siege_owner.get("army_cell", []), INVALID_CELL)
	var city_cell := World.array_to_cell(city.get("cell", []), INVALID_CELL)
	if not World.is_inside_world(siege_owner_cell) or not World.is_inside_world(city_cell) or World.hex_distance(siege_owner_cell, city_cell) > 1:
		return false
	var siege_relation := DiplomacyCatalog.get_record(diplomacy_relations, defender_id, siege_attacker_id)
	return str(siege_relation.get("treaty", "peace")) == "war"


static func resolve_existing_war_target(
		kingdom: Dictionary,
		kingdoms: Array[Dictionary],
		diplomacy_relations: Dictionary,
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		player_cities: Array[Dictionary] = []
) -> Dictionary:
	# Keep a selected destination stable for the duration of a march. The target
	# is still revalidated every movement turn, and a field army is released as
	# soon as its strength advantage disappears or the army is eliminated.
	var kingdom_id := int(kingdom.get("id", -1))
	var target_id := int(kingdom.get("war_target_kingdom_id", -99))
	var target_kind := str(kingdom.get("war_target_kind", ""))
	var city_index := int(kingdom.get("war_target_city_index", -1))
	if target_id == -99 or target_kind not in ["army", "city", "player"]:
		return {}
	if target_id == kingdom_id:
		return {}
	var relation := DiplomacyCatalog.get_record(diplomacy_relations, kingdom_id, target_id)
	if str(relation.get("treaty", "peace")) != "war":
		return {}
	var target_cell := INVALID_CELL
	if target_id == DiplomacyCatalog.PLAYER_ID:
		if target_kind == "player":
			target_cell = player_cell
		elif target_kind == "city" and city_index >= 0 and city_index < player_city_cells.size():
			if city_index < player_cities.size() and _is_city_sieged_by_other(
					player_cities[city_index], DiplomacyCatalog.PLAYER_ID, kingdom_id, kingdoms, diplomacy_relations
				):
				return {}
			target_cell = player_city_cells[city_index]
		else:
			return {}
	else:
		if target_id < 0 or target_id >= kingdoms.size():
			return {}
		var enemy: Dictionary = kingdoms[target_id]
		if not bool(enemy.get("alive", true)):
			return {}
		if target_kind == "army":
			var enemy_army_value: Variant = enemy.get("army", [])
			if not enemy_army_value is Array or enemy_army_value.is_empty():
				return {}
			var enemy_cell := World.array_to_cell(
				enemy.get("army_cell", enemy.get("capital_cell", [])),
				World.array_to_cell(enemy.get("capital_cell", []), INVALID_CELL)
			)
			if not World.is_inside_world(enemy_cell):
				return {}
			var own_strength := estimate_force_strength(kingdom.get("army", []))
			var enemy_strength := estimate_force_strength(enemy_army_value)
			if enemy_strength <= 0.0:
				return {}
			var power_ratio := own_strength / maxf(1.0, enemy_strength)
			var own_cities_value: Variant = kingdom.get("cities", [])
			var own_city_cells: Array[Vector2i] = []
			if own_cities_value is Array:
				for city_value in own_cities_value:
					if city_value is Dictionary:
						own_city_cells.append(World.array_to_cell(city_value.get("cell", [])))
			var defensive_distance := _nearest_distance_to_cells(enemy_cell, own_city_cells)
			var minimum_ratio := FIELD_ARMY_TARGET_MIN_STRENGTH_RATIO
			if defensive_distance <= FIELD_ARMY_DEFENSIVE_DISTANCE:
				minimum_ratio = FIELD_ARMY_DEFENSIVE_MIN_STRENGTH_RATIO
			if power_ratio < minimum_ratio:
				return {}
			target_cell = enemy_cell
		elif target_kind == "city":
			var enemy_cities_value: Variant = enemy.get("cities", [])
			if not enemy_cities_value is Array or city_index < 0 or city_index >= enemy_cities_value.size():
				return {}
			var city_value: Variant = enemy_cities_value[city_index]
			if not city_value is Dictionary or _is_city_sieged_by_other(city_value, target_id, kingdom_id, kingdoms, diplomacy_relations):
				return {}
			target_cell = World.array_to_cell(city_value.get("cell", []), INVALID_CELL)
		else:
			return {}
	if target_kind == "city":
		var previous_city_cell := World.array_to_cell(kingdom.get("war_target_cell", []), INVALID_CELL)
		if previous_city_cell != INVALID_CELL and previous_city_cell != target_cell:
			return {}
	if not World.is_inside_world(target_cell):
		return {}
	return {
		"war_active": true,
		"has_target": true,
		"cell": target_cell,
		"kingdom_id": target_id,
		"target_kind": target_kind,
		"city_index": city_index,
		"score": 0.0,
		"retained": true,
	}


static func build_expansion_scoring_context(
		own_city_records: Array,
		kingdoms: Array[Dictionary],
		current_kingdom_id: int,
		player_city_cells: Array[Vector2i],
		player_outpost_cells: Array[Vector2i] = [],
		own_outpost_cells: Array[Vector2i] = []
) -> Dictionary:
	var own_city_cells: Array[Vector2i] = []
	for city_value in own_city_records:
		if city_value is Dictionary:
			own_city_cells.append(World.array_to_cell(city_value.get("cell", [])))
	var other_city_cells: Array[Vector2i] = []
	var other_outpost_cells: Array[Vector2i] = []
	for other in kingdoms:
		if int(other.get("id", -1)) == current_kingdom_id or not bool(other.get("alive", true)):
			continue
		for other_outpost in other.get("outposts", []):
			if other_outpost is Dictionary:
				other_outpost_cells.append(World.array_to_cell(other_outpost.get("cell", [])))
		var other_cities_value: Variant = other.get("cities", [])
		if not other_cities_value is Array:
			continue
		for other_city in other_cities_value:
			if other_city is Dictionary:
				other_city_cells.append(World.array_to_cell(other_city.get("cell", [])))
	return {
		"own_city_cells": own_city_cells,
		"other_city_cells": other_city_cells,
		"other_outpost_cells": other_outpost_cells,
		"player_city_cells": player_city_cells,
		"player_outpost_cells": player_outpost_cells,
		"own_outpost_cells": own_outpost_cells,
	}


static func score_expansion_cell(
		candidate: Vector2i,
		capital_cell: Vector2i,
		own_city_records: Array,
		kingdoms: Array[Dictionary],
		current_kingdom_id: int,
		player_cell: Vector2i,
		player_city_cells: Array[Vector2i],
		world_seed: int,
		world_generation_version: int,
		neutral_location_cells: Array[Vector2i],
		player_outpost_cells: Array[Vector2i] = [],
		own_outpost_cells: Array[Vector2i] = []
) -> float:
	var context := build_expansion_scoring_context(
		own_city_records,
		kingdoms,
		current_kingdom_id,
		player_city_cells,
		player_outpost_cells,
		own_outpost_cells
	)
	return score_expansion_cell_with_context(
		candidate,
		capital_cell,
		context,
		player_cell,
		world_seed,
		world_generation_version,
		neutral_location_cells
	)


static func score_expansion_cell_with_context(
		candidate: Vector2i,
		capital_cell: Vector2i,
		context: Dictionary,
		player_cell: Vector2i,
		world_seed: int,
		world_generation_version: int,
		neutral_location_cells: Array[Vector2i]
) -> float:
	if not World.is_inside_world(candidate):
		return -999999.0
	var terrain := World.terrain_at(candidate, world_seed, world_generation_version)
	if terrain == "water" or terrain == "void":
		return -999999.0
	var terrain_score := 0.0
	match terrain:
		"farmland":
			terrain_score = 24.0
		"plain":
			terrain_score = 15.0
		"forest":
			terrain_score = 12.0
		"hills":
			terrain_score = 10.0
		"marsh":
			terrain_score = 2.0
	var capital_distance := World.hex_distance(candidate, capital_cell)
	var score := terrain_score + 18.0 - absf(float(capital_distance) - 5.5) * 3.5
	var favorable_neighbors := 0
	for offset in World.neighbors():
		var neighbor_terrain := World.terrain_at(candidate + offset, world_seed, world_generation_version)
		if neighbor_terrain == "farmland":
			favorable_neighbors += 2
		elif neighbor_terrain in ["plain", "forest", "hills"]:
			favorable_neighbors += 1
	score += float(favorable_neighbors) * 1.2
	var own_city_cells: Array[Vector2i] = context.get("own_city_cells", [])
	for own_cell in own_city_cells:
		if own_cell == capital_cell:
			continue
		var own_distance := World.hex_distance(candidate, own_cell)
		if own_distance < SettlementCatalog.CITY_MIN_CITY_DISTANCE:
			return -999999.0
		score += minf(4.0, float(own_distance) * 0.25)
	var other_outpost_cells: Array[Vector2i] = context.get("other_outpost_cells", [])
	for other_outpost_cell in other_outpost_cells:
		if World.hex_distance(candidate, other_outpost_cell) < SettlementCatalog.CITY_MIN_OUTPOST_DISTANCE:
			return -999999.0
	var other_city_cells: Array[Vector2i] = context.get("other_city_cells", [])
	for other_cell in other_city_cells:
		var enemy_distance := World.hex_distance(candidate, other_cell)
		if enemy_distance < 3:
			return -999999.0
		if enemy_distance < 7:
			score -= float(7 - enemy_distance) * 3.0
	var player_city_cells: Array[Vector2i] = context.get("player_city_cells", [])
	for player_city in player_city_cells:
		var player_distance := World.hex_distance(candidate, player_city)
		if player_distance < 3:
			return -999999.0
		if player_distance < 7:
			score -= float(7 - player_distance) * 3.0
	var player_outpost_cells: Array[Vector2i] = context.get("player_outpost_cells", [])
	for player_outpost in player_outpost_cells:
		if World.hex_distance(candidate, player_outpost) < SettlementCatalog.CITY_MIN_OUTPOST_DISTANCE:
			return -999999.0
	var own_outpost_cells: Array[Vector2i] = context.get("own_outpost_cells", [])
	for own_outpost in own_outpost_cells:
		if World.hex_distance(candidate, own_outpost) < SettlementCatalog.CITY_MIN_OUTPOST_DISTANCE:
			return -999999.0
	var player_army_distance := World.hex_distance(candidate, player_cell)
	if player_army_distance < 3:
		score -= 18.0
	elif player_army_distance < 7:
		score -= float(7 - player_army_distance) * 1.5
	var nearest_neutral := 999999
	for neutral_cell in neutral_location_cells:
		nearest_neutral = mini(nearest_neutral, World.hex_distance(candidate, neutral_cell))
	if nearest_neutral <= 3:
		score += 7.0
	elif nearest_neutral <= 6:
		score += 3.0
	var tie_break := float(posmod(candidate.x * 31 + candidate.y * 17 + world_seed, 97)) * 0.001
	return score + tie_break

static func _nearest_distance_to_cells(cell: Vector2i, cells: Array[Vector2i]) -> int:
	if cells.is_empty():
		return 999999
	var nearest := 999999
	for other_cell in cells:
		nearest = mini(nearest, World.hex_distance(cell, other_cell))
	return nearest
