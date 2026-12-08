extends Node
## Player preferences are stored independently from campaign saves.
signal settings_changed
enum GraphicsQuality { LOW, MEDIUM, HIGH }
const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_MASTER_VOLUME := 1.0
const DEFAULT_MUSIC_VOLUME := 0.72
const DEFAULT_SFX_VOLUME := 0.82
const DEFAULT_UI_VOLUME := 0.88
const DEFAULT_VOICES_VOLUME := 0.78
var graphics_quality: int = GraphicsQuality.MEDIUM
var master_volume: float = DEFAULT_MASTER_VOLUME
var music_volume: float = DEFAULT_MUSIC_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var ui_volume: float = DEFAULT_UI_VOLUME
var voices_volume: float = DEFAULT_VOICES_VOLUME
var sound_on_background: bool = false
var disable_music_on_background: bool = true
var muffle_sounds_at_x4: bool = true
var ui_scale: float = 1.0
var show_fps_overlay: bool = false
var hero_abilities_enabled: bool = false
var vibration_enabled: bool = true
var camera_speed: float = 1.0
var quality_auto_detected: bool = false
func _ready() -> void:
	load_settings()
	_ensure_audio_buses()
	_apply_audio_settings()
	_apply_ui_scale()
func load_settings() -> bool:
	var config := ConfigFile.new()
	var error := config.load(SETTINGS_PATH)
	if error != OK:
		graphics_quality = _detect_initial_quality()
		master_volume = DEFAULT_MASTER_VOLUME
		music_volume = DEFAULT_MUSIC_VOLUME
		sfx_volume = DEFAULT_SFX_VOLUME
		ui_volume = DEFAULT_UI_VOLUME
		voices_volume = DEFAULT_VOICES_VOLUME
		sound_on_background = false
		disable_music_on_background = true
		muffle_sounds_at_x4 = true
		ui_scale = 1.0
		show_fps_overlay = false
		hero_abilities_enabled = false
		vibration_enabled = true
		camera_speed = 1.0
		quality_auto_detected = true
		save_settings()
		return false
	graphics_quality = clampi(int(config.get_value("graphics", "quality", _detect_initial_quality())), GraphicsQuality.LOW, GraphicsQuality.HIGH)
	master_volume = clampf(float(config.get_value("audio", "master", DEFAULT_MASTER_VOLUME)), 0.0, 1.0)
	music_volume = clampf(float(config.get_value("audio", "music", DEFAULT_MUSIC_VOLUME)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("audio", "sfx", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
	ui_volume = clampf(float(config.get_value("audio", "ui", DEFAULT_UI_VOLUME)), 0.0, 1.0)
	voices_volume = clampf(float(config.get_value("audio", "voices", DEFAULT_VOICES_VOLUME)), 0.0, 1.0)
	sound_on_background = bool(config.get_value("audio", "sound_on_background", false))
	disable_music_on_background = bool(config.get_value("audio", "disable_music_on_background", true))
	muffle_sounds_at_x4 = bool(config.get_value("audio", "muffle_sounds_at_x4", true))
	ui_scale = clampf(float(config.get_value("interface", "scale", 1.0)), 0.8, 1.6)
	show_fps_overlay = bool(config.get_value("debug", "show_fps_overlay", false))
	hero_abilities_enabled = bool(config.get_value("gameplay", "hero_abilities_enabled_v2", false))
	vibration_enabled = bool(config.get_value("accessibility", "vibration", true))
	camera_speed = clampf(float(config.get_value("controls", "camera_speed", 1.0)), 0.5, 2.0)
	quality_auto_detected = bool(config.get_value("graphics", "auto_detected", false))
	_apply_audio_settings()
	_apply_ui_scale()
	settings_changed.emit()
	return true
func save_settings() -> bool:
	var config := ConfigFile.new()
	config.set_value("graphics", "quality", graphics_quality)
	config.set_value("graphics", "auto_detected", quality_auto_detected)
	config.set_value("audio", "master", master_volume)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.set_value("audio", "ui", ui_volume)
	config.set_value("audio", "voices", voices_volume)
	config.set_value("audio", "sound_on_background", sound_on_background)
	config.set_value("audio", "disable_music_on_background", disable_music_on_background)
	config.set_value("audio", "muffle_sounds_at_x4", muffle_sounds_at_x4)
	config.set_value("interface", "scale", ui_scale)
	config.set_value("debug", "show_fps_overlay", show_fps_overlay)
	config.set_value("gameplay", "hero_abilities_enabled_v2", hero_abilities_enabled)
	config.set_value("accessibility", "vibration", vibration_enabled)
	config.set_value("controls", "camera_speed", camera_speed)
	return config.save(SETTINGS_PATH) == OK
func set_graphics_quality(value: int) -> void:
	graphics_quality = clampi(value, GraphicsQuality.LOW, GraphicsQuality.HIGH)
	quality_auto_detected = false
	_commit_change()
func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_audio_settings()
	_commit_change()
func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_audio_settings()
	_commit_change()
func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_audio_settings()
	_commit_change()

func set_ui_volume(value: float) -> void:
	ui_volume = clampf(value, 0.0, 1.0)
	_apply_audio_settings()
	_commit_change()

func set_voices_volume(value: float) -> void:
	voices_volume = clampf(value, 0.0, 1.0)
	_apply_audio_settings()
	_commit_change()

func set_sound_on_background(value: bool) -> void:
	sound_on_background = value
	_apply_audio_settings()
	_commit_change()

func set_disable_music_on_background(value: bool) -> void:
	disable_music_on_background = value
	_apply_audio_settings()
	_commit_change()

func set_muffle_sounds_at_x4(value: bool) -> void:
	muffle_sounds_at_x4 = value
	_apply_audio_settings()
	_commit_change()
func set_ui_scale(value: float) -> void:
	ui_scale = clampf(value, 0.8, 1.6)
	_apply_ui_scale()
	_commit_change()
func set_show_fps_overlay(value: bool) -> void:
	show_fps_overlay = value
	_commit_change()
func set_vibration_enabled(value: bool) -> void:
	vibration_enabled = value
	_commit_change()
func set_hero_abilities_enabled(value: bool) -> void:
	hero_abilities_enabled = value
	_commit_change()
func set_camera_speed(value: float) -> void:
	camera_speed = clampf(value, 0.5, 2.0)
	_commit_change()
func get_quality_name() -> String:
	match graphics_quality:
		GraphicsQuality.LOW:
			return "Низкое"
		GraphicsQuality.HIGH:
			return "Высокое"
		_:
			return "Среднее"
func _commit_change() -> void:
	save_settings()
	settings_changed.emit()
func _detect_initial_quality() -> int:
	var screen_size := DisplayServer.screen_get_size()
	var processor_count := OS.get_processor_count()
	if OS.has_feature("mobile"):
		if minf(float(screen_size.x), float(screen_size.y)) < 720.0 or processor_count <= 4:
			return GraphicsQuality.LOW
		return GraphicsQuality.MEDIUM
	return GraphicsQuality.HIGH
func _apply_ui_scale() -> void:
	# UiMetrics owns dp-to-reference-pixel conversion. Do not scale the root
	# viewport again or the DPI conversion would be applied twice.
	if is_inside_tree() and has_node("/root/UiMetrics"):
		var metrics := get_node_or_null("/root/UiMetrics")
		if is_instance_valid(metrics):
			metrics.refresh_metrics()
func _ensure_audio_buses() -> void:
	for bus_name in ["Music", "SFX", "UI", "Ambient", "Voices"]:
		_ensure_audio_bus(bus_name)
func _ensure_audio_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var bus_index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus_index, bus_name)
	AudioServer.set_bus_send(bus_index, "Master")
func _apply_audio_settings() -> void:
	_apply_bus_volume("Master", master_volume)
	_apply_bus_volume("Music", music_volume)
	_apply_bus_volume("SFX", sfx_volume)
	_apply_bus_volume("UI", ui_volume)
	_apply_bus_volume("Ambient", sfx_volume)
	_apply_bus_volume("Voices", voices_volume)
	var manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(manager) and manager.has_method("_on_settings_changed"):
		manager.call("_on_settings_changed")
func _apply_bus_volume(bus_name: String, linear_volume: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	var volume_db := -80.0 if linear_volume <= 0.001 else linear_to_db(linear_volume)
	AudioServer.set_bus_volume_db(bus_index, volume_db)
