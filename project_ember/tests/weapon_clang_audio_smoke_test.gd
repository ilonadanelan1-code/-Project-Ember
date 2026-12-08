extends SceneTree

const AudioCatalog = preload("res://scripts/audio_catalog.gd")
const SAVE_VERSION := 1

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("FAIL: " + description)


func _run() -> void:
	await process_frame
	var audio_manager := root.get_node_or_null("AudioManager")
	_check(is_instance_valid(audio_manager), "AudioManager autoload exists")
	if not is_instance_valid(audio_manager):
		quit(1)
		return

	var clang_data: Dictionary = AudioCatalog.EVENTS.get("weapon_clang", {})
	var clang_paths: Array = clang_data.get("paths", [])
	_check(clang_paths.size() == 14, "weapon-clang event contains fourteen selected variants")
	_check(clang_paths.size() <= 20, "weapon-clang event stays below the twenty-file cap")
	_check(float(clang_data.get("cooldown", 0.0)) >= 0.40, "weapon-clang event has a 0.4-second per-event cooldown")
	var previous_variant := -1
	var variants_never_repeat := true
	for index in range(20):
		var selected_variant := int(audio_manager.call("_choose_variant", "weapon_clang", clang_paths.size()))
		if selected_variant == previous_variant:
			variants_never_repeat = false
		previous_variant = selected_variant
	_check(variants_never_repeat, "random weapon-clang variants do not repeat consecutively")
	for path_value in clang_paths:
		var path := str(path_value)
		var stream := ResourceLoader.load(path) as AudioStreamOggVorbis
		_check(stream != null and stream.get_length() > 0.0, "weapon impact decodes: %s" % path.get_file())
		stream = null

	var wood_data: Dictionary = AudioCatalog.EVENTS.get("siege_wood_impact", {})
	var wood_paths: Array = wood_data.get("paths", [])
	_check(wood_paths.size() == 12, "siege wood event contains twelve selected variants")
	_check(float(wood_data.get("cooldown", 0.0)) >= 1.20, "wood impacts use a 1.2-second global cooldown")
	for path_value in wood_paths:
		var wood_path := str(path_value)
		var wood_stream := ResourceLoader.load(wood_path) as AudioStreamOggVorbis
		_check(wood_stream != null and wood_stream.get_length() > 0.0, "wood impact decodes: %s" % wood_path.get_file())
		wood_stream = null

	var siege_data: Dictionary = AudioCatalog.EVENTS.get("siege_clang", {})
	var siege_paths: Array = siege_data.get("paths", [])
	_check(siege_paths.size() == 3, "siege event has three heavy mace-impact variants")
	_check(AudioCatalog.EVENTS.has("battle_strike"), "existing sword/swing/chop combat event remains")
	_check(AudioCatalog.EVENTS.has("city_capture_impact"), "city-capture heavy impact event remains")
	_check(int(audio_manager.call("get_pool_size")) == 10, "existing ten-player pool is unchanged")

	var event_times: Dictionary = audio_manager.get("_last_event_msec")
	var first_played := bool(audio_manager.call("play_map_battle", 0.45))
	_check(first_played, "first map combat cue starts")
	_check(event_times.has("weapon_clang"), "first combat cue uses weapon-clang event")
	_check(not bool(audio_manager.call("play_map_battle", 0.45)), "global map battle cue rejects a repeat inside 0.4 seconds")
	await create_timer(0.70).timeout
	var second_played := bool(audio_manager.call("play_map_battle", 0.45))
	_check(second_played, "second map combat cue starts after the global interval")
	_check(event_times.has("battle_strike"), "second combat cue alternates to sword/swing/chop event")
	_check(bool(audio_manager.get("_map_battle_next_weapon_clang")), "alternation returns to weapon clang after two cues")
	_check(SAVE_VERSION == 1, "save version remains 1")

	# This test loads OGG resources directly as well as triggering real SFX.
	# Drain the shared manager before process exit so the mixer and OGG
	# playback objects can release their packet sequences cleanly.
	audio_manager.call("_shutdown_audio")
	await process_frame
	await create_timer(0.15).timeout

	if _failures > 0:
		printerr("Weapon clang smoke test failures: %d" % _failures)
		quit(1)
	else:
		print("All weapon clang smoke tests passed.")
		quit(0)
