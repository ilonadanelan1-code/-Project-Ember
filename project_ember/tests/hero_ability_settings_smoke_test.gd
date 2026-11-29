extends Node

const Catalog = preload("res://scripts/hero_ability_catalog.gd")
const SettingsPanelScript = preload("res://scripts/settings_panel.gd")

var checks: int = 0
var failures: int = 0

func _ready() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("TEST FAILED: " + label)

func _run() -> void:
	var original_project_gate := bool(ProjectSettings.get_setting(Catalog.FEATURE_SETTING, false))
	var original_preference := bool(GameSettings.hero_abilities_enabled)
	var legacy_config := ConfigFile.new()
	legacy_config.set_value("gameplay", "hero_abilities_enabled", true)
	legacy_config.save(GameSettings.SETTINGS_PATH)
	GameSettings.load_settings()

	_check(not bool(ProjectSettings.get_setting(Catalog.FEATURE_SETTING, true)), "project feature flag is disabled by default")
	_check(not GameSettings.hero_abilities_enabled, "fresh v2 device preference defaults to disabled")
	_check(not Catalog.is_feature_enabled(), "legacy rc2 enabled preference is ignored")

	var panel := SettingsPanelScript.new()
	add_child(panel)
	await get_tree().process_frame
	var toggle := panel.find_child("HeroAbilitiesTestToggle", true, false) as CheckButton
	_check(is_instance_valid(toggle), "gear settings contains the hero abilities test checkbox")
	if is_instance_valid(toggle):
		_check(toggle.text == "Способности героев (тест)", "checkbox uses the requested label")
		_check(not toggle.button_pressed, "checkbox reflects default-off state")
		toggle.button_pressed = true
		toggle.toggled.emit(true)

	_check(GameSettings.hero_abilities_enabled, "turning checkbox on changes the device preference")
	_check(Catalog.is_feature_enabled(), "turning checkbox on enables B2 abilities")
	var saved_enabled := ConfigFile.new()
	var enabled_error := saved_enabled.load(GameSettings.SETTINGS_PATH)
	_check(enabled_error == OK, "enabled player settings file can be reloaded")
	_check(bool(saved_enabled.get_value("gameplay", "hero_abilities_enabled_v2", false)), "enabled state persists in v2 settings")

	GameSettings.set_hero_abilities_enabled(false)
	var saved_disabled := ConfigFile.new()
	var disabled_error := saved_disabled.load(GameSettings.SETTINGS_PATH)
	_check(disabled_error == OK, "disabled player settings file can be reloaded")
	_check(not bool(saved_disabled.get_value("gameplay", "hero_abilities_enabled_v2", true)), "disabled state persists in v2 settings")
	_check(not Catalog.is_feature_enabled(), "turning checkbox off disables abilities")

	GameSettings.set_hero_abilities_enabled(original_preference)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, original_project_gate)
	if is_instance_valid(panel):
		panel.queue_free()
	print("All %d hero ability settings checks passed." % checks)
	get_tree().quit(0 if failures == 0 else 1)
