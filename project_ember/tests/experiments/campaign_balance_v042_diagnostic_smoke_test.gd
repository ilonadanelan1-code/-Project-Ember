extends SceneTree

const Runner = preload("res://tests/experiments/campaign_balance_experiment_runner.gd")
const COEFFICIENT := 0.20
const COHORT := "all16"
const SEEDS: Array[int] = [
	842173, 1, 17, 1902407, 3, 42, 314159, 27182818,
	20261129, 8675309, 123456789, 987654321,
	42424242, 31415926, 2718281, 654321,
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Runner.run(self, COHORT, COEFFICIENT, SEEDS)
