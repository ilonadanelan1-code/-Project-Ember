extends Node

const AudioCatalog = preload("res://scripts/audio_catalog.gd")

var _failures: int = 0
var _passes: int = 0


func _ready() -> void:
	for script_path in ["res://tests/music_streaming_smoke_test.gd", "res://tests/peaceful_music_playlist_smoke_test.gd"]:
		_expect(load(script_path) is Script, "updated regression test parses: %s" % script_path)
	await get_tree().process_frame
	await get_tree().create_timer(0.20).timeout
	var startup_state: Dictionary = AudioManager.get_music_debug_state()
	var startup_count := _count_music_in_flight(startup_state)
	_expect(startup_count <= 1, "startup requests only the active menu track")
	_expect(str(startup_state.get("playlist_state", "")) == "menu", "menu playlist remains active at startup")
	_expect(AudioManager.get_music_loaded_track_count() < AudioCatalog.MUSIC_TRACKS.size(), "startup does not load the complete music catalog")

	AudioManager.set_music_battle_active(true)
	await get_tree().process_frame
	var battle_state: Dictionary = AudioManager.get_music_debug_state()
	_expect(str(battle_state.get("target_track", "")) == "battlefield", "battle state selects the battlefield track")
	_expect(_count_music_in_flight(battle_state) <= 2, "battle state requests only its selected track")
	var battlefield_started := false
	for _frame in range(180):
		await get_tree().process_frame
		battle_state = AudioManager.get_music_debug_state()
		if str(battle_state.get("active_player_track", "")) == "battlefield":
			battlefield_started = true
			break
	_expect(battlefield_started, "battlefield stream starts after its on-demand load")

	_expect(bool(AudioManager.call("play_music_jingle", "victory_theme")), "victory jingle is accepted before its stream is loaded")
	await get_tree().process_frame
	var jingle_state: Dictionary = AudioManager.get_music_debug_state()
	_expect(_count_music_in_flight(jingle_state) <= 3, "jingle request loads only the jingle in addition to active tracks")

	var jingle_started := false
	for _frame in range(180):
		await get_tree().process_frame
		jingle_state = AudioManager.get_music_debug_state()
		if str(jingle_state.get("jingle_active", "")) == "victory_theme":
			jingle_started = true
			break
	_expect(jingle_started, "victory jingle starts after its on-demand stream load")
	AudioManager.call("_shutdown_audio")
	_expect(AudioManager.get_music_loaded_track_count() == 0, "shutdown releases cached music streams")
	_expect(AudioManager.get_pool_size() == 0, "shutdown releases SFX player pool references")
	await get_tree().process_frame
	await get_tree().create_timer(0.15).timeout

	print("MUSIC LAZY LOADING: %d PASS, %d FAIL" % [_passes, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _count_music_in_flight(debug_state: Dictionary) -> int:
	return int(debug_state.get("loaded_tracks", 0)) + int(debug_state.get("loading_tracks", 0))


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passes += 1
		print("PASS: ", label)
	else:
		_failures += 1
		push_error("FAIL: " + label)
