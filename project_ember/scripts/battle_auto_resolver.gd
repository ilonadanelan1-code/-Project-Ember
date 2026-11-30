extends RefCounted
class_name BattleAutoResolver

## Deterministic automatic resolution built from the read-only strategic battle forecast.
## This does not replace manual tactical combat and does not mutate source records.

const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")
const BattleBalanceCatalogScript = preload("res://scripts/battle_balance_catalog.gd")
const MIN_SURVIVOR_HEALTH_RATIO := 0.12


static func resolve(
		player_units: Array,
		enemy_units: Array,
		player_hero: Dictionary,
		enemy_hero: Dictionary,
		player_hero_stats: Dictionary,
		enemy_hero_stats: Dictionary,
		estimate: Dictionary,
		apply_loss_calibration: bool = false
) -> Dictionary:
	if not bool(estimate.get("valid", false)):
		return {"valid": false, "message": "Для автобоя нужен действительный прогноз сражения."}
	for required_key in ["battle_duration", "player_remaining_ratio", "enemy_remaining_ratio", "player_dps", "enemy_dps"]:
		if not estimate.has(required_key):
			return {"valid": false, "message": "Прогноз не содержит данных для автоматического разрешения."}
	if player_units.is_empty() or enemy_units.is_empty():
		return {"valid": false, "message": "Для автобоя нужны две полевые армии."}

	var duration := maxf(0.01, float(estimate.get("battle_duration", 0.01)))
	var player_ratio := clampf(float(estimate.get("player_remaining_ratio", 0.0)), 0.0, 1.0)
	var enemy_ratio := clampf(float(estimate.get("enemy_remaining_ratio", 0.0)), 0.0, 1.0)
	

	var enemy_total_health := maxf(0.0, float(estimate.get("enemy_total_health", 0.0)))
	var player_total_health := maxf(0.0, float(estimate.get("player_total_health", 0.0)))
	var enemy_effective_health := maxf(enemy_total_health, float(estimate.get("enemy_effective_total_health", enemy_total_health)))
	var player_effective_health := maxf(player_total_health, float(estimate.get("player_effective_total_health", player_total_health)))
	var player_damage := minf(enemy_effective_health, maxf(0.0, float(estimate.get("player_dps", 0.0)) * duration))
	var enemy_damage := minf(player_effective_health, maxf(0.0, float(estimate.get("enemy_dps", 0.0)) * duration))

	var player_loss_multiplier := _get_matchup_loss_multiplier(player_units, enemy_units) if apply_loss_calibration else 1.0
	var enemy_loss_multiplier := _get_matchup_loss_multiplier(enemy_units, player_units) if apply_loss_calibration else 1.0
	var player_survivor_limit := _get_calibrated_survivor_limit(player_units, player_ratio, player_loss_multiplier) if apply_loss_calibration else -1
	var enemy_survivor_limit := _get_calibrated_survivor_limit(enemy_units, enemy_ratio, enemy_loss_multiplier) if apply_loss_calibration else -1
	var resolved_player_units := _build_survivors(
		player_units,
		player_ratio,
		enemy_units.size() - _count_survivors(enemy_units, enemy_ratio),
		player_damage,
		player_survivor_limit
	)
	var resolved_enemy_units := _build_survivors(
		enemy_units,
		enemy_ratio,
		player_units.size() - _count_survivors(player_units, player_ratio),
		enemy_damage,
		enemy_survivor_limit
	)
	var player_commander_health := _get_commander_health(player_hero, player_hero_stats, player_ratio, bool(estimate.get("player_hero_included", false)))
	var enemy_commander_health := _get_commander_health(enemy_hero, enemy_hero_stats, enemy_ratio, bool(estimate.get("enemy_hero_included", false)))
	var mutual_destruction: bool
	var player_won: bool
	if apply_loss_calibration:
		# Commanders are full combatants in the current tactical scene. A
		# commander who survives after both field rosters are eliminated must
		# still win the calibrated production auto-battle.
		var player_force_survives := not resolved_player_units.is_empty() or player_commander_health > 0.0
		var enemy_force_survives := not resolved_enemy_units.is_empty() or enemy_commander_health > 0.0
		mutual_destruction = not player_force_survives and not enemy_force_survives
		player_won = player_force_survives and (
			not enemy_force_survives or player_ratio > enemy_ratio
		)
	else:
		# Preserve v0.43's uncalibrated resolver output exactly for legacy
		# parity checks and feature-off compatibility.
		mutual_destruction = resolved_player_units.is_empty() and resolved_enemy_units.is_empty()
		player_won = player_ratio > enemy_ratio and not mutual_destruction
	var player_losses := maxi(0, player_units.size() - resolved_player_units.size())
	var enemy_losses := maxi(0, enemy_units.size() - resolved_enemy_units.size())

	var stats := {
		"duration": duration,
		"player_losses": player_losses,
		"enemy_losses": enemy_losses,
		"player_kills": enemy_losses,
		"enemy_kills": player_losses,
		"player_damage": player_damage,
		"enemy_damage": enemy_damage,
		"player_flank_attacks": 0,
		"enemy_flank_attacks": 0,
		"terrain_rules_version": 1,
		"auto_resolved": true,
		"mutual_destruction": mutual_destruction,
		"resolution_model": "battle_estimator_v2_expected_hero_abilities",
		"abilities_enabled": bool(estimate.get("abilities_enabled", false)),
		"player_ability_profile": estimate.get("player_ability_profile", {}).duplicate(true),
		"enemy_ability_profile": estimate.get("enemy_ability_profile", {}).duplicate(true),
		"player_expected_healing": float(estimate.get("player_ability_profile", {}).get("expected_healing", 0.0)),
		"enemy_expected_healing": float(estimate.get("enemy_ability_profile", {}).get("expected_healing", 0.0)),
	}
	if apply_loss_calibration:
		stats["loss_calibration_applied"] = true
		stats["loss_multiplier"] = BattleBalanceCatalogScript.AUTO_BATTLE_LOSS_MULTIPLIER
		stats["player_loss_multiplier"] = player_loss_multiplier
		stats["enemy_loss_multiplier"] = enemy_loss_multiplier
	return {
		"valid": true,
		"victory": player_won,
		"player_survivors": resolved_player_units,
		"enemy_survivors": resolved_enemy_units,
		"player_commander_health": player_commander_health,
		"enemy_commander_health": enemy_commander_health,
		"stats": stats,
	}



static func _get_matchup_loss_multiplier(
		source_units: Array,
		opposing_units: Array,
		base_multiplier: float = -1.0
) -> float:
	## A spear-heavy force that counters a cavalry-heavy opponent removes enemy
	## damage sources earlier than the static-DPS forecast can represent. Apply a
	## small composition-weighted relief only to that counter matchup.
	var base := BattleBalanceCatalogScript.AUTO_BATTLE_LOSS_MULTIPLIER if base_multiplier < 0.0 else maxf(0.0, base_multiplier)
	var source_count := 0
	var anti_cavalry_weight := 0.0
	for value in source_units:
		if not value is Dictionary:
			continue
		source_count += 1
		if str(value.get("role", "")) != UnitCatalogScript.ROLE_SPEAR:
			continue
		var spear_data := UnitCatalogScript.get_data(UnitCatalogScript.ROLE_SPEAR)
		var anti_cavalry_bonus := maxf(0.0, float(spear_data.get("anti_cavalry_multiplier", 1.0)) - 1.0)
		anti_cavalry_weight += clampf(anti_cavalry_bonus / 0.65, 0.0, 1.0)
	var opposing_count := 0
	var cavalry_count := 0
	for value in opposing_units:
		if not value is Dictionary:
			continue
		opposing_count += 1
		if str(value.get("role", "")) == UnitCatalogScript.ROLE_CAVALRY:
			cavalry_count += 1
	if source_count <= 0 or opposing_count <= 0:
		return base
	var counter_share := clampf(
		(anti_cavalry_weight / float(source_count)) * (float(cavalry_count) / float(opposing_count)),
		0.0,
		1.0
	)
	return clampf(
		base - BattleBalanceCatalogScript.AUTO_BATTLE_COUNTER_LOSS_RELIEF * counter_share,
		0.0,
		base
	)


static func _get_calibrated_survivor_limit(
		source_units: Array,
		remaining_ratio: float,
		loss_multiplier: float
) -> int:
	var safe_ratio := clampf(remaining_ratio, 0.0, 1.0)
	var base_survivors := _count_survivors(source_units, safe_ratio)
	var base_losses := maxi(0, source_units.size() - base_survivors)
	var scaled_loss_value := (
		(1.0 - safe_ratio) * float(source_units.size()) * maxf(0.0, loss_multiplier)
	)
	var scaled_losses := roundi(scaled_loss_value)
	# _count_survivors() already removes units that fall below 12% health.
	# When survivors sit just above that hard cutoff, rounding the synthetic
	# casualty estimate upward can remove an additional whole troop despite
	# every unit remaining technically alive. Use the lower integer in this
	# narrow threshold band; ordinary battles keep nearest-integer rounding.
	if _has_near_threshold_survivor(source_units, safe_ratio):
		scaled_losses = floori(scaled_loss_value)
	var target_losses := clampi(maxi(base_losses, scaled_losses), 0, source_units.size())
	return source_units.size() - target_losses


static func _has_near_threshold_survivor(source_units: Array, remaining_ratio: float) -> bool:
	var safe_ratio := clampf(remaining_ratio, 0.0, 1.0)
	var near_threshold_upper := MIN_SURVIVOR_HEALTH_RATIO * 1.5
	for unit_value in source_units:
		if not unit_value is Dictionary:
			continue
		var unit: Dictionary = unit_value
		var data := UnitCatalogScript.get_data(str(unit.get("role", UnitCatalogScript.ROLE_MELEE)))
		if data.is_empty():
			continue
		var max_health := maxf(1.0, float(data.get("max_health", 1.0)))
		var current_health := clampf(float(unit.get("health", max_health)), 0.0, max_health)
		var projected_health_ratio := current_health * safe_ratio / max_health
		if projected_health_ratio >= MIN_SURVIVOR_HEALTH_RATIO \
				and projected_health_ratio < near_threshold_upper:
			return true
	return false


static func _get_weakest_survivor_index(survivors: Array[Dictionary]) -> int:
	if survivors.is_empty():
		return -1
	var weakest_index := 0
	var weakest_health_ratio := INF
	var weakest_experience := 2147483647
	for index in range(survivors.size()):
		var unit: Dictionary = survivors[index]
		var data := UnitCatalogScript.get_data(str(unit.get("role", UnitCatalogScript.ROLE_MELEE)))
		var maximum := maxf(1.0, float(data.get("max_health", 1.0)))
		var health_ratio := clampf(float(unit.get("health", maximum)) / maximum, 0.0, 1.0)
		var experience := clampi(int(unit.get("experience", 0)), 0, 999999)
		if health_ratio < weakest_health_ratio or (
			is_equal_approx(health_ratio, weakest_health_ratio) and experience < weakest_experience
		):
			weakest_index = index
			weakest_health_ratio = health_ratio
			weakest_experience = experience
	return weakest_index

static func _count_survivors(source_units: Array, remaining_ratio: float) -> int:
	var survivors := 0
	for unit_value in source_units:
		if not unit_value is Dictionary:
			continue
		var unit: Dictionary = unit_value
		var data := UnitCatalogScript.get_data(str(unit.get("role", UnitCatalogScript.ROLE_MELEE)))
		if data.is_empty():
			continue
		var max_health := maxf(1.0, float(data.get("max_health", 1.0)))
		var current_health := clampf(float(unit.get("health", max_health)), 0.0, max_health)
		if current_health * remaining_ratio >= max_health * MIN_SURVIVOR_HEALTH_RATIO:
			survivors += 1
	return survivors


static func _build_survivors(
		source_units: Array,
		remaining_ratio: float,
		enemy_losses: int,
		total_damage: float,
		survivor_limit: int = -1
) -> Array[Dictionary]:
	var survivors: Array[Dictionary] = []
	for unit_value in source_units:
		if not unit_value is Dictionary:
			continue
		var unit: Dictionary = unit_value.duplicate(true)
		var data := UnitCatalogScript.get_data(str(unit.get("role", UnitCatalogScript.ROLE_MELEE)))
		if data.is_empty():
			continue
		var max_health := maxf(1.0, float(data.get("max_health", 1.0)))
		var current_health := clampf(float(unit.get("health", max_health)), 0.0, max_health)
		var resolved_health := current_health * clampf(remaining_ratio, 0.0, 1.0)
		if resolved_health < max_health * MIN_SURVIVOR_HEALTH_RATIO:
			continue
		unit["health"] = snappedf(resolved_health, 0.01)
		survivors.append(unit)

	if survivor_limit >= 0:
		var safe_limit := clampi(survivor_limit, 0, survivors.size())
		while survivors.size() > safe_limit:
			var weakest_index := _get_weakest_survivor_index(survivors)
			if weakest_index < 0:
				break
			survivors.remove_at(weakest_index)

	if survivors.is_empty():
		return survivors

	var base_kills := floori(float(maxi(0, enemy_losses)) / float(survivors.size()))
	var extra_kills := maxi(0, enemy_losses) - base_kills * survivors.size()
	var damage_per_survivor := maxf(0.0, total_damage) / float(survivors.size())
	for index in range(survivors.size()):
		var unit: Dictionary = survivors[index]
		var previous_experience := clampi(int(unit.get("experience", 0)), 0, 999999)
		var kills_for_unit := base_kills + (1 if index < extra_kills else 0)
		var gained_experience := UnitCatalogScript.get_battle_experience(kills_for_unit, damage_per_survivor)
		unit["experience"] = mini(999999, previous_experience + gained_experience)
		unit["battle_xp_gained"] = gained_experience
		unit["previous_veterancy_rank"] = UnitCatalogScript.get_veterancy_rank(previous_experience)
		survivors[index] = unit
	return survivors


static func _get_commander_health(hero: Dictionary, hero_stats: Dictionary, remaining_ratio: float, included: bool) -> float:
	if not included or hero.is_empty() or hero_stats.is_empty():
		return -1.0
	var max_health := maxf(1.0, float(hero_stats.get("max_health", 210.0)))
	var current_health := clampf(float(hero.get("health", max_health)), 0.0, max_health)
	return snappedf(clampf(current_health * clampf(remaining_ratio, 0.0, 1.0), 0.0, max_health), 0.01)
