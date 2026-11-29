extends RefCounted
class_name HeroAbilityBattlePolicy

## Shared expected-use and live tactical activation policy.
const Catalog = preload("res://scripts/hero_ability_catalog.gd")

const PRIORITY: Array[String] = [
	Catalog.ABILITY_RALLY,
	Catalog.ABILITY_FEAR,
	Catalog.ABILITY_BREAKTHROUGH,
	Catalog.ABILITY_HEAL,
]

# Single source of activation thresholds for both sides and both battle models.
const RALLY_TRIGGER_FRACTION: float = 0.08
const FEAR_TRIGGER_FRACTION: float = 0.12
const BREAKTHROUGH_TRIGGER_FRACTION: float = 0.18
const HEAL_TRIGGER_FRACTION: float = 0.42
const MIN_RALLY_ALLIES: int = 3
const MIN_FEAR_ENEMIES: int = 3
const MIN_BREAKTHROUGH_UNITS: int = 2
const MIN_HEAL_TARGETS: int = 2
const MIN_HEAL_TOTAL_HEALTH_RATIO: float = 0.04
const HEAL_SEARCH_STEP_SECONDS: float = 0.25
const MAX_EXPECTED_ACTIVATIONS: int = 32


static func build_expected_profile(
		own_combatants: Array,
		enemy_combatants: Array,
		hero_record: Dictionary,
		hero_included: bool,
		incoming_base_dps: float,
		expected_duration: float,
		abilities_enabled: bool
) -> Dictionary:
	var duration := maxf(0.0, expected_duration)
	var neutral := _neutral_profile(duration, abilities_enabled)
	if not abilities_enabled or not hero_included or hero_record.is_empty() or duration <= 0.0:
		return neutral
	var skills_value: Variant = hero_record.get("skills", {})
	var skills: Dictionary = skills_value if skills_value is Dictionary else {}
	var own_live := _get_live_count(own_combatants)
	var enemy_live := _get_live_count(enemy_combatants)
	var breakthrough_live := _get_breakthrough_count(own_combatants)
	if own_live <= 0:
		return neutral

	var desired_at: Dictionary = {
		Catalog.ABILITY_RALLY: duration * RALLY_TRIGGER_FRACTION,
		Catalog.ABILITY_FEAR: duration * FEAR_TRIGGER_FRACTION,
		Catalog.ABILITY_BREAKTHROUGH: duration * BREAKTHROUGH_TRIGGER_FRACTION,
		Catalog.ABILITY_HEAL: duration * HEAL_TRIGGER_FRACTION,
	}
	var cooldown_until: Dictionary = {}
	var uses: Dictionary = {}
	var events: Array[Dictionary] = []
	var resource := Catalog.RESOURCE_INITIAL
	var current_time := 0.0
	var expected_healing := 0.0
	var heal_target_count := 0

	for _activation_index in range(MAX_EXPECTED_ACTIVATIONS):
		var selected_id := ""
		var selected_time := INF
		var pending_heal_time := INF
		var pending_heal_cost := 0.0
		var heal_data := Catalog.get_data(Catalog.ABILITY_HEAL)
		var heal_limit := int(heal_data.get("uses_per_battle", -1))
		if Catalog.is_unlocked(skills, Catalog.ABILITY_HEAL) 				and (heal_limit < 0 or int(uses.get(Catalog.ABILITY_HEAL, 0)) < heal_limit):
			var heal_desired_time := _find_heal_activation_time(
				own_combatants,
				incoming_base_dps,
				_get_total_max_health(own_combatants),
				maxf(
					float(desired_at.get(Catalog.ABILITY_HEAL, duration)),
					float(cooldown_until.get(Catalog.ABILITY_HEAL, 0.0))
				),
				duration
			)
			if is_finite(heal_desired_time):
				pending_heal_cost = float(heal_data.get("cost", 0.0))
				var heal_affordability_time := current_time + maxf(
					0.0,
					pending_heal_cost - resource
				) / maxf(0.001, Catalog.RESOURCE_REGEN_PER_SECOND)
				pending_heal_time = maxf(heal_desired_time, heal_affordability_time)
		for ability_id in PRIORITY:
			var data := Catalog.get_data(ability_id)
			if data.is_empty() or not Catalog.is_unlocked(skills, ability_id):
				continue
			var use_count := int(uses.get(ability_id, 0))
			var use_limit := int(data.get("uses_per_battle", -1))
			if use_limit >= 0 and use_count >= use_limit:
				continue
			if not _has_static_targets(ability_id, own_live, enemy_live, breakthrough_live):
				continue
			var desired_time := float(desired_at.get(ability_id, duration))
			if ability_id == Catalog.ABILITY_HEAL:
				desired_time = _find_heal_activation_time(
					own_combatants,
					incoming_base_dps,
					_get_total_max_health(own_combatants),
					maxf(desired_time, float(cooldown_until.get(ability_id, 0.0))),
					duration
				)
			if not is_finite(desired_time):
				continue
			var reserve_heal_resource := (
				ability_id != Catalog.ABILITY_HEAL
				and int(uses.get(Catalog.ABILITY_HEAL, 0)) == 0
				and is_finite(pending_heal_time)
			)
			var required_resource := float(data.get("cost", 0))
			if reserve_heal_resource:
				required_resource += pending_heal_cost
			var affordability_time := current_time + maxf(
				0.0,
				required_resource - resource
			) / maxf(0.001, Catalog.RESOURCE_REGEN_PER_SECOND)
			var candidate_time := maxf(
				desired_time,
				maxf(float(cooldown_until.get(ability_id, 0.0)), affordability_time)
			)
			if candidate_time >= duration or candidate_time >= selected_time:
				continue
			selected_id = ability_id
			selected_time = candidate_time

		if selected_id.is_empty() or not is_finite(selected_time):
			break
		resource = minf(
			Catalog.RESOURCE_MAX,
			resource + maxf(0.0, selected_time - current_time) * Catalog.RESOURCE_REGEN_PER_SECOND
		)
		current_time = selected_time
		var selected_data := Catalog.get_data(selected_id)
		var cost := float(selected_data.get("cost", 0))
		if resource + 0.001 < cost:
			break
		resource = maxf(0.0, resource - cost)

		var effect_duration := maxf(0.0, float(selected_data.get("duration", 0.0)))
		var expected_heal := 0.0
		var expected_heal_targets := 0
		if selected_id == Catalog.ABILITY_HEAL:
			var heal_value := _get_expected_heal(own_combatants, incoming_base_dps, current_time)
			expected_heal = float(heal_value.get("amount", 0.0))
			expected_heal_targets = int(heal_value.get("targets", 0))
			expected_healing += expected_heal
			heal_target_count = maxi(heal_target_count, expected_heal_targets)
		events.append({
			"ability_id": selected_id,
			"start": current_time,
			"duration": minf(effect_duration, maxf(0.0, duration - current_time)),
			"cost": int(cost),
			"expected_healing": snappedf(expected_heal, 0.01),
			"heal_targets": expected_heal_targets,
		})
		uses[selected_id] = int(uses.get(selected_id, 0)) + 1
		cooldown_until[selected_id] = current_time + float(selected_data.get("cooldown", 0.0))
		var limit := int(selected_data.get("uses_per_battle", -1))
		desired_at[selected_id] = INF if limit == 1 else current_time + maxf(
			float(selected_data.get("cooldown", 0.0)),
			0.25
		)

	# Resource continues regenerating after the last scheduled activation.
	resource = minf(
		Catalog.RESOURCE_MAX,
		resource + maxf(0.0, duration - current_time) * Catalog.RESOURCE_REGEN_PER_SECOND
	)
	var averaged := _integrate_effect_intervals(events, duration)
	var total_uses := 0
	var resource_spent := 0.0
	for ability_id in uses:
		total_uses += int(uses[ability_id])
	for event in events:
		resource_spent += float(event.get("cost", 0.0))
	return {
		"enabled": true,
		"outgoing_dps_multiplier": snappedf(float(averaged.get("outgoing", 1.0)), 0.0001),
		"incoming_dps_multiplier": snappedf(float(averaged.get("incoming", 1.0)), 0.0001),
		"movement_speed_multiplier": snappedf(float(averaged.get("movement", 1.0)), 0.0001),
		"enemy_movement_speed_multiplier": snappedf(float(averaged.get("enemy_movement", 1.0)), 0.0001),
		"expected_healing": snappedf(expected_healing, 0.01),
		"expected_heal_targets": heal_target_count,
		"resource_initial": Catalog.RESOURCE_INITIAL,
		"resource_remaining": snappedf(resource, 0.01),
		"resource_spent": snappedf(resource_spent, 0.01),
		"used_abilities": uses.duplicate(true),
		"activation_count": total_uses,
		"schedule": events.duplicate(true),
		"duration": snappedf(duration, 0.01),
	}


static func choose_tactical_ability(
		system: Variant,
		commander: BattleUnit,
		own_units: Array,
		enemy_units: Array,
		elapsed: float,
		expected_duration: float
) -> String:
	if not is_instance_valid(commander) or commander.health <= 0.0 or system == null:
		return ""
	var duration := maxf(1.0, expected_duration)
	var all_units: Array = []
	all_units.append_array(own_units)
	all_units.append_array(enemy_units)
	for ability_id in PRIORITY:
		if elapsed < duration * _get_trigger_fraction(ability_id):
			continue
		if not _has_live_targets(ability_id, own_units, enemy_units):
			continue
		if ability_id == Catalog.ABILITY_HEAL:
			var heal_value := _get_live_heal_potential(own_units)
			var own_health := _get_live_total_max_health(own_units)
			if int(heal_value.get("targets", 0)) < MIN_HEAL_TARGETS:
				continue
			if float(heal_value.get("amount", 0.0)) < own_health * MIN_HEAL_TOTAL_HEALTH_RATIO:
				continue
		if system.can_activate(ability_id, commander, all_units):
			return ability_id
	return ""


static func _neutral_profile(duration: float, feature_active: bool) -> Dictionary:
	return {
		"enabled": false,
		"outgoing_dps_multiplier": 1.0,
		"incoming_dps_multiplier": 1.0,
		"movement_speed_multiplier": 1.0,
		"enemy_movement_speed_multiplier": 1.0,
		"expected_healing": 0.0,
		"expected_heal_targets": 0,
		"resource_initial": Catalog.RESOURCE_INITIAL if feature_active else 0.0,
		"resource_remaining": Catalog.RESOURCE_INITIAL if feature_active else 0.0,
		"resource_spent": 0.0,
		"used_abilities": {},
		"activation_count": 0,
		"schedule": [],
		"duration": snappedf(duration, 0.01),
	}


static func _get_trigger_fraction(ability_id: String) -> float:
	match ability_id:
		Catalog.ABILITY_RALLY:
			return RALLY_TRIGGER_FRACTION
		Catalog.ABILITY_FEAR:
			return FEAR_TRIGGER_FRACTION
		Catalog.ABILITY_BREAKTHROUGH:
			return BREAKTHROUGH_TRIGGER_FRACTION
		Catalog.ABILITY_HEAL:
			return HEAL_TRIGGER_FRACTION
	return 1.0


static func _has_static_targets(ability_id: String, own_count: int, enemy_count: int, breakthrough_count: int) -> bool:
	match ability_id:
		Catalog.ABILITY_RALLY:
			return own_count >= MIN_RALLY_ALLIES
		Catalog.ABILITY_FEAR:
			return enemy_count >= MIN_FEAR_ENEMIES
		Catalog.ABILITY_BREAKTHROUGH:
			return breakthrough_count >= MIN_BREAKTHROUGH_UNITS
		Catalog.ABILITY_HEAL:
			return own_count >= MIN_HEAL_TARGETS
	return false


static func _get_live_count(combatants: Array) -> int:
	var count := 0
	for unit_value in combatants:
		if unit_value is Dictionary and float(unit_value.get("health", 0.0)) > 0.0:
			count += 1
	return count


static func _get_breakthrough_count(combatants: Array) -> int:
	var count := 0
	for unit_value in combatants:
		if not unit_value is Dictionary:
			continue
		var unit: Dictionary = unit_value
		if float(unit.get("health", 0.0)) > 0.0 and str(unit.get("role_id", "")) != "commander":
			count += 1
	return count


static func _get_total_max_health(combatants: Array) -> float:
	var total := 0.0
	for unit_value in combatants:
		if unit_value is Dictionary and float(unit_value.get("health", 0.0)) > 0.0:
			total += maxf(0.0, float(unit_value.get("max_health", 0.0)))
	return total


static func _find_heal_activation_time(
		own_combatants: Array,
		incoming_dps: float,
		total_max_health: float,
		start_time: float,
		duration: float
) -> float:
	if incoming_dps <= 0.001 or total_max_health <= 0.0:
		return INF
	var time := maxf(0.0, start_time)
	while time < duration:
		var heal_value := _get_expected_heal(own_combatants, incoming_dps, time)
		if int(heal_value.get("targets", 0)) >= MIN_HEAL_TARGETS \
				and float(heal_value.get("amount", 0.0)) >= total_max_health * MIN_HEAL_TOTAL_HEALTH_RATIO:
			return time
		time += HEAL_SEARCH_STEP_SECONDS
	return INF


static func _get_expected_heal(own_combatants: Array, incoming_dps: float, elapsed: float) -> Dictionary:
	var total_max_health := _get_total_max_health(own_combatants)
	if total_max_health <= 0.0:
		return {"amount": 0.0, "targets": 0}
	var damage_budget := maxf(0.0, incoming_dps) * maxf(0.0, elapsed)
	var total_heal := 0.0
	var targets := 0
	for unit_value in own_combatants:
		if not unit_value is Dictionary:
			continue
		var unit: Dictionary = unit_value
		var health := maxf(0.0, float(unit.get("health", 0.0)))
		var max_health := maxf(1.0, float(unit.get("max_health", health)))
		if health <= 0.0:
			continue
		var projected_health := maxf(0.0, health - damage_budget * max_health / total_max_health)
		var missing := maxf(0.0, max_health - projected_health)
		if missing > 0.01:
			targets += 1
			total_heal += minf(missing, max_health * Catalog.HEAL_HEALTH_PERCENT)
	return {"amount": total_heal, "targets": targets}


static func _integrate_effect_intervals(events: Array[Dictionary], duration: float) -> Dictionary:
	if duration <= 0.0:
		return {"outgoing": 1.0, "incoming": 1.0, "movement": 1.0, "enemy_movement": 1.0}
	var boundaries: Array[float] = [0.0, duration]
	for event in events:
		var start := clampf(float(event.get("start", 0.0)), 0.0, duration)
		var finish := clampf(start + float(event.get("duration", 0.0)), 0.0, duration)
		if finish > start:
			boundaries.append(start)
			boundaries.append(finish)
	boundaries.sort()
	var unique_boundaries: Array[float] = []
	for boundary in boundaries:
		if unique_boundaries.is_empty() or absf(boundary - unique_boundaries[-1]) > 0.0001:
			unique_boundaries.append(boundary)

	var outgoing_integral := 0.0
	var incoming_integral := 0.0
	var movement_integral := 0.0
	var enemy_movement_integral := 0.0
	for index in range(unique_boundaries.size() - 1):
		var left := float(unique_boundaries[index])
		var right := float(unique_boundaries[index + 1])
		var segment := maxf(0.0, right - left)
		var midpoint := (left + right) * 0.5
		var outgoing := 1.0
		var incoming := 1.0
		var movement := 1.0
		var enemy_movement := 1.0
		for event in events:
			var start := float(event.get("start", 0.0))
			var finish := start + float(event.get("duration", 0.0))
			if midpoint < start or midpoint >= finish:
				continue
			match str(event.get("ability_id", "")):
				Catalog.ABILITY_RALLY:
					outgoing *= Catalog.RALLY_DAMAGE_MULTIPLIER * Catalog.RALLY_ATTACK_SPEED_MULTIPLIER
				Catalog.ABILITY_BREAKTHROUGH:
					outgoing *= Catalog.BREAKTHROUGH_DAMAGE_MULTIPLIER
					movement *= Catalog.BREAKTHROUGH_MOVE_SPEED_MULTIPLIER
				Catalog.ABILITY_FEAR:
					incoming *= Catalog.FEAR_ATTACK_SPEED_MULTIPLIER
					enemy_movement *= Catalog.FEAR_MOVE_SPEED_MULTIPLIER
		outgoing_integral += segment * outgoing
		incoming_integral += segment * incoming
		movement_integral += segment * movement
		enemy_movement_integral += segment * enemy_movement
	return {
		"outgoing": outgoing_integral / duration,
		"incoming": incoming_integral / duration,
		"movement": movement_integral / duration,
		"enemy_movement": enemy_movement_integral / duration,
	}


static func _has_live_targets(ability_id: String, own_units: Array, enemy_units: Array) -> bool:
	match ability_id:
		Catalog.ABILITY_RALLY:
			return _count_live(own_units) >= MIN_RALLY_ALLIES
		Catalog.ABILITY_FEAR:
			return _count_live(enemy_units) >= MIN_FEAR_ENEMIES
		Catalog.ABILITY_BREAKTHROUGH:
			return _count_live_breakthrough_units(own_units) >= MIN_BREAKTHROUGH_UNITS
		Catalog.ABILITY_HEAL:
			return _count_live(own_units) >= MIN_HEAL_TARGETS
	return false


static func _count_live(units: Array) -> int:
	var count := 0
	for unit in units:
		if is_instance_valid(unit) and unit is BattleUnit and unit.health > 0.0:
			count += 1
	return count


static func _count_live_breakthrough_units(units: Array) -> int:
	var count := 0
	for unit in units:
		if not is_instance_valid(unit) or not unit is BattleUnit or unit.health <= 0.0:
			continue
		if unit.role != BattleUnit.UnitRole.COMMANDER:
			count += 1
	return count


static func _get_live_total_max_health(units: Array) -> float:
	var total := 0.0
	for unit in units:
		if is_instance_valid(unit) and unit is BattleUnit and unit.health > 0.0:
			total += unit.max_health
	return total


static func _get_live_heal_potential(units: Array) -> Dictionary:
	var amount := 0.0
	var targets := 0
	for unit in units:
		if not is_instance_valid(unit) or not unit is BattleUnit or unit.health <= 0.0:
			continue
		var missing := maxf(0.0, unit.max_health - unit.health)
		if missing > 0.01:
			targets += 1
			amount += minf(missing, unit.max_health * Catalog.HEAL_HEALTH_PERCENT)
	return {"amount": amount, "targets": targets}
