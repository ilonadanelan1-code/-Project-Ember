extends RefCounted
class_name HeroAbilitySystem

const Catalog = preload("res://scripts/hero_ability_catalog.gd")

var resource: float = Catalog.RESOURCE_INITIAL
var _hero_record: Dictionary = {}
var _has_hero: bool = false
var _cooldowns: Dictionary = {}
var _uses: Dictionary = {}


func begin_battle(hero_record: Dictionary) -> void:
	_hero_record = hero_record.duplicate(true)
	_has_hero = not _hero_record.is_empty()
	resource = Catalog.RESOURCE_INITIAL if _has_hero and Catalog.is_feature_enabled() else 0.0
	_cooldowns.clear()
	_uses.clear()


func has_hero() -> bool:
	return _has_hero


func get_unlocked_ids() -> Array[String]:
	if not _has_hero:
		return []
	return Catalog.get_unlocked_ids(_hero_record)


func is_unlocked(ability_id: String) -> bool:
	if not _has_hero:
		return false
	var skills_value: Variant = _hero_record.get("skills", {})
	var skills: Dictionary = skills_value if skills_value is Dictionary else {}
	return Catalog.is_unlocked(skills, ability_id)


func get_cooldown(ability_id: String) -> float:
	return maxf(0.0, float(_cooldowns.get(ability_id, 0.0)))


func get_uses(ability_id: String) -> int:
	return int(_uses.get(ability_id, 0))


func can_activate(ability_id: String, commander: BattleUnit, battle_units: Array) -> bool:
	if not Catalog.is_feature_enabled() or not _has_hero:
		return false
	if not is_instance_valid(commander) or commander.health <= 0.0:
		return false
	if commander.role != BattleUnit.UnitRole.COMMANDER:
		return false
	var data := Catalog.get_data(ability_id)
	if data.is_empty() or not is_unlocked(ability_id):
		return false
	if resource + 0.001 < float(data.get("cost", 0)):
		return false
	if get_cooldown(ability_id) > 0.0:
		return false
	var uses_limit := int(data.get("uses_per_battle", -1))
	if uses_limit >= 0 and get_uses(ability_id) >= uses_limit:
		return false
	return _has_eligible_target(ability_id, commander, battle_units)


func activate(ability_id: String, commander: BattleUnit, battle_units: Array) -> bool:
	if not can_activate(ability_id, commander, battle_units):
		return false
	var data := Catalog.get_data(ability_id)
	var affected := 0
	for node in battle_units:
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var unit := node as BattleUnit
		if unit.health <= 0.0:
			continue
		var is_ally := unit.team == commander.team
		match ability_id:
			Catalog.ABILITY_RALLY:
				if is_ally:
					unit.apply_hero_ability_effect(ability_id, float(data.get("duration", 0.0)), {
						"damage_multiplier": float(data.get("damage_multiplier", 1.0)),
						"attack_speed_multiplier": float(data.get("attack_speed_multiplier", 1.0)),
					})
					affected += 1
			Catalog.ABILITY_HEAL:
				if is_ally and unit.health < unit.max_health - 0.001:
					var previous_health := unit.health
					unit.health = minf(unit.max_health, unit.health + unit.max_health * float(data.get("health_percent", 0.0)))
					if unit.health > previous_health:
						unit._update_health_bar()
						affected += 1
			Catalog.ABILITY_BREAKTHROUGH:
				if is_ally and unit.role in [BattleUnit.UnitRole.MELEE, BattleUnit.UnitRole.RANGED, BattleUnit.UnitRole.SPEAR, BattleUnit.UnitRole.CAVALRY]:
					unit.apply_hero_ability_effect(ability_id, float(data.get("duration", 0.0)), {
						"damage_multiplier": float(data.get("damage_multiplier", 1.0)),
						"move_speed_multiplier": float(data.get("move_speed_multiplier", 1.0)),
					})
					affected += 1
			Catalog.ABILITY_FEAR:
				if not is_ally:
					unit.apply_hero_ability_effect(ability_id, float(data.get("duration", 0.0)), {
						"move_speed_multiplier": float(data.get("move_speed_multiplier", 1.0)),
						"attack_speed_multiplier": float(data.get("attack_speed_multiplier", 1.0)),
					})
					affected += 1
	if affected <= 0:
		return false
	resource = maxf(0.0, resource - float(data.get("cost", 0)))
	_cooldowns[ability_id] = float(data.get("cooldown", 0.0))
	_uses[ability_id] = get_uses(ability_id) + 1
	return true


func tick(delta: float, commander: BattleUnit) -> void:
	if not Catalog.is_feature_enabled() or delta <= 0.0:
		return
	if _has_hero and is_instance_valid(commander) and commander.health > 0.0:
		resource = minf(Catalog.RESOURCE_MAX, resource + Catalog.RESOURCE_REGEN_PER_SECOND * delta)
	for ability_id in _cooldowns.keys():
		_cooldowns[ability_id] = maxf(0.0, float(_cooldowns[ability_id]) - delta)


func _has_eligible_target(ability_id: String, commander: BattleUnit, battle_units: Array) -> bool:
	for node in battle_units:
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var unit := node as BattleUnit
		if unit.health <= 0.0:
			continue
		var is_ally := unit.team == commander.team
		match ability_id:
			Catalog.ABILITY_RALLY:
				if is_ally:
					return true
			Catalog.ABILITY_HEAL:
				if is_ally and unit.health < unit.max_health - 0.001:
					return true
			Catalog.ABILITY_BREAKTHROUGH:
				if is_ally and unit.role in [BattleUnit.UnitRole.MELEE, BattleUnit.UnitRole.RANGED, BattleUnit.UnitRole.SPEAR, BattleUnit.UnitRole.CAVALRY]:
					return true
			Catalog.ABILITY_FEAR:
				if not is_ally:
					return true
	return false
