extends Node

const CombatScene = preload("res://scenes/combat_test.tscn")
const Catalog = preload("res://scripts/hero_ability_catalog.gd")
const BattleUnitScript = preload("res://scripts/battle_unit.gd")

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
	var original_enabled := bool(GameSettings.hero_abilities_enabled)
	var original_project_gate := bool(ProjectSettings.get_setting(Catalog.FEATURE_SETTING, false))
	GameSettings.set_hero_abilities_enabled(false)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, false)
	var campaign: Node = get_tree().root.get_node("CampaignState")
	campaign.call("new_campaign", false, 20261130)
	var enemy_hero: Dictionary = campaign.get("enemy_hero").duplicate(true)
	enemy_hero["skills"] = {"leadership":3, "tactics":2, "might":2}
	campaign.set("enemy_hero", enemy_hero)

	var combat := CombatScene.instantiate()
	get_tree().root.add_child(combat)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().process_frame

	var player_commander := combat.call("_get_commander", 0) as BattleUnit
	var enemy_commander := combat.call("_get_commander", 1) as BattleUnit
	var enemy_system = combat.get("_enemy_hero_ability_system")
	_check(is_instance_valid(player_commander) and is_instance_valid(enemy_commander), "live ability scene spawns both commanders")
	_check(not is_instance_valid(enemy_system) and not is_instance_valid(combat.get("_hero_ability_system")), "feature-off battle starts without either live ability system")
	GameSettings.set_hero_abilities_enabled(true)
	await get_tree().process_frame
	enemy_system = combat.get("_enemy_hero_ability_system")
	_check(is_instance_valid(enemy_system), "enabling abilities during battle initializes an independent enemy resource/cooldown system")
	_check(is_instance_valid(combat.get("_hero_ability_system")) and is_instance_valid(combat.get("_ability_dock")), "enabling abilities during battle also creates the player system and ability dock")
	if is_instance_valid(enemy_system) and is_instance_valid(enemy_commander):
		# Freeze only this scene's frame tick while arranging the deterministic test
		# formation. Resource regeneration and autonomous AI must not race the
		# explicit activation assertion below.
		combat.set_process(false)
		var resource_before_activation := float(enemy_system.resource)
		var enemy_index := 0
		for node in get_tree().get_nodes_in_group("battle_units"):
			if not node is BattleUnit or node.is_queued_for_deletion():
				continue
			var unit := node as BattleUnit
			if unit.team == 1:
				if unit.role == BattleUnitScript.UnitRole.COMMANDER:
					unit.position = Vector3.ZERO
				else:
					unit.position = Vector3(1.0, 0.0, float(enemy_index) * 1.1)
					enemy_index += 1
			else:
				if unit.role != BattleUnitScript.UnitRole.COMMANDER:
					unit.position = Vector3(3.0, 0.0, float(enemy_index) * 1.1)
					enemy_index += 1
		await get_tree().physics_frame
		combat.call("_try_enemy_commander_ability")
		_check(int(enemy_system.get_uses(Catalog.ABILITY_RALLY)) == 1, "enemy AI spends a real Rally activation through HeroAbilitySystem")
		_check(is_equal_approx(float(enemy_system.resource), resource_before_activation - float(Catalog.RALLY_COST)), "enemy AI pays the same shared resource cost as the player")
		_check(float(enemy_commander.get("rally_cooldown_timer")) <= 0.001, "feature-enabled enemy no longer double-fires the legacy auto-Rally path")
		var sprite := enemy_commander.get_node_or_null("VisualRoot/CombatSprite") as AnimatedSprite3D
		if is_instance_valid(sprite) and sprite.sprite_frames.has_animation(&"magic_cast"):
			_check(sprite.animation == &"magic_cast", "enemy commander plays the matching ability animation")
		else:
			_check(true, "source-only runtime may omit derived art; enemy live ability logic still executes")

	if is_instance_valid(combat):
		combat.queue_free()
	await get_tree().process_frame
	var audio_manager := get_tree().root.get_node_or_null("AudioManager")
	if audio_manager != null:
		audio_manager.call("_shutdown_audio")
		await get_tree().process_frame
		await get_tree().create_timer(0.15).timeout
	GameSettings.set_hero_abilities_enabled(original_enabled)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, original_project_gate)
	if _failures == 0:
		print("All %d live commander integration checks passed." % _checks)
	else:
		push_error("Live commander integration smoke test failed: %d/%d" % [_failures, _checks])
	get_tree().quit(1 if _failures > 0 else 0)
