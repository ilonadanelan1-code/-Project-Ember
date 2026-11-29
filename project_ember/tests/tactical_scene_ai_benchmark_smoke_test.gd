extends Node

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const EstimatorScript = preload("res://scripts/battle_estimator.gd")
const AutoResolverScript = preload("res://scripts/battle_auto_resolver.gd")
const CombatScene = preload("res://scenes/combat_test.tscn")
const Catalog = preload("res://scripts/hero_ability_catalog.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")

var checks := 0
var failures := 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("TEST FAILED: " + label)


func _hero(hero_id: String) -> Dictionary:
	return {
		"id": hero_id,
		"name": "B2 QA Commander",
		"title": "Test",
		"level": 8,
		"health": 210.0,
		"skills": {"leadership": 3, "tactics": 2, "might": 2},
		"equipment": {"weapon": "", "armor": "", "relic": ""},
		"inventory": [],
	}


func _make_army() -> Array[Dictionary]:
	var roles := ["melee", "melee", "melee", "ranged", "spear", "spear", "cavalry", "melee"]
	var result: Array[Dictionary] = []
	for role_id in roles:
		var data := UnitCatalogScript.get_data(role_id)
		var max_health := float(data.get("max_health", 100.0))
		result.append({
			"role": role_id,
			"health": max_health * 0.78,
			"experience": 40,
			"army_upgrade_rank": 0,
		})
	return result


func _sum_uses(value: Variant) -> int:
	if not value is Dictionary:
		return 0
	var total := 0
	for count in value.values():
		total += int(count)
	return total


func _run() -> void:
	var original_preference := bool(GameSettings.hero_abilities_enabled)
	GameSettings.set_hero_abilities_enabled(true)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, false)
	_check(Catalog.is_feature_enabled(), "device test preference can enable abilities even with project default off")

	var state := get_tree().root.get_node("CampaignState") as CampaignState
	state.new_campaign(false, 20261130)
	state._prevent_save_overwrite = true
	state.player_hero = _hero("b2_player")
	state.enemy_hero = _hero("b2_enemy")
	state.player_units = _make_army()
	state.enemy_units = _make_army()
	state.battle_in_progress = true
	state.battle_target_type = "kingdom"
	state.battle_territory_armor_bonus = 0.0
	state.battlefield_biome_id = "grassland"
	state.battlefield_seed = 20261130

	var player_stats := state.get_hero_combat_stats(state.player_hero)
	var enemy_stats := state.get_hero_combat_stats(state.enemy_hero)
	var estimate := EstimatorScript.estimate(
		state.player_units,
		state.enemy_units,
		state.player_hero,
		state.enemy_hero,
		player_stats,
		enemy_stats,
		state.army_upgrades,
		{},
		"grassland",
		0.0,
		true
	)
	_check(bool(estimate.get("valid", false)), "B2 estimator produces a forecast for the tactical benchmark armies")
	_check(bool(estimate.get("abilities_enabled", false)), "forecast records that the ability feature is enabled")
	var player_profile: Dictionary = estimate.get("player_ability_profile", {})
	var enemy_profile: Dictionary = estimate.get("enemy_ability_profile", {})
	_check(int(player_profile.get("activation_count", 0)) > 0, "forecast schedules expected player-side ability uses")
	_check(int(enemy_profile.get("activation_count", 0)) > 0, "forecast schedules expected enemy-side ability uses")

	var automatic := AutoResolverScript.resolve(
		state.player_units,
		state.enemy_units,
		state.player_hero,
		state.enemy_hero,
		player_stats,
		enemy_stats,
		estimate
	)
	_check(bool(automatic.get("valid", false)), "automatic resolver accepts the B2 forecast")
	var auto_stats: Dictionary = automatic.get("stats", {})
	_check(str(auto_stats.get("resolution_model", "")).contains("expected_hero_abilities"), "auto result is marked with the B2 expected-ability model")

	# This is the real tactical scene, not a stand-in: BattleUnit AI, physics,
	# targeting, attacks, damage, death and the B2 ability systems all run.
	var combat := CombatScene.instantiate()
	combat.set("_headless_qa_mode", true)
	get_tree().root.add_child(combat)
	var completed := false
	for frame in range(12000):
		await get_tree().process_frame
		var report_value: Variant = combat.get("_headless_qa_result")
		if report_value is Dictionary and not (report_value as Dictionary).is_empty():
			completed = true
			break
		if frame > 0 and frame % 3000 == 0:
			print("TACTICAL_SCENE_HEADLESS_PROGRESS|frames=%d|battle_time=%.1f" % [
				frame, float(combat.get("_battle_time")),
			])
	_check(completed, "real combat_test.tscn completes a full AI-vs-AI battle without a window")
	var report: Dictionary = combat.get("_headless_qa_result")
	if completed:
		_check(_sum_uses(report.get("player_ability_uses", {})) > 0, "player-side tactical AI activates abilities through the shared policy")
		_check(_sum_uses(report.get("enemy_ability_uses", {})) > 0, "enemy-side tactical AI activates abilities through the same shared policy")
		var actual_winner := str(report.get("winner", "unknown"))
		var auto_winner := "player" if bool(automatic.get("victory", false)) else "enemy"
		print("TACTICAL_SCENE_VS_AUTO_RESOLVER|scene_winner=%s|auto_winner=%s|scene_player_survivors=%d|auto_player_survivors=%d|scene_enemy_survivors=%d|auto_enemy_survivors=%d|scene_duration=%.2f" % [
			actual_winner,
			auto_winner,
			int(report.get("player_survivors", 0)),
			(automatic.get("player_survivors", []) as Array).size(),
			int(report.get("enemy_survivors", 0)),
			(automatic.get("enemy_survivors", []) as Array).size(),
			float(report.get("duration", 0.0)),
		])
	if is_instance_valid(combat):
		combat.queue_free()
	await get_tree().process_frame
	BattleUnit.headless_benchmark_mode = false
	GameSettings.set_hero_abilities_enabled(original_preference)

	if failures == 0:
		print("All %d tactical scene benchmark checks passed." % checks)
	else:
		push_error("Tactical scene benchmark failed: %d/%d" % [failures, checks])
	get_tree().quit(0 if failures == 0 else 1)
