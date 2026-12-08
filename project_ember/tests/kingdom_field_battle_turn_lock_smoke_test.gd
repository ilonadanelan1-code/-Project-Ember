extends SceneTree

const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	var kingdoms := KingdomAIScript.create_initial_kingdoms(470046)
	var attacker: Dictionary = kingdoms[0].duplicate(true)
	var defender: Dictionary = kingdoms[1].duplicate(true)

	_check(not KingdomAIScript._has_resolved_field_battle_this_turn(attacker, 12), "legacy kingdom without a field-battle marker is not locked")
	_check(not KingdomAIScript._has_resolved_field_battle_this_turn(defender, 12), "legacy defender without a field-battle marker is not locked")

	KingdomAIScript._mark_field_battle_for_turn(attacker, defender, 12)
	_check(int(attacker.get("last_field_battle_turn", -1)) == 12, "attacker receives the current-turn battle marker")
	_check(int(defender.get("last_field_battle_turn", -1)) == 12, "defender receives the same current-turn battle marker")
	_check(KingdomAIScript._has_resolved_field_battle_this_turn(attacker, 12), "attacker cannot start a second field battle in the same turn")
	_check(KingdomAIScript._has_resolved_field_battle_this_turn(defender, 12), "defender cannot counter-resolve the same field battle in the same turn")
	_check(not KingdomAIScript._has_resolved_field_battle_this_turn(attacker, 13), "attacker becomes eligible for a new battle on the next turn")
	_check(not KingdomAIScript._has_resolved_field_battle_this_turn(defender, 13), "defender becomes eligible for a new battle on the next turn")

	var normalized_attacker := KingdomAIScript.normalize_kingdom(
		{"last_field_battle_turn": 21}, kingdoms[0]
	)
	_check(int(normalized_attacker.get("last_field_battle_turn", -1)) == 21, "save normalization preserves a valid battle-turn marker")
	var normalized_legacy := KingdomAIScript.normalize_kingdom({}, kingdoms[0])
	_check(int(normalized_legacy.get("last_field_battle_turn", -1)) == -1, "legacy saves receive an unlocked default")
	var normalized_invalid := KingdomAIScript.normalize_kingdom(
		{"last_field_battle_turn": "invalid"}, kingdoms[0]
	)
	_check(int(normalized_invalid.get("last_field_battle_turn", -1)) == -1, "invalid battle-turn marker is discarded safely")

	var audio_manager := root.get_node_or_null("AudioManager")
	if audio_manager != null:
		audio_manager.call("_shutdown_audio")
	if _failures > 0:
		printerr("Kingdom field battle turn-lock tests failed: %d / %d" % [_failures, _checks])
		quit(1)
	else:
		print("All kingdom field battle turn-lock smoke tests passed: %d checks." % _checks)
		quit(0)
