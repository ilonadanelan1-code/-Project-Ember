extends SceneTree

const Runner = preload("res://tests/experiments/campaign_balance_experiment_runner.gd")
const COEFFICIENT := 0.25
const COHORT := "legacy8"
const SEEDS: Array[int] = [842173, 1, 17, 1902407, 3, 42, 314159, 27182818]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Runner.run(self, COHORT, COEFFICIENT, SEEDS)
