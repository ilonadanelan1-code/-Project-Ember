extends Node

const Runner = preload("res://tests/experiments/campaign_balance_experiment_runner.gd")
const SEEDS: Array[int] = [
	842173, 1, 17, 1902407, 3, 42, 314159, 27182818,
	20261129, 8675309, 123456789, 987654321,
	42424242, 31415926, 2718281, 654321,
]
const WORLD_IDS: Array[String] = ["small", "standard", "large"]
const MAP_COEFFICIENT := 0.20
const REQUESTED_TURNS := 180

var _checks := 0
var _failures := 0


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
	print("HERO_ABILITY_CAMPAIGN_180_START|difficulty=standard|seeds=%d|world_profiles=%d|turns=%d|coefficient=%.2f" % [
		SEEDS.size(), WORLD_IDS.size(), REQUESTED_TURNS, MAP_COEFFICIENT
	])
	ProjectSettings.set_setting("ember_features/hero_abilities_enabled", false)
	GameSettings.set_hero_abilities_enabled(false)
	var off_summary: Dictionary = Runner.run(
		get_tree(), "b2-hero-ability-180-off", MAP_COEFFICIENT, SEEDS, "standard", false
	)
	ProjectSettings.set_setting("ember_features/hero_abilities_enabled", true)
	GameSettings.set_hero_abilities_enabled(true)
	var on_summary: Dictionary = Runner.run(
		get_tree(), "b2-hero-ability-180-on", MAP_COEFFICIENT, SEEDS, "standard", false
	)
	ProjectSettings.set_setting("ember_features/hero_abilities_enabled", false)
	GameSettings.set_hero_abilities_enabled(false)

	_check(bool(off_summary.get("success", false)), "abilities-OFF 180-turn campaign cohort completes")
	_check(bool(on_summary.get("success", false)), "abilities-ON 180-turn campaign cohort completes")
	_check(int(off_summary.get("scenario_count", 0)) == SEEDS.size() * WORLD_IDS.size(),
		"abilities-OFF completes all 48 seed/world pairs")
	_check(int(on_summary.get("scenario_count", 0)) == SEEDS.size() * WORLD_IDS.size(),
		"abilities-ON completes all 48 seed/world pairs")

	for world_id in WORLD_IDS:
		var off_wins := int(off_summary.get("wins_by_world", {}).get(world_id, 0))
		var on_wins := int(on_summary.get("wins_by_world", {}).get(world_id, 0))
		var off_gold := float(off_summary.get("gold_total_by_world", {}).get(world_id, 0)) / float(SEEDS.size())
		var on_gold := float(on_summary.get("gold_total_by_world", {}).get(world_id, 0)) / float(SEEDS.size())
		var off_gold_per_realm := float(off_summary.get("gold_per_living_realm_by_world", {}).get(world_id, 0.0)) / float(SEEDS.size())
		var on_gold_per_realm := float(on_summary.get("gold_per_living_realm_by_world", {}).get(world_id, 0.0)) / float(SEEDS.size())
		var off_nexuses := float(off_summary.get("nexus_clears_by_world", {}).get(world_id, 0)) / float(SEEDS.size())
		var on_nexuses := float(on_summary.get("nexus_clears_by_world", {}).get(world_id, 0)) / float(SEEDS.size())
		var off_pois := float(off_summary.get("poi_clears_by_world", {}).get(world_id, 0)) / float(SEEDS.size())
		var on_pois := float(on_summary.get("poi_clears_by_world", {}).get(world_id, 0)) / float(SEEDS.size())
		print("HERO_ABILITY_CAMPAIGN_180_WORLD|world=%s|off_magic_wins=%d/%d|on_magic_wins=%d/%d|delta_wins=%+d|off_avg_ai_gold=%.2f|on_avg_ai_gold=%.2f|delta_gold=%.2f|off_avg_gold_per_living_realm=%.2f|on_avg_gold_per_living_realm=%.2f|off_avg_nexus_clears=%.2f|on_avg_nexus_clears=%.2f|off_avg_poi_clears=%.2f|on_avg_poi_clears=%.2f" % [
			world_id, off_wins, SEEDS.size(), on_wins, SEEDS.size(), on_wins - off_wins,
			off_gold, on_gold, on_gold - off_gold,
			off_gold_per_realm, on_gold_per_realm,
			off_nexuses, on_nexuses, off_pois, on_pois,
		])

	var off_turns := int(off_summary.get("actual_turns", 0))
	var on_turns := int(on_summary.get("actual_turns", 0))
	print("HERO_ABILITY_CAMPAIGN_180_SUMMARY|difficulty=standard|off_scenarios=%d|on_scenarios=%d|off_actual_turns=%d|on_actual_turns=%d|same_seeds=%d|world_profiles=%d|requested_turns=%d" % [
		int(off_summary.get("scenario_count", 0)), int(on_summary.get("scenario_count", 0)),
		off_turns, on_turns, SEEDS.size(), WORLD_IDS.size(), REQUESTED_TURNS,
	])
	_check(off_turns > 0 and on_turns > 0, "both cohorts advance the campaign for actual turns")
	_check(off_turns <= REQUESTED_TURNS * SEEDS.size() * WORLD_IDS.size()
		and on_turns <= REQUESTED_TURNS * SEEDS.size() * WORLD_IDS.size(),
		"campaign turn totals remain bounded by the 180-turn request")
	print("HERO_ABILITY_CAMPAIGN_180_COMPLETE|difficulty=standard|world_profiles=%d|seeds=%d|requested_turns=%d|scenarios_per_mode=%d|checks=%d|failures=%d" % [
		WORLD_IDS.size(), SEEDS.size(), REQUESTED_TURNS,
		SEEDS.size() * WORLD_IDS.size(), _checks, _failures,
	])
	get_tree().quit(0 if _failures == 0 else 1)
