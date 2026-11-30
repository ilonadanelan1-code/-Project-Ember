extends SceneTree

const Catalog = preload("res://scripts/hero_ability_catalog.gd")
const Policy = preload("res://scripts/hero_ability_battle_policy.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("TEST FAILED: " + label)


func _make_combatants(current_ratio: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in range(5):
		result.append({
			"role_id": "melee" if index < 3 else ("spear" if index == 3 else "cavalry"),
			"health": 100.0 * current_ratio,
			"max_health": 100.0,
		})
	result.append({
		"role_id": "commander",
		"health": 210.0 * current_ratio,
		"max_health": 210.0,
	})
	return result


func _run() -> void:
	var hero := {
		"id": "b2_policy_test",
		"skills": {"leadership": 3, "tactics": 2, "might": 2},
	}
	var own := _make_combatants(0.75)
	var enemy := _make_combatants(0.75)

	var disabled := Policy.build_expected_profile(own, enemy, hero, true, 18.0, 60.0, false)
	_check(not bool(disabled.get("enabled", true)), "disabled mode returns a neutral ability profile")
	_check(int(disabled.get("activation_count", -1)) == 0, "disabled mode schedules no activations")
	_check(is_equal_approx(float(disabled.get("outgoing_dps_multiplier", 0.0)), 1.0), "disabled outgoing multiplier is neutral")
	_check(is_equal_approx(float(disabled.get("incoming_dps_multiplier", 0.0)), 1.0), "disabled incoming multiplier is neutral")

	var player_profile := Policy.build_expected_profile(own, enemy, hero, true, 18.0, 90.0, true)
	var enemy_profile := Policy.build_expected_profile(enemy, own, hero, true, 18.0, 90.0, true)
	_check(bool(player_profile.get("enabled", false)), "enabled mode produces a live policy profile")
	_check(player_profile == enemy_profile, "mirrored sides receive identical policy decisions and multipliers")
	_check(int(player_profile.get("activation_count", 0)) > 0, "policy schedules abilities when skills, targets and resource allow")
	_check(player_profile.get("used_abilities", {}).has(Catalog.ABILITY_RALLY), "Leadership I enables expected Rally use")
	_check(player_profile.get("used_abilities", {}).has(Catalog.ABILITY_FEAR), "Might II enables expected Fear use")
	_check(player_profile.get("used_abilities", {}).has(Catalog.ABILITY_BREAKTHROUGH), "Tactics II enables expected Breakthrough use")
	_check(int(player_profile.get("used_abilities", {}).get(Catalog.ABILITY_HEAL, 0)) == 1, "Army Heal is limited to one use per battle")
	_check(float(player_profile.get("expected_healing", 0.0)) > 0.0, "policy estimates healing only when incoming damage creates missing health")
	_check(float(player_profile.get("outgoing_dps_multiplier", 1.0)) > 1.0, "timed allied buffs raise average outgoing damage")
	_check(float(player_profile.get("incoming_dps_multiplier", 1.0)) < 1.0, "Fear reduces average incoming enemy pressure")
	_check(float(player_profile.get("movement_speed_multiplier", 1.0)) > 1.0, "Breakthrough contributes its duration-weighted movement effect")
	_check(float(player_profile.get("enemy_movement_speed_multiplier", 1.0)) < 1.0, "Fear contributes its duration-weighted enemy movement effect")

	var resource_initial := float(player_profile.get("resource_initial", -1.0))
	var resource_remaining := float(player_profile.get("resource_remaining", -1.0))
	var resource_spent := float(player_profile.get("resource_spent", -1.0))
	_check(is_equal_approx(resource_initial, Catalog.RESOURCE_INITIAL), "policy starts with the same resource as tactical combat")
	_check(resource_remaining >= 0.0 and resource_remaining <= Catalog.RESOURCE_MAX, "remaining resource respects the combat resource bounds")
	_check(resource_spent > 0.0, "resource cost is recorded for all expected activations")
	var schedule: Array = player_profile.get("schedule", [])
	var total_cost := 0.0
	for event in schedule:
		total_cost += float(event.get("cost", 0.0))
	_check(is_equal_approx(total_cost, resource_spent), "event schedule accounts for every resource spend")
	_check(schedule.size() == int(player_profile.get("activation_count", -1)), "activation count matches the ability event schedule")

	var no_rank := Policy.build_expected_profile(own, enemy, {"id":"untrained", "skills":{}}, true, 18.0, 90.0, true)
	_check(int(no_rank.get("activation_count", -1)) == 0, "heroes without required skill ranks cannot use locked abilities")
	var absent_hero := Policy.build_expected_profile(own, enemy, hero, false, 18.0, 90.0, true)
	_check(int(absent_hero.get("activation_count", -1)) == 0, "armies without an included commander receive no expected ability benefit")

	if failures == 0:
		print("All %d hero ability policy checks passed." % checks)
	else:
		push_error("Hero ability policy checks failed: %d/%d" % [failures, checks])
	quit(0 if failures == 0 else 1)
