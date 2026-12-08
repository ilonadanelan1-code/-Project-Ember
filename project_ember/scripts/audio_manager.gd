extends Node

const AudioCatalog = preload("res://scripts/audio_catalog.gd")
const PLAYER_POOL_SIZE := 10
const MAX_SIMULTANEOUS_SOUNDS := 8
const PAUSE_DUCK := 0.24
const BACKGROUND_DUCK := 0.12
const MUSIC_CROSSFADE_SECONDS := 1.8
const MUSIC_RESUME_WINDOW_MSEC := 20000
const MUSIC_WAR_HOLD_MSEC := 30000
const MUSIC_INTENSITY_RISE_SECONDS := 1.6
const MUSIC_INTENSITY_DECAY_SECONDS := 5.0
const MUSIC_BACKGROUND_DUCK := 0.12
const MUSIC_X4_DUCK := 0.62
const MUSIC_LOAD_POLL_SECONDS := 0.10
const MUSIC_PLAYLIST_CROSSFADE_SECONDS := 1.8
const MUSIC_JINGLE_DUCK := 0.26
const MUSIC_JINGLE_DUCK_SECONDS := 0.32

var _players: Array[AudioStreamPlayer] = []
var _loaded_streams: Dictionary = {}
var _last_variant: Dictionary = {}
var _last_event_msec: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _live_world_speed: float = 1.0
var _application_backgrounded: bool = false
var _last_mix_paused: bool = false
var _last_mix_backgrounded: bool = false
var _last_mix_speed: float = -1.0
var _mix_check_accumulator: float = 0.0
var _last_map_battle_sound_msec: int = -10000
var _map_battle_next_weapon_clang: bool = true
var _last_crowd_sound_msec: int = -10000
var _last_footstep_msec: int = -10000

# Two persistent stream players are enough for a crossfade; they are never
# recreated during playback and remain separate from the SFX player pool.
var _music_players: Array[AudioStreamPlayer] = []
var _music_jingle_player: AudioStreamPlayer
var _music_jingle_active_id: String = ""
var _music_jingle_pending_id: String = ""
var _music_jingle_duck: float = 1.0
var _music_jingle_duck_target: float = 1.0
var _music_streams: Dictionary = {}
var _music_load_requested: Dictionary = {}
var _music_load_poll_accumulator: float = 0.0
var _music_bus_update_accumulator: float = 0.0
var _music_last_resume_position: float = 0.0
var _music_filter: AudioEffectLowPassFilter
var _music_filter_owned: bool = false
var _music_filter_previous_cutoff_hz: float = -1.0
var _music_base_state: String = "menu"
var _music_resolved_state: String = "menu"
var _music_target_track: String = ""
var _music_current_track: String = ""
var _music_pending_track: String = ""
var _music_active_player: AudioStreamPlayer
var _music_transition_active: bool = false
var _music_transition_from: AudioStreamPlayer
var _music_transition_to: AudioStreamPlayer
var _music_transition_elapsed: float = 0.0
var _music_transition_from_gain: float = 0.0
var _music_transition_to_start_gain: float = 0.0
var _music_transition_to_target_gain: float = 0.0
var _music_transition_from_track: String = ""
var _music_resume_cache: Dictionary = {}
var _music_war_nearby_until_msec: int = 0
var _music_siege_active: bool = false
var _music_battle_active: bool = false
var _music_large_war_nearby: bool = false
var _music_intensity: float = 0.0
var _music_intensity_target: float = 0.0
var _music_playlist_rng := RandomNumberGenerator.new()
var _music_playlist_active: bool = false
var _music_playlist_state: String = ""
var _music_playlist_current_track_id: String = ""
var _music_playlist_last_index_by_state: Dictionary = {}
var _music_playlist_last_track_by_state: Dictionary = {}
var _music_playlist_pending_track_id: String = ""
var _music_playlist_silence_remaining: float = 0.0
var _music_playlist_fade_out_pending: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_music_playlist_rng.randomize()
	_load_catalog_streams()
	_create_player_pool()
	_create_music_players()
	_ensure_music_filter()
	get_tree().node_added.connect(_on_tree_node_added)
	if GameSettings.settings_changed.is_connected(_on_settings_changed) == false:
		GameSettings.settings_changed.connect(_on_settings_changed)
	_apply_mix(true)
	set_music_state("menu")
	set_process(true)


func _exit_tree() -> void:
	_shutdown_audio()


func _shutdown_audio() -> void:
	set_process(false)
	_drain_pending_music_loads()
	var tree := get_tree()
	if is_instance_valid(tree) and tree.node_added.is_connected(_on_tree_node_added):
		tree.node_added.disconnect(_on_tree_node_added)
	if is_instance_valid(GameSettings) and GameSettings.settings_changed.is_connected(_on_settings_changed):
		GameSettings.settings_changed.disconnect(_on_settings_changed)
	for player in _players:
		_release_audio_player(player)
	for player in _music_players:
		_release_audio_player(player)
	_release_audio_player(_music_jingle_player)
	_release_music_filter()
	_players.clear()
	_music_players.clear()
	_loaded_streams.clear()
	_music_streams.clear()
	_music_load_requested.clear()
	_music_active_player = null
	_music_transition_from = null
	_music_transition_to = null
	_music_jingle_player = null
	_music_transition_active = false
	_music_playlist_active = false
	_music_pending_track = ""
	_music_playlist_pending_track_id = ""
	_music_jingle_pending_id = ""


func _drain_pending_music_loads() -> void:
	# ResourceLoader has no cancellation API for threaded requests. Consume each
	# outstanding path before dropping our tracking dictionary so its worker
	# cannot leave an orphaned RefCounted load task during shutdown.
	if _music_load_requested.is_empty():
		return
	var pending_paths: Dictionary = {}
	for path_value in _music_load_requested.values():
		var path := str(path_value)
		if not path.is_empty():
			pending_paths[path] = true
	for path_value in pending_paths.keys():
		var path := str(path_value)
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or status == ResourceLoader.THREAD_LOAD_LOADED:
			var completed_resource: Resource = ResourceLoader.load_threaded_get(path)
			completed_resource = null
	_music_load_requested.clear()


func _release_audio_player(player: AudioStreamPlayer) -> void:
	if not is_instance_valid(player):
		return
	player.stop()
	player.stream = null


func _release_music_filter() -> void:
	if not is_instance_valid(_music_filter):
		_music_filter = null
		_music_filter_owned = false
		_music_filter_previous_cutoff_hz = -1.0
		return
	var bus_index := AudioServer.get_bus_index("Music")
	if bus_index >= 0:
		if _music_filter_owned:
			for effect_index in range(AudioServer.get_bus_effect_count(bus_index) - 1, -1, -1):
				if AudioServer.get_bus_effect(bus_index, effect_index) == _music_filter:
					AudioServer.remove_bus_effect(bus_index, effect_index)
					break
		elif _music_filter_previous_cutoff_hz > 0.0:
			_music_filter.cutoff_hz = _music_filter_previous_cutoff_hz
	_music_filter = null
	_music_filter_owned = false
	_music_filter_previous_cutoff_hz = -1.0


func _create_player_pool() -> void:
	for index in range(PLAYER_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "AudioVoice_%02d" % index
		player.bus = "SFX"
		player.max_polyphony = 1
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_players.append(player)


func _load_catalog_streams() -> void:
	_loaded_streams.clear()
	var stream_cache_by_path: Dictionary = {}
	for event_value in AudioCatalog.EVENTS.keys():
		var event_data: Dictionary = AudioCatalog.EVENTS[event_value]
		var streams: Array[AudioStream] = []
		for path_value in event_data.get("paths", []):
			var path := str(path_value)
			var stream: AudioStream = null
			if stream_cache_by_path.has(path):
				stream = stream_cache_by_path[path] as AudioStream
			else:
				stream = ResourceLoader.load(path) as AudioStream
				stream_cache_by_path[path] = stream
				if stream == null:
					push_warning("AudioManager: не удалось загрузить звук: %s" % path)
			if stream == null:
				continue
			streams.append(stream)
		_loaded_streams[str(event_value)] = streams


func get_pool_size() -> int:
	return _players.size()


func get_loaded_stream_count() -> int:
	var total := 0
	for streams_value in _loaded_streams.values():
		if streams_value is Array:
			total += (streams_value as Array).size()
	return total


func set_live_world_speed(multiplier: float) -> void:
	_live_world_speed = clampf(multiplier, 1.0, 4.0)
	_apply_mix(true)


func play_ui(event_id: String = "ui_click", volume_scale: float = 1.0) -> bool:
	return play(event_id, volume_scale)


func play_notification(priority: String) -> bool:
	match priority:
		"critical":
			return play("notification_critical")
		"important":
			return play("notification_important")
		_:
			return play("notification_normal")


func play(event_id: String, volume_scale: float = 1.0) -> bool:
	if not _loaded_streams.has(event_id):
		return false
	var adjusted_volume := clampf(volume_scale, 0.0, 2.0)
	if adjusted_volume <= 0.001:
		return false
	if _application_backgrounded and not GameSettings.sound_on_background:
		return false
	var streams: Array = _loaded_streams[event_id]
	if streams.is_empty():
		return false
	var event_data := AudioCatalog.get_event(event_id)
	var now := Time.get_ticks_msec()
	var cooldown := maxf(0.0, float(event_data.get("cooldown", 0.08)))
	var group := str(event_data.get("group", "sfx"))
	var speed_sensitive := group in ["event", "battle", "footstep", "voice"]
	if speed_sensitive and _live_world_speed > 1.0:
		cooldown *= _live_world_speed
	if now - int(_last_event_msec.get(event_id, -10000)) < int(cooldown * 1000.0):
		return false
	# Reserve an idle voice before changing per-event variant state. A saturated
	# pool must reject the request without consuming a random variant choice.
	var player := _acquire_player()
	if not is_instance_valid(player):
		return false
	var stream_index := _choose_variant(event_id, streams.size())
	var stream := streams[stream_index] as AudioStream
	if stream == null:
		return false
	player.stop()
	player.stream = stream
	player.bus = str(event_data.get("bus", "SFX"))
	player.pitch_scale = _rng.randf_range(0.95, 1.05)
	var gain_db := float(event_data.get("gain_db", -6.0))
	# Скоростное приглушение применяется один раз к шинам SFX/Voices в _apply_mix().
	player.volume_db = gain_db + linear_to_db(adjusted_volume)
	player.play()
	_last_event_msec[event_id] = now
	return true


func play_map_battle(volume_scale: float = 1.0) -> bool:
	var now := Time.get_ticks_msec()
	var interval := int(400.0 * _live_world_speed)
	if now - _last_map_battle_sound_msec < interval:
		return false
	var event_id := "weapon_clang" if _map_battle_next_weapon_clang else "battle_strike"
	if play(event_id, volume_scale):
		_map_battle_next_weapon_clang = not _map_battle_next_weapon_clang
		_last_map_battle_sound_msec = now
		return true
	return false


func play_battle_crowd(volume_scale: float = 1.0) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_crowd_sound_msec < int(8000.0 * _live_world_speed):
		return false
	if _rng.randf() > 0.34:
		return false
	if play("battle_crowd", volume_scale):
		_last_crowd_sound_msec = now
		return true
	return false


func play_siege_crowd(volume_scale: float = 0.35) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_crowd_sound_msec < int(8000.0 * _live_world_speed):
		return false
	if play("siege_crowd", volume_scale):
		_last_crowd_sound_msec = now
		return true
	return false


func play_city_capture_crowd(volume_scale: float = 1.0) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_crowd_sound_msec < int(8000.0 * _live_world_speed):
		return false
	if play("city_capture_crowd", volume_scale):
		_last_crowd_sound_msec = now
		return true
	return false


func play_army_footstep() -> bool:
	if _live_world_speed > 1.0:
		return false
	var now := Time.get_ticks_msec()
	if now - _last_footstep_msec < 1500:
		return false
	if play("army_footstep", 0.55):
		_last_footstep_msec = now
		return true
	return false


func _choose_variant(event_id: String, count: int) -> int:
	if count <= 1:
		return 0
	var previous := int(_last_variant.get(event_id, -1))
	var selected := _rng.randi_range(0, count - 1)
	while selected == previous:
		selected = _rng.randi_range(0, count - 1)
	_last_variant[event_id] = selected
	return selected


func _acquire_player() -> AudioStreamPlayer:
	var active_count := 0
	for player in _players:
		if player.playing:
			active_count += 1
	if active_count >= MAX_SIMULTANEOUS_SOUNDS:
		return null
	for player in _players:
		if not player.playing:
			return player
	return null


func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("ember_audio_hooked"):
		node.set_meta("ember_audio_hooked", true)
		(node as BaseButton).pressed.connect(_on_global_button_pressed.bind(node.get_instance_id()))
	elif node is ScrollContainer and not node.has_meta("ember_audio_scroll_hooked"):
		node.set_meta("ember_audio_scroll_hooked", true)
		(node as ScrollContainer).gui_input.connect(_on_scroll_gui_input.bind(node.get_instance_id()))


func _on_global_button_pressed(instance_id: int) -> void:
	var object := instance_from_id(instance_id)
	if not is_instance_valid(object):
		return
	if object is CheckButton or object is CheckBox:
		play_ui("ui_toggle")
		return
	var button_text := ""
	if object is Button:
		button_text = str((object as Button).text).to_lower()
	var visible_panels_before := _count_visible_panels()
	# Button handlers run after this signal callback; defer the comparison so
	# panel visibility has already changed before choosing open/close feedback.
	call_deferred("_play_deferred_button_feedback", instance_id, visible_panels_before, button_text)


func _play_deferred_button_feedback(instance_id: int, visible_panels_before: int, button_text: String) -> void:
	if not is_instance_valid(instance_from_id(instance_id)):
		return
	var visible_panels_after := _count_visible_panels()
	if visible_panels_after > visible_panels_before:
		play_ui("ui_open")
	elif visible_panels_after < visible_panels_before:
		play_ui("ui_back" if button_text.contains("назад") or button_text.contains("отмена") else "ui_close")
	elif button_text.contains("назад") or button_text.contains("отмена"):
		play_ui("ui_back")
	elif button_text.contains("свернуть"):
		play_ui("ui_minimize")
	elif button_text.contains("развернуть"):
		play_ui("ui_maximize")
	elif button_text.contains("открыть") or button_text.contains("настройки"):
		play_ui("ui_open")
	else:
		play_ui("ui_click")


func _count_visible_panels() -> int:
	if get_tree() == null:
		return 0
	var count := 0
	var pending: Array[Node] = [get_tree().root]
	while not pending.is_empty():
		var current: Node = pending.pop_back()
		for child in current.get_children():
			pending.append(child)
			if child is PanelContainer:
				if (child as Control).is_visible_in_tree():
					count += 1
			elif child is Window:
				if (child as Window).visible:
					count += 1
	return count


func _on_scroll_gui_input(event: InputEvent, _instance_id: int) -> void:
	if event is InputEventScreenDrag:
		play_ui("ui_scroll", 0.45)
	elif event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			play_ui("ui_scroll", 0.45)


func _on_settings_changed() -> void:
	_apply_mix(true)


func _process(delta: float) -> void:
	_process_music(delta)
	_mix_check_accumulator += delta
	if _mix_check_accumulator < 0.20:
		return
	_mix_check_accumulator = 0.0
	_apply_mix(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_application_backgrounded = true
		_apply_mix(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_application_backgrounded = false
		_apply_mix(true)


func _apply_mix(force: bool) -> void:
	var paused := get_tree() != null and get_tree().paused
	if get_tree() != null:
		var live_world_controller := get_tree().get_first_node_in_group("live_world_controller")
		if is_instance_valid(live_world_controller) and live_world_controller.has_method("is_audio_simulation_paused"):
			paused = paused or bool(live_world_controller.call("is_audio_simulation_paused"))
	if not force and paused == _last_mix_paused and _application_backgrounded == _last_mix_backgrounded and is_equal_approx(_live_world_speed, _last_mix_speed):
		return
	_last_mix_paused = paused
	_last_mix_backgrounded = _application_backgrounded
	_last_mix_speed = _live_world_speed
	var master_factor := 1.0
	var sfx_background_factor := 1.0
	var music_background_factor := 1.0
	if _application_backgrounded:
		sfx_background_factor = BACKGROUND_DUCK if GameSettings.sound_on_background else 0.0
		music_background_factor = 0.0 if GameSettings.disable_music_on_background else MUSIC_BACKGROUND_DUCK
		master_factor = BACKGROUND_DUCK if sfx_background_factor > 0.0 or music_background_factor > 0.0 else 0.0
	elif paused:
		master_factor = PAUSE_DUCK
	var speed_factor := 1.0
	var music_speed_factor := 1.0
	if _live_world_speed >= 4.0:
		speed_factor = 0.56 if GameSettings.muffle_sounds_at_x4 else 0.78
		music_speed_factor = MUSIC_X4_DUCK if GameSettings.muffle_sounds_at_x4 else 1.0
	elif _live_world_speed >= 2.0:
		speed_factor = 0.82
	_set_bus_volume("Master", GameSettings.master_volume * master_factor)
	_set_bus_volume("Music", GameSettings.music_volume * music_background_factor * music_speed_factor * (1.0 + _music_intensity * 0.16))
	_set_bus_volume("SFX", GameSettings.sfx_volume * sfx_background_factor * speed_factor)
	_set_bus_volume("UI", GameSettings.ui_volume * sfx_background_factor)
	_set_bus_volume("Ambient", GameSettings.sfx_volume * sfx_background_factor * speed_factor)
	_set_bus_volume("Voices", GameSettings.voices_volume * sfx_background_factor * speed_factor)
	_update_music_filter()
	_apply_music_background_playback()


func _set_bus_volume(bus_name: String, value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	var safe_value := clampf(value, 0.0, 1.0)
	AudioServer.set_bus_volume_db(index, -80.0 if safe_value <= 0.001 else linear_to_db(safe_value))


# -----------------------------------------------------------------------------
# STREAMING MUSIC LAYER
# -----------------------------------------------------------------------------

func _create_music_players() -> void:
	_music_players.clear()
	for index in range(2):
		var player := AudioStreamPlayer.new()
		player.name = "MusicStream_%02d" % index
		player.bus = "Music"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.set_meta("music_base_gain", 0.0)
		player.volume_db = -80.0
		add_child(player)
		_music_players.append(player)
	_music_jingle_player = AudioStreamPlayer.new()
	_music_jingle_player.name = "MusicJingleStream"
	_music_jingle_player.bus = "Music"
	_music_jingle_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_music_jingle_player.volume_db = -80.0
	add_child(_music_jingle_player)
	_music_jingle_player.finished.connect(_on_music_jingle_finished)


func _ensure_music_filter() -> void:
	var bus_index := AudioServer.get_bus_index("Music")
	if bus_index < 0:
		return
	for effect_index in range(AudioServer.get_bus_effect_count(bus_index)):
		var effect := AudioServer.get_bus_effect(bus_index, effect_index)
		if effect is AudioEffectLowPassFilter:
			_music_filter = effect as AudioEffectLowPassFilter
			_music_filter_previous_cutoff_hz = _music_filter.cutoff_hz
			_music_filter.cutoff_hz = 18000.0
			_music_filter_owned = false
			return
	_music_filter = AudioEffectLowPassFilter.new()
	_music_filter.cutoff_hz = 18000.0
	_music_filter_owned = true
	_music_filter_previous_cutoff_hz = -1.0
	AudioServer.add_bus_effect(bus_index, _music_filter)


func _request_music_stream(track_id: String) -> void:
	if _music_streams.has(track_id) or _music_load_requested.has(track_id):
		return
	var track_data: Dictionary = AudioCatalog.MUSIC_TRACKS.get(track_id, {})
	var path := str(track_data.get("path", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("AudioManager: музыкальный файл не найден: %s" % path)
		return
	var request_error := ResourceLoader.load_threaded_request(path, "AudioStreamOggVorbis", true)
	if request_error == OK or request_error == ERR_BUSY:
		_music_load_requested[track_id] = path
	else:
		push_warning("AudioManager: не удалось запустить фоновую загрузку музыки: %s (%s)" % [path, error_string(request_error)])


func _poll_music_stream_loads() -> void:
	if _music_load_requested.is_empty():
		return
	var loaded_ids: Array[String] = []
	for track_id_value in _music_load_requested.keys():
		var track_id := str(track_id_value)
		var path := str(_music_load_requested[track_id_value])
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var stream := ResourceLoader.load_threaded_get(path) as AudioStreamOggVorbis
			if is_instance_valid(stream):
				var track_data: Dictionary = AudioCatalog.MUSIC_TRACKS.get(track_id, {})
				stream.loop = bool(track_data.get("loop", true))
				stream.loop_offset = 0.0
				_music_streams[track_id] = stream
			else:
				push_warning("AudioManager: загруженный музыкальный ресурс имеет неподдерживаемый тип: %s" % path)
		else:
			push_warning("AudioManager: фоновая загрузка музыки завершилась ошибкой: %s" % path)
		loaded_ids.append(track_id)
	for track_id in loaded_ids:
		_music_load_requested.erase(track_id)
	if not _music_pending_track.is_empty() and _music_streams.has(_music_pending_track):
		var pending := _music_pending_track
		_music_pending_track = ""
		if pending == _music_target_track:
			_start_music_transition(pending)
	if not _music_playlist_pending_track_id.is_empty() and _music_streams.has(_music_playlist_pending_track_id):
		var playlist_pending := _music_playlist_pending_track_id
		_music_playlist_pending_track_id = ""
		if _music_playlist_active and playlist_pending == _music_playlist_current_track_id:
			_start_music_transition(playlist_pending)
	if not _music_jingle_pending_id.is_empty() and _music_streams.has(_music_jingle_pending_id):
		var jingle_pending := _music_jingle_pending_id
		_music_jingle_pending_id = ""
		_start_music_jingle(jingle_pending)


func set_music_state(state_id: String) -> void:
	if not AudioCatalog.MUSIC_STATES.has(state_id):
		return
	if _music_base_state == state_id and state_id not in ["menu", "map_world"]:
		return
	_music_base_state = state_id
	if state_id in ["menu", "map_world"]:
		_music_war_nearby_until_msec = 0
		_music_siege_active = false
		_music_battle_active = false
		_music_large_war_nearby = false
	_music_intensity_target = 0.0
	_refresh_music_state()


func notify_music_battle_event(is_siege: bool = false, is_large_war: bool = false, near_player: bool = true) -> void:
	if not near_player:
		return
	_music_war_nearby_until_msec = Time.get_ticks_msec() + MUSIC_WAR_HOLD_MSEC
	_music_large_war_nearby = _music_large_war_nearby or is_large_war
	if is_siege:
		_music_siege_active = true
	_refresh_music_state()


func set_music_battle_active(active: bool) -> void:
	if _music_battle_active == active:
		return
	_music_battle_active = active
	_refresh_music_state()


func set_music_siege_active(active: bool) -> void:
	if _music_siege_active == active:
		return
	_music_siege_active = active
	if active:
		_music_war_nearby_until_msec = maxi(_music_war_nearby_until_msec, Time.get_ticks_msec() + MUSIC_WAR_HOLD_MSEC)
	_refresh_music_state()


func clear_music_combat_context() -> void:
	_music_battle_active = false
	_music_siege_active = false
	_music_large_war_nearby = false
	_music_war_nearby_until_msec = 0
	_music_intensity_target = 0.0
	_refresh_music_state()


func get_music_debug_state() -> Dictionary:
	return {
		"base_state": _music_base_state,
		"resolved_state": _music_resolved_state,
		"target_track": _music_target_track,
		"current_track": _music_current_track,
		"loaded_tracks": _music_streams.size(),
		"loading_tracks": _music_load_requested.size(),
		"transition_active": _music_transition_active,
		"intensity": _music_intensity,
		"player_count": _music_players.size(),
		"active_playing": is_instance_valid(_music_active_player) and _music_active_player.playing,
		"active_player_track": str(_music_active_player.get_meta("music_track_id", "")) if is_instance_valid(_music_active_player) else "",
		"active_position": _music_active_player.get_playback_position() if is_instance_valid(_music_active_player) and _music_active_player.playing else 0.0,
		"last_resume_position": _music_last_resume_position,
		"war_hold_remaining_msec": maxi(0, _music_war_nearby_until_msec - Time.get_ticks_msec()),
		"music_intensity_target": _music_intensity_target,
		"music_lowpass_cutoff_hz": _music_filter.cutoff_hz if is_instance_valid(_music_filter) else -1.0,
		"playlist_active": _music_playlist_active,
		"playlist_state": _music_playlist_state,
		"playlist_track": _music_playlist_current_track_id,
		"playlist_silence_remaining": _music_playlist_silence_remaining,
		"jingle_active": _music_jingle_active_id,
		"jingle_playing": is_instance_valid(_music_jingle_player) and _music_jingle_player.playing,
		"jingle_duck": _music_jingle_duck,
	}


func _resolve_music_state() -> String:
	if _music_battle_active:
		return "battle"
	if _music_siege_active:
		return "siege"
	if Time.get_ticks_msec() < _music_war_nearby_until_msec:
		return "war_nearby"
	return _music_base_state


func _refresh_music_state() -> void:
	var resolved := _resolve_music_state()
	if AudioCatalog.MUSIC_PLAYLISTS.has(resolved):
		if resolved == _music_resolved_state and _music_playlist_active and _music_playlist_state == resolved:
			return
		_music_resolved_state = resolved
		_music_target_track = ""
		_music_pending_track = ""
		_activate_music_playlist(resolved)
		return
	var track_id := str(AudioCatalog.MUSIC_STATES.get(resolved, ""))
	if resolved == _music_resolved_state and track_id == _music_target_track and not _music_playlist_active:
		return
	_deactivate_music_playlist()
	_music_resolved_state = resolved
	_music_target_track = track_id
	if track_id.is_empty():
		_music_pending_track = ""
		_start_music_transition("")
	elif _music_streams.has(track_id):
		_music_pending_track = ""
		_start_music_transition(track_id)
	else:
		_music_pending_track = track_id
		_request_music_stream(track_id)


func _activate_music_playlist(state_id: String) -> void:
	var playlist: Dictionary = AudioCatalog.MUSIC_PLAYLISTS.get(state_id, {})
	var track_values: Variant = playlist.get("tracks", [])
	if not track_values is Array or (track_values as Array).is_empty():
		_music_playlist_active = false
		_music_playlist_state = ""
		_start_music_transition("")
		return
	_music_playlist_active = true
	_music_playlist_state = state_id
	_music_playlist_silence_remaining = 0.0
	_music_playlist_fade_out_pending = false
	_music_playlist_pending_track_id = ""
	var track_id := ""
	var previous_track := str(_music_playlist_last_track_by_state.get(state_id, ""))
	if not previous_track.is_empty() and _music_resume_cache.has(previous_track):
		var cached: Dictionary = _music_resume_cache[previous_track]
		if Time.get_ticks_msec() - int(cached.get("saved_msec", -MUSIC_RESUME_WINDOW_MSEC - 1)) <= MUSIC_RESUME_WINDOW_MSEC:
			track_id = previous_track
	if track_id.is_empty():
		track_id = _choose_next_playlist_track(state_id)
	_music_playlist_current_track_id = track_id
	_start_playlist_track(track_id)


func _deactivate_music_playlist() -> void:
	_music_playlist_active = false
	_music_playlist_state = ""
	_music_playlist_silence_remaining = 0.0
	_music_playlist_fade_out_pending = false
	_music_playlist_pending_track_id = ""


func _choose_next_playlist_track(state_id: String) -> String:
	var playlist: Dictionary = AudioCatalog.MUSIC_PLAYLISTS.get(state_id, {})
	var track_values: Variant = playlist.get("tracks", [])
	if not track_values is Array or (track_values as Array).is_empty():
		return ""
	var tracks: Array = track_values
	var previous_index := int(_music_playlist_last_index_by_state.get(state_id, -1))
	var next_index := (previous_index + 1) % tracks.size()
	if tracks.size() > 1 and next_index == previous_index:
		next_index = (next_index + 1) % tracks.size()
	_music_playlist_last_index_by_state[state_id] = next_index
	var track_id := str(tracks[next_index])
	_music_playlist_last_track_by_state[state_id] = track_id
	return track_id


func _start_playlist_track(track_id: String) -> void:
	if track_id.is_empty():
		return
	_music_playlist_current_track_id = track_id
	_music_target_track = track_id
	_music_playlist_fade_out_pending = false
	_music_playlist_silence_remaining = 0.0
	if _music_streams.has(track_id):
		_music_playlist_pending_track_id = ""
		_start_music_transition(track_id)
	else:
		_music_playlist_pending_track_id = track_id
		_request_music_stream(track_id)


func _start_next_playlist_track() -> void:
	if not _music_playlist_active:
		return
	var next_track := _choose_next_playlist_track(_music_playlist_state)
	_start_playlist_track(next_track)


func _schedule_playlist_silence() -> void:
	var playlist: Dictionary = AudioCatalog.MUSIC_PLAYLISTS.get(_music_playlist_state, {})
	var minimum := maxf(0.0, float(playlist.get("silence_min_seconds", 0.0)))
	var maximum := maxf(minimum, float(playlist.get("silence_max_seconds", minimum)))
	_music_playlist_silence_remaining = _music_playlist_rng.randf_range(minimum, maximum) if maximum > minimum else minimum
	_music_playlist_current_track_id = ""
	_music_target_track = ""
	_music_playlist_fade_out_pending = false
	if _music_playlist_silence_remaining <= 0.0:
		_start_next_playlist_track()


func _process_music_playlist(delta: float) -> void:
	if not _music_playlist_active or _music_playlist_fade_out_pending:
		return
	if _music_playlist_silence_remaining > 0.0:
		_music_playlist_silence_remaining = maxf(0.0, _music_playlist_silence_remaining - delta)
		if _music_playlist_silence_remaining <= 0.0:
			_start_next_playlist_track()
		return
	if _music_transition_active or not _music_playlist_pending_track_id.is_empty():
		return
	var active := _music_active_player
	if not is_instance_valid(active) or not active.playing:
		if _music_playlist_state == "map_world":
			_schedule_playlist_silence()
		else:
			_start_next_playlist_track()
		return
	var track_id := str(active.get_meta("music_track_id", ""))
	if track_id != _music_playlist_current_track_id:
		return
	var stream := active.stream as AudioStreamOggVorbis
	if not is_instance_valid(stream):
		return
	var remaining := stream.get_length() - active.get_playback_position()
	if remaining > MUSIC_PLAYLIST_CROSSFADE_SECONDS:
		return
	if _music_playlist_state == "map_world":
		_music_playlist_fade_out_pending = true
		_start_music_transition("")
		if not _music_transition_active:
			_schedule_playlist_silence()
	else:
		_start_next_playlist_track()


func play_music_jingle(jingle_id: String) -> bool:
	var track_data: Dictionary = AudioCatalog.MUSIC_TRACKS.get(jingle_id, {})
	if track_data.is_empty() or not bool(track_data.get("jingle", false)):
		return false
	if _music_jingle_active_id == jingle_id and is_instance_valid(_music_jingle_player) and _music_jingle_player.playing:
		return false
	if _music_streams.has(jingle_id):
		# A cached jingle starts immediately and supersedes any older pending
		# request; otherwise that older load could overwrite this one on completion.
		_music_jingle_pending_id = ""
		_start_music_jingle(jingle_id)
	else:
		_music_jingle_pending_id = jingle_id
		_request_music_stream(jingle_id)
	return true


func _start_music_jingle(jingle_id: String) -> void:
	if not is_instance_valid(_music_jingle_player) or not _music_streams.has(jingle_id):
		return
	_music_jingle_player.stop()
	_music_jingle_player.stream = _music_streams[jingle_id]
	_music_jingle_player.pitch_scale = 1.0
	_music_jingle_player.volume_db = float(AudioCatalog.MUSIC_TRACKS.get(jingle_id, {}).get("gain_db", -9.0))
	_music_jingle_active_id = jingle_id
	_music_jingle_duck_target = MUSIC_JINGLE_DUCK
	_music_jingle_player.play()


func _on_music_jingle_finished() -> void:
	_music_jingle_active_id = ""
	_music_jingle_duck_target = 1.0


func _get_music_player_base_gain(player: AudioStreamPlayer) -> float:
	if not is_instance_valid(player):
		return 0.0
	return maxf(0.0, float(player.get_meta("music_base_gain", db_to_linear(player.volume_db))))


func _set_music_player_base_gain(player: AudioStreamPlayer, gain: float) -> void:
	if not is_instance_valid(player):
		return
	var safe_gain := maxf(0.0, gain)
	player.set_meta("music_base_gain", safe_gain)
	var actual_gain := safe_gain * _music_jingle_duck
	player.volume_db = linear_to_db(actual_gain) if actual_gain > 0.0001 else -80.0


func _start_music_transition(track_id: String) -> void:
	# If this track is already audible (possibly fading out), reuse its player.
	# This avoids restarting when states map to the same track or quickly return.
	if not track_id.is_empty():
		for player in _music_players:
			if player.playing and str(player.get_meta("music_track_id", "")) == track_id:
				var other := _get_other_music_player(player)
				if is_instance_valid(other) and other.playing:
					_cache_music_player_position(other)
					other.stop()
					other.stream = null
				_music_transition_from = null
				_music_transition_to = player
				_music_transition_from_gain = 0.0
				_music_transition_to_start_gain = _get_music_player_base_gain(player)
				_music_transition_to_target_gain = db_to_linear(float(AudioCatalog.MUSIC_TRACKS.get(track_id, {}).get("gain_db", -12.0)))
				_music_transition_elapsed = 0.0
				_music_transition_active = not is_equal_approx(_music_transition_to_start_gain, _music_transition_to_target_gain)
				_music_active_player = player
				_music_current_track = track_id
				if not _music_transition_active:
					_set_music_player_base_gain(player, db_to_linear(float(AudioCatalog.MUSIC_TRACKS.get(track_id, {}).get("gain_db", -12.0))))
				return
	var from_player := _get_loudest_music_player()
	var from_gain := _get_music_player_base_gain(from_player) if is_instance_valid(from_player) else 0.0
	var from_track := str(from_player.get_meta("music_track_id", "")) if is_instance_valid(from_player) else ""
	if is_instance_valid(from_player):
		_cache_music_player_position(from_player)
	var to_player: AudioStreamPlayer = null
	var to_start_gain := 0.0
	var to_target_gain := 0.0
	if not track_id.is_empty():
		to_player = _get_other_music_player(from_player)
		if not is_instance_valid(to_player):
			to_player = _music_players[0]
		if to_player.playing:
			_cache_music_player_position(to_player)
		to_player.stop()
		var stream := _music_streams.get(track_id) as AudioStreamOggVorbis
		if not is_instance_valid(stream):
			_music_pending_track = track_id
			return
		to_player.stream = stream
		to_player.set_meta("music_track_id", track_id)
		to_player.bus = "Music"
		to_player.pitch_scale = 1.0
		var resume_position := _get_music_resume_position(track_id, stream)
		_music_last_resume_position = resume_position
		_set_music_player_base_gain(to_player, 0.0)
		to_player.play(resume_position)
		to_target_gain = db_to_linear(float(AudioCatalog.MUSIC_TRACKS.get(track_id, {}).get("gain_db", -12.0)))
		_music_resume_cache.erase(track_id)
	if is_instance_valid(from_player) and from_player == to_player:
		from_player = null
		from_gain = 0.0
	_music_transition_from = from_player
	_music_transition_to = to_player
	_music_transition_elapsed = 0.0
	_music_transition_from_gain = from_gain
	_music_transition_to_start_gain = to_start_gain
	_music_transition_to_target_gain = to_target_gain
	_music_transition_from_track = from_track
	_music_transition_active = is_instance_valid(from_player) or is_instance_valid(to_player)
	_music_active_player = to_player
	_music_current_track = track_id
	if not _music_transition_active:
		_music_current_track = ""


func _get_other_music_player(player: AudioStreamPlayer) -> AudioStreamPlayer:
	for candidate in _music_players:
		if candidate != player:
			return candidate
	return null


func _get_loudest_music_player() -> AudioStreamPlayer:
	var result: AudioStreamPlayer
	var best_gain := 0.0
	for player in _music_players:
		if not player.playing:
			continue
		var gain := _get_music_player_base_gain(player)
		if gain > best_gain:
			best_gain = gain
			result = player
	return result


func _cache_music_player_position(player: AudioStreamPlayer) -> void:
	if not is_instance_valid(player) or not player.playing:
		return
	var track_id := str(player.get_meta("music_track_id", ""))
	if track_id.is_empty():
		return
	_music_resume_cache[track_id] = {
		"position": player.get_playback_position(),
		"saved_msec": Time.get_ticks_msec(),
	}


func _get_music_resume_position(track_id: String, stream: AudioStreamOggVorbis) -> float:
	var cache_value: Variant = _music_resume_cache.get(track_id, {})
	if not cache_value is Dictionary:
		return 0.0
	var cache: Dictionary = cache_value
	if Time.get_ticks_msec() - int(cache.get("saved_msec", -MUSIC_RESUME_WINDOW_MSEC - 1)) > MUSIC_RESUME_WINDOW_MSEC:
		_music_resume_cache.erase(track_id)
		return 0.0
	var length := stream.get_length()
	if length <= 0.0:
		return 0.0
	return fposmod(maxf(0.0, float(cache.get("position", 0.0))), length)


func _process_music(delta: float) -> void:
	_music_load_poll_accumulator += delta
	if _music_load_poll_accumulator >= MUSIC_LOAD_POLL_SECONDS:
		_music_load_poll_accumulator = 0.0
		_poll_music_stream_loads()
	var resolved := _resolve_music_state()
	if resolved != _music_resolved_state:
		_refresh_music_state()
	var target_intensity := 0.0
	if _music_siege_active:
		target_intensity = 0.95
	elif _music_battle_active:
		target_intensity = 0.78
	else:
		match _music_resolved_state:
			"war_nearby":
				target_intensity = 0.62 if _music_large_war_nearby else 0.28
			_:
				target_intensity = 0.0
	_music_intensity_target = target_intensity
	var transition_seconds := MUSIC_INTENSITY_RISE_SECONDS if target_intensity > _music_intensity else MUSIC_INTENSITY_DECAY_SECONDS
	_music_intensity = move_toward(_music_intensity, target_intensity, delta / maxf(0.1, transition_seconds))
	if _music_transition_active:
		_music_transition_elapsed += delta
		var t := clampf(_music_transition_elapsed / MUSIC_CROSSFADE_SECONDS, 0.0, 1.0)
		var eased := t * t * (3.0 - 2.0 * t)
		if is_instance_valid(_music_transition_from) and _music_transition_from.playing:
			var from_gain := _music_transition_from_gain * (1.0 - eased)
			_set_music_player_base_gain(_music_transition_from, from_gain)
		if is_instance_valid(_music_transition_to) and _music_transition_to.playing:
			var to_gain := lerpf(_music_transition_to_start_gain, _music_transition_to_target_gain, eased)
			_set_music_player_base_gain(_music_transition_to, to_gain)
		if t >= 1.0:
			if is_instance_valid(_music_transition_from):
				_cache_music_player_position(_music_transition_from)
				_music_transition_from.stop()
				_music_transition_from.stream = null
			if is_instance_valid(_music_transition_to):
				_set_music_player_base_gain(_music_transition_to, _music_transition_to_target_gain)
			_music_transition_from = null
			_music_transition_to = null
			_music_transition_active = false
			if not is_instance_valid(_music_active_player) or not _music_active_player.playing:
				_music_current_track = ""
			if _music_playlist_fade_out_pending and _music_playlist_active:
				_schedule_playlist_silence()
	# Keep the separate one-shot player above the background playlist while ducking
	# only the two base music players, not the Music bus (which also carries jingles).
	_music_jingle_duck = move_toward(_music_jingle_duck, _music_jingle_duck_target, delta / MUSIC_JINGLE_DUCK_SECONDS)
	for music_player in _music_players:
		if music_player.playing:
			_set_music_player_base_gain(music_player, _get_music_player_base_gain(music_player))
	_process_music_playlist(delta)
	# Update server-side filter/mix at 10 Hz; the crossfade itself remains per-frame.
	_music_bus_update_accumulator += delta
	if _music_bus_update_accumulator >= 0.10:
		_music_bus_update_accumulator = 0.0
		_apply_music_bus_mix()
	if Time.get_ticks_msec() >= _music_war_nearby_until_msec and not _music_siege_active and not _music_battle_active:
		_music_large_war_nearby = false


func _apply_music_bus_mix() -> void:
	var background_factor := 1.0
	if _application_backgrounded:
		background_factor = 0.0 if GameSettings.disable_music_on_background else MUSIC_BACKGROUND_DUCK
	var speed_factor := MUSIC_X4_DUCK if _live_world_speed >= 4.0 and GameSettings.muffle_sounds_at_x4 else 1.0
	_set_bus_volume("Music", GameSettings.music_volume * background_factor * speed_factor * (1.0 + _music_intensity * 0.16))
	_update_music_filter()
	_apply_music_background_playback()


func _apply_music_background_playback() -> void:
	var pause_music := _application_backgrounded and GameSettings.disable_music_on_background
	for player in _music_players:
		player.stream_paused = pause_music
	if is_instance_valid(_music_jingle_player):
		_music_jingle_player.stream_paused = pause_music


func _update_music_filter() -> void:
	if not is_instance_valid(_music_filter):
		return
	# A subtle low-pass deepens as siege/battle pressure rises, then relaxes over 5 s.
	_music_filter.cutoff_hz = lerpf(18000.0, 10500.0, clampf(_music_intensity, 0.0, 1.0))


func get_music_loaded_track_count() -> int:
	return _music_streams.size()


func get_music_looping_track_count() -> int:
	var total := 0
	for stream_value in _music_streams.values():
		if stream_value is AudioStreamOggVorbis and (stream_value as AudioStreamOggVorbis).loop:
			total += 1
	return total
