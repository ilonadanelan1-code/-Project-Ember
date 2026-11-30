extends SceneTree

const Runner = preload("res://tests/experiments/campaign_balance_experiment_runner.gd")
const COEFFICIENT := 0.20
const SEEDS: Array[int] = [
	842173, 1, 17, 1902407, 3, 42, 314159, 27182818,
	20261129, 8675309, 123456789, 987654321,
	42424242, 31415926, 2718281, 654321,
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("GARRISON_BALANCE_COMPARISON_START|coefficient=%s|seeds=%s|turns=180|profiles=compact,standard,large" % [str(COEFFICIENT), JSON.stringify(SEEDS)])
	var standard_summary: Dictionary = Runner.run(self, "garrison-comparison", COEFFICIENT, SEEDS, "standard", false)
	var veteran_summary: Dictionary = Runner.run(self, "garrison-comparison", COEFFICIENT, SEEDS, "veteran", false)
	if not bool(standard_summary.get("success", false)) or not bool(veteran_summary.get("success", false)):
		push_error("Garrison comparison did not complete successfully for both difficulty profiles.")
		quit(1)
		return
	var difficulty_gate_failures: Array[String] = []
	for world_id in ["small", "standard", "large"]:
		var standard_wins := int(standard_summary["wins_by_world"][world_id])
		var veteran_wins := int(veteran_summary["wins_by_world"][world_id])
		var standard_gold := float(standard_summary["gold_total_by_world"][world_id]) / float(SEEDS.size())
		var veteran_gold := float(veteran_summary["gold_total_by_world"][world_id]) / float(SEEDS.size())
		var standard_gold_per_realm := float(standard_summary["gold_per_living_realm_by_world"][world_id]) / float(SEEDS.size())
		var veteran_gold_per_realm := float(veteran_summary["gold_per_living_realm_by_world"][world_id]) / float(SEEDS.size())
		if veteran_gold_per_realm <= standard_gold_per_realm:
			difficulty_gate_failures.append("%s: Veteran AI gold per living realm (%.2f) did not exceed Standard (%.2f)" % [world_id, veteran_gold_per_realm, standard_gold_per_realm])
		var standard_nexuses := float(standard_summary["nexus_clears_by_world"][world_id]) / float(SEEDS.size())
		var veteran_nexuses := float(veteran_summary["nexus_clears_by_world"][world_id]) / float(SEEDS.size())
		var standard_pois := float(standard_summary["poi_clears_by_world"][world_id]) / float(SEEDS.size())
		var veteran_pois := float(veteran_summary["poi_clears_by_world"][world_id]) / float(SEEDS.size())
		print("GARRISON_BALANCE_COMPARISON|world=%s|standard_magic_wins=%d/%d|veteran_magic_wins=%d/%d|delta_wins=%+d|standard_avg_ai_gold=%.2f|veteran_avg_ai_gold=%.2f|delta_gold=%.2f|standard_avg_gold_per_living_realm=%.2f|veteran_avg_gold_per_living_realm=%.2f|standard_avg_ai_cleared_nexuses=%.2f|veteran_avg_ai_cleared_nexuses=%.2f|standard_avg_ai_cleared_pois=%.2f|veteran_avg_ai_cleared_pois=%.2f" % [
			world_id, standard_wins, SEEDS.size(), veteran_wins, SEEDS.size(), veteran_wins - standard_wins,
			standard_gold, veteran_gold, veteran_gold - standard_gold,
			standard_gold_per_realm, veteran_gold_per_realm,
			standard_nexuses, veteran_nexuses, standard_pois, veteran_pois,
		])
	if not difficulty_gate_failures.is_empty():
		for failure in difficulty_gate_failures:
			push_error("DIFFICULTY_ADVANTAGE_GATE_FAILED|%s" % failure)
		quit(1)
		return
	print("GARRISON_BALANCE_COMPARISON_COMPLETE|coefficient=%s|same_seeds=%d|world_profiles=3|difficulty_pairs=%d|veteran_economy_advantage=PASS" % [str(COEFFICIENT), SEEDS.size(), SEEDS.size() * 3])
	quit(0)
