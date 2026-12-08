extends Node

const SCRIPTS_TO_COMPILE := [
	"res://scripts/audio_catalog.gd",
	"res://scripts/audio_manager.gd",
	"res://scripts/game_settings.gd",
	"res://scripts/settings_panel.gd",
	"res://scripts/live_world.gd",
	"res://scripts/strategy_map.gd",
	"res://scripts/toast_manager.gd",
	"res://scripts/combat_effects.gd",
]

var _failures: int = 0


func _ready() -> void:
	for script_path in SCRIPTS_TO_COMPILE:
		var script_resource: Resource = load(script_path)
		_expect(script_resource is Script, "runtime script loads: %s" % script_path)
	var audio_manager := get_node_or_null("/root/AudioManager")
	_expect(is_instance_valid(audio_manager), "AudioManager autoload exists in full project runtime")
	if is_instance_valid(audio_manager):
		_expect(int(audio_manager.call("get_pool_size")) == 10, "fixed audio pool has ten players")
		_expect(not bool(audio_manager.call("play", "__missing_audio_event__")), "unknown audio event is safely ignored")
		var assigned_sfx_streams_before := 0
		for player_value in audio_manager.get("_players"):
			var player := player_value as AudioStreamPlayer
			if is_instance_valid(player) and player.stream != null:
				assigned_sfx_streams_before += 1
		_expect(not bool(audio_manager.call("play", "ui_click", 0.0)), "zero-volume SFX is safely skipped")
		var assigned_sfx_streams_after := 0
		for player_value in audio_manager.get("_players"):
			var player := player_value as AudioStreamPlayer
			if is_instance_valid(player) and player.stream != null:
				assigned_sfx_streams_after += 1
		_expect(assigned_sfx_streams_after == assigned_sfx_streams_before, "zero-volume SFX does not acquire or retain a player")
		_expect(has_node("/root/GameSettings"), "GameSettings autoload is available before gameplay")
		var music_bus_index := AudioServer.get_bus_index("Music")
		var initial_music_effect_count := AudioServer.get_bus_effect_count(music_bus_index) if music_bus_index >= 0 else -1
		var managed_filter: AudioEffectLowPassFilter = audio_manager.get("_music_filter") as AudioEffectLowPassFilter
		var manager_owns_filter := bool(audio_manager.get("_music_filter_owned"))
		_expect(music_bus_index >= 0 and initial_music_effect_count >= 0, "Music bus is available before audio shutdown")
		_expect(is_instance_valid(managed_filter), "AudioManager has a valid music low-pass filter")
		if is_instance_valid(managed_filter) and music_bus_index >= 0:
			var filter_is_attached := false
			for effect_index in range(AudioServer.get_bus_effect_count(music_bus_index)):
				if AudioServer.get_bus_effect(music_bus_index, effect_index) == managed_filter:
					filter_is_attached = true
					break
			_expect(filter_is_attached, "AudioManager filter is attached to the Music bus")
			audio_manager.call("_shutdown_audio")
			await get_tree().process_frame
			await get_tree().create_timer(0.15).timeout
			var expected_effect_count := initial_music_effect_count - 1 if manager_owns_filter else initial_music_effect_count
			_expect(AudioServer.get_bus_effect_count(music_bus_index) == expected_effect_count, "AudioManager releases only the music filter it owns")
		else:
			audio_manager.call("_shutdown_audio")
	print("AUDIO_RUNTIME_BOOTSTRAP_RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: %s" % label)
	else:
		_failures += 1
		push_error("FAIL: %s" % label)
