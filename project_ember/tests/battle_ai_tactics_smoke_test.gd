extends SceneTree

const BattleAITacticsScript = preload("res://scripts/battle_ai_tactics.gd")
const BattleUnitScript = preload("res://scripts/battle_unit.gd")
const CombatSpriteLibraryScript = preload("res://scripts/combat_sprite_library.gd")

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	var cavalry_score := BattleAITacticsScript.get_target_score(1, 3, 8.0, 1.0)
	var infantry_score := BattleAITacticsScript.get_target_score(1, 0, 8.0, 1.0)
	_check(cavalry_score > infantry_score, "archers prefer cavalry over an equally distant infantry target")

	var spear_cavalry_score := BattleAITacticsScript.get_target_score(2, 3, 8.0, 1.0)
	var spear_infantry_score := BattleAITacticsScript.get_target_score(2, 0, 8.0, 1.0)
	_check(spear_cavalry_score > spear_infantry_score, "spearmen strongly prioritize cavalry")

	var cavalry_archer_score := BattleAITacticsScript.get_target_score(3, 1, 8.0, 1.0)
	var cavalry_spear_score := BattleAITacticsScript.get_target_score(3, 2, 8.0, 1.0)
	_check(cavalry_archer_score > cavalry_spear_score, "cavalry prioritize ranged units")

	var wounded_target_score := BattleAITacticsScript.get_target_score(0, 0, 8.0, 0.2)
	var healthy_target_score := BattleAITacticsScript.get_target_score(0, 0, 8.0, 1.0)
	_check(wounded_target_score > healthy_target_score, "AI mildly prefers a wounded target of the same role")
	_check(BattleAITacticsScript.get_target_score(0, 0, 10.0, 1.0) < BattleAITacticsScript.get_target_score(0, 0, 5.0, 1.0), "AI still prefers a closer target when role preference is equal")


	# A critically wounded AI unit may disengage once, but must rejoin after
	# reaching its rear line and completing the short re-engagement delay.
	var player_unit := BattleUnitScript.new() as BattleUnit
	player_unit.team = 0
	player_unit.role = BattleUnitScript.UnitRole.MELEE
	player_unit.position = Vector3.ZERO
	root.add_child(player_unit)
	var enemy_unit := BattleUnitScript.new() as BattleUnit
	enemy_unit.team = 1
	enemy_unit.role = BattleUnitScript.UnitRole.MELEE
	enemy_unit.position = Vector3(8.0, 0.0, 0.0)
	root.add_child(enemy_unit)
	await process_frame
	var combat_art_available := CombatSpriteLibraryScript.has_assets()
	if combat_art_available:
		_check(
			is_instance_valid(player_unit.get("_combat_sprite"))
			and not is_instance_valid(player_unit.get("_action_mesh")),
			"playable test unit receives its pixel-art sprite without a fallback action mesh"
		)
	else:
		_check(
			not is_instance_valid(player_unit.get("_combat_sprite"))
			and not is_instance_valid(player_unit.get("_action_mesh")),
			"source-only test unit has no sprite or fallback action mesh"
		)
	player_unit.play_attack_animation()
	player_unit._physics_process(0.10)
	_check(
		float(player_unit.get("_attack_animation_elapsed")) > 0.0,
		"attack animation timer advances independently of visual asset availability"
	)
	for _frame in range(4):
		player_unit._physics_process(0.10)
	_check(
		float(player_unit.get("_attack_animation_elapsed")) < 0.0,
		"attack lock clears independently of visual assets so combat can continue"
	)
	enemy_unit.health = enemy_unit.max_health * 0.20
	enemy_unit._physics_process(1.0 / 60.0)
	_check(
		bool(enemy_unit.get("_has_used_auto_retreat"))
		and int(enemy_unit.get("_order_mode")) == int(BattleUnitScript.OrderMode.RETREAT),
		"critically wounded AI unit performs its one automatic retreat"
	)
	var retreat_destination: Vector3 = enemy_unit.get("_destination")
	enemy_unit.global_position = retreat_destination
	enemy_unit.call("_move_to_destination")
	_check(
		int(enemy_unit.get("_order_mode")) == int(BattleUnitScript.OrderMode.AUTO)
		and float(enemy_unit.get("_retreat_cooldown_timer")) > 0.0,
		"AI retreat returns to AUTO after reaching the rear line"
	)
	enemy_unit.set("_retreat_cooldown_timer", 0.0)
	enemy_unit._physics_process(1.0 / 60.0)
	_check(
		int(enemy_unit.get("_order_mode")) == int(BattleUnitScript.OrderMode.AUTO)
		and enemy_unit.call("_has_valid_target")
		and enemy_unit.velocity.length_squared() > 0.0,
		"AI re-engages instead of retreating repeatedly at critical health"
	)
	enemy_unit.free()
	player_unit.free()

	if _failures > 0:
		printerr("Battle AI tactics smoke tests failed: %d" % _failures)
		quit(1)
	else:
		print("All battle AI tactics smoke tests passed.")
		quit(0)
