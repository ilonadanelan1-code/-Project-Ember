extends SceneTree

const BattleEstimatorScript = preload("res://scripts/battle_estimator.gd")
const BattleAutoResolverScript = preload("res://scripts/battle_auto_resolver.gd")
const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")
const BattleBalanceCatalogScript = preload("res://scripts/battle_balance_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _hero() -> Dictionary:
	return {"id": "hero_auto_test", "name": "Проверочный командир", "health": 210.0, "level": 1, "skills": {}}


func _hero_stats() -> Dictionary:
	return {
		"max_health": 210.0,
		"attack_damage": 24.0,
		"attack_cooldown": 0.88,
		"armor": 4.0,
		"leadership": 0,
		"tactics": 0,
	}


func _make_units(count: int, role: String = "melee") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var max_health := float(UnitCatalogScript.get_data(role).get("max_health", 100.0))
	for _index in range(count):
		result.append({"role": role, "health": max_health, "experience": 0})
	return result


func _run() -> void:
	var invalid := BattleAutoResolverScript.resolve([], [], {}, {}, {}, {}, {"valid": false})
	_check(not bool(invalid.get("valid", true)), "invalid forecasts are rejected without generating a battle result")

	var strong_player := _make_units(6)
	var weak_enemy := _make_units(1)
	var strong_estimate := BattleEstimatorScript.estimate(
		strong_player, weak_enemy, _hero(), _hero(), _hero_stats(), _hero_stats()
	)
	var strong_resolution := BattleAutoResolverScript.resolve(
		strong_player, weak_enemy, _hero(), _hero(), _hero_stats(), _hero_stats(), strong_estimate
	)
	_check(bool(strong_resolution.get("valid", false)) and bool(strong_resolution.get("victory", false)), "the stronger force wins the deterministic automatic resolution")
	var strong_player_survivors: Array = strong_resolution.get("player_survivors", [])
	var strong_enemy_survivors: Array = strong_resolution.get("enemy_survivors", [])
	_check(not strong_player_survivors.is_empty() and strong_enemy_survivors.is_empty(), "automatic victory retains the winning troops and removes the defeated roster")
	if not strong_player_survivors.is_empty():
		var survivor: Dictionary = strong_player_survivors[0]
		_check(float(survivor.get("health", 125.0)) < 125.0, "survivors retain projected battle damage")
		_check(int(survivor.get("battle_xp_gained", 0)) >= 6 and int(survivor.get("experience", 0)) > 0, "survivors receive battle experience in the same format as tactical combat")
	_check(float(strong_resolution.get("player_commander_health", 0.0)) > 0.0 and is_zero_approx(float(strong_resolution.get("enemy_commander_health", -1.0))), "commander health follows the winning and defeated force ratios")

	# The calibration may eliminate every field unit while leaving a commander
	# alive. The commander is a real tactical combatant and must decide the result.
	var commander_only_estimate := {
		"valid": true,
		"battle_duration": 10.0,
		# Below the 12% field-unit survival threshold, but above zero so
		# the player commander still survives the calibrated battle result.
		"player_remaining_ratio": 0.11,
		"enemy_remaining_ratio": 0.0,
		"player_dps": 50.0,
		"enemy_dps": 40.0,
		"player_total_health": 1000.0,
		"enemy_total_health": 1000.0,
		"player_effective_total_health": 1000.0,
		"enemy_effective_total_health": 1000.0,
		"player_hero_included": true,
		"enemy_hero_included": true,
	}
	var commander_only_resolution := BattleAutoResolverScript.resolve(
		_make_units(5), _make_units(5), _hero(), _hero(), _hero_stats(), _hero_stats(),
		commander_only_estimate, true
	)
	var commander_only_player_survivors: Array = commander_only_resolution.get("player_survivors", [])
	var commander_only_enemy_survivors: Array = commander_only_resolution.get("enemy_survivors", [])
	_check(
		commander_only_player_survivors.is_empty() and commander_only_enemy_survivors.is_empty(),
		"calibrated commander-only fixture has no surviving field units"
	)
	_check(
		float(commander_only_resolution.get("player_commander_health", 0.0)) > 0.0
		and is_zero_approx(float(commander_only_resolution.get("enemy_commander_health", -1.0))),
		"commander-only fixture leaves only the player's commander alive"
	)
	_check(
		bool(commander_only_resolution.get("victory", false))
		and not bool(commander_only_resolution.get("stats", {}).get("mutual_destruction", true)),
		"a surviving commander wins when both field rosters are eliminated"
	)
	# Spear-heavy armies counter cavalry. Their anti-cavalry bonus removes
	# opposing damage sources earlier than the static-DPS estimate can express.
	var spear_counter_army := _make_units(4, "spear")
	spear_counter_army.append_array(_make_units(1, "melee"))
	var cavalry_army := _make_units(4, "cavalry")
	var counter_estimate := {
		"valid": true,
		"battle_duration": 10.0,
		"player_remaining_ratio": 0.1434,
		"enemy_remaining_ratio": 0.0,
		"player_dps": 50.0,
		"enemy_dps": 40.0,
		"player_total_health": 1000.0,
		"enemy_total_health": 1000.0,
		"player_effective_total_health": 1000.0,
		"enemy_effective_total_health": 1000.0,
		"player_hero_included": false,
		"enemy_hero_included": false,
	}
	var counter_calibrated := BattleAutoResolverScript.resolve(
		spear_counter_army, cavalry_army, {}, {}, {}, {}, counter_estimate, true
	)
	var counter_survivors: Array = counter_calibrated.get("player_survivors", [])
	_check(counter_survivors.size() == 3, "spear-heavy force receives the matchup-specific loss relief against cavalry")
	_check(
		is_equal_approx(float(counter_calibrated.get("stats", {}).get("player_loss_multiplier", 1.0)), 0.55),
		"four spears and one melee unit against pure cavalry use the measured 0.55 effective loss multiplier"
	)
	_check(
		is_equal_approx(
			BattleAutoResolverScript._get_matchup_loss_multiplier(cavalry_army, spear_counter_army),
			BattleBalanceCatalogScript.AUTO_BATTLE_LOSS_MULTIPLIER
		),
		"cavalry does not receive spear counter relief when it is the losing force"
	)
	_check(
		is_equal_approx(
			BattleAutoResolverScript._get_matchup_loss_multiplier(_make_units(4, "spear"), _make_units(4, "melee")),
			BattleBalanceCatalogScript.AUTO_BATTLE_LOSS_MULTIPLIER
		),
		"anti-cavalry relief does not change matchups without cavalry"
	)
	var counter_uncalibrated := BattleAutoResolverScript.resolve(
		spear_counter_army, cavalry_army, {}, {}, {}, {}, counter_estimate
	)
	var uncalibrated_counter_survivors: Array = counter_uncalibrated.get("player_survivors", [])
	_check(
		uncalibrated_counter_survivors.size() == spear_counter_army.size(),
		"counter-matchup relief does not alter the legacy uncalibrated resolver path"
	)
	var repeated_resolution := BattleAutoResolverScript.resolve(
		strong_player, weak_enemy, _hero(), _hero(), _hero_stats(), _hero_stats(), strong_estimate
	)
	_check(strong_resolution == repeated_resolution, "the same armies and forecast always produce the same automatic result")

	# Regression for the near-threshold case from mixed_armies: all five
	# field units project just above the 12% survival cutoff. Calibration must
	# not round an additional synthetic casualty upward and remove three units.
	var threshold_player := _make_units(5)
	var threshold_enemy := _make_units(2)
	var threshold_player_health := 0.0
	var threshold_enemy_health := 0.0
	for index in range(threshold_player.size()):
		var unit: Dictionary = threshold_player[index]
		var maximum := float(UnitCatalogScript.get_data(str(unit.get("role", "melee"))).get("max_health", 125.0))
		unit["health"] = maximum * 0.90
		threshold_player[index] = unit
		threshold_player_health += float(unit["health"])
	for unit in threshold_enemy:
		threshold_enemy_health += float(unit.get("health", 0.0))
	var threshold_estimate := {
		"valid": true,
		"battle_duration": 1.0,
		"player_remaining_ratio": 0.1688,
		"enemy_remaining_ratio": 0.0,
		"player_dps": 10.0,
		"enemy_dps": 10.0,
		"player_total_health": threshold_player_health,
		"enemy_total_health": threshold_enemy_health,
		"player_effective_total_health": threshold_player_health,
		"enemy_effective_total_health": threshold_enemy_health,
		"player_hero_included": false,
		"enemy_hero_included": false,
	}
	var threshold_resolution := BattleAutoResolverScript.resolve(
		threshold_player, threshold_enemy, {}, {}, {}, {}, threshold_estimate, true
	)
	_check(
		bool(threshold_resolution.get("valid", false))
		and (threshold_resolution.get("player_survivors", []) as Array).size() == 3,
		"near-threshold calibration rounds down instead of deleting an extra whole troop"
	)

	var weak_player := _make_units(1)
	var reinforced_enemy := _make_units(6)
	var weak_estimate := BattleEstimatorScript.estimate(
		weak_player, reinforced_enemy, _hero(), _hero(), _hero_stats(), _hero_stats()
	)
	var weak_resolution := BattleAutoResolverScript.resolve(
		weak_player, reinforced_enemy, _hero(), _hero(), _hero_stats(), _hero_stats(), weak_estimate
	)
	_check(not bool(weak_resolution.get("victory", true)), "the weaker force loses the deterministic automatic resolution")
	var weak_player_survivors: Array = weak_resolution.get("player_survivors", [])
	var weak_enemy_survivors: Array = weak_resolution.get("enemy_survivors", [])
	_check(weak_player_survivors.is_empty() and not weak_enemy_survivors.is_empty(), "a defeated force is removed while the winning force survives")
	_check(is_zero_approx(float(weak_resolution.get("player_commander_health", -1.0))) and float(weak_resolution.get("enemy_commander_health", 0.0)) > 0.0, "the losing commander receives zero battle health")

	var balanced_player := _make_units(3)
	var balanced_enemy := _make_units(3)
	var balanced_player_copy := balanced_player.duplicate(true)
	var balanced_enemy_copy := balanced_enemy.duplicate(true)
	var balanced_estimate := BattleEstimatorScript.estimate(
		balanced_player, balanced_enemy, _hero(), _hero(), _hero_stats(), _hero_stats()
	)
	var balanced_resolution := BattleAutoResolverScript.resolve(
		balanced_player, balanced_enemy, _hero(), _hero(), _hero_stats(), _hero_stats(), balanced_estimate
	)
	var balanced_player_survivors: Array = balanced_resolution.get("player_survivors", [])
	var balanced_enemy_survivors: Array = balanced_resolution.get("enemy_survivors", [])
	var balanced_stats: Dictionary = balanced_resolution.get("stats", {})
	_check(bool(balanced_stats.get("mutual_destruction", false)), "identical forces resolve as an explicit mutual destruction")
	_check(balanced_player_survivors.is_empty() and balanced_enemy_survivors.is_empty(), "mutual destruction leaves neither field army with survivors")
	_check(balanced_player == balanced_player_copy and balanced_enemy == balanced_enemy_copy, "automatic resolution never mutates its source army records")

	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false)
	state.player_units = _make_units(6)
	var target_id := 0
	var target_kingdom: Dictionary = state.kingdoms[target_id]
	target_kingdom["army"] = _make_units(1)
	target_kingdom["army_cell"] = WorldGeneratorScript.cell_to_array(state.player_cell + Vector2i(1, 0))
	target_kingdom["alive"] = true
	state.kingdoms[target_id] = target_kingdom
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, target_id, "war", state.turn_number)
	var campaign_estimate := state.get_battle_estimate(target_id)
	_check(bool(campaign_estimate.get("available", false)), "CampaignState exposes a valid adjacent field battle to auto-resolution")
	if bool(campaign_estimate.get("available", false)):
		var campaign_result: Dictionary = state.resolve_battle_automatically(target_id)
		_check(bool(campaign_result.get("success", false)), "CampaignState starts and completes an automatic field battle")
		_check(not state.battle_in_progress and bool(state.last_battle_result.get("auto_resolved", false)), "the shared complete_battle path closes and labels the automatic battle")
		_check(state.last_battle_report_pending and int(state.campaign_statistics.get("battles_total", 0)) == 1, "automatic battle updates campaign statistics and queues the ordinary result report")
		var applied_enemy_army: Array = state.kingdoms[target_id].get("army", [])
		_check(state.player_units.size() > 0 and applied_enemy_army.is_empty(), "the automatic result is applied to both campaign army records")
		_check(CampaignStateScript.SAVE_VERSION == 1, "automatic battle preserves the campaign save schema version")
	state.queue_free()

	if _failures == 0:
		print("All %d automatic battle checks passed." % _checks)
	else:
		push_error("Automatic battle checks failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
