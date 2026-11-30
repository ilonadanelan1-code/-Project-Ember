extends SceneTree

const BaselineEstimator = preload("res://tests/fixtures/v043/battle_estimator_baseline.gd")
const BaselineResolver = preload("res://tests/fixtures/v043/battle_auto_resolver_baseline.gd")
const CurrentEstimator = preload("res://scripts/battle_estimator.gd")
const CurrentResolver = preload("res://scripts/battle_auto_resolver.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")

const CASES: Array[Dictionary] = [
	{"id":"small_infantry", "player":["melee","melee","melee"], "enemy":["melee","melee","melee"], "p_hp":1.0, "e_hp":1.0, "p_xp":0, "e_xp":0, "p_skills":{}, "e_skills":{}, "biome":"grassland"},
	{"id":"infantry_swarm", "player":["melee","melee","melee","melee","melee","melee","melee","melee"], "enemy":["melee","melee","spear","spear"], "p_hp":1.0, "e_hp":1.0, "p_xp":40, "e_xp":0, "p_skills":{"leadership":1}, "e_skills":{}, "biome":"woodland"},
	{"id":"archer_line", "player":["ranged","ranged","ranged","ranged","ranged","melee","melee"], "enemy":["melee","melee","melee","spear","cavalry"], "p_hp":1.0, "e_hp":0.9, "p_xp":80, "e_xp":40, "p_skills":{"leadership":3,"tactics":2,"might":2}, "e_skills":{}, "biome":"highlands"},
	{"id":"cavalry_vs_spear", "player":["cavalry","cavalry","cavalry","cavalry","melee"], "enemy":["spear","spear","spear","spear","spear","melee"], "p_hp":0.9, "e_hp":1.0, "p_xp":100, "e_xp":40, "p_skills":{"leadership":3,"tactics":2,"might":2}, "e_skills":{"leadership":1}, "biome":"grassland"},
	{"id":"all_roles", "player":["melee","melee","ranged","ranged","spear","cavalry"], "enemy":["melee","ranged","ranged","spear","spear","cavalry"], "p_hp":0.82, "e_hp":0.93, "p_xp":180, "e_xp":100, "p_skills":{"leadership":3,"tactics":2,"might":2}, "e_skills":{"leadership":1}, "biome":"marsh"},
	{"id":"weak_vs_strong", "player":["melee","melee","ranged"], "enemy":["melee","melee","melee","melee","spear","spear","ranged","ranged","cavalry"], "p_hp":0.55, "e_hp":1.0, "p_xp":0, "e_xp":180, "p_skills":{"leadership":1}, "e_skills":{"leadership":3,"tactics":2,"might":2}, "biome":"woodland"},
]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		push_error("TEST FAILED: " + label)


func _run() -> void:
	print("BATTLE_V043_PARITY_START|baseline=PR23-bdbc6b1|cases=%d" % CASES.size())
	var case_index := 0
	for profile in CASES:
		var player_units := _build_units(profile["player"], float(profile["p_hp"]), int(profile["p_xp"]))
		var enemy_units := _build_units(profile["enemy"], float(profile["e_hp"]), int(profile["e_xp"]))
		var player_hero := _hero("parity-player-%d" % case_index, profile["p_skills"], float(profile["p_hp"]))
		var enemy_hero := _hero("parity-enemy-%d" % case_index, profile["e_skills"], float(profile["e_hp"]))
		var player_stats := _hero_stats(profile["p_skills"])
		var enemy_stats := _hero_stats(profile["e_skills"])
		var player_upgrades := {"melee":1, "ranged":0, "spear":1, "cavalry":0}
		var enemy_upgrades := {"melee":0, "ranged":1, "spear":0, "cavalry":1}
		var biome := str(profile["biome"])

		var old_estimate: Dictionary = BaselineEstimator.estimate(
			player_units, enemy_units, player_hero, enemy_hero,
			player_stats, enemy_stats, player_upgrades, enemy_upgrades, biome, 0.15
		)
		# Deliberately omit the final abilities_enabled parameter: default OFF
		# must retain every v0.43-rc1 forecast value.
		var new_estimate: Dictionary = CurrentEstimator.estimate(
			player_units, enemy_units, player_hero, enemy_hero,
			player_stats, enemy_stats, player_upgrades, enemy_upgrades, biome, 0.15
		)
		_check(bool(old_estimate.get("valid", false)) and bool(new_estimate.get("valid", false)),
			"%s: both baseline and current forecasts are valid" % str(profile["id"]))
		_check(not bool(new_estimate.get("abilities_enabled", true)),
			"%s: omitted feature parameter defaults to OFF" % str(profile["id"]))
		_check(int(new_estimate.get("player_ability_profile", {}).get("activation_count", -1)) == 0
			and int(new_estimate.get("enemy_ability_profile", {}).get("activation_count", -1)) == 0,
			"%s: feature-off policy schedules no activations" % str(profile["id"]))
		_check(_compare_common_dictionary(old_estimate, new_estimate, ["estimate_note"]),
			"%s: all v0.43-rc1 forecast fields match with no numeric drift" % str(profile["id"]))

		var old_resolution: Dictionary = BaselineResolver.resolve(
			player_units, enemy_units, player_hero, enemy_hero,
			player_stats, enemy_stats, old_estimate
		)
		var new_resolution: Dictionary = CurrentResolver.resolve(
			player_units, enemy_units, player_hero, enemy_hero,
			player_stats, enemy_stats, new_estimate
		)
		_check(bool(old_resolution.get("valid", false)) and bool(new_resolution.get("valid", false)),
			"%s: both baseline and current auto-resolutions are valid" % str(profile["id"]))
		_check(_compare_common_dictionary(old_resolution, new_resolution, ["stats"]),
			"%s: v0.43-rc1 auto-resolver outputs match" % str(profile["id"]))
		_check(_compare_common_dictionary(old_resolution.get("stats", {}), new_resolution.get("stats", {}), ["resolution_model"]),
			"%s: every shared auto-resolution statistic matches" % str(profile["id"]))
		print("BATTLE_V043_PARITY_CASE|id=%s|chance=%d|duration=%.2f|player_survivors=%d|enemy_survivors=%d" % [
			str(profile["id"]), int(new_estimate.get("player_win_chance", 0)),
			float(new_estimate.get("battle_duration", 0.0)),
			int(new_estimate.get("player_survivors", 0)),
			int(new_estimate.get("enemy_survivors", 0)),
		])
		case_index += 1

	print("BATTLE_V043_PARITY_COMPLETE|scenarios=%d|checks=%d|failures=%d" % [case_index, _checks, _failures])
	if _failures == 0 and case_index == CASES.size():
		print("All v0.43-rc1 parity checks passed.")
	quit(0 if _failures == 0 and case_index == CASES.size() else 1)


func _build_units(roles: Array, health_ratio: float, experience: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for role_value in roles:
		var role := str(role_value)
		var data := UnitCatalog.get_data(role)
		var maximum := maxf(1.0, float(data.get("max_health", 1.0)))
		result.append({"role":role, "health":maximum * clampf(health_ratio, 0.01, 1.0), "experience":experience})
	return result


func _hero(hero_id: String, skills: Dictionary, health_ratio: float) -> Dictionary:
	return {
		"id":hero_id, "level":1, "health":210.0 * clampf(health_ratio, 0.01, 1.0),
		"skills":skills.duplicate(true), "equipment":{"weapon":"","armor":"","relic":""},
	}


func _hero_stats(skills: Dictionary) -> Dictionary:
	return {
		"max_health":210.0, "attack_damage":24.0, "armor":4.0, "attack_cooldown":0.88,
		"leadership":int(skills.get("leadership", 0)), "tactics":int(skills.get("tactics", 0)),
	}


func _compare_common_dictionary(old_value: Dictionary, new_value: Dictionary, ignored_keys: Array) -> bool:
	for key in old_value.keys():
		if ignored_keys.has(key):
			continue
		if not new_value.has(key) or not _deep_equal(old_value[key], new_value[key]):
			print("PARITY_MISMATCH|key=%s|old=%s|new=%s" % [str(key), str(old_value[key]), str(new_value.get(key, "<missing>"))])
			return false
	return true


func _deep_equal(left: Variant, right: Variant) -> bool:
	if (left is float or left is int) and (right is float or right is int):
		return is_equal_approx(float(left), float(right))
	if left is Dictionary and right is Dictionary:
		if left.size() != right.size():
			return false
		for key in left.keys():
			if not right.has(key) or not _deep_equal(left[key], right[key]):
				return false
		return true
	if left is Array and right is Array:
		if left.size() != right.size():
			return false
		for index in range(left.size()):
			if not _deep_equal(left[index], right[index]):
				return false
		return true
	return left == right
