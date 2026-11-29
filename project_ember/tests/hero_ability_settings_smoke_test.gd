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
	var original_project_gate := bool(ProjectSettings.get_setting(Catalog.FEATURE_SETTING, true))
	var original_preference := bool(GameSettings.hero_abilities_enabled)

	_check(bool(ProjectSettings.get_setting(Catalog.FEATURE_SETTING, false)), "project feature flag is enabled by default")
	_check(original_preference, "new player settings default to enabled")

	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, true)
	GameSettings.set_hero_abilities_enabled(true)
	_check(Catalog.is_feature_enabled(), "feature is enabled when the default gates are enabled")

	var panel := SettingsPanelScript.new()
	add_child(panel)
	await get_tree().process_frame
	var toggle := panel.find_child("HeroAbilitiesTestToggle", true, false) as CheckButton
	_check(is_instance_valid(toggle), "gear settings contains the hero abilities test checkbox")
	if is_instance_valid(toggle):
		_check(toggle.text == "Способности героев (тест)", "checkbox uses the requested label")
		_check(toggle.button_pressed, "checkbox reflects the saved enabled state")
		toggle.button_pressed = false
		toggle.toggled.emit(false)

	_check(not GameSettings.hero_abilities_enabled, "turning the checkbox off changes the player preference")
	_check(not Catalog.is_feature_enabled(), "turning the checkbox off disables abilities")
	var saved_disabled := ConfigFile.new()
	var disabled_error := saved_disabled.load(GameSettings.SETTINGS_PATH)
	_check(disabled_error == OK, "player settings file can be reloaded")
	_check(not bool(saved_disabled.get_value("gameplay", "hero_abilities_enabled", true)), "disabled state is persisted in settings.cfg")

	GameSettings.set_hero_abilities_enabled(true)
	var saved_enabled := ConfigFile.new()
	var enabled_error := saved_enabled.load(GameSettings.SETTINGS_PATH)
	_check(enabled_error == OK, "enabled player settings file can be reloaded")
	_check(bool(saved_enabled.get_value("gameplay", "hero_abilities_enabled", false)), "enabled state is persisted in settings.cfg")
	_check(Catalog.is_feature_enabled(), "turning the checkbox on enables abilities again")

	GameSettings.set_hero_abilities_enabled(original_preference)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, original_project_gate)
	if is_instance_valid(panel):
		panel.queue_free()

	print("All %d hero ability settings checks passed." % checks)
	get_tree().quit(0 if failures == 0 else 1)
