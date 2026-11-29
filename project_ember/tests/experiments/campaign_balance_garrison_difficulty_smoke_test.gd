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
	print("HERO_ABILITY_CAMPAIGN_REGRESSION_START|coefficient=%s|seeds=%s|turns=180|world_sizes=small,standard,large|difficulty=standard" % [
		str(COEFFICIENT), JSON.stringify(SEEDS),
	])
	var off_summary: Dictionary = Runner.run(
		self, "b2-abilities-off", COEFFICIENT, SEEDS, "standard", false, false
	)
	var on_summary: Dictionary = Runner.run(
		self, "b2-abilities-on", COEFFICIENT, SEEDS, "standard", false, true
	)
	if not bool(off_summary.get("success", false)) or not bool(on_summary.get("success", false)):
		push_error("B2 campaign regression did not complete all 48 scenarios with abilities both off and on.")
		quit(1)
		return
	if int(off_summary.get("scenario_count", 0)) != 48 or int(on_summary.get("scenario_count", 0)) != 48:
		push_error("B2 paired regression expected exactly 48 scenarios for each feature state.")
		quit(1)
		return
	for world_id in ["small", "standard", "large"]:
		var off_wins := int(off_summary["wins_by_world"][world_id])
		var on_wins := int(on_summary["wins_by_world"][world_id])
		var off_gold := float(off_summary["gold_total_by_world"][world_id]) / float(SEEDS.size())
		var on_gold := float(on_summary["gold_total_by_world"][world_id]) / float(SEEDS.size())
		var off_nexuses := float(off_summary["nexus_clears_by_world"][world_id]) / float(SEEDS.size())
		var on_nexuses := float(on_summary["nexus_clears_by_world"][world_id]) / float(SEEDS.size())
		print("HERO_ABILITY_CAMPAIGN_DELTA|world=%s|abilities_off_magic_wins=%d/%d|abilities_on_magic_wins=%d/%d|delta_wins=%+d|abilities_off_avg_ai_gold=%.2f|abilities_on_avg_ai_gold=%.2f|delta_gold=%.2f|abilities_off_avg_nexus_clears=%.2f|abilities_on_avg_nexus_clears=%.2f" % [
			world_id, off_wins, SEEDS.size(), on_wins, SEEDS.size(), on_wins - off_wins,
			off_gold, on_gold, on_gold - off_gold, off_nexuses, on_nexuses,
		])
	print("HERO_ABILITY_CAMPAIGN_REGRESSION_COMPLETE|paired_scenarios=48|runs=96|seeds=16|world_sizes=3|difficulty=standard|abilities=off,on")
	quit(0)
