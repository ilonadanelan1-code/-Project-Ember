extends Node

const LiveWorldScript = preload("res://scripts/live_world.gd")

var _failures: int = 0


func _ready() -> void:
	_check(LiveWorldScript._get_turns_since_saved_snapshot(10, 10) == 0, "save completion on the snapshot turn leaves zero unsaved turns")
	_check(LiveWorldScript._get_turns_since_saved_snapshot(11, 10) == 1, "one turn advanced during async disk IO remains in the autosave counter")
	_check(LiveWorldScript._get_turns_since_saved_snapshot(19, 10) == 9, "nine turns advanced during async disk IO are not discarded")
	_check(LiveWorldScript._get_turns_since_saved_snapshot(20, 10) == 10, "the autosave threshold is preserved when reached during async disk IO")
	_check(LiveWorldScript._get_turns_since_saved_snapshot(26, 10) == 10, "post-snapshot progress is capped at one full autosave interval")
	_check(LiveWorldScript._get_turns_since_saved_snapshot(9, 10) == 0, "a restored lower campaign turn cannot create a negative autosave counter")
	_check(LiveWorldScript._get_turns_since_saved_snapshot(20, -1) == 0, "an absent snapshot marker safely falls back to zero")
	if _failures > 0:
		printerr("Live World autosave cadence tests failed: %d" % _failures)
		get_tree().quit(1)
	else:
		print("All Live World autosave cadence smoke tests passed.")
		get_tree().quit(0)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)
