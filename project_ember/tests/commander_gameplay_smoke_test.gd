extends Node

const CombatScene = preload("res://scenes/combat_test.tscn")
const BattleUnitScript = preload("res://scripts/battle_unit.gd")
const CommanderStatsScript = preload("res://scripts/commander_stats.gd")
const Catalog = preload("res://scripts/hero_ability_catalog.gd")

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		push_error("TEST FAILED: " + label)


func _run() -> void:
	var original_abilities := bool(GameSettings.hero_abilities_enabled)
	var original_project_gate := bool(ProjectSettings.get_setting(Catalog.FEATURE_SETTING, false))
	GameSettings.set_hero_abilities_enabled(false)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, false)
	var campaign: Node = get_tree().root.get_node("CampaignState")
	campaign.call("new_campaign", false, 20261130)

	var combat := CombatScene.instantiate()
	get_tree().root.add_child(combat)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().process_frame

	var player_commander := combat.call("_get_commander", 0) as BattleUnit
	var enemy_commander := combat.call("_get_commander", 1) as BattleUnit
	_check(is_instance_valid(player_commander), "production tactical scene spawns the player commander")
	_check(is_instance_valid(enemy_commander), "production tactical scene spawns the enemy commander")
	if is_instance_valid(player_commander) and is_instance_valid(enemy_commander):
		_check(player_commander.role == BattleUnitScript.UnitRole.COMMANDER and enemy_commander.role == BattleUnitScript.UnitRole.COMMANDER, "both commanders use the production COMMANDER unit role")
		_check(player_commander.health > 0.0 and enemy_commander.health > 0.0, "both commanders enter the battle alive")
		_check(player_commander.max_health > 200.0 and enemy_commander.max_health > 200.0, "commanders receive dedicated hero health rather than infantry health")
		_check(player_commander.get_node_or_null("SelectionRing") != null and player_commander.get_node_or_null("HealthFill") != null, "commander owns the normal selection and health UI nodes")

		var player_hero: Dictionary = campaign.get("player_hero")
		var equipment_modifiers: Dictionary = campaign.call("get_hero_equipment_modifiers", player_hero)
		var expected_stats := CommanderStatsScript.calculate(player_hero, equipment_modifiers)
		_check(is_equal_approx(player_commander.max_health, float(expected_stats.get("max_health", -1.0))), "tactical commander health matches campaign hero statistics")
		_check(is_equal_approx(player_commander.attack_damage, float(expected_stats.get("attack_damage", -1.0))), "tactical commander attack matches campaign hero statistics")

		player_commander.set_selected(true)
		_check(bool(player_commander.get_node("SelectionRing").visible), "player commander can be selected and highlights normally")
		player_commander.set_targeted(true)
		_check(bool(player_commander.get_node("SelectionRing").visible), "commander supports focused-target highlighting")
		player_commander.set_targeted(false)
		player_commander.order_move(Vector3(-2.0, 0.0, 2.0))
		_check(int(player_commander.get("_order_mode")) == int(BattleUnitScript.OrderMode.MOVE), "commander accepts movement orders")
		player_commander.order_hold()
		_check(int(player_commander.get("_order_mode")) == int(BattleUnitScript.OrderMode.HOLD), "commander accepts Hold orders")
		var enemy_target: BattleUnit
		for node in get_tree().get_nodes_in_group("battle_units"):
			if node is BattleUnit and node.team == 1 and node.role != BattleUnitScript.UnitRole.COMMANDER and node.health > 0.0:
				enemy_target = node as BattleUnit
				break
		_check(is_instance_valid(enemy_target), "enemy field army provides a commander attack target")
		if is_instance_valid(enemy_target):
			player_commander.order_attack(enemy_target)
			_check(int(player_commander.get("_order_mode")) == int(BattleUnitScript.OrderMode.ATTACK) and player_commander.get("_target") == enemy_target, "commander accepts a direct attack order against an enemy unit")
		player_commander.order_stop()

		var before_health := enemy_commander.health
		var before_damage := player_commander.damage_dealt
		enemy_commander.take_damage(28.0, player_commander)
		_check(enemy_commander.health < before_health, "commander receives mitigated combat damage")
		_check(player_commander.damage_dealt > before_damage, "commander damage contributes to battle statistics")
		_check(is_equal_approx(float(combat.call("_get_commander_health", 1)), enemy_commander.health), "battle result path reads the living enemy commander's actual health")
		var player_survivors: Array = combat.call("_collect_survivors", 0)
		var has_commander_record := false
		for survivor in player_survivors:
			if str(survivor.get("role", "")) == "commander":
				has_commander_record = true
		_check(not has_commander_record, "commanders remain separate from ordinary army survivor records")

	# Exercise the exact production death pipeline on an isolated commander so
	# the test does not end the live scene before its result checks finish.
	var doomed := BattleUnitScript.new() as BattleUnit
	doomed.team = 1
	doomed.role = BattleUnitScript.UnitRole.COMMANDER
	get_tree().root.add_child(doomed)
	await get_tree().process_frame
	var lethal_damage := doomed.health + doomed.armor + 10.0
	doomed.take_damage(lethal_damage, player_commander if is_instance_valid(player_commander) else null)
	_check(doomed.health <= 0.0, "commander can be defeated by ordinary battle damage")
	_check(bool(doomed.get("_is_corpse")), "defeated commander enters the existing corpse/death presentation")
	_check(not doomed.is_in_group("battle_units"), "defeated commander is removed from the live battle roster")

	if is_instance_valid(combat):
		combat.queue_free()
	if is_instance_valid(doomed):
		doomed.queue_free()
	await get_tree().process_frame
	GameSettings.set_hero_abilities_enabled(original_abilities)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, original_project_gate)
	if _failures == 0:
		print("All %d commander gameplay checks passed." % _checks)
	else:
		push_error("Commander gameplay smoke test failed: %d/%d" % [_failures, _checks])
	get_tree().quit(1 if _failures > 0 else 0)
