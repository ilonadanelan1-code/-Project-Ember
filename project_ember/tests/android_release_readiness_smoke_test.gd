extends Node

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	var preset := ConfigFile.new()
	var project_config := ConfigFile.new()
	_check(project_config.load("res://project.godot") == OK, "project.godot is readable")
	_check(preset.load("res://export_presets.cfg") == OK, "Android export preset is readable")
	_check(str(ProjectSettings.get_setting("application/config/name", "")) == "Project Ember", "application title is stable")
	_check(str(ProjectSettings.get_setting("application/config/version", "")) == "0.52.80", "application version is set")
	_check(int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) == 4, "display orientation is landscape")
	_check(str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "gl_compatibility", "renderer is GL Compatibility")
	_check(ResourceLoader.exists("res://assets/project_ember_app_icon.png"), "launcher icon resource exists")
	_check(ResourceLoader.load("res://assets/project_ember_app_icon.png") is Texture2D, "launcher icon imports as a texture")
	_check(ResourceLoader.load("res://scenes/strategy_map.tscn") is PackedScene, "first-run strategy scene loads")
	var surface_renderer := HexMapBatchRenderer.new()
	var surface_fallback := surface_renderer.call("_create_surface_fallback_texture") as Texture2D
	_check(surface_fallback != null and surface_fallback.get_size() == Vector2(32.0, 32.0), "missing strategic surface atlas has a small mipmapped fallback")
	var detail_renderer := WorldDetailBatchRenderer.new()
	var detail_fallback := detail_renderer.call("_create_detail_fallback_texture") as Texture2D
	_check(detail_fallback != null and detail_fallback.get_size() == Vector2(16.0, 16.0), "missing decorative atlas has a transparent fallback")
	surface_renderer.free()
	detail_renderer.free()

	var preset_name := str(preset.get_value("preset.0", "name", ""))
	_check(preset_name == "Android Release ARM64", "Android release preset name is correct")
	_check(str(preset.get_value("preset.0", "platform", "")) == "Android", "export target is Android")
	_check(bool(preset.get_value("preset.0.options", "architectures/arm64-v8a", false)), "arm64-v8a is enabled")
	_check(not bool(preset.get_value("preset.0.options", "architectures/armeabi-v7a", true)), "32-bit ARM export is disabled")
	_check(not bool(preset.get_value("preset.0.options", "architectures/x86", true)), "x86 export is disabled")
	_check(not bool(preset.get_value("preset.0.options", "architectures/x86_64", true)), "x86_64 export is disabled")
	_check(str(preset.get_value("preset.0.options", "gradle_build/min_sdk", "")) == "24", "minimum Android SDK is 24")
	_check(str(preset.get_value("preset.0.options", "gradle_build/target_sdk", "")) == "36", "target Android SDK is 36")
	_check(str(preset.get_value("preset.0.options", "version/name", "")) == "0.52.80", "Android version name matches project version")
	_check(int(preset.get_value("preset.0.options", "version/code", 0)) == 52080, "Android version code matches this release")
	_check(str(preset.get_value("preset.0.options", "package/name", "")) == "Project Ember", "Android application label is set")
	_check(str(preset.get_value("preset.0.options", "launcher_icons/main_192x192", "")) == "res://assets/project_ember_app_icon.png", "Android launcher icon is assigned")
	_check(not bool(preset.get_value("preset.0.options", "permissions/internet", true)), "unneeded INTERNET permission is disabled")
	_check(bool(preset.get_value("preset.0.options", "permissions/vibrate", false)), "VIBRATE permission is enabled for haptics")
	_check(CampaignState.SAVE_VERSION == 1, "save format version remains 1")
	_check(is_instance_valid(get_node_or_null("/root/ErrorJournal")), "ErrorJournal autoload is active")

	var journal := get_node_or_null("/root/ErrorJournal")
	if is_instance_valid(journal):
		journal.call("record_info", "RELEASE_JOURNAL_FIRST_MARKER", "release-smoke-test")
		var payload := "X".repeat(1600)
		for index in range(100):
			journal.call("record_warning", payload + " entry=" + str(index), "release-smoke-test")
		journal.call("record_info", "RELEASE_JOURNAL_LAST_MARKER", "release-smoke-test")
		var log_path := ProjectSettings.globalize_path("user://project_ember_errors.log")
		var journal_file := FileAccess.open("user://project_ember_errors.log", FileAccess.READ)
		var file_size := journal_file.get_length() if journal_file != null else -1
		if journal_file != null:
			journal_file.close()
		EmberDiagnostics.record_warning_once("release-smoke-bridge-test", "RELEASE_DIAGNOSTICS_BRIDGE_MARKER", "release-smoke")
		var log_text := str(journal.call("get_log_text"))
		_check(file_size >= 0 and file_size <= 128 * 1024, "diagnostic journal remains within 128 KiB")
		_check(log_text.contains("RELEASE_JOURNAL_LAST_MARKER"), "latest diagnostic journal entry is retained")
		_check(not log_text.contains("RELEASE_JOURNAL_FIRST_MARKER"), "old journal entries are trimmed when the limit is reached")
		_check(log_text.contains("RELEASE_DIAGNOSTICS_BRIDGE_MARKER"), "diagnostic bridge forwards messages into the journal")
		if FileAccess.file_exists("user://project_ember_errors.log"):
			DirAccess.remove_absolute(log_path)

	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await get_tree().process_frame
		await get_tree().create_timer(0.15).timeout
	print("ANDROID RELEASE READINESS: %d passed / %d failed" % [_passed, _failed])
	print("SMOKE TEST: %d checks passed" % _passed if _failed == 0 else "SMOKE TEST FAILED")
	get_tree().quit(1 if _failed > 0 else 0)
