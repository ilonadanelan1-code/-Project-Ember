extends Node3D

const CombatScene = preload("res://scenes/combat_test.tscn")
const Estimator = preload("res://scripts/battle_estimator.gd")
const AutoResolver = preload("res://scripts/battle_auto_resolver.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const BattleUnitScript = preload("res://scripts/battle_unit.gd")
const HeroAbilityCatalog = preload("res://scripts/hero_ability_catalog.gd")
const HeroAbilityPolicy = preload("res://scripts/hero_ability_battle_policy.gd")

const MAX_FRAMES_PER_BATTLE := 2400
const SIMULATION_TIME_SCALE := 4.0
const PLAYER_ABILITY_DECISION_FRAMES := 5
const CASES: Array[Dictionary] = [
	{"id":"equal_infantry", "player":["melee","melee","melee","melee"], "enemy":["melee","melee","melee","melee"], "p_hp":1.0, "e_hp":1.0, "p_xp":0, "e_xp":0},
	{"id":"archers_vs_line", "player":["ranged","ranged","ranged","ranged","melee","melee"], "enemy":["melee","melee","melee","melee","spear"], "p_hp":1.0, "e_hp":1.0, "p_xp":40, "e_xp":0},
	{"id":"cavalry_vs_spears", "player":["cavalry","cavalry","cavalry","cavalry"], "enemy":["spear","spear","spear","spear","melee"], "p_hp":1.0, "e_hp":1.0, "p_xp":40, "e_xp":40},
	{"id":"mixed_armies", "player":["melee","melee","ranged","spear","cavalry"], "enemy":["melee","ranged","ranged","spear","cavalry"], "p_hp":0.9, "e_hp":0.9, "p_xp":80, "e_xp":80},
	{"id":"player_larger_force", "player":["melee","melee","melee","ranged","ranged","spear","cavalry"], "enemy":["melee","melee","spear"], "p_hp":1.0, "e_hp":1.0, "p_xp":80, "e_xp":0},
	{"id":"enemy_larger_force", "player":["melee","melee","spear"], "enemy":["melee","melee","melee","ranged","ranged","spear","cavalry"], "p_hp":1.0, "e_hp":1.0, "p_xp":0, "e_xp":80},
	{"id":"weak_player", "player":["melee","melee","ranged"], "enemy":["melee","melee","melee","melee","spear","ranged"], "p_hp":0.5, "e_hp":1.0, "p_xp":0, "e_xp":120},
	{"id":"weak_enemy", "player":["melee","melee","melee","spear","ranged","cavalry"], "enemy":["melee","melee","ranged"], "p_hp":1.0, "e_hp":0.5, "p_xp":120, "e_xp":0},
]

var _checks := 0
var _failures := 0
var _active_combat: Node3D
var _player_live_ability_uses := 0
var _enemy_live_ability_uses := 0
var _scene_player_wins := 0
var _scene_player_survival_sum := 0.0
var _auto_player_survival_sum := 0.0
var _forecast_chance_sum := 0.0
var _forecast_low_sum := 0.0
var _forecast_high_sum := 0.0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		push_error("TEST FAILED: " + label)


func _run() -> void:
	var original_enabled := bool(GameSettings.hero_abilities_enabled)
	var original_project_gate := bool(ProjectSettings.get_setting(HeroAbilityCatalog.FEATURE_SETTING, false))
	GameSettings.set_hero_abilities_enabled(true)
	ProjectSettings.set_setting(HeroAbilityCatalog.FEATURE_SETTING, true)
	Engine.time_scale = 1.0
	get_tree().paused = false
	CampaignState.new_campaign(false, 20261130)
	CampaignState.turn_number = 31
	print("TACTICAL_SCENE_ABILITIES_ON_START|profiles=%d|orientations=2|abilities=on|turn=31" % CASES.size())

	var zero_upgrades := {"melee":0, "ranged":0, "spear":0, "cavalry":0}
	for profile_index in range(CASES.size()):
		var profile: Dictionary = CASES[profile_index]
		for orientation in range(2):
			var mirrored := orientation == 1
			var player_roles: Array = profile["enemy"] if mirrored else profile["player"]
			var enemy_roles: Array = profile["player"] if mirrored else profile["enemy"]
			var player_health := float(profile["e_hp"] if mirrored else profile["p_hp"])
			var enemy_health := float(profile["p_hp"] if mirrored else profile["e_hp"])
			var player_xp := int(profile["e_xp"] if mirrored else profile["p_xp"])
			var enemy_xp := int(profile["p_xp"] if mirrored else profile["e_xp"])
			var player_units := _build_units(player_roles, player_health, player_xp)
			var enemy_units := _build_units(enemy_roles, enemy_health, enemy_xp)
			var player_hero := _make_hero("ability-player-%s-%d" % [profile["id"], orientation], {"leadership":3, "tactics":2, "might":2})
			var enemy_hero := _make_hero("ability-enemy-%s-%d" % [profile["id"], orientation], {"leadership":0, "tactics":0, "might":0})
			var enemy_ability_hero := HeroAbilityPolicy.build_enemy_battle_hero_record(enemy_hero, CampaignState.turn_number)

			CampaignState.player_units = player_units.duplicate(true)
			CampaignState.enemy_units = enemy_units.duplicate(true)
			CampaignState.player_hero = player_hero.duplicate(true)
			CampaignState.enemy_hero = enemy_hero.duplicate(true)
			CampaignState.battle_target_type = "kingdom"
			CampaignState.battle_kingdom_id = 0
			CampaignState.battle_territory_armor_bonus = 0.0
			CampaignState.battlefield_biome_id = "grassland"
			CampaignState.battlefield_seed = 20261130 + profile_index
			CampaignState.army_upgrades = zero_upgrades.duplicate(true)
			CampaignState._prevent_save_overwrite = true
			CampaignState.battle_in_progress = true
			CampaignState._sync_selected_player_army_from_legacy()

			var player_stats: Dictionary = CampaignState.get_hero_combat_stats(player_hero)
			var enemy_stats: Dictionary = CampaignState.get_hero_combat_stats(enemy_hero)
			var estimate: Dictionary = Estimator.estimate(
				player_units, enemy_units, player_hero, enemy_ability_hero,
				player_stats, enemy_stats, zero_upgrades, zero_upgrades,
				"grassland", 0.0, true
			)
			var auto_result: Dictionary = AutoResolver.resolve(
				player_units, enemy_units, player_hero, enemy_ability_hero,
				player_stats, enemy_stats, estimate, true
			)
			_check(
				bool(estimate.get("valid", false))
				and bool(estimate.get("abilities_enabled", false))
				and int(estimate.get("player_ability_profile", {}).get("activation_count", 0)) > 0
				and int(estimate.get("enemy_ability_profile", {}).get("activation_count", 0)) > 0,
				"%s/%d: ability-enabled forecast schedules abilities for both commanders" % [str(profile["id"]), orientation]
			)
			_check(
				bool(auto_result.get("valid", false))
				and bool(auto_result.get("stats", {}).get("abilities_enabled", false)),
				"%s/%d: auto-resolution retains the ability-enabled forecast" % [str(profile["id"]), orientation]
			)

			seed(CampaignState.battlefield_seed)
			_active_combat = CombatScene.instantiate() as Node3D
			add_child(_active_combat)
			CampaignState.battle_in_progress = false
			await get_tree().process_frame
			await get_tree().physics_frame
			await get_tree().process_frame

			var player_system: Variant = _active_combat.get("_hero_ability_system")
			var enemy_system: Variant = _active_combat.get("_enemy_hero_ability_system")
			# Match the test-only symmetric AI adapter used by the OFF benchmark.
			# In production, team 1 receives a wider auto-engagement radius; the
			# adapter removes that side bias so mirrored ON cases are comparable.
			for unit_node in get_tree().get_nodes_in_group("battle_units"):
				if unit_node is BattleUnit and not unit_node.is_queued_for_deletion():
					(unit_node as BattleUnit).detection_range = 32.0
			_check(
				is_instance_valid(player_system) and is_instance_valid(enemy_system),
				"%s/%d: live tactical scene creates independent player and enemy ability systems" % [str(profile["id"]), orientation]
			)
			var actual_initial_player := int(_active_combat.call("_count_team", 0))
			var actual_initial_enemy := int(_active_combat.call("_count_team", 1))
			_check(
				actual_initial_player == player_units.size() + 1 and actual_initial_enemy == enemy_units.size() + 1,
				"%s/%d: real tactical scene spawns both armies and commanders" % [str(profile["id"]), orientation]
			)

			Engine.time_scale = SIMULATION_TIME_SCALE
			var frames := 0
			while not bool(_active_combat.get("_game_over")) and frames < MAX_FRAMES_PER_BATTLE:
				if frames % PLAYER_ABILITY_DECISION_FRAMES == 0:
					_mirror_player_auto_behaviors()
				await get_tree().physics_frame
				frames += 1
			Engine.time_scale = 1.0

			if not bool(_active_combat.get("_game_over")):
				_check(false, "%s/%d: ability-enabled tactical scene completes within %d physics frames" % [
					str(profile["id"]), orientation, MAX_FRAMES_PER_BATTLE
				])
				_active_combat.queue_free()
				await get_tree().process_frame
				await get_tree().physics_frame
				_active_combat = null
				continue

			var scene_player_units: Array = _active_combat.call("_collect_survivors", 0)
			var scene_enemy_units: Array = _active_combat.call("_collect_survivors", 1)
			var player_commander = _active_combat.call("_get_commander", 0)
			var enemy_commander = _active_combat.call("_get_commander", 1)
			var scene_player_count := scene_player_units.size()
			var scene_enemy_count := scene_enemy_units.size()
			if is_instance_valid(player_commander) and float(player_commander.get("health")) > 0.0:
				scene_player_count += 1
			if is_instance_valid(enemy_commander) and float(enemy_commander.get("health")) > 0.0:
				scene_enemy_count += 1

			var auto_player_units: Array = auto_result.get("player_survivors", [])
			var auto_enemy_units: Array = auto_result.get("enemy_survivors", [])
			var auto_player_count := auto_player_units.size() + (1 if float(auto_result.get("player_commander_health", -1.0)) > 0.0 else 0)
			var auto_enemy_count := auto_enemy_units.size() + (1 if float(auto_result.get("enemy_commander_health", -1.0)) > 0.0 else 0)
			var initial_player := float(player_units.size() + 1)
			var initial_enemy := float(enemy_units.size() + 1)
			var scene_player_rate := float(scene_player_count) / initial_player
			var auto_player_rate := float(auto_player_count) / initial_player
			var scene_enemy_rate := float(scene_enemy_count) / initial_enemy
			var auto_enemy_rate := float(auto_enemy_count) / initial_enemy
			var player_delta := auto_player_rate - scene_player_rate
			var enemy_delta := auto_enemy_rate - scene_enemy_rate
			_check(
				absf(player_delta) <= 0.25 and absf(enemy_delta) <= 0.25,
				"%s/%d: ability-enabled auto survival stays within a one-troop-equivalent tolerance (player=%+.4f enemy=%+.4f)" % [
					str(profile["id"]), orientation, player_delta, enemy_delta
				]
			)
			var auto_victory := bool(auto_result.get("victory", false))
			_check(
				auto_victory == (scene_enemy_count == 0 and scene_player_count > 0),
				"%s/%d: auto and live ability-enabled tactical combat agree on battle winner" % [
					str(profile["id"]), orientation
				]
			)
			var player_remaining_ratio := float(estimate.get("player_remaining_ratio", 0.0))
			var enemy_remaining_ratio := float(estimate.get("enemy_remaining_ratio", 0.0))
			var player_expected_profile: Dictionary = estimate.get("player_ability_profile", {})
			var enemy_expected_profile: Dictionary = estimate.get("enemy_ability_profile", {})
			var forecast_chance := float(estimate.get("player_win_chance", 50.0))
			var forecast_low := float(estimate.get("confidence_low", maxf(0.0, forecast_chance - 12.0)))
			var forecast_high := float(estimate.get("confidence_high", minf(100.0, forecast_chance + 12.0)))
			var scene_player_won := scene_enemy_count == 0 and scene_player_count > 0
			if scene_player_won:
				_scene_player_wins += 1
			_scene_player_survival_sum += scene_player_rate
			_auto_player_survival_sum += auto_player_rate
			_forecast_chance_sum += forecast_chance
			_forecast_low_sum += forecast_low
			_forecast_high_sum += forecast_high

			var player_uses := _get_live_ability_uses(player_system)
			var enemy_uses := _get_live_ability_uses(enemy_system)
			_player_live_ability_uses += player_uses
			_enemy_live_ability_uses += enemy_uses
			print("TACTICAL_SCENE_ABILITIES_ON_CASE|profile=%s|orientation=%d|scene_player_survival=%.4f|auto_player_survival=%.4f|scene_enemy_survival=%.4f|auto_enemy_survival=%.4f|player_delta=%+.4f|enemy_delta=%+.4f|player_remaining_ratio=%.4f|enemy_remaining_ratio=%.4f|player_expected_activations=%d|enemy_expected_activations=%d|scene_victory=%s|auto_victory=%s|player_live_uses=%d|enemy_live_uses=%d|forecast_chance=%.2f|confidence_low=%.2f|confidence_high=%.2f|frames=%d" % [
				str(profile["id"]), orientation, scene_player_rate, auto_player_rate,
				scene_enemy_rate, auto_enemy_rate, player_delta, enemy_delta,
				player_remaining_ratio, enemy_remaining_ratio,
				int(player_expected_profile.get("activation_count", 0)),
				int(enemy_expected_profile.get("activation_count", 0)),
				str(scene_player_won), str(auto_victory),
				player_uses, enemy_uses, forecast_chance, forecast_low, forecast_high, frames
			])

			_active_combat.queue_free()
			await get_tree().process_frame
			await get_tree().physics_frame
			await get_tree().process_frame
			_active_combat = null
			_check(
				get_tree().get_nodes_in_group("battle_units").is_empty(),
				"%s/%d: ability-enabled scene units are cleaned before next case" % [str(profile["id"]), orientation]
			)

	var scenario_count := CASES.size() * 2
	var scene_win_rate := 100.0 * float(_scene_player_wins) / float(maxi(scenario_count, 1))
	var average_forecast_low := _forecast_low_sum / float(maxi(scenario_count, 1))
	var average_forecast_high := _forecast_high_sum / float(maxi(scenario_count, 1))
	var forecast_corridor_pass := scene_win_rate >= average_forecast_low and scene_win_rate <= average_forecast_high
	_check(_player_live_ability_uses > 0, "player commander actually activates at least one ability during live tactical combat")
	_check(_enemy_live_ability_uses > 0, "enemy commander actually activates at least one ability during live tactical combat")
	_check(forecast_corridor_pass, "ability-enabled real-scene win rate remains inside the forecast confidence corridor")
	print("TACTICAL_SCENE_ABILITIES_ON_SUMMARY|pairs=%d|scene_player_wins=%d|scene_win_rate=%.2f|avg_auto_player_survival=%.4f|avg_scene_player_survival=%.4f|player_live_uses=%d|enemy_live_uses=%d|confidence_low=%.2f|confidence_high=%.2f|corridor=%s|checks=%d|failures=%d" % [
		scenario_count, _scene_player_wins, scene_win_rate,
		_auto_player_survival_sum / float(maxi(scenario_count, 1)),
		_scene_player_survival_sum / float(maxi(scenario_count, 1)),
		_player_live_ability_uses, _enemy_live_ability_uses,
		average_forecast_low, average_forecast_high,
		"pass" if forecast_corridor_pass else "fail", _checks, _failures
	])
	Engine.time_scale = 1.0
	get_tree().paused = false
	CampaignState.battle_in_progress = false
	CampaignState._prevent_save_overwrite = false
	GameSettings.set_hero_abilities_enabled(original_enabled)
	ProjectSettings.set_setting(HeroAbilityCatalog.FEATURE_SETTING, original_project_gate)
	if _failures > 0:
		push_error("Ability-enabled tactical vs auto benchmark failed: %d/%d" % [_failures, _checks])
	else:
		print("All ability-enabled tactical vs auto checks passed.")
	get_tree().quit(1 if _failures > 0 else 0)


func _mirror_player_auto_behaviors() -> void:
	var all_units := get_tree().get_nodes_in_group("battle_units")
	for node in all_units:
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var unit := node as BattleUnit
		if unit.team != 0 or unit.health <= 0.0:
			continue
		if unit.role == BattleUnitScript.UnitRole.COMMANDER:
			_try_player_commander_ability(unit, all_units)
			continue
		if int(unit.get("_order_mode")) == int(BattleUnitScript.OrderMode.AUTO) \
				and float(unit.get("_retreat_cooldown_timer")) <= 0.0 \
				and unit.health <= unit.max_health * 0.22:
			unit.order_retreat()
			unit.set("_retreat_reengage_after_arrival", true)


func _try_player_commander_ability(commander: BattleUnit, all_units: Array) -> void:
	var ability_system: Variant = _active_combat.get("_hero_ability_system")
	if not is_instance_valid(ability_system):
		return
	var own_units: Array = []
	var enemy_units: Array = []
	for value in all_units:
		if not value is BattleUnit or value.is_queued_for_deletion() or value.health <= 0.0:
			continue
		var unit := value as BattleUnit
		if unit.team == 0:
			own_units.append(unit)
		else:
			enemy_units.append(unit)
	var ability_id := HeroAbilityPolicy.choose_live_activation(commander, ability_system, own_units, enemy_units)
	if ability_id.is_empty():
		return
	if ability_system.activate(ability_id, commander, all_units):
		commander.play_commander_ability_animation(ability_id)


func _get_live_ability_uses(system: Variant) -> int:
	if not is_instance_valid(system):
		return 0
	var total := 0
	for ability_id in HeroAbilityCatalog.get_ability_ids():
		total += int(system.get_uses(ability_id))
	return total


func _build_units(roles: Array, health_ratio: float, experience: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for role_value in roles:
		var role := str(role_value)
		var data := UnitCatalog.get_data(role)
		var maximum := maxf(1.0, float(data.get("max_health", 1.0)))
		result.append({"role":role, "health":maximum * clampf(health_ratio, 0.01, 1.0), "experience":experience})
	return result


func _make_hero(hero_id: String, skills: Dictionary) -> Dictionary:
	var hero: Dictionary = CampaignState.call("_make_hero_record", hero_id, "Headless ability benchmark")
	hero["id"] = hero_id
	hero["skills"] = skills.duplicate(true)
	hero["health"] = 210.0
	return hero
