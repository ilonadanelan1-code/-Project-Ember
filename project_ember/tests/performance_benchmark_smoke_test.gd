extends SceneTree

const Benchmark = preload("res://scripts/performance_benchmark.gd")

var _checks := 0
var _failures := 0


class MockBenchmarkMap:
	extends Node
	var camera_state := {"center": Vector2(12.0, -8.0), "zoom": 0.21}
	var restored_state: Dictionary = {}
	var applied_stage_ids: Array[String] = []
	var prepared := false

	func get_performance_benchmark_camera_state() -> Dictionary:
		return camera_state.duplicate(true)

	func prepare_performance_benchmark_camera() -> bool:
		prepared = true
		return true

	func apply_performance_benchmark_camera(stage_id: String, _progress: float) -> void:
		applied_stage_ids.append(stage_id)

	func restore_performance_benchmark_camera(state: Dictionary) -> void:
		restored_state = state.duplicate(true)


class MockBenchmarkController:
	extends Node
	var state := {"speed_multiplier": 2.0, "simulation_running": false, "turn_accumulator": 0.18, "benchmark_safe": true}
	var state_history: Array[Dictionary] = []
	var battle_active := false

	func get_performance_benchmark_state() -> Dictionary:
		return state.duplicate(true)

	func set_performance_benchmark_state(value: Dictionary) -> void:
		state = value.duplicate(true)
		state_history.append(state.duplicate(true))

	func get_performance_benchmark_turn_snapshot() -> Dictionary:
		return {"turn_completion_serial": 0, "last_turn_ms": -1.0, "last_turn_worker_ms": -1.0, "last_turn_commit_ms": -1.0, "last_turn_block_ms": -1.0, "battle_active": battle_active}


func _initialize() -> void:
	var idle_benchmark := Benchmark.new()
	_expect(idle_benchmark.process_frame(0.016).is_empty(), "disabled benchmark does not collect samples")
	var samples: Array[float] = [1.0, 2.0, 3.0, 4.0, 5.0]
	_expect(is_equal_approx(Benchmark.percentile(samples, 0.50), 3.0), "p50 percentile")
	_expect(is_equal_approx(Benchmark.percentile(samples, 0.95), 4.8), "p95 percentile interpolation")
	_expect(is_equal_approx(Benchmark.percentile(samples, 0.99), 4.96), "p99 percentile interpolation")
	_expect(is_equal_approx(Benchmark.percentile([], 0.95), 0.0), "empty percentile fallback")

	_expect(Benchmark.STAGES.size() == 1, "one continuous benchmark stage")
	_expect(Benchmark.BUDGETS.size() == 24, "budgets include GPU utilization availability states")
	var duration_total := 0.0
	for stage in Benchmark.STAGES:
		duration_total += float(stage.get("duration", 0.0))
	_expect(is_equal_approx(duration_total, Benchmark.TOTAL_DURATION_SEC), "sixty second scenario duration")
	_expect(str(Benchmark.STAGES[0].get("id", "")) == "real_game", "real-game stage is the only stage")
	_expect(str(Benchmark.STAGES[0].get("kind", "")) == "real_game", "real-game stage animates the camera while simulating")
	_expect(float(Benchmark.STAGES[0].get("speed", 0.0)) == 4.0, "real-game scenario runs simulation at x4")

	var pass_metrics := {
		"avg_fps": 55.0,
		"avg_frame_ms": 18.2,
		"p50_ms": 17.0,
		"p95_ms": 24.0,
		"p99_ms": 44.0,
		"max_frame_ms": 48.0,
		"frames_over_33_pct": 2.0,
		"frames_over_50_pct": 0.0,
		"draw_calls_avg": 700.0,
		"draw_calls_max": 760.0,
		"turn_avg_ms": 130.0,
		"turn_worker_avg_ms": 120.0,
		"turn_p95_ms": 150.0,
		"turn_max_ms": 180.0,
		"turn_commit_avg_ms": 4.0,
		"turn_commit_max_ms": 6.0,
		"turn_snapshot_max_ms": 3.0,
		"turn_commit_frame_max_ms": 6.0,
		"turn_block_avg_ms": 5.0,
		"turn_block_max_ms": 8.0,
		"ram_avg_mb": 280.0,
		"ram_peak_mb": 300.0,
		"gpu_avg_mb": 110.0,
		"gpu_peak_mb": 120.0,
		"gpu_util_avg_pct": -1.0,
		"gpu_util_peak_pct": -1.0,
	}
	var pass_budgets := Benchmark.evaluate_budgets(pass_metrics)
	for budget in Benchmark.BUDGETS:
		var budget_key := str(budget.get("key", ""))
		_expect(pass_metrics.has(budget_key), "benchmark fixture provides configured metric: %s" % budget_key)
		var expected_status := "Н/Д" if budget_key.begins_with("gpu_util_") else "OK"
		_expect(str(pass_budgets.get(budget_key, "")) == expected_status, "budget status %s: %s" % [expected_status, budget_key])
	# Aggregate per-turn commit CPU is reported separately from the frame-sliced
	# commit budget; it must remain present in metrics without inventing a limit.
	_expect(pass_metrics.has("turn_commit_avg_ms") and pass_metrics.has("turn_commit_max_ms"), "aggregate turn-commit metrics remain available for reports")

	var fail_metrics := pass_metrics.duplicate(true)
	fail_metrics["avg_fps"] = 24.0
	fail_metrics["p95_ms"] = 41.0
	fail_metrics["turn_block_max_ms"] = 24.0
	fail_metrics["ram_peak_mb"] = 600.0
	var fail_budgets := Benchmark.evaluate_budgets(fail_metrics)
	_expect(str(fail_budgets.get("avg_fps", "")) == "ПЛОХО", "low FPS budget fail")
	_expect(str(fail_budgets.get("p95_ms", "")) == "ПЛОХО", "high p95 budget fail")
	_expect(str(fail_budgets.get("turn_block_max_ms", "")) == "ПЛОХО", "input block budget fail")
	_expect(str(fail_budgets.get("ram_peak_mb", "")) == "ПЛОХО", "RAM budget fail")
	_expect(str(Benchmark.evaluate_budgets({"ram_peak_mb": -1.0}).get("ram_peak_mb", "")) == "Н/Д", "unavailable metric status")
	_expect(str(Benchmark.evaluate_budgets({"gpu_util_avg_pct": -1.0}).get("gpu_util_avg_pct", "")) == "Н/Д", "GPU utilization is explicitly unavailable rather than fabricated")

	var old_report := {"stages": [{"id": "pan_slow", "title": "Медленная панорама", "metrics": {"avg_fps": 40.0, "p95_ms": 40.0}}]}
	var new_report := {"stages": [{"id": "pan_slow", "title": "Медленная панорама", "metrics": {"avg_fps": 50.0, "p95_ms": 30.0}}]}
	var comparison: Array[Dictionary] = Benchmark.compare_reports(new_report, old_report)
	_expect(comparison.size() == 2, "comparison contains both comparable metrics")
	_expect(str(comparison[0].get("trend", "")) == "улучшение", "FPS improvement trend")
	_expect(str(comparison[1].get("trend", "")) == "улучшение", "p95 improvement trend")
	new_report["comparison"] = comparison
	var first_stage_metrics: Dictionary = (new_report["stages"] as Array)[0]["metrics"]
	first_stage_metrics["terrain_cache"] = {
		"tilemap_precomputed_base_cells": 100,
		"tilemap_precomputed_transition_cells": 20,
		"tilemap_ground_set_cell_total_calls": 120,
		"tilemap_ground_set_cell_total_ms": 1.0,
		"tilemap_ground_set_cell_total_max_call_ms": 0.1,
		"tilemap_transition_cells": 10,
		"tilemap_precomputed_base_terrain_count": 7,
		"tilemap_precomputed_exact_pattern_count": 301,
		"tilemap_window_apply_batch_total_ms": 2.0,
		"tilemap_window_apply_batch_total_count": 4,
		"tilemap_window_apply_batch_total_max_ms": 0.8,
		"tilemap_window_apply_frame_fragment_max_ms": 1.5,
	}
	new_report["previous_timestamp"] = "2026-12-02T12:00:00"
	new_report["build"] = "Project Ember test build"
	new_report["timestamp"] = "2026-12-03T12:00:00"
	new_report["godot_version"] = "4.7.2.stable.official"
	new_report["platform"] = "Android"
	new_report["os_version"] = "Android test"
	new_report["viewport"] = Vector2i(2400, 1080)
	new_report["duration_sec"] = 60.0
	var report_text := Benchmark.build_report(new_report)
	_expect(report_text.contains("PROJECT EMBER — СТЕНД ПРОИЗВОДИТЕЛЬНОСТИ"), "report header")
	_expect(report_text.to_lower().contains("кадр p50/p95/p99"), "frame percentile report fields")
	_expect(report_text.contains("Кадры >33/>50 мс"), "slow frame counters")
	_expect(report_text.contains("Draw calls среднее/максимум"), "draw call report fields")
	_expect(report_text.contains("Занятие главного потока"), "input block budget label")
	_expect(report_text.contains("Загрузка GPU средняя/пик: Н/Д / Н/Д"), "GPU utilization is reported as unavailable instead of using memory as a proxy")
	_expect(report_text.contains("Предвычисленные atlas-тайлы через set_cell"), "report includes exact base and transition atlas metrics")
	_expect(report_text.contains("точных шестисторонних рисунков: 301"), "report includes six-sided TileSet pattern coverage")
	_expect(report_text.contains("Занятие главного потока (максимальный фрагмент кадра)"), "actual main-thread block timing report")
	_expect(report_text.contains("улучшение +25.0%"), "previous report delta")

	var mock_map := MockBenchmarkMap.new()
	var mock_controller := MockBenchmarkController.new()
	root.add_child(mock_map)
	root.add_child(mock_controller)
	var benchmark := Benchmark.new()
	_expect(benchmark.start(mock_map, mock_controller), "benchmark accepts compatible Live World adapters")
	_expect(mock_map.prepared, "camera prepared for benchmark")
	_expect(mock_controller.state_history.size() >= 1 and bool(mock_controller.state_history[0].get("simulation_running", false)), "real-game benchmark keeps simulation running")
	_expect(float(mock_controller.state_history[0].get("speed_multiplier", 0.0)) == 4.0, "real-game benchmark applies x4 speed")
	for frame_index in range(120):
		var frame_update: Dictionary = benchmark.process_frame(0.5)
		if bool(frame_update.get("stage_transition_pending", false)):
			var advance_update: Dictionary = benchmark.advance_pending_stage()
			if bool(advance_update.get("finish_pending", false)):
				benchmark.finalize_pending()
	_expect(not benchmark.is_running(), "benchmark completes after 60 simulated seconds")
	var completed_result: Dictionary = benchmark.get_last_result()
	var completed_stages: Array = completed_result.get("stages", [])
	_expect(bool(completed_result.get("completed", false)), "benchmark marks full run completed")
	_expect(completed_stages.size() == 1, "benchmark records exactly one continuous real-game stage")
	_expect(mock_map.applied_stage_ids.has("real_game"), "real-game scenario continuously moves camera and zooms")
	_expect(not benchmark.get_saved_report_path().is_empty(), "benchmark writes a text report")
	_expect(FileAccess.file_exists(benchmark.get_saved_report_path()), "saved text report file exists")
	var saved_json_path := benchmark.get_saved_report_path().replace(".txt", ".json")
	_expect(FileAccess.file_exists(saved_json_path), "saved JSON report file exists")
	_expect(benchmark.get_saved_report_path().to_lower().contains("project-ember-v0"), "report filename includes the build version slug")
	_expect(mock_map.restored_state == mock_map.camera_state, "camera state restored after benchmark")
	_expect(float(mock_controller.state.get("speed_multiplier", 0.0)) == 2.0, "simulation speed restored after benchmark")
	_expect(not bool(mock_controller.state.get("simulation_running", true)), "simulation pause state restored after benchmark")
	_expect(is_equal_approx(float(mock_controller.state.get("turn_accumulator", 0.0)), 0.18), "simulation accumulator restored after benchmark")
	benchmark.cancel()
	mock_map.queue_free()
	mock_controller.queue_free()

	var cancel_map := MockBenchmarkMap.new()
	var cancel_controller := MockBenchmarkController.new()
	root.add_child(cancel_map)
	root.add_child(cancel_controller)
	var cancellable := Benchmark.new()
	_expect(cancellable.start(cancel_map, cancel_controller), "cancellable benchmark starts")
	for frame_index in range(5):
		cancellable.process_frame(0.5)
	cancellable.cancel()
	_expect(not cancellable.is_running(), "cancel stops active benchmark")
	_expect(cancel_map.restored_state == cancel_map.camera_state, "cancel restores camera")
	_expect(float(cancel_controller.state.get("speed_multiplier", 0.0)) == 2.0 and not bool(cancel_controller.state.get("simulation_running", true)), "cancel restores simulation speed and pause state")
	_expect(not bool(cancellable.get_last_result().get("completed", true)), "cancel saves partial report as incomplete")
	var battle_map := MockBenchmarkMap.new()
	var battle_controller := MockBenchmarkController.new()
	root.add_child(battle_map)
	root.add_child(battle_controller)
	var battle_runner := Benchmark.new()
	_expect(battle_runner.start(battle_map, battle_controller), "real-game benchmark starts before an in-test battle")
	battle_controller.battle_active = true
	var battle_update: Dictionary = battle_runner.process_frame(0.5)
	_expect(bool(battle_update.get("running", false)), "real-game benchmark continues through a battle")
	_expect(bool(battle_controller.state.get("simulation_running", false)) and float(battle_controller.state.get("speed_multiplier", 0.0)) == 4.0, "battle does not pause x4 world simulation in the benchmark")
	battle_runner.cancel()
	_expect(battle_map.restored_state == battle_map.camera_state, "cancel during battle restores camera")
	_expect(not bool(battle_controller.state.get("simulation_running", true)), "benchmark does not restart simulation while a battle is active")
	battle_map.queue_free()
	battle_controller.queue_free()
	var unsafe_map := MockBenchmarkMap.new()
	var unsafe_controller := MockBenchmarkController.new()
	unsafe_controller.state["benchmark_safe"] = false
	root.add_child(unsafe_map)
	root.add_child(unsafe_controller)
	var unsafe_runner := Benchmark.new()
	_expect(not unsafe_runner.start(unsafe_map, unsafe_controller), "benchmark refuses to start while a turn or battle is pending")
	unsafe_map.queue_free()
	unsafe_controller.queue_free()
	cancel_map.queue_free()
	cancel_controller.queue_free()

	if _failures > 0:
		push_error("Performance benchmark smoke failed: %d failures" % _failures)
		quit(1)
		return
	print("All performance benchmark smoke tests passed (%d checks)." % _checks)
	quit(0)


func _expect(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		return
	_failures += 1
	push_error("FAIL: %s" % description)
