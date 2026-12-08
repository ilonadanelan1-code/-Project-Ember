extends Node

const AudioCatalog = preload("res://scripts/audio_catalog.gd")

var _passes: int = 0
var _failures: int = 0


func _ready() -> void:
	await get_tree().process_frame
	var audio_manager := get_node_or_null("/root/AudioManager")
	_expect(is_instance_valid(audio_manager), "AudioManager autoload exists")
	if not is_instance_valid(audio_manager):
		get_tree().quit(1)
		return

	var music_streams: Dictionary = audio_manager.get("_music_streams")
	var defeat_data: Dictionary = AudioCatalog.MUSIC_TRACKS.get("defeat_theme", {})
	var defeat_path := str(defeat_data.get("path", ""))
	var defeat_stream := ResourceLoader.load(defeat_path) as AudioStreamOggVorbis
	_expect(is_instance_valid(defeat_stream), "cached replacement jingle resource loads")
	if not is_instance_valid(defeat_stream):
		get_tree().quit(1)
		return
	music_streams["defeat_theme"] = defeat_stream

	var first_accepted: bool = bool(audio_manager.call("play_music_jingle", "victory_theme"))
	_expect(first_accepted, "first jingle is accepted and begins threaded loading")
	_expect(str(audio_manager.get("_music_jingle_pending_id")) == "victory_theme", "first jingle is tracked as pending")

	var replacement_accepted: bool = bool(audio_manager.call("play_music_jingle", "defeat_theme"))
	_expect(replacement_accepted, "already-loaded replacement jingle is accepted")
	_expect(str(audio_manager.get("_music_jingle_pending_id")).is_empty(), "immediate replacement clears stale pending jingle")
	_expect(str(audio_manager.get("_music_jingle_active_id")) == "defeat_theme", "replacement jingle becomes active immediately")
	var jingle_player := audio_manager.get("_music_jingle_player") as AudioStreamPlayer
	_expect(is_instance_valid(jingle_player) and jingle_player.playing, "replacement jingle player starts")

	var first_load_completed := false
	for _frame in range(180):
		await get_tree().process_frame
		var requested: Dictionary = audio_manager.get("_music_load_requested")
		if not requested.has("victory_theme"):
			first_load_completed = true
			break
	_expect(first_load_completed, "older threaded jingle request completes")
	_expect(str(audio_manager.get("_music_jingle_active_id")) == "defeat_theme", "older completed request does not override replacement")
	_expect(str(audio_manager.get("_music_jingle_pending_id")).is_empty(), "no stale jingle remains pending after load completion")

	audio_manager.call("_shutdown_audio")
	await get_tree().process_frame
	await get_tree().create_timer(0.15).timeout
	_expect(not jingle_player.playing and jingle_player.stream == null, "jingle player is released during teardown")

	print("MUSIC JINGLE PENDING PRIORITY: %d PASS, %d FAIL" % [_passes, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passes += 1
		print("PASS: ", label)
	else:
		_failures += 1
		push_error("FAIL: " + label)
