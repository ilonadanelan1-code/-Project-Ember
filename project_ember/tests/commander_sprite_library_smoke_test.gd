extends SceneTree

const CommanderLibrary = preload("res://scripts/commander_sprite_library.gd")
const CombatLibrary = preload("res://scripts/combat_sprite_library.gd")
const BattleUnitScript = preload("res://scripts/battle_unit.gd")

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
	_check(CommanderLibrary.get_ability_animation("hero_rally") == &"magic_cast", "Battle Cry maps to magic cast")
	_check(CommanderLibrary.get_ability_animation("hero_heal") == &"magic_cast", "Army Heal maps to magic cast")
	_check(CommanderLibrary.get_ability_animation("hero_breakthrough") == &"super_attack", "Breakthrough maps to super attack")
	_check(CommanderLibrary.get_ability_animation("hero_fear") == &"super_attack", "Fear maps to super attack")
	_check(CommanderLibrary.get_ability_animation("unknown").is_empty(), "unknown abilities do not select arbitrary animations")

	var dedicated_art_available := CommanderLibrary.has_assets(0) and CommanderLibrary.has_assets(1)
	var base_art_available := CombatLibrary.has_assets()
	for team in range(2):
		var expected_frames: SpriteFrames
		if dedicated_art_available:
			expected_frames = CommanderLibrary.get_frames(team)
			_check(is_instance_valid(expected_frames), "team %d dedicated commander SpriteFrames build" % team)
		else:
			_check(CommanderLibrary.get_frames(team) == null, "team %d correctly reports absent optional commander strips" % team)
			if base_art_available:
				expected_frames = CombatLibrary.get_frames(team, BattleUnitScript.UnitRole.MELEE)
				_check(is_instance_valid(expected_frames), "team %d has a same-faction warrior fallback" % team)
			else:
				expected_frames = null

		var commander = BattleUnitScript.new()
		commander.team = team
		commander.role = BattleUnitScript.UnitRole.COMMANDER
		root.add_child(commander)
		await process_frame
		var sprite := commander.get_node_or_null("VisualRoot/CombatSprite") as AnimatedSprite3D
		if is_instance_valid(expected_frames):
			_check(is_instance_valid(sprite), "team %d commander creates an AnimatedSprite3D" % team)
			if is_instance_valid(sprite):
				_check(sprite.sprite_frames == expected_frames, "team %d commander uses the expected faction art" % team)
				_check(sprite.flip_h == (team == 1), "team %d commander faces the opposing side" % team)
				_check(sprite.sprite_frames.has_animation(&"idle"), "team %d commander has idle animation" % team)
				_check(sprite.sprite_frames.has_animation(&"run"), "team %d commander has run animation" % team)
				_check(sprite.sprite_frames.has_animation(&"guard"), "team %d commander has guard animation" % team)
				commander.play_attack_animation(false)
				var expected_attack: StringName = &"strike" if dedicated_art_available else &"attack_a"
				_check(sprite.animation == expected_attack, "team %d commander attack animation starts" % team)
				commander._attack_animation_elapsed = -1.0
				commander._rally_animation_timer = 0.0
				commander._update_combat_sprite_animation(0.016, true)
				_check(sprite.animation == &"run", "team %d moving commander selects run" % team)
				commander._update_combat_sprite_animation(0.016, false)
				_check(sprite.animation == &"idle", "team %d stationary commander returns to idle" % team)
				_check(commander.play_commander_ability_animation("hero_rally"), "team %d accepts Battle Cry animation" % team)
				_check(sprite.animation == (&"magic_cast" if dedicated_art_available else &"guard"), "team %d Battle Cry selects an available authored animation" % team)
				_check(commander.play_commander_ability_animation("hero_heal"), "team %d accepts Army Heal animation" % team)
				_check(sprite.animation == (&"magic_cast" if dedicated_art_available else &"guard"), "team %d Army Heal selects an available authored animation" % team)
				_check(commander.play_commander_ability_animation("hero_breakthrough"), "team %d accepts Breakthrough animation" % team)
				_check(sprite.animation == (&"super_attack" if dedicated_art_available else &"attack_b"), "team %d Breakthrough selects an available authored animation" % team)
				_check(commander.play_commander_ability_animation("hero_fear"), "team %d accepts Fear animation" % team)
				_check(sprite.animation == (&"super_attack" if dedicated_art_available else &"attack_b"), "team %d Fear selects an available authored animation" % team)
				commander._attack_animation_elapsed = -1.0
				commander.order_hold()
				commander._update_combat_sprite_animation(0.016, false)
				_check(sprite.animation == &"guard", "team %d hold order selects guard stance" % team)
		else:
			_check(sprite == null, "source-only team %d stays mesh-free when all licensed combat art is absent" % team)
			_check(commander.get_node_or_null("VisualRoot") != null, "source-only team %d preserves the battle visual-root contract" % team)
		commander.queue_free()
		await process_frame

	if _failures > 0:
		printerr("Commander sprite integration tests failed: %d" % _failures)
		quit(1)
	else:
		print("All commander sprite integration tests passed.")
		quit(0)
