extends Node

const AudioCatalog = preload("res://scripts/audio_catalog.gd")

var _failures: int = 0
var _passes: int = 0

func _ready() -> void:
	await get_tree().process_frame
	_check(AudioManager.get_pool_size() == 10, "SFX pool first-stage size preserved")
	_check(AudioManager.get_music_debug_state().get("player_count", 0) == 2, "Two persistent music stream players")
	_check(AudioCatalog.MUSIC_STATES.get("menu", "x") == "" and AudioCatalog.MUSIC_PLAYLISTS.get("menu", {}).get("tracks", []).size() == 2, "Menu uses a two-track peaceful playlist")
	_check(AudioCatalog.MUSIC_STATES.get("map_world", "x") == "" and AudioCatalog.MUSIC_PLAYLISTS.get("map_world", {}).get("tracks", []).size() == 4, "World map uses a four-track peaceful playlist")
	_check(AudioCatalog.MUSIC_STATES.get("war_nearby", "") == "war_march", "Nearby war maps to the march")
	_check(AudioCatalog.MUSIC_STATES.get("siege", "") == "battlefield", "Siege maps to battlefield track")
	_check(AudioCatalog.MUSIC_STATES.get("battle", "") == "battlefield", "Battle maps to battlefield track")
	for track_id in AudioCatalog.MUSIC_TRACKS.keys():
		var data: Dictionary = AudioCatalog.MUSIC_TRACKS[track_id]
		_check(ResourceLoader.exists(str(data.get("path", ""))), "Music resource exists: %s" % track_id)
	await get_tree().create_timer(0.4).timeout
	var startup_music_state: Dictionary = AudioManager.get_music_debug_state()
	var startup_music_in_flight := int(startup_music_state.get("loaded_tracks", 0)) + int(startup_music_state.get("loading_tracks", 0))
	_check(startup_music_in_flight <= 1, "Startup requests only the selected menu track instead of the full music catalog")
	_check(AudioManager.get_music_looping_track_count() == 0, "War tracks remain unloaded until a combat state requests them")
	AudioManager.set_music_state("map_world")
	AudioManager.notify_music_battle_event(false, true, true)
	_check(AudioManager.get_music_debug_state().get("resolved_state", "") == "war_nearby", "Battle event enters nearby-war state")
	_check(AudioManager.get_music_debug_state().get("target_track", "") == "war_march", "Nearby-war state selects march")
	_check(int(AudioManager.get_music_debug_state().get("war_hold_remaining_msec", 0)) >= 29500, "Nearby war is held for at least 30 seconds")
	await get_tree().create_timer(2.1).timeout
	var first_music_state: Dictionary = AudioManager.get_music_debug_state()
	_check(first_music_state.get("active_playing", false) and first_music_state.get("active_player_track", "") == "war_march", "March stream starts and plays")
	var march_position_before := float(first_music_state.get("active_position", 0.0))
	AudioManager.notify_music_battle_event(true, true, true)
	_check(AudioManager.get_music_debug_state().get("resolved_state", "") == "siege", "Siege state is selected")
	await get_tree().create_timer(2.1).timeout
	var siege_state: Dictionary = AudioManager.get_music_debug_state()
	_check(siege_state.get("active_player_track", "") == "battlefield", "Battlefield stream replaces the march")
	_check(AudioManager.get_music_looping_track_count() == 2, "Both looping war tracks are loaded on demand after war and siege states request them")
	_check(float(siege_state.get("music_lowpass_cutoff_hz", 18000.0)) < 18000.0, "Low-pass intensifies during siege")
	AudioManager.set_music_siege_active(false)
	await get_tree().create_timer(2.1).timeout
	var resumed_state: Dictionary = AudioManager.get_music_debug_state()
	_check(resumed_state.get("active_player_track", "") == "war_march", "March returns after siege while war remains nearby")
	_check(float(resumed_state.get("last_resume_position", 0.0)) > march_position_before, "March resumes from cached position")
	AudioManager.set_music_battle_active(true)
	_check(AudioManager.get_music_debug_state().get("resolved_state", "") == "battle", "Tactical battle state overrides nearby war")
	AudioManager.set_music_battle_active(false)
	AudioManager.set_music_siege_active(true)
	_check(AudioManager.get_music_debug_state().get("resolved_state", "") == "siege", "Siege state can be selected again")
	await get_tree().create_timer(2.1).timeout
	var battlefield_position_before := float(AudioManager.get_music_debug_state().get("active_position", 0.0))
	AudioManager.set_music_battle_active(true)
	await get_tree().process_frame
	_check(is_equal_approx(float(AudioManager.get_music_debug_state().get("music_intensity_target", 0.0)), 0.95), "Siege intensity remains high while tactical battle is active")
	await get_tree().create_timer(0.35).timeout
	var battlefield_position_after := float(AudioManager.get_music_debug_state().get("active_position", 0.0))
	_check(battlefield_position_after > battlefield_position_before, "Battle-to-siege state reuses the same battlefield track")
	AudioManager.set_music_battle_active(false)
	AudioManager.set_music_siege_active(false)
	AudioManager.clear_music_combat_context()
	_check(AudioManager.get_music_debug_state().get("resolved_state", "") == "map_world", "Combat context clears back to world map")
	AudioManager.notify_music_battle_event(false, true, false)
	_check(int(AudioManager.get_music_debug_state().get("war_hold_remaining_msec", 0)) == 0, "Battle events outside player area do not start nearby-war music")
	AudioManager.set_live_world_speed(4.0)
	_check(AudioManager.get_music_debug_state().get("player_count", 0) == 2, "Music player count stays fixed at x4")
	var old_background_setting := GameSettings.disable_music_on_background
	GameSettings.set_disable_music_on_background(not old_background_setting)
	var settings_config := ConfigFile.new()
	var settings_loaded := settings_config.load("user://settings.cfg") == OK
	_check(settings_loaded and bool(settings_config.get_value("audio", "disable_music_on_background", old_background_setting)) == (not old_background_setting), "Music background preference is persisted")
	GameSettings.set_disable_music_on_background(old_background_setting)
	print("MUSIC STREAMING: %d PASS, %d FAIL" % [_passes, _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _check(condition: bool, label: String) -> void:
	if condition:
		_passes += 1
		print("PASS: ", label)
	else:
		_failures += 1
		push_error("FAIL: " + label)
