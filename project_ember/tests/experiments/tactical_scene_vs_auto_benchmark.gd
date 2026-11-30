extends Node3D

const CombatScene = preload("res://scenes/combat_test.tscn")
const Estimator = preload("res://scripts/battle_estimator.gd")
const AutoResolver = preload("res://scripts/battle_auto_resolver.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const BattleUnitScript = preload("res://scripts/battle_unit.gd")
const BalanceCatalogScript = preload("res://scripts/battle_balance_catalog.gd")

const MAX_FRAMES_PER_BATTLE := 2400
const SIMULATION_TIME_SCALE := 4.0
const CALIBRATION_SWEEP: Array[float] = [0.35, 0.40, 0.45, 0.50, 0.55, 0.60, 0.65, 0.70, 0.75, 0.85, 1.00, 1.10, 1.25, 1.50]
const MAX_SCENARIO_SURVIVAL_DELTA := 0.25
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
	ProjectSettings.set_setting("ember_features/hero_abilities_enabled", false)
	GameSettings.set_hero_abilities_enabled(false)
	Engine.time_scale = 1.0
	get_tree().paused = false
	var mode_summaries: Dictionary = {}
	var calibration_sums: Dictionary = {}
	for candidate in CALIBRATION_SWEEP:
		calibration_sums["%.2f" % candidate] = 0.0
	var calibration_pairs := 0
	print("TACTICAL_SCENE_VS_AUTO_START|profiles=%d|orientations=2|modes=symmetric,asymmetric|abilities=off" % CASES.size())

	for mode_id in ["symmetric", "asymmetric"]:
		var scenario_count := 0
		var player_delta_sum := 0.0
		var auto_player_sum := 0.0
		var raw_auto_player_sum := 0.0
		var scene_player_sum := 0.0
		var auto_total_sum := 0.0
		var scene_total_sum := 0.0
		var forecast_chance_sum := 0.0
		var forecast_low_sum := 0.0
		var forecast_high_sum := 0.0
		var scene_player_wins := 0
		print("TACTICAL_SCENE_VS_AUTO_MODE_START|mode=%s|profiles=%d|orientations=2" % [mode_id, CASES.size()])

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
				var player_hero := _make_hero("scene-player-%s-%d" % [profile["id"], orientation])
				var enemy_hero := _make_hero("scene-enemy-%s-%d" % [profile["id"], orientation])
				var zero_upgrades := {"melee":0, "ranged":0, "spear":0, "cavalry":0}

				CampaignState.player_units = player_units.duplicate(true)
				CampaignState.enemy_units = enemy_units.duplicate(true)
				CampaignState.player_hero = player_hero.duplicate(true)
				CampaignState.enemy_hero = enemy_hero.duplicate(true)
				CampaignState.battle_target_type = "kingdom"
				CampaignState.battle_kingdom_id = 0
				CampaignState.battle_territory_armor_bonus = 0.0
				CampaignState.battlefield_biome_id = "grassland"
				CampaignState.battlefield_seed = 841207 + profile_index
				CampaignState.army_upgrades = zero_upgrades.duplicate(true)
				CampaignState._prevent_save_overwrite = true
				CampaignState.battle_in_progress = true

				var player_stats: Dictionary = CampaignState.get_hero_combat_stats(player_hero)
				var enemy_stats: Dictionary = CampaignState.get_hero_combat_stats(enemy_hero)
				var estimate: Dictionary = Estimator.estimate(
					player_units, enemy_units, player_hero, enemy_hero,
					player_stats, enemy_stats, zero_upgrades, zero_upgrades,
					"grassland", 0.0, false
				)
				var auto_raw_result: Dictionary = AutoResolver.resolve(
					player_units, enemy_units, player_hero, enemy_hero,
					player_stats, enemy_stats, estimate
				)
				var auto_result: Dictionary = AutoResolver.resolve(
					player_units, enemy_units, player_hero, enemy_hero,
					player_stats, enemy_stats, estimate, true
				)
				_check(bool(estimate.get("valid", false)) and bool(auto_raw_result.get("valid", false)) and bool(auto_result.get("valid", false)),
					"%s/%s/%d: autobattle forecast is valid" % [str(profile["id"]), mode_id, orientation])

				# Use the same RNG seed for a profile/orientation in both modes.
				# The symmetric adapter is the only mode difference.
				seed(CampaignState.battlefield_seed)
				_active_combat = CombatScene.instantiate() as Node3D
				add_child(_active_combat)
				CampaignState.battle_in_progress = false
				await get_tree().process_frame
				await get_tree().physics_frame
				if mode_id == "symmetric":
					_configure_symmetric_test_ai()
				else:
					for node in get_tree().get_nodes_in_group("battle_units"):
						if node is BattleUnit and not node.is_queued_for_deletion():
							var unit := node as BattleUnit
							_check(int(unit.get("_order_mode")) == int(BattleUnitScript.OrderMode.AUTO),
								"asymmetric production rule: team %d starts in AUTO" % unit.team)

				var actual_initial_player := int(_active_combat.call("_count_team", 0))
				var actual_initial_enemy := int(_active_combat.call("_count_team", 1))
				_check(actual_initial_player == player_units.size() + 1 and actual_initial_enemy == enemy_units.size() + 1,
					"%s/%s/%d: real combat_test.tscn spawned both armies and commanders" % [str(profile["id"]), mode_id, orientation])

				Engine.time_scale = SIMULATION_TIME_SCALE
				var frames := 0
				while not bool(_active_combat.get("_game_over")) and frames < MAX_FRAMES_PER_BATTLE:
					if mode_id == "symmetric":
						_mirror_team_zero_auto_behaviors()
					await get_tree().physics_frame
					frames += 1
				Engine.time_scale = 1.0
				if not bool(_active_combat.get("_game_over")):
					_log_timed_out_battle(str(profile["id"]), mode_id, orientation, frames)
					_check(false, "%s/%s/%d: real tactical scene reaches a result within %d physics frames" % [
						str(profile["id"]), mode_id, orientation, MAX_FRAMES_PER_BATTLE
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
				var raw_auto_player_units: Array = auto_raw_result.get("player_survivors", [])
				var auto_enemy_units: Array = auto_result.get("enemy_survivors", [])
				var auto_player_count := auto_player_units.size() + (1 if float(auto_result.get("player_commander_health", -1.0)) > 0.0 else 0)
				var auto_enemy_count := auto_enemy_units.size() + (1 if float(auto_result.get("enemy_commander_health", -1.0)) > 0.0 else 0)
				var initial_player := float(player_units.size() + 1)
				var initial_enemy := float(enemy_units.size() + 1)
				var scene_player_rate := float(scene_player_count) / initial_player
				var scene_enemy_rate := float(scene_enemy_count) / initial_enemy
				var auto_player_rate := float(auto_player_count) / initial_player
				var raw_auto_player_count := raw_auto_player_units.size() + (1 if float(auto_raw_result.get("player_commander_health", -1.0)) > 0.0 else 0)
				var raw_auto_player_rate := float(raw_auto_player_count) / initial_player
				var auto_enemy_rate := float(auto_enemy_count) / initial_enemy
				var player_delta := auto_player_rate - scene_player_rate
				if mode_id == "asymmetric":
					_check(
						absf(player_delta) <= MAX_SCENARIO_SURVIVAL_DELTA,
						"%s/%d: calibrated auto survival stays within one-troop-equivalent tolerance (delta=%+.4f)" % [
							str(profile["id"]), orientation, player_delta
						]
					)
				var player_remaining_ratio := clampf(float(estimate.get("player_remaining_ratio", 0.0)), 0.0, 1.0)
				var forecast_chance := float(estimate.get("player_win_chance", 50.0))
				var forecast_low := float(estimate.get("confidence_low", maxf(0.0, forecast_chance - 12.0)))
				var forecast_high := float(estimate.get("confidence_high", minf(100.0, forecast_chance + 12.0)))
				var scene_player_won := scene_enemy_count == 0 and scene_player_count > 0
				forecast_chance_sum += forecast_chance
				forecast_low_sum += forecast_low
				forecast_high_sum += forecast_high
				if scene_player_won:
					scene_player_wins += 1
				if mode_id == "asymmetric":
					calibration_pairs += 1
					var raw_unit_losses := player_units.size() - raw_auto_player_units.size()
					for candidate in CALIBRATION_SWEEP:
						var candidate_loss_multiplier := AutoResolver._get_matchup_loss_multiplier(player_units, enemy_units, candidate)
						var scaled_unit_losses := roundi((1.0 - player_remaining_ratio) * float(player_units.size()) * candidate_loss_multiplier)
						var calibrated_unit_losses := clampi(maxi(raw_unit_losses, scaled_unit_losses), 0, player_units.size())
						var calibrated_commander := 1 if float(auto_raw_result.get("player_commander_health", -1.0)) > 0.0 else 0
						var candidate_survival := float(player_units.size() - calibrated_unit_losses + calibrated_commander) / float(player_units.size() + 1)
						var candidate_key := "%.2f" % candidate
						calibration_sums[candidate_key] = float(calibration_sums.get(candidate_key, 0.0)) + candidate_survival
				player_delta_sum += player_delta
				auto_player_sum += auto_player_rate
				raw_auto_player_sum += raw_auto_player_rate
				scene_player_sum += scene_player_rate
				auto_total_sum += auto_player_rate + auto_enemy_rate
				scene_total_sum += scene_player_rate + scene_enemy_rate
				print("TACTICAL_SCENE_VS_AUTO_CASE|mode=%s|profile=%s|orientation=%d|scene_player_survival=%.4f|auto_player_survival=%.4f|raw_auto_player_survival=%.4f|player_delta=%+.4f|loss_multiplier=%.2f|player_loss_multiplier=%.2f|enemy_loss_multiplier=%.2f|player_remaining_ratio=%.4f|forecast_chance=%.2f|confidence_low=%.2f|confidence_high=%.2f|scene_enemy_survival=%.4f|auto_enemy_survival=%.4f|scene_victory=%s|auto_victory=%s|frames=%d" % [
					mode_id, str(profile["id"]), orientation,
					scene_player_rate, auto_player_rate, raw_auto_player_rate, player_delta,
					float(auto_result.get("stats", {}).get("loss_multiplier", 1.0)),
					float(auto_result.get("stats", {}).get("player_loss_multiplier", 1.0)),
					float(auto_result.get("stats", {}).get("enemy_loss_multiplier", 1.0)),
					player_remaining_ratio, forecast_chance, forecast_low, forecast_high,
					scene_enemy_rate, auto_enemy_rate,
					str(scene_player_won),
					str(bool(auto_result.get("victory", false))), frames,
				])
				scenario_count += 1

				_active_combat.queue_free()
				await get_tree().process_frame
				await get_tree().physics_frame
				await get_tree().process_frame
				_active_combat = null
				_check(get_tree().get_nodes_in_group("battle_units").is_empty(),
					"%s/%s/%d: tactical scene units are cleaned before next case" % [str(profile["id"]), mode_id, orientation])

		var average_player_delta := player_delta_sum / float(maxi(scenario_count, 1))
		var average_auto_player := auto_player_sum / float(maxi(scenario_count, 1))
		var average_raw_auto_player := raw_auto_player_sum / float(maxi(scenario_count, 1))
		var average_scene_player := scene_player_sum / float(maxi(scenario_count, 1))
		var average_auto_total := auto_total_sum / float(maxi(scenario_count, 1))
		var average_scene_total := scene_total_sum / float(maxi(scenario_count, 1))
		var average_forecast_chance := forecast_chance_sum / float(maxi(scenario_count, 1))
		var average_forecast_low := forecast_low_sum / float(maxi(scenario_count, 1))
		var average_forecast_high := forecast_high_sum / float(maxi(scenario_count, 1))
		var observed_scene_win_rate := 100.0 * float(scene_player_wins) / float(maxi(scenario_count, 1))
		var forecast_corridor_pass := observed_scene_win_rate >= average_forecast_low and observed_scene_win_rate <= average_forecast_high
		var criterion_pass := average_player_delta <= 0.000001
		_check(scenario_count == CASES.size() * 2, "%s mode completes all profiles in both orientations" % mode_id)
		print("TACTICAL_SCENE_VS_AUTO_SUMMARY|mode=%s|pairs=%d|avg_scene_player_survival=%.4f|avg_auto_player_survival=%.4f|avg_raw_auto_player_survival=%.4f|avg_player_delta=%+.4f|loss_multiplier=%.2f|avg_scene_total_survival=%.4f|avg_auto_total_survival=%.4f|criterion=%s" % [
			mode_id, scenario_count, average_scene_player, average_auto_player, average_raw_auto_player, average_player_delta, BalanceCatalogScript.AUTO_BATTLE_LOSS_MULTIPLIER,
			average_scene_total / 2.0, average_auto_total / 2.0, "pass" if criterion_pass else "fail",
		])
		print("TACTICAL_SCENE_FORECAST_CORRIDOR|mode=%s|scene_win_rate=%.2f|forecast_avg=%.2f|confidence_low=%.2f|confidence_high=%.2f|corridor=%s" % [
			mode_id, observed_scene_win_rate, average_forecast_chance, average_forecast_low, average_forecast_high,
			"pass" if forecast_corridor_pass else "fail",
		])
		var complete_token := "TACTICAL_SCENE_VS_AUTO_SYMMETRIC_COMPLETE" if mode_id == "symmetric" else "TACTICAL_SCENE_VS_AUTO_ASYMMETRIC_COMPLETE"
		print("%s|pairs=%d|profiles=%d|orientations=2|criterion=%s|avg_scene_player=%.4f|avg_auto_player=%.4f|avg_delta=%+.4f" % [
			complete_token, scenario_count, CASES.size(), "pass" if criterion_pass else "fail",
			average_scene_player, average_auto_player, average_player_delta,
		])
		mode_summaries[mode_id] = {
			"pairs": scenario_count,
			"avg_scene_player": average_scene_player,
			"avg_auto_player": average_auto_player,
			"avg_raw_auto_player": average_raw_auto_player,
			"avg_delta": average_player_delta,
			"forecast_corridor_pass": forecast_corridor_pass,
			"criterion_pass": criterion_pass,
		}

	if calibration_pairs > 0:
		var scene_target := float(mode_summaries.get("asymmetric", {}).get("avg_scene_player", 0.0))
		for candidate in CALIBRATION_SWEEP:
			var key := "%.2f" % candidate
			var candidate_average := float(calibration_sums.get(key, 0.0)) / float(calibration_pairs)
			print("TACTICAL_SCENE_CALIBRATION_CANDIDATE|multiplier=%.2f|pairs=%d|avg_scene_player=%.4f|avg_auto_player=%.4f|gap=%+.4f|criterion=%s" % [
				candidate, calibration_pairs, scene_target, candidate_average,
				candidate_average - scene_target, "pass" if candidate_average <= scene_target + 0.000001 else "fail",
			])
	var asymmetric_summary: Dictionary = mode_summaries.get("asymmetric", {})
	var asymmetric_pass := bool(asymmetric_summary.get("criterion_pass", false))
	var asymmetric_corridor_pass := bool(asymmetric_summary.get("forecast_corridor_pass", false))
	var require_asymmetric_pass := OS.get_environment("EMBER_REQUIRE_ASYMMETRIC_PASS") == "1"
	if require_asymmetric_pass:
		_check(asymmetric_pass, "calibrated autobattle preserves no more average player units than the ordinary asymmetric tactical scene")
		_check(asymmetric_corridor_pass, "asymmetric real-scene win rate remains inside the forecast confidence corridor")
	print("TACTICAL_SCENE_VS_AUTO_ALL_COMPLETE|symmetric_pairs=%d|asymmetric_pairs=%d|asymmetric_criterion=%s|asymmetric_forecast_corridor=%s|loss_multiplier=%.2f|strict_asymmetric_gate=%s|checks=%d|failures=%d" % [
		int(mode_summaries.get("symmetric", {}).get("pairs", 0)),
		int(asymmetric_summary.get("pairs", 0)),
		"pass" if asymmetric_pass else "fail",
		"pass" if asymmetric_corridor_pass else "fail",
		BalanceCatalogScript.AUTO_BATTLE_LOSS_MULTIPLIER,
		str(require_asymmetric_pass), _checks, _failures,
	])
	Engine.time_scale = 1.0
	get_tree().paused = false
	CampaignState.battle_in_progress = false
	get_tree().quit(0 if _failures == 0 else 1)


func _log_timed_out_battle(profile_id: String, mode_id: String, orientation: int, frames: int) -> void:
	var live_units: Array = get_tree().get_nodes_in_group("battle_units")
	var player_count := int(_active_combat.call("_count_team", 0))
	var enemy_count := int(_active_combat.call("_count_team", 1))
	print(
		"TACTICAL_SCENE_TIMEOUT|mode=%s|profile=%s|orientation=%d|frames=%d|battle_time=%.2f|player_live=%d|enemy_live=%d|units=%d"
		% [mode_id, profile_id, orientation, frames, float(_active_combat.get("_battle_time")), player_count, enemy_count, live_units.size()]
	)
	for node in live_units:
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var unit := node as BattleUnit
		var target_text := "none"
		var target_distance := -1.0
		var target_value: Variant = unit.get("_target")
		if target_value is BattleUnit and is_instance_valid(target_value):
			var target := target_value as BattleUnit
			target_text = "team%d_%s_hp%.1f" % [target.team, str(target.call("_get_role_id")), target.health]
			target_distance = unit.global_position.distance_to(target.global_position)
		var destination: Vector3 = unit.get("_destination")
		print(
			"TACTICAL_SCENE_TIMEOUT_UNIT|team=%d|role=%s|hp=%.1f/%.1f|position=(%.2f,%.2f)|velocity=%.2f|target=%s|target_distance=%.2f|order=%s|detection=%.1f|attack_range=%.1f|preferred_range=%.1f|attack_timer=%.2f|animation_timer=%.2f|retreat_timer=%.2f|destination=(%.2f,%.2f)"
			% [
				unit.team, str(unit.call("_get_role_id")), unit.health, unit.max_health,
				unit.global_position.x, unit.global_position.z, unit.velocity.length(),
				target_text, target_distance, str(unit.get("_order_mode")),
				unit.detection_range, unit.attack_range, unit.preferred_range,
				float(unit.get("_attack_timer")), float(unit.get("_attack_animation_elapsed")),
				float(unit.get("_retreat_cooldown_timer")),
				destination.x, destination.z,
			]
		)


# combat_test.gd intentionally has team-specific AI helpers for the computer side.
# This test-only adapter gives the player side the same engagement radius,
# automatic retreat/re-engagement and legacy Rally trigger, so the benchmark
# compares symmetric AI-vs-AI instead of human-player controls vs computer AI.
# No production combat script is modified.
func _configure_symmetric_test_ai() -> void:
	var all_units := get_tree().get_nodes_in_group("battle_units")
	for node in all_units:
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var unit := node as BattleUnit
		unit.detection_range = 32.0
		_check(int(unit.get("_order_mode")) == int(BattleUnitScript.OrderMode.AUTO),
			"team %d unit starts in the production AUTO order" % unit.team)


func _mirror_team_zero_auto_behaviors() -> void:
	var all_units := get_tree().get_nodes_in_group("battle_units")
	for node in all_units:
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var unit := node as BattleUnit
		if unit.team != 0 or unit.health <= 0.0:
			continue

		if unit.role == BattleUnitScript.UnitRole.COMMANDER:
			_mirror_legacy_auto_rally(unit, all_units)
			continue

		if int(unit.get("_order_mode")) == int(BattleUnitScript.OrderMode.AUTO) \
				and float(unit.get("_retreat_cooldown_timer")) <= 0.0 \
				and unit.health <= unit.max_health * 0.22:
			unit.order_retreat()
			# order_retreat() deliberately treats team 0 as a human-issued retreat.
			# The benchmark mirrors the computer-side AUTO retreat/re-engage policy.
			unit.set("_retreat_reengage_after_arrival", true)


func _mirror_legacy_auto_rally(commander: BattleUnit, all_units: Array) -> void:
	if float(commander.get("rally_cooldown_timer")) > 0.0:
		return
	var radius := 8.0 + float(commander.commander_leadership) * 0.85
	var nearby_allies := 0
	var wounded_allies := 0
	for node in all_units:
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var ally := node as BattleUnit
		if ally.team != 0 or ally.health <= 0.0:
			continue
		if commander.global_position.distance_to(ally.global_position) <= radius:
			nearby_allies += 1
			if ally.health <= ally.max_health * 0.72:
				wounded_allies += 1
	if nearby_allies >= 3 and wounded_allies >= 2:
		commander.activate_rally()
func _build_units(roles: Array, health_ratio: float, experience: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for role_value in roles:
		var role := str(role_value)
		var data := UnitCatalog.get_data(role)
		var maximum := maxf(1.0, float(data.get("max_health", 1.0)))
		result.append({"role":role, "health":maximum * clampf(health_ratio, 0.01, 1.0), "experience":experience})
	return result


func _make_hero(hero_id: String) -> Dictionary:
	var hero: Dictionary = CampaignState.call("_make_hero_record", hero_id, "Headless benchmark")
	hero["id"] = hero_id
	hero["skills"] = {"leadership":0, "tactics":0, "might":0}
	hero["health"] = 210.0
	return hero
