extends RefCounted
class_name PerformanceBenchmark

const STAGE_DURATION_SEC := 60.0
const TOTAL_DURATION_SEC := 60.0
const MEMORY_SAMPLE_INTERVAL_MSEC := 500
const TURN_SAMPLE_INTERVAL_MSEC := 100
const TOP5_SAMPLE_INTERVAL_MSEC := 250
const REPORT_DIRECTORY := "user://performance_benchmarks"
const REPORT_SCHEMA_VERSION := 1

const STAGES: Array[Dictionary] = [
	{"id": "real_game", "title": "Реальная игра · ×4 · камера + симуляция", "kind": "real_game", "speed": 4.0, "duration": 60.0},
]

const COMPARISON_METRICS: Array[Dictionary] = [
	{"key": "avg_fps", "title": "Средний FPS", "direction": "min"},
	{"key": "avg_frame_ms", "title": "Среднее время кадра", "direction": "max"},
	{"key": "p50_ms", "title": "p50 кадра", "direction": "max"},
	{"key": "p95_ms", "title": "p95 кадра", "direction": "max"},
	{"key": "p99_ms", "title": "p99 кадра", "direction": "max"},
	{"key": "max_frame_ms", "title": "Максимальный кадр", "direction": "max"},
	{"key": "frames_over_33_pct", "title": "Кадры > 33 мс", "direction": "max"},
	{"key": "frames_over_50_pct", "title": "Кадры > 50 мс", "direction": "max"},
	{"key": "draw_calls_avg", "title": "Draw calls среднее", "direction": "max"},
	{"key": "draw_calls_max", "title": "Draw calls максимум", "direction": "max"},
	{"key": "cache_rebuilding_pct", "title": "Доля времени пересборки кэша", "direction": "max"},
	{"key": "turn_avg_ms", "title": "Среднее время хода end-to-end", "direction": "max"},
	{"key": "turn_worker_avg_ms", "title": "Время WorkerThreadPool", "direction": "max"},
	{"key": "turn_snapshot_avg_ms", "title": "Снимок состояния (главный поток), среднее", "direction": "max"},
	{"key": "turn_snapshot_max_ms", "title": "Снимок состояния (главный поток), максимум", "direction": "max"},
	{"key": "turn_p95_ms", "title": "p95 времени хода", "direction": "max"},
	{"key": "turn_max_ms", "title": "Максимальное время хода", "direction": "max"},
	{"key": "turn_commit_avg_ms", "title": "Среднее применение результата", "direction": "max"},
	{"key": "turn_commit_max_ms", "title": "Максимальное применение результата (сумма CPU на ход)", "direction": "max"},
	{"key": "turn_commit_frame_max_ms", "title": "Максимальный фрагмент применения за кадр", "direction": "max"},
	{"key": "turn_block_avg_ms", "title": "Среднее занятие главного потока (максимальный фрагмент кадра)", "direction": "max"},
	{"key": "turn_block_max_ms", "title": "Максимальное занятие главного потока", "direction": "max"},
	{"key": "ram_avg_mb", "title": "RAM среднее", "direction": "max"},
	{"key": "ram_peak_mb", "title": "RAM пик", "direction": "max"},
	{"key": "gpu_avg_mb", "title": "GPU-память среднее", "direction": "max"},
	{"key": "gpu_peak_mb", "title": "GPU-память пик", "direction": "max"},
	{"key": "gpu_util_avg_pct", "title": "Загрузка GPU средняя", "direction": "max"},
	{"key": "gpu_util_peak_pct", "title": "Пик загрузки GPU", "direction": "max"},
]

const BUDGETS: Array[Dictionary] = [
	{"key": "avg_fps", "title": "Средний FPS", "direction": "min", "limit": 30.0, "unit": "FPS"},
	{"key": "avg_frame_ms", "title": "Среднее время кадра", "direction": "max", "limit": 33.3, "unit": "мс"},
	{"key": "p50_ms", "title": "p50 кадра", "direction": "max", "limit": 33.0, "unit": "мс"},
	{"key": "p95_ms", "title": "p95 кадра", "direction": "max", "limit": 33.0, "unit": "мс"},
	{"key": "p99_ms", "title": "p99 кадра", "direction": "max", "limit": 50.0, "unit": "мс"},
	{"key": "max_frame_ms", "title": "Максимальный кадр", "direction": "max", "limit": 50.0, "unit": "мс"},
	{"key": "frames_over_33_pct", "title": "Кадры > 33 мс", "direction": "max", "limit": 5.0, "unit": "%"},
	{"key": "frames_over_50_pct", "title": "Кадры > 50 мс", "direction": "max", "limit": 1.0, "unit": "%"},
	{"key": "draw_calls_avg", "title": "Среднее draw calls", "direction": "max", "limit": 800.0, "unit": "выз."},
	{"key": "draw_calls_max", "title": "Максимум draw calls", "direction": "max", "limit": 800.0, "unit": "выз."},
	{"key": "turn_avg_ms", "title": "Среднее время хода end-to-end", "direction": "max", "limit": 250.0, "unit": "мс"},
	{"key": "turn_worker_avg_ms", "title": "Среднее время WorkerThreadPool", "direction": "max", "limit": 250.0, "unit": "мс"},
	{"key": "turn_p95_ms", "title": "p95 времени хода", "direction": "max", "limit": 400.0, "unit": "мс"},
	{"key": "turn_max_ms", "title": "Максимальное время хода", "direction": "max", "limit": 750.0, "unit": "мс"},
	{"key": "turn_snapshot_max_ms", "title": "Максимальный снимок состояния (главный поток)", "direction": "max", "limit": 8.0, "unit": "мс"},
	{"key": "turn_commit_frame_max_ms", "title": "Максимальный фрагмент применения за кадр", "direction": "max", "limit": 8.0, "unit": "мс"},
	{"key": "turn_block_avg_ms", "title": "Среднее занятие главного потока (фрагмент кадра)", "direction": "max", "limit": 8.0, "unit": "мс"},
	{"key": "turn_block_max_ms", "title": "Максимальное занятие главного потока (фрагмент кадра)", "direction": "max", "limit": 8.0, "unit": "мс"},
	{"key": "ram_avg_mb", "title": "RAM движка среднее", "direction": "max", "limit": 450.0, "unit": "МБ"},
	{"key": "ram_peak_mb", "title": "Пик RAM движка", "direction": "max", "limit": 512.0, "unit": "МБ"},
	{"key": "gpu_avg_mb", "title": "GPU-память среднее", "direction": "max", "limit": 224.0, "unit": "МБ"},
	{"key": "gpu_peak_mb", "title": "Пик GPU-памяти движка", "direction": "max", "limit": 256.0, "unit": "МБ"},
	{"key": "gpu_util_avg_pct", "title": "Загрузка GPU средняя", "direction": "max", "limit": 90.0, "unit": "%"},
	{"key": "gpu_util_peak_pct", "title": "Пик загрузки GPU", "direction": "max", "limit": 95.0, "unit": "%"},
]

var _running := false
var _stage_transition_pending := false
var _finish_pending := false
var _map: Node
var _controller: Node
var _saved_camera_state: Dictionary = {}
var _saved_controller_state: Dictionary = {}
var _stage_index := -1
var _stage_elapsed_sec := 0.0
var _total_elapsed_sec := 0.0
var _last_memory_sample_msec := 0
var _last_turn_sample_msec := 0
var _last_top5_sample_msec := 0
var _last_turn_serial := -1
var _frame_samples: Array[float] = []
var _draw_call_samples: Array[float] = []
var _turn_samples: Array[float] = []
var _turn_worker_samples: Array[float] = []
var _turn_snapshot_samples: Array[float] = []
var _turn_commit_samples: Array[float] = []
var _turn_commit_frame_max_samples: Array[float] = []
var _turn_block_samples: Array[float] = []
var _turn_samples_skipped_battle: int = 0
var _ram_samples_mb: Array[float] = []
var _gpu_samples_mb: Array[float] = []
var _cache_rebuilding_elapsed_sec := 0.0
var _scenario_performance_top_by_scope: Dictionary = {}
var _stage_results: Array[Dictionary] = []
var _status_text := ""
var _last_report_text := ""
var _last_result: Dictionary = {}
var _saved_report_path := ""


func is_running() -> bool:
	return _running


func get_status_text() -> String:
	return _status_text


func get_last_report_text() -> String:
	return _last_report_text


func get_saved_report_path() -> String:
	return _saved_report_path


func get_last_result() -> Dictionary:
	return _last_result.duplicate(true)


func start(map_node: Node, controller_node: Node) -> bool:
	if _running or _finish_pending or not is_instance_valid(map_node) or not is_instance_valid(controller_node):
		return false
	if not map_node.has_method("get_performance_benchmark_camera_state"):
		return false
	if not map_node.has_method("prepare_performance_benchmark_camera") or not map_node.has_method("apply_performance_benchmark_camera") or not map_node.has_method("restore_performance_benchmark_camera"):
		return false
	if not controller_node.has_method("get_performance_benchmark_state") or not controller_node.has_method("set_performance_benchmark_state"):
		return false
	if not controller_node.has_method("get_performance_benchmark_turn_snapshot"):
		return false

	_map = map_node
	_controller = controller_node
	_saved_camera_state = _map.call("get_performance_benchmark_camera_state")
	_saved_controller_state = _controller.call("get_performance_benchmark_state")
	if _saved_camera_state.is_empty() or _saved_controller_state.is_empty() or not bool(_saved_controller_state.get("benchmark_safe", true)):
		_map = null
		_controller = null
		return false

	_stage_results.clear()
	_stage_transition_pending = false
	_finish_pending = false
	_last_report_text = ""
	_last_result.clear()
	_saved_report_path = ""
	_total_elapsed_sec = 0.0
	if not bool(_map.call("prepare_performance_benchmark_camera")):
		_map.call("restore_performance_benchmark_camera", _saved_camera_state)
		_map = null
		_controller = null
		_saved_camera_state.clear()
		_saved_controller_state.clear()
		return false
	if _map.has_method("get_performance_cost_tracker"):
		var tracker_value: Variant = _map.call("get_performance_cost_tracker")
		if is_instance_valid(tracker_value) and tracker_value.has_method("clear"):
			tracker_value.call("clear")
	if _map.has_method("get_live_world_heavy_cache_recent_work_ms"):
		_map.call("get_live_world_heavy_cache_recent_work_ms")
	_running = true
	_begin_stage(0)
	return true


func cancel() -> void:
	if not _running and not _finish_pending:
		return
	_finish(false)


func process_frame(delta: float) -> Dictionary:
	if not _running:
		return {}
	if _stage_transition_pending:
		return {
			"running": true,
			"stage_transition_pending": true,
			"stage_index": _stage_index,
			"status": _status_text,
			"completed_stages": _stage_results.size(),
			"total_elapsed_sec": _total_elapsed_sec,
		}

	var safe_delta := maxf(0.0, delta)
	_stage_elapsed_sec += safe_delta
	_total_elapsed_sec += safe_delta
	_frame_samples.append(maxf(0.0, delta * 1000.0))
	_draw_call_samples.append(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))

	var stage: Dictionary = STAGES[_stage_index]
	var stage_duration_sec := float(stage.get("duration", STAGE_DURATION_SEC))
	if str(stage.get("kind", "")) == "camera" or str(stage.get("kind", "")) == "real_game":
		_map.call("apply_performance_benchmark_camera", str(stage.get("id", "")), clampf(_stage_elapsed_sec / stage_duration_sec, 0.0, 1.0))
	if is_instance_valid(_map) and _map.has_method("is_live_world_cache_rebuilding") and bool(_map.call("is_live_world_cache_rebuilding")):
		_cache_rebuilding_elapsed_sec += safe_delta

	var now_msec := Time.get_ticks_msec()
	if _last_top5_sample_msec <= 0 or now_msec - _last_top5_sample_msec >= TOP5_SAMPLE_INTERVAL_MSEC:
		_last_top5_sample_msec = now_msec
		_capture_performance_top5_window()
	var turn_snapshot_value: Variant = null
	if is_instance_valid(_controller):
		turn_snapshot_value = _controller.call("get_performance_benchmark_turn_snapshot")
	if _last_memory_sample_msec <= 0 or now_msec - _last_memory_sample_msec >= MEMORY_SAMPLE_INTERVAL_MSEC:
		_last_memory_sample_msec = now_msec
		_record_memory_sample()
	if _last_turn_sample_msec <= 0 or now_msec - _last_turn_sample_msec >= TURN_SAMPLE_INTERVAL_MSEC:
		_last_turn_sample_msec = now_msec
		_record_turn_samples(turn_snapshot_value)

	_status_text = "Этап %d/%d · %s · %.1f/%.0f с" % [
		_stage_index + 1, STAGES.size(),
		str(stage.get("title", "Этап")),
		minf(_stage_elapsed_sec, stage_duration_sec),
		stage_duration_sec,
	]

	if _stage_elapsed_sec >= stage_duration_sec:
		_stage_transition_pending = true
	return {
		"running": _running,
		"stage_transition_pending": _stage_transition_pending,
		"stage_index": _stage_index,
		"status": _status_text,
		"completed_stages": _stage_results.size(),
		"total_elapsed_sec": _total_elapsed_sec,
	}


func advance_pending_stage() -> Dictionary:
	if not _running or not _stage_transition_pending:
		return {"running": _running, "finish_pending": _finish_pending}
	_stage_transition_pending = false
	_finish_stage()
	if _stage_index + 1 < STAGES.size():
		_begin_stage(_stage_index + 1)
		return {
			"running": true,
			"finish_pending": false,
			"stage_index": _stage_index,
			"completed_stages": _stage_results.size(),
		}
	_running = false
	_finish_pending = true
	return {
		"running": false,
		"finish_pending": true,
		"stage_index": _stage_index,
		"completed_stages": _stage_results.size(),
	}


func finalize_pending() -> void:
	if not _finish_pending:
		return
	_finish_pending = false
	_finish(true)


func _begin_stage(index: int) -> void:
	_stage_index = index
	_stage_elapsed_sec = 0.0
	_cache_rebuilding_elapsed_sec = 0.0
	_frame_samples.clear()
	_draw_call_samples.clear()
	_turn_samples.clear()
	_turn_worker_samples.clear()
	_turn_snapshot_samples.clear()
	_turn_commit_samples.clear()
	_turn_commit_frame_max_samples.clear()
	_turn_block_samples.clear()
	_turn_samples_skipped_battle = 0
	_ram_samples_mb.clear()
	_gpu_samples_mb.clear()
	_last_memory_sample_msec = 0
	_last_turn_sample_msec = 0
	_last_top5_sample_msec = 0
	_scenario_performance_top_by_scope.clear()
	_last_turn_serial = -1
	var terrain_renderer := _map.get_node_or_null("HexTerrainTileMapRenderer") if is_instance_valid(_map) else null
	if is_instance_valid(terrain_renderer) and terrain_renderer.has_method("reset_performance_benchmark_metrics"):
		terrain_renderer.call("reset_performance_benchmark_metrics")
	if is_instance_valid(_controller):
		var initial_snapshot_value: Variant = _controller.call("get_performance_benchmark_turn_snapshot")
		if initial_snapshot_value is Dictionary:
			_last_turn_serial = int((initial_snapshot_value as Dictionary).get("turn_completion_serial", 0))

	var stage: Dictionary = STAGES[_stage_index]
	var speed := float(stage.get("speed", 1.0))
	var stage_kind := str(stage.get("kind", ""))
	var run_simulation := stage_kind == "speed" or stage_kind == "real_game"
	_controller.call("set_performance_benchmark_state", {
		"speed_multiplier": speed,
		"simulation_running": run_simulation,
		"turn_accumulator": 0.0,
		"adaptive_turn_interval_seconds": 0.0,
	})
	_map.call("apply_performance_benchmark_camera", str(stage.get("id", "")), 0.0)
	_status_text = "Этап %d/%d · %s · подготовка" % [_stage_index + 1, STAGES.size(), str(stage.get("title", "Этап"))]


func _capture_performance_top5_window() -> void:
	if not is_instance_valid(_map) or not _map.has_method("get_performance_cost_tracker"):
		return
	var tracker_value: Variant = _map.call("get_performance_cost_tracker")
	if not is_instance_valid(tracker_value) or not tracker_value.has_method("get_top_slowest"):
		return
	# The runtime tracker keeps a rolling five-second window. Sampling it four
	# times per second preserves peaks from the full 60-second scenario.
	var current_values: Variant = tracker_value.call("get_top_slowest", 32)
	if not current_values is Array:
		return
	for current_value in current_values:
		if not current_value is Dictionary:
			continue
		var current: Dictionary = current_value
		var scope_name := str(current.get("name", ""))
		if scope_name.is_empty():
			continue
		var previous_value: Variant = _scenario_performance_top_by_scope.get(scope_name, {})
		var previous: Dictionary = previous_value if previous_value is Dictionary else {}
		_scenario_performance_top_by_scope[scope_name] = {
			"name": scope_name,
			"peak_ms": maxf(float(previous.get("peak_ms", 0.0)), float(current.get("peak_ms", 0.0))),
			"average_ms": maxf(float(previous.get("average_ms", 0.0)), float(current.get("average_ms", 0.0))),
			"last_ms": float(current.get("last_ms", 0.0)),
			"samples": maxi(int(previous.get("samples", 0)), int(current.get("samples", 0))),
		}


func _get_scenario_performance_top5() -> Array[Dictionary]:
	var ranked: Array[Dictionary] = []
	for value in _scenario_performance_top_by_scope.values():
		if value is Dictionary:
			ranked.append(value)
	ranked.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		if not is_equal_approx(float(first.get("peak_ms", 0.0)), float(second.get("peak_ms", 0.0))):
			return float(first.get("peak_ms", 0.0)) > float(second.get("peak_ms", 0.0))
		return float(first.get("average_ms", 0.0)) > float(second.get("average_ms", 0.0))
	)
	var result: Array[Dictionary] = []
	for index in range(mini(5, ranked.size())):
		result.append(ranked[index])
	return result


func _record_memory_sample() -> void:
	var ram_bytes := int(OS.get_static_memory_usage())
	if ram_bytes > 0:
		_ram_samples_mb.append(float(ram_bytes) / 1048576.0)
	var gpu_bytes := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	if gpu_bytes > 0:
		_gpu_samples_mb.append(float(gpu_bytes) / 1048576.0)


func _record_turn_samples(snapshot_value: Variant = null) -> bool:
	if not is_instance_valid(_controller):
		return true
	if snapshot_value == null:
		snapshot_value = _controller.call("get_performance_benchmark_turn_snapshot")
	if not snapshot_value is Dictionary:
		return true
	var snapshot: Dictionary = snapshot_value
	var serial := int(snapshot.get("turn_completion_serial", 0))
	if bool(snapshot.get("battle_active", false)):
		_turn_samples_skipped_battle += 1
		_last_turn_serial = serial
		return true
	if _last_turn_serial < 0:
		_last_turn_serial = serial
		return true
	if serial != _last_turn_serial:
		_last_turn_serial = serial
		var turn_ms := float(snapshot.get("last_turn_ms", -1.0))
		var worker_ms := float(snapshot.get("last_turn_worker_ms", -1.0))
		var snapshot_ms := float(snapshot.get("last_turn_snapshot_ms", -1.0))
		var commit_ms := float(snapshot.get("last_turn_commit_ms", -1.0))
		var commit_frame_max_ms := float(snapshot.get("last_turn_commit_frame_max_ms", -1.0))
		var block_ms := float(snapshot.get("last_turn_block_ms", -1.0))
		if turn_ms > 0.0:
			_turn_samples.append(turn_ms)
		if worker_ms > 0.0:
			_turn_worker_samples.append(worker_ms)
		if snapshot_ms >= 0.0:
			_turn_snapshot_samples.append(snapshot_ms)
		if commit_ms >= 0.0:
			_turn_commit_samples.append(commit_ms)
		if commit_frame_max_ms >= 0.0:
			_turn_commit_frame_max_samples.append(commit_frame_max_ms)
		if block_ms >= 0.0:
			_turn_block_samples.append(block_ms)
	return true


func _finish_stage() -> void:
	_record_turn_samples()
	var stage: Dictionary = STAGES[_stage_index]
	var frame_count := _frame_samples.size()
	var average_frame_ms := _average(_frame_samples)
	var over_33 := 0
	var over_50 := 0
	for frame_ms in _frame_samples:
		if frame_ms > 33.0:
			over_33 += 1
		if frame_ms > 50.0:
			over_50 += 1
	_capture_performance_top5_window()
	var top5: Array = _get_scenario_performance_top5()
	var terrain_cache_stats: Dictionary = {}
	var cached_layer_stats: Dictionary = {}
	if is_instance_valid(_map) and _map.has_method("get_live_world_terrain_cache_stats"):
		var terrain_stats_value: Variant = _map.call("get_live_world_terrain_cache_stats")
		if terrain_stats_value is Dictionary:
			terrain_cache_stats = terrain_stats_value
	if is_instance_valid(_map) and _map.has_method("get_live_world_cached_layer_stats"):
		var layer_stats_value: Variant = _map.call("get_live_world_cached_layer_stats")
		if layer_stats_value is Dictionary:
			cached_layer_stats = layer_stats_value
	var metrics := {
		"performance_top5": top5,
		"cache_rebuilding_sec": _cache_rebuilding_elapsed_sec,
		"cache_rebuilding_pct": 100.0 * _cache_rebuilding_elapsed_sec / maxf(0.001, _stage_elapsed_sec),
		"terrain_cache": terrain_cache_stats,
		"cached_layers": cached_layer_stats,
		"turn_samples_skipped_battle": _turn_samples_skipped_battle,
		"sample_count": frame_count,
		"duration_sec": _stage_elapsed_sec,
		"avg_fps": 1000.0 / average_frame_ms if average_frame_ms > 0.0 else 0.0,
		"avg_frame_ms": average_frame_ms,
		"p50_ms": percentile(_frame_samples, 0.50),
		"p95_ms": percentile(_frame_samples, 0.95),
		"p99_ms": percentile(_frame_samples, 0.99),
		"max_frame_ms": _maximum(_frame_samples),
		"frames_over_33": over_33,
		"frames_over_50": over_50,
		"frames_over_33_pct": 100.0 * float(over_33) / float(maxi(1, frame_count)),
		"frames_over_50_pct": 100.0 * float(over_50) / float(maxi(1, frame_count)),
		"draw_calls_avg": _average(_draw_call_samples),
		"draw_calls_max": _maximum(_draw_call_samples),
		"draw_call_samples": _draw_call_samples.size(),
		"turn_samples": _turn_samples.size(),
		"turn_avg_ms": _average_or_unavailable(_turn_samples),
		"turn_worker_samples": _turn_worker_samples.size(),
		"turn_worker_avg_ms": _average_or_unavailable(_turn_worker_samples),
		"turn_snapshot_samples": _turn_snapshot_samples.size(),
		"turn_snapshot_avg_ms": _average_or_unavailable(_turn_snapshot_samples),
		"turn_snapshot_max_ms": _maximum_or_unavailable(_turn_snapshot_samples),
		"turn_p95_ms": percentile_or_unavailable(_turn_samples, 0.95),
		"turn_max_ms": _maximum_or_unavailable(_turn_samples),
		"turn_commit_samples": _turn_commit_samples.size(),
		"turn_commit_avg_ms": _average_or_unavailable(_turn_commit_samples),
		"turn_commit_max_ms": _maximum_or_unavailable(_turn_commit_samples),
		"turn_commit_frame_max_avg_ms": _average_or_unavailable(_turn_commit_frame_max_samples),
		"turn_commit_frame_max_ms": _maximum_or_unavailable(_turn_commit_frame_max_samples),
		"turn_commit_frame_max_samples": _turn_commit_frame_max_samples.size(),
		"turn_block_samples": _turn_block_samples.size(),
		"turn_block_avg_ms": _average_or_unavailable(_turn_block_samples),
		"turn_block_max_ms": _maximum_or_unavailable(_turn_block_samples),
		"ram_samples": _ram_samples_mb.size(),
		"ram_avg_mb": _average_or_unavailable(_ram_samples_mb),
		"ram_peak_mb": _maximum_or_unavailable(_ram_samples_mb),
		"gpu_samples": _gpu_samples_mb.size(),
		"gpu_avg_mb": _average_or_unavailable(_gpu_samples_mb),
		"gpu_peak_mb": _maximum_or_unavailable(_gpu_samples_mb),
		"gpu_util_avg_pct": -1.0,
		"gpu_util_peak_pct": -1.0,
	}
	metrics["budgets"] = evaluate_budgets(metrics)
	_stage_results.append({
		"id": str(stage.get("id", "stage_%d" % _stage_index)),
		"title": str(stage.get("title", "Этап")),
		"speed_multiplier": float(stage.get("speed", 1.0)),
		"metrics": metrics,
	})


func _finish(completed: bool) -> void:
	_stage_transition_pending = false
	_finish_pending = false
	if _stage_elapsed_sec > 0.0 and _stage_index >= 0 and _stage_results.size() <= _stage_index:
		_finish_stage()
	if is_instance_valid(_map) and _map.has_method("restore_performance_benchmark_camera"):
		_map.call("restore_performance_benchmark_camera", _saved_camera_state)
	if is_instance_valid(_controller) and _controller.has_method("set_performance_benchmark_state"):
		var restore_controller_state := _saved_controller_state.duplicate(true)
		if _controller.has_method("get_performance_benchmark_turn_snapshot"):
			var final_snapshot_value: Variant = _controller.call("get_performance_benchmark_turn_snapshot")
			if final_snapshot_value is Dictionary and bool((final_snapshot_value as Dictionary).get("battle_active", false)):
				restore_controller_state["simulation_running"] = false
		_controller.call("set_performance_benchmark_state", restore_controller_state)
	_running = false
	var engine_version: Dictionary = Engine.get_version_info()
	var build := _read_build_version()
	var world_snapshot: Dictionary = {}
	if is_instance_valid(_controller) and _controller.has_method("get_performance_benchmark_world_snapshot"):
		var world_value: Variant = _controller.call("get_performance_benchmark_world_snapshot")
		if world_value is Dictionary:
			world_snapshot = world_value
	var report_data: Dictionary = {
		"schema_version": REPORT_SCHEMA_VERSION,
		"completed": completed,
		"build": build,
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"unix_time": int(Time.get_unix_time_from_system()),
		"godot_version": str(engine_version.get("string", "unknown")),
		"platform": OS.get_name(),
		"os_version": OS.get_version(),
		"viewport": {"width": _get_viewport_size().x, "height": _get_viewport_size().y},
		"world": world_snapshot,
		"duration_sec": _total_elapsed_sec,
		"expected_duration_sec": TOTAL_DURATION_SEC,
		"stages": _stage_results.duplicate(true),
		"budgets": BUDGETS.duplicate(true),
	}
	var previous_data := _load_previous_report()
	if not previous_data.is_empty():
		report_data["previous_timestamp"] = str(previous_data.get("timestamp", ""))
		report_data["comparison"] = compare_reports(report_data, previous_data)
	else:
		report_data["comparison"] = []
	_saved_report_path = _save_report(report_data)
	_last_result = report_data.duplicate(true)
	_last_report_text = build_report(report_data)
	_status_text = "Тест завершён · %d/%d сценарий · %s" % [
		_stage_results.size(), STAGES.size(), "отчёт сохранён" if not _saved_report_path.is_empty() else "ошибка сохранения",
	]


func _save_report(report_data: Dictionary) -> String:
	var make_dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT_DIRECTORY))
	if make_dir_error != OK and make_dir_error != ERR_ALREADY_EXISTS:
		return ""
	var stamp := str(report_data.get("timestamp", "unknown")).replace(":", "-").replace("/", "-").replace("T", "_").replace(" ", "_")
	var build_slug := str(report_data.get("build", "build")).to_lower()
	for character in [" ", ".", "/", "\\", ":", "—", "(", ")"]:
		build_slug = build_slug.replace(character, "-")
	while build_slug.contains("--"):
		build_slug = build_slug.replace("--", "-")
	var basename := "%s_%s_%d" % [stamp, build_slug.strip_edges(), int(report_data.get("unix_time", 0))]
	var json_path := "%s/%s.json" % [REPORT_DIRECTORY, basename]
	var json_file := FileAccess.open(json_path, FileAccess.WRITE)
	if json_file == null:
		return ""
	json_file.store_string(JSON.stringify(report_data, "\t", false) + "\n")
	json_file.close()
	var text_path := "%s/%s.txt" % [REPORT_DIRECTORY, basename]
	var text_file := FileAccess.open(text_path, FileAccess.WRITE)
	if text_file != null:
		text_file.store_string(build_report(report_data))
		text_file.close()
	return text_path


func _load_previous_report() -> Dictionary:
	var directory := DirAccess.open(REPORT_DIRECTORY)
	if directory == null:
		return {}
	var filenames := PackedStringArray()
	directory.list_dir_begin()
	var filename := directory.get_next()
	while not filename.is_empty():
		if not directory.current_is_dir() and filename.ends_with(".json"):
			filenames.append(filename)
		filename = directory.get_next()
	directory.list_dir_end()
	if filenames.is_empty():
		return {}
	filenames.sort()
	for file_index in range(filenames.size() - 1, -1, -1):
		var previous_file := FileAccess.open("%s/%s" % [REPORT_DIRECTORY, filenames[file_index]], FileAccess.READ)
		if previous_file == null:
			continue
		var parsed: Variant = JSON.parse_string(previous_file.get_as_text())
		previous_file.close()
		if parsed is Dictionary and int(parsed.get("schema_version", 0)) == REPORT_SCHEMA_VERSION and bool(parsed.get("completed", false)):
			return parsed
	return {}


static func build_report(report_data: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append("PROJECT EMBER — СТЕНД ПРОИЗВОДИТЕЛЬНОСТИ")
	lines.append("Сборка: %s" % str(report_data.get("build", "неизвестно")))
	lines.append("Дата: %s" % str(report_data.get("timestamp", "неизвестно")))
	lines.append("Godot: %s | Рендерер проекта: GL Compatibility" % str(report_data.get("godot_version", "неизвестно")))
	lines.append("Платформа: %s | ОС: %s" % [str(report_data.get("platform", "неизвестно")), str(report_data.get("os_version", "неизвестно"))])
	var viewport_value: Variant = report_data.get("viewport", Vector2i.ZERO)
	var viewport := Vector2i.ZERO
	if viewport_value is Vector2i:
		viewport = viewport_value
	elif viewport_value is Dictionary:
		viewport = Vector2i(int((viewport_value as Dictionary).get("width", 0)), int((viewport_value as Dictionary).get("height", 0)))
	lines.append("Viewport: %d×%d | длительность: %.1f/60 с" % [viewport.x, viewport.y, float(report_data.get("duration_sec", 0.0))])
	var world_value: Variant = report_data.get("world", {})
	if world_value is Dictionary and not (world_value as Dictionary).is_empty():
		var world: Dictionary = world_value
		lines.append("Мир: %s · радиус %d · гексов %d" % [
			str(world.get("world_size_id", "неизвестно")),
			int(world.get("world_radius", 0)),
			int(world.get("world_hex_count", 0)),
		])
		lines.append("Вход в Live World (до первого preview): %s · bootstrap: %s · первый слой: %s" % [
			_format_metric(world.get("entry_duration_ms", -1.0), "%.1f мс"),
			_format_metric(world.get("world_state_bootstrap_ms", -1.0), "%.1f мс"),
			"готов" if bool(world.get("initial_terrain_preview_ready", false)) else "тайм-аут / не готов",
		])
		lines.append("Старт приложения · чтение/проверка сохранения: %s · применение сохранения: %s · прогрев мира: %s" % [
			_format_metric(world.get("campaign_save_read_ms", -1.0), "%.1f мс"),
			_format_metric(world.get("campaign_save_apply_ms", -1.0), "%.1f мс"),
			_format_metric(world.get("campaign_world_prewarm_ms", -1.0), "%.1f мс"),
		])
	lines.append("Статус сценария: %s" % ("ПОЛНЫЙ" if bool(report_data.get("completed", false)) else "ПРЕРВАН / ЧАСТИЧНЫЙ"))
	lines.append("Бюджеты: p95 кадра ≤33 мс · максимум кадра ≤50 мс · фрагмент применения ≤8 мс")
	lines.append("")
	var stages_value: Variant = report_data.get("stages", [])
	if stages_value is Array:
		for stage_value in stages_value:
			if not stage_value is Dictionary:
				continue
			var stage: Dictionary = stage_value
			var metrics_value: Variant = stage.get("metrics", {})
			if not metrics_value is Dictionary:
				continue
			var metrics: Dictionary = metrics_value
			lines.append("[%s] %s" % [str(stage.get("id", "stage")), str(stage.get("title", "Этап"))])
			lines.append("  FPS средний: %.1f | кадр p50/p95/p99: %.2f / %.2f / %.2f мс | максимум: %.2f мс" % [
				float(metrics.get("avg_fps", 0.0)), float(metrics.get("p50_ms", 0.0)), float(metrics.get("p95_ms", 0.0)),
				float(metrics.get("p99_ms", 0.0)), float(metrics.get("max_frame_ms", 0.0)),
			])
			lines.append("  Кадры >33/>50 мс: %d / %d (%.2f%% / %.2f%%)" % [
				int(metrics.get("frames_over_33", 0)), int(metrics.get("frames_over_50", 0)),
				float(metrics.get("frames_over_33_pct", 0.0)), float(metrics.get("frames_over_50_pct", 0.0)),
			])
			lines.append("  Draw calls среднее/максимум: %.1f / %.0f" % [float(metrics.get("draw_calls_avg", 0.0)), float(metrics.get("draw_calls_max", 0.0))])
			lines.append("  Доля времени «Кэш карты: пересобирается»: %.2f%% (%.2f из %.1f с)" % [float(metrics.get("cache_rebuilding_pct", -1.0)), float(metrics.get("cache_rebuilding_sec", -1.0)), float(metrics.get("duration_sec", 0.0))])
			lines.append("  Ход end-to-end: %s | WorkerThreadPool: %s (замеров %d) | p95 хода %s | максимум %s | замеров %d" % [
				_format_metric(metrics.get("turn_avg_ms", -1.0), "%.2f мс"),
				_format_metric(metrics.get("turn_worker_avg_ms", -1.0), "%.2f мс"),
				int(metrics.get("turn_worker_samples", 0)),
				_format_metric(metrics.get("turn_p95_ms", -1.0), "%.2f мс"),
				_format_metric(metrics.get("turn_max_ms", -1.0), "%.2f мс"),
				int(metrics.get("turn_samples", 0)),
			])
			lines.append("  Снимок состояния (главный поток): среднее %s | максимум %s | замеров %d" % [
				_format_metric(metrics.get("turn_snapshot_avg_ms", -1.0), "%.2f мс"),
				_format_metric(metrics.get("turn_snapshot_max_ms", -1.0), "%.2f мс"),
				int(metrics.get("turn_snapshot_samples", 0)),
			])
			lines.append("  Применение результата: сумма CPU за ход — среднее %s | максимум %s | замеров %d" % [
				_format_metric(metrics.get("turn_commit_avg_ms", -1.0), "%.2f мс"),
				_format_metric(metrics.get("turn_commit_max_ms", -1.0), "%.2f мс"),
				int(metrics.get("turn_commit_samples", 0)),
			])
			lines.append("  Максимальный фрагмент применения за кадр: среднее %s | максимум %s | замеров %d" % [
				_format_metric(metrics.get("turn_commit_frame_max_avg_ms", -1.0), "%.2f мс"),
				_format_metric(metrics.get("turn_commit_frame_max_ms", -1.0), "%.2f мс"),
				int(metrics.get("turn_commit_frame_max_samples", 0)),
			])
			lines.append("  Занятие главного потока (максимальный фрагмент кадра): среднее %s | максимум %s | замеров %d" % [
				_format_metric(metrics.get("turn_block_avg_ms", -1.0), "%.2f мс"),
				_format_metric(metrics.get("turn_block_max_ms", -1.0), "%.2f мс"),
				int(metrics.get("turn_block_samples", 0)),
			])
			lines.append("  RAM движка среднее/пик: %s / %s | GPU-память среднее/пик: %s / %s" % [
				_format_metric(metrics.get("ram_avg_mb", -1.0), "%.1f МБ"), _format_metric(metrics.get("ram_peak_mb", -1.0), "%.1f МБ"),
				_format_metric(metrics.get("gpu_avg_mb", -1.0), "%.1f МБ"), _format_metric(metrics.get("gpu_peak_mb", -1.0), "%.1f МБ"),
			])
			lines.append("  Загрузка GPU средняя/пик: %s / %s (API Godot не предоставляет процент загрузки)" % [
				_format_metric(metrics.get("gpu_util_avg_pct", -1.0), "%.1f%%"), _format_metric(metrics.get("gpu_util_peak_pct", -1.0), "%.1f%%"),
			])
			var budgets_value: Variant = metrics.get("budgets", {})
			if budgets_value is Dictionary:
				var budget_parts := PackedStringArray()
				for budget in BUDGETS:
					var budget_key := str(budget.get("key", ""))
					budget_parts.append("%s: %s" % [str(budget.get("title", budget_key)), str((budgets_value as Dictionary).get(budget_key, "Н/Д"))])
				lines.append("  Бюджеты: " + " · ".join(budget_parts))
			var cache_value: Variant = metrics.get("terrain_cache", {})
			if cache_value is Dictionary and not (cache_value as Dictionary).is_empty():
				var cache_stats: Dictionary = cache_value
				lines.append("  TileMap: LOD %d · окно %d гексов · тайлов %d · кэшей %d · загрузка TileSet %.2f мс · update_internals %.2f мс" % [
					int(cache_stats.get("lod_step", 0)), int(cache_stats.get("source_cells", 0)), int(cache_stats.get("rendered_tiles", 0)), int(cache_stats.get("cached_lod_windows", 0)), float(cache_stats.get("tilemap_tileset_load_ms", -1.0)), float(cache_stats.get("tilemap_update_internals_ms", 0.0)),
				])
				lines.append("  tilemap_set_cells_terrain_connect: %.2f мс · вызовов %d · максимум вызова %.2f мс (%d клет.)" % [
					float(cache_stats.get("tilemap_set_cells_terrain_connect_total_ms", 0.0)),
					int(cache_stats.get("tilemap_set_cells_terrain_connect_total_calls", 0)),
					float(cache_stats.get("tilemap_set_cells_terrain_connect_total_max_call_ms", 0.0)),
					int(cache_stats.get("tilemap_set_cells_terrain_connect_total_max_cells", 0)),
				])
				lines.append("  Предвычисленные atlas-тайлы через set_cell: %d базовых + %d переходных · %d вызовов · %.2f мс (макс. %.2f мс)" % [
					int(cache_stats.get("tilemap_precomputed_base_cells", 0)),
					int(cache_stats.get("tilemap_precomputed_transition_cells", 0)),
					int(cache_stats.get("tilemap_ground_set_cell_total_calls", 0)),
					float(cache_stats.get("tilemap_ground_set_cell_total_ms", 0.0)),
					float(cache_stats.get("tilemap_ground_set_cell_total_max_call_ms", 0.0)),
				])
				lines.append("  Рисунки без точного atlas-совпадения → Terrain Connect: %d клеток · готовых типов базовых тайлов: %d · точных шестисторонних рисунков: %d" % [
					int(cache_stats.get("tilemap_transition_cells", 0)),
					int(cache_stats.get("tilemap_precomputed_base_terrain_count", 0)),
					int(cache_stats.get("tilemap_precomputed_exact_pattern_count", 0)),
				])
				lines.append("  tilemap_window_apply_batch CPU: сумма %.2f мс · логических батчей %d · максимум CPU батча %.2f мс · фрагмент одного кадра максимум %.2f мс" % [
					float(cache_stats.get("tilemap_window_apply_batch_total_ms", 0.0)),
					int(cache_stats.get("tilemap_window_apply_batch_total_count", 0)),
					float(cache_stats.get("tilemap_window_apply_batch_total_max_ms", 0.0)),
					float(cache_stats.get("tilemap_window_apply_frame_fragment_max_ms", 0.0)),
				])
				lines.append("  feature set_cell: %.2f мс / %d вызовов (макс. %.2f мс)" % [
					float(cache_stats.get("tilemap_feature_set_cell_total_ms", 0.0)),
					int(cache_stats.get("tilemap_feature_set_cell_total_calls", 0)),
					float(cache_stats.get("tilemap_feature_set_cell_total_max_call_ms", 0.0)),
				])
				lines.append("  Подготовка кэша: %.2f мс · ImageTexture.update: см. ТОП-5 · ΔRAM %.1f КБ · Δобъектов %+d" % [
					float(cache_stats.get("window_prepare_ms", 0.0)),
					float(cache_stats.get("window_static_memory_delta_kb", 0.0)),
					int(cache_stats.get("window_object_delta", 0)),
				])
			if int(metrics.get("turn_samples_skipped_battle", 0)) > 0:
				lines.append("  Пропущено интервалов замера хода во время битвы: %d" % int(metrics.get("turn_samples_skipped_battle", 0)))
			var top5_value: Variant = metrics.get("performance_top5", [])
			if top5_value is Array and not (top5_value as Array).is_empty():
				lines.append("  ТОП-5 дорогих участков за весь сценарий (максимумы скользящих окон 5 с):")
				for top_value in top5_value:
					if not top_value is Dictionary:
						continue
					lines.append("    %s · пик %.2f мс · макс. среднее окна %.2f мс · замеров в окне %d" % [
						str(top_value.get("name", "")),
						float(top_value.get("peak_ms", 0.0)),
						float(top_value.get("average_ms", 0.0)),
						int(top_value.get("samples", 0)),
					])
			lines.append("")

	var comparison_value: Variant = report_data.get("comparison", [])
	lines.append("СРАВНЕНИЕ С ПРЕДЫДУЩИМ ОТЧЁТОМ")
	if not comparison_value is Array or (comparison_value as Array).is_empty():
		lines.append("  Предыдущего отчёта нет — эта серия станет базовой.")
	else:
		lines.append("  Предыдущий отчёт: %s" % str(report_data.get("previous_timestamp", "неизвестно")))
		for comparison_value_item in comparison_value:
			if not comparison_value_item is Dictionary:
				continue
			var comparison: Dictionary = comparison_value_item
			lines.append("  %s · %s: %s" % [str(comparison.get("stage", "этап")), str(comparison.get("metric", "метрика")), str(comparison.get("result", "нет данных"))])
	lines.append("")
	lines.append("Примечания: RAM — оценка памяти, выделенной движку; GPU-память — оценка видеопамяти RenderingServer, не полный PSS процесса и не счётчик физической VRAM. Загрузка GPU в процентах не предоставляется API Godot 4 для этого рендерного пути и указана Н/Д. Если значение памяти недоступно в Release/GL Compatibility, указано Н/Д. Время хода end-to-end и WorkerThreadPool выводятся отдельно. Занятие главного потока включает ожидание WorkerThreadPool и применение результата внутри синхронного завершения хода; это индикатор потенциальной блокировки ввода, не синтетическая задержка касания. Применение результата выделено отдельно. Счётчик draw calls — значение рендерера на момент выборки.")
	return "\n".join(lines) + "\n"


static func evaluate_budgets(metrics: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for budget in BUDGETS:
		var key := str(budget.get("key", ""))
		var value := float(metrics.get(key, -1.0))
		if value < 0.0:
			result[key] = "Н/Д"
			continue
		var limit := float(budget.get("limit", 0.0))
		var passed := value >= limit if str(budget.get("direction", "max")) == "min" else value <= limit
		result[key] = "OK" if passed else "ПЛОХО"
	return result


static func compare_reports(current_report: Dictionary, previous_report: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var old_stages: Dictionary = {}
	var old_stages_value: Variant = previous_report.get("stages", [])
	if old_stages_value is Array:
		for old_stage_value in old_stages_value:
			if old_stage_value is Dictionary:
				old_stages[str(old_stage_value.get("id", ""))] = old_stage_value
	var new_stages_value: Variant = current_report.get("stages", [])
	if not new_stages_value is Array:
		return result
	for new_stage_value in new_stages_value:
		if not new_stage_value is Dictionary:
			continue
		var new_stage: Dictionary = new_stage_value
		var stage_id := str(new_stage.get("id", ""))
		if not old_stages.has(stage_id):
			continue
		var new_metrics_value: Variant = new_stage.get("metrics", {})
		var old_metrics_value: Variant = old_stages[stage_id].get("metrics", {})
		if not new_metrics_value is Dictionary or not old_metrics_value is Dictionary:
			continue
		var new_metrics: Dictionary = new_metrics_value
		var old_metrics: Dictionary = old_metrics_value
		for metric_definition in COMPARISON_METRICS:
			var metric_key := str(metric_definition.get("key", ""))
			var new_value := float(new_metrics.get(metric_key, -1.0))
			var old_value := float(old_metrics.get(metric_key, -1.0))
			if new_value < 0.0 or old_value < 0.0:
				continue
			var result_text := ""
			var delta_pct := 0.0
			var trend := "без заметных изменений"
			if old_value <= 0.0001:
				if new_value > 0.0001:
					trend = "ухудшение" if str(metric_definition.get("direction", "max")) == "max" else "улучшение"
					result_text = "%s (новое значение вместо 0; процент не вычисляется)" % trend
			else:
				delta_pct = (new_value - old_value) / old_value * 100.0
				var lower_is_better := str(metric_definition.get("direction", "max")) == "max"
				var improved := delta_pct < -0.5 if lower_is_better else delta_pct > 0.5
				var worsened := delta_pct > 0.5 if lower_is_better else delta_pct < -0.5
				trend = "улучшение" if improved else ("ухудшение" if worsened else "без заметных изменений")
				result_text = "%s %+.1f%%" % [trend, delta_pct]
			result.append({
				"stage": str(new_stage.get("title", stage_id)),
				"metric": str(metric_definition.get("title", metric_key)),
				"key": metric_key,
				"current": new_value,
				"previous": old_value,
				"delta_pct": delta_pct,
				"trend": trend,
				"result": result_text,
			})
	return result


static func percentile(values: Array[float], ratio: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var clamped_ratio := clampf(ratio, 0.0, 1.0)
	var position := clamped_ratio * float(sorted.size() - 1)
	var lower_index := floori(position)
	var upper_index := mini(sorted.size() - 1, lower_index + 1)
	var fraction := position - float(lower_index)
	return lerpf(sorted[lower_index], sorted[upper_index], fraction)


static func percentile_or_unavailable(values: Array[float], ratio: float) -> float:
	return percentile(values, ratio) if not values.is_empty() else -1.0


static func _average(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += value
	return total / float(values.size())


static func _average_or_unavailable(values: Array[float]) -> float:
	return _average(values) if not values.is_empty() else -1.0


static func _maximum(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var result := values[0]
	for value in values:
		result = maxf(result, value)
	return result


static func _maximum_or_unavailable(values: Array[float]) -> float:
	return _maximum(values) if not values.is_empty() else -1.0


static func _format_metric(value: Variant, format_string: String) -> String:
	var metric := float(value)
	return "Н/Д" if metric < 0.0 else format_string % metric


func _read_build_version() -> String:
	var file := FileAccess.open("res://VERSION.txt", FileAccess.READ)
	if file == null:
		return "Project Ember (версия не указана)"
	var result := file.get_line().strip_edges()
	file.close()
	return result if not result.is_empty() else "Project Ember (версия не указана)"


func _get_viewport_size() -> Vector2i:
	if is_instance_valid(_map) and _map.get_viewport() != null:
		return Vector2i(_map.get_viewport().get_visible_rect().size)
	return Vector2i.ZERO
