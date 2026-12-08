extends SceneTree

const StateScript = preload("res://scripts/campaign_state.gd")
const Catalog = preload("res://scripts/hero_ability_catalog.gd")
const AbilitySystemScript = preload("res://scripts/hero_ability_system.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("TEST FAILED: " + label)

func _run() -> void:
	var test_settings := ConfigFile.new()
	test_settings.set_value("gameplay", "hero_abilities_enabled_v2", true)
	test_settings.save("user://settings.cfg")
	var main_tree := Engine.get_main_loop() as SceneTree
	var settings_node := main_tree.root.get_node_or_null("GameSettings") if is_instance_valid(main_tree) else null
	if is_instance_valid(settings_node):
		settings_node.call("set_hero_abilities_enabled", true)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, true)
	var state := StateScript.new()
	root.add_child(state)
	state.new_campaign()
	var fallback: Dictionary = state._make_hero_record("Legacy", "Commander")
	var old_hero := {
		"id":"hero_legacy", "kind":"ruler", "name":"Legacy", "title":"Commander",
		"level":4, "experience":18, "skill_points":2,
		"skills":{"leadership":1,"tactics":0,"might":0}, "health":172.0,
		"wounded_turns":0, "equipment":{"weapon":"","armor":"","relic":""}, "inventory":[]
	}
	state.player_hero = state._read_hero_record(old_hero, fallback)
	state.hero_roster = [state.player_hero.duplicate(true)]
	state.active_hero_id = "hero_legacy"
	_check(not state.player_hero.has("ability_resource") and not state.player_hero.has("ability_cooldowns"), "old hero record has no ability fields")
	_check(state.save_campaign(), "old-format hero can be saved")
	state.player_hero["name"] = "Changed"
	_check(state.load_campaign(), "old-format hero can be loaded")
	_check(str(state.player_hero.get("name", "")) == "Legacy", "hero identity survives save and load")
	_check(int(state.player_hero.get("skills", {}).get("leadership", 0)) == 1, "existing skill ranks survive save and load")
	_check(not state.player_hero.has("ability_resource") and not state.player_hero.has("ability_cooldowns") and not state.player_hero.has("ability_uses"), "loaded record still requires no new ability fields")
	_check(StateScript.SAVE_VERSION == 1, "save schema version remains 1")
	var system := AbilitySystemScript.new()
	system.begin_battle(state.player_hero)
	_check(is_equal_approx(system.resource, Catalog.RESOURCE_INITIAL), "battle resource is transient and recreated from constants")
	_check(not state.player_hero.has("ability_resource"), "battle resource never mutates the saved hero")
	state.queue_free()
	await process_frame
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if failures > 0:
		print("hero ability save compatibility failed: %d" % failures)
	else:
		print("All hero ability save compatibility tests passed.")
	quit(1 if failures > 0 else 0)
