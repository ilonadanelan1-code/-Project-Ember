extends RefCounted
class_name BattleAutoResolver

## Deterministic automatic resolution built from the read-only strategic battle forecast.
## This does not replace manual tactical combat and does not mutate source records.

const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")
const MIN_SURVIVOR_HEALTH_RATIO := 0.12


static func resolve(
		player_units: Array,
		enemy_units: Array,
		player_hero: Dictionary,
		enemy_hero: Dictionary,
		player_hero_stats: Dictionary,
		enemy_hero_stats: Dictionary,
		estimate: Dictionary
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

	var resolved_player_units := _build_survivors(
		player_units,
		player_ratio,
		enemy_units.size() - _count_survivors(enemy_units, enemy_ratio),
		player_damage
	)
	var resolved_enemy_units := _build_survivors(
		enemy_units,
		enemy_ratio,
		player_units.size() - _count_survivors(player_units, player_ratio),
		enemy_damage
	)
	var mutual_destruction := resolved_player_units.is_empty() and resolved_enemy_units.is_empty()
	var player_won := player_ratio > enemy_ratio and not mutual_destruction
	var player_losses := maxi(0, player_units.size() - resolved_player_units.size())
	var enemy_losses := maxi(0, enemy_units.size() - resolved_enemy_units.size())
	var player_commander_health := _get_commander_health(player_hero, player_hero_stats, player_ratio, bool(estimate.get("player_hero_included", false)))
	var enemy_commander_health := _get_commander_health(enemy_hero, enemy_hero_stats, enemy_ratio, bool(estimate.get("enemy_hero_included", false)))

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
	return {
		"valid": true,
		"victory": player_won,
		"player_survivors": resolved_player_units,
		"enemy_survivors": resolved_enemy_units,
		"player_commander_health": player_commander_health,
		"enemy_commander_health": enemy_commander_health,
		"stats": stats,
	}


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
		total_damage: float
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
