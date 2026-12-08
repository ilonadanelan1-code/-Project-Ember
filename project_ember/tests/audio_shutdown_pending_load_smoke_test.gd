extends Node

var _failures: int = 0


func _ready() -> void:
	var audio_manager := get_node_or_null("/root/AudioManager")
	_expect(is_instance_valid(audio_manager), "AudioManager autoload exists")
	if not is_instance_valid(audio_manager):
		get_tree().quit(1)
		return

	# Start a second distinct music request so shutdown has a deterministic
	# pending path to consume, in addition to the menu track requested at boot.
	audio_manager.call("_request_music_stream", "menu_kings_feast")
	var requested: Dictionary = audio_manager.get("_music_load_requested")
	var pending_paths: Array[String] = []
	for path_value in requested.values():
		var path := str(path_value)
		if not pending_paths.has(path):
			pending_paths.append(path)
	_expect(not pending_paths.is_empty(), "startup leaves at least one tracked threaded music request")

	audio_manager.call("_shutdown_audio")
	_expect((audio_manager.get("_music_load_requested") as Dictionary).is_empty(), "shutdown clears tracked music requests")
	_expect((audio_manager.get("_music_streams") as Dictionary).is_empty(), "shutdown releases completed music streams")
	for player_value in audio_manager.get("_music_players"):
		var player := player_value as AudioStreamPlayer
		_expect(is_instance_valid(player) and not player.playing and player.stream == null, "shutdown stops and detaches each music player")

	print("AUDIO_SHUTDOWN_PENDING_LOAD: PASS, %d FAIL" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: %s" % label)
	else:
		_failures += 1
		push_error("FAIL: %s" % label)
