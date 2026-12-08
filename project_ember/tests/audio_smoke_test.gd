extends SceneTree

const AudioCatalog = preload("res://scripts/audio_catalog.gd")
const CombatEffectsScript = preload("res://scripts/combat_effects.gd")
const FactionCatalog = preload("res://scripts/faction_catalog.gd")
const LiveWorldSimulator = preload("res://scripts/live_world_simulator.gd")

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
	_check(is_instance_valid(audio_manager), "AudioManager autoload is registered")
	if not is_instance_valid(audio_manager):
		quit(1)
		return
	_check(int(audio_manager.call("get_pool_size")) == 10, "fixed player pool has ten players")
	_check(int(audio_manager.call("get_loaded_stream_count")) >= 70, "pre-recorded variants load into memory")
	for bus_name in ["Master", "Music", "SFX", "UI", "Ambient", "Voices"]:
		_check(AudioServer.get_bus_index(bus_name) >= 0, "audio bus exists: %s" % bus_name)
	var checked_paths := 0
	var unique_paths: Dictionary = {}
	var missing_paths: Array[String] = []
	var invalid_audio_paths: Array[String] = []
	var empty_event_ids: Array[String] = []
	for event_id in AudioCatalog.EVENTS:
		var event_data: Dictionary = AudioCatalog.EVENTS[event_id]
		var event_paths: Variant = event_data.get("paths", [])
		if not event_paths is Array or event_paths.is_empty():
			empty_event_ids.append(str(event_id))
			continue
		for path_value in event_paths:
			var path := str(path_value)
			checked_paths += 1
			unique_paths[path] = true
			if not ResourceLoader.exists(path):
				missing_paths.append(path)
	for path_value in unique_paths.keys():
		var path := str(path_value)
		if ResourceLoader.load(path) as AudioStream == null:
			invalid_audio_paths.append(path)
	_check(missing_paths.is_empty(), "all %d catalogued SFX path references exist" % checked_paths)
	_check(empty_event_ids.is_empty(), "all %d SFX events define at least one variant" % AudioCatalog.EVENTS.size())
	_check(invalid_audio_paths.is_empty(), "all %d unique catalogued SFX resources load as AudioStream" % unique_paths.size())
	_check(int(audio_manager.call("get_loaded_stream_count")) == checked_paths, "AudioManager stores all %d catalogued event variants" % checked_paths)
	var normal_notification: Dictionary = AudioCatalog.EVENTS.get("notification_normal", {})
	var important_notification: Dictionary = AudioCatalog.EVENTS.get("notification_important", {})
	var critical_notification: Dictionary = AudioCatalog.EVENTS.get("notification_critical", {})
	_check(normal_notification.get("bus", "") == "SFX" and normal_notification.get("group", "") == "event", "normal notification follows event speed attenuation")
	_check(important_notification.get("bus", "") == "SFX" and important_notification.get("group", "") == "event", "important notification follows event speed attenuation")
	_check(critical_notification.get("bus", "") == "SFX" and critical_notification.get("group", "") == "event", "critical notification follows event speed attenuation")
	_check(not FactionCatalog.people_ids().has("orc"), "current faction catalog has no orc faction")
	for required_id in ["orc_grunt", "orc_growl", "orc_fight", "orc_dies", "orc_laugh"]:
		_check(AudioCatalog.EVENTS.has(required_id), "future orc sound remains catalogued: %s" % required_id)
	_check(int(LiveWorldSimulator.SAVE_VERSION) == 1, "campaign/save version remains 1")
	var combat_effects := CombatEffectsScript.new()
	root.add_child(combat_effects)
	await process_frame
	_check(combat_effects.get_audio_pool_size() == 10, "combat effects use central ten-player pool")
	_check(combat_effects.get_generated_sound_count() >= 70, "combat effects expose pre-recorded stream count")
	_check(combat_effects.get_sound_stream("melee") == null, "no generated PCM sound is used")
	combat_effects.play_sound("melee", Vector3.ZERO)
	combat_effects.play_sound("rally", Vector3.ZERO)
	combat_effects.queue_free()
	await process_frame
	audio_manager.call("_shutdown_audio")
	await process_frame
	# Give the audio mixer thread one short idle window to retire stopped OGG
	# playback objects before the headless test process exits.
	await create_timer(0.15).timeout
	if _failures > 0:
		printerr("Audio smoke test failures: %d" % _failures)
		quit(1)
	else:
		print("All audio smoke tests passed.")
		quit(0)
