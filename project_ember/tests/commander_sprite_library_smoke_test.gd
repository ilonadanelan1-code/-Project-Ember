extends SceneTree

const CommanderLibrary = preload("res://scripts/commander_sprite_library.gd")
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

	var commander_art_available := CommanderLibrary.has_assets(0) and CommanderLibrary.has_assets(1)
	if not commander_art_available:
		# The public source checkout deliberately excludes art derived from the
		# owner-provided Tiny Swords pack. Missing files must never be replaced
		# with procedural geometry or fake SpriteFrames.
		for team in range(2):
			_check(CommanderLibrary.get_frames(team) == null, "source-only team %d does not manufacture replacement commander frames" % team)
			var commander = BattleUnitScript.new()
			commander.team = team
			commander.role = BattleUnitScript.UnitRole.COMMANDER
			root.add_child(commander)
			await process_frame
			_check(commander.get_node_or_null("VisualRoot/CombatSprite") == null, "source-only team %d keeps the commander visual mesh-free without licensed art" % team)
			_check(commander.get_node_or_null("VisualRoot") != null, "source-only team %d preserves the battle visual-root contract" % team)
			commander.queue_free()
			await process_frame
	else:
		var expected_frames := {
			"idle": 8,
			"run": 6,
			"strike": 4,
			"super_attack": 8,
			"guard": 6,
			"magic_cast": 8,
		}
		var expected_fps := {
			"idle": 8.0,
			"run": 8.0,
			"strike": 12.0,
			"super_attack": 12.0,
			"guard": 8.0,
			"magic_cast": 10.0,
		}

		for team in range(2):
			_check(CommanderLibrary.has_assets(team), "team %d has all six commander animation strips" % team)
			var frames: SpriteFrames = CommanderLibrary.get_frames(team)
			_check(is_instance_valid(frames), "team %d commander SpriteFrames build successfully" % team)
			if not is_instance_valid(frames):
				continue
			for animation_name in expected_frames.keys():
				var animation := StringName(animation_name)
				_check(frames.has_animation(animation), "team %d has %s" % [team, animation_name])
				if not frames.has_animation(animation):
					continue
				_check(frames.get_frame_count(animation) == int(expected_frames[animation_name]), "%s frame count is correct" % animation_name)
				_check(is_equal_approx(frames.get_animation_speed(animation), float(expected_fps[animation_name])), "%s playback speed is correct" % animation_name)
				_check(frames.get_frame_texture(animation, 0) != null, "%s first frame texture is valid" % animation_name)
				_check(frames.get_animation_loop(animation) == (animation_name in ["idle", "run", "guard"]), "%s loop setting is correct" % animation_name)
			_check(frames == CommanderLibrary.get_frames(team), "team %d SpriteFrames are cached" % team)

		# Instantiate both live commander teams using the same BattleUnit runtime
		# path as combat_test.gd. This catches accidental loader-only integration.
		for team in range(2):
			var commander = BattleUnitScript.new()
			commander.team = team
			commander.role = BattleUnitScript.UnitRole.COMMANDER
			root.add_child(commander)
			await process_frame
			var sprite := commander.get_node_or_null("VisualRoot/CombatSprite") as AnimatedSprite3D
			_check(is_instance_valid(sprite), "team %d commander creates an AnimatedSprite3D" % team)
			if is_instance_valid(sprite):
				_check(sprite.sprite_frames.has_animation(&"strike"), "team %d commander uses the new strike animation" % team)
				_check(sprite.sprite_frames.has_animation(&"super_attack"), "team %d commander has super attack animation" % team)
				_check(sprite.flip_h == (team == 1), "team %d commander initially faces the opposing side" % team)
				commander.play_attack_animation(false)
				_check(sprite.animation == &"strike", "team %d normal attack selects strike" % team)
				commander._attack_animation_elapsed = -1.0
				commander._rally_animation_timer = 0.0
				commander._update_combat_sprite_animation(0.016, true)
				_check(sprite.animation == &"run", "team %d moving commander selects run" % team)
				commander._update_combat_sprite_animation(0.016, false)
				_check(sprite.animation == &"idle", "team %d stationary commander returns to idle" % team)
				_check(commander.play_commander_ability_animation("hero_rally"), "team %d accepts Battle Cry animation" % team)
				_check(sprite.animation == &"magic_cast", "team %d Battle Cry plays magic cast" % team)
				_check(commander.play_commander_ability_animation("hero_heal"), "team %d accepts Army Heal animation" % team)
				_check(sprite.animation == &"magic_cast", "team %d Army Heal plays magic cast" % team)
				_check(commander.play_commander_ability_animation("hero_breakthrough"), "team %d accepts Breakthrough animation" % team)
				_check(sprite.animation == &"super_attack", "team %d Breakthrough plays super attack" % team)
				_check(commander.play_commander_ability_animation("hero_fear"), "team %d accepts Fear animation" % team)
				_check(sprite.animation == &"super_attack", "team %d Fear plays super attack" % team)
				commander._attack_animation_elapsed = -1.0
				commander.order_hold()
				commander._update_combat_sprite_animation(0.016, false)
				_check(sprite.animation == &"guard", "team %d hold order selects guard stance" % team)
			commander.queue_free()
			await process_frame

	if _failures > 0:
		printerr("Commander sprite integration tests failed: %d" % _failures)
		quit(1)
	else:
		print("All commander sprite integration tests passed.")
		quit(0)
