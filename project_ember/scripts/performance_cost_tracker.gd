extends RefCounted
class_name PerformanceCostTracker

const WINDOW_MSEC := 5000
const MAX_SAMPLES_PER_SCOPE := 600
const SAMPLE_STRIDE := 2

# Each sample is stored as two integers [timestamp_msec, elapsed_usec].
# Avoid one transient Dictionary allocation for every measured frame scope.
var _samples_by_scope: Dictionary = {}


func record_usec(scope_name: String, elapsed_usec: int) -> void:
	if scope_name.is_empty():
		return
	var samples: Array[int]
	if _samples_by_scope.has(scope_name):
		samples = _samples_by_scope[scope_name]
	else:
		samples = []
		_samples_by_scope[scope_name] = samples
	var now := Time.get_ticks_msec()
	samples.append(now)
	samples.append(maxi(0, elapsed_usec))
	while samples.size() >= SAMPLE_STRIDE and now - samples[0] > WINDOW_MSEC:
		samples.pop_front()
		samples.pop_front()
	while samples.size() > MAX_SAMPLES_PER_SCOPE * SAMPLE_STRIDE:
		samples.pop_front()
		samples.pop_front()


func get_top_slowest(max_count: int = 5) -> Array[Dictionary]:
	var ranked: Array[Dictionary] = []
	var now := Time.get_ticks_msec()
	for scope_name in _samples_by_scope:
		var samples: Array[int] = _samples_by_scope[scope_name]
		var total_usec := 0
		var peak_usec := 0
		var last_usec := 0
		var valid_count := 0
		for sample_index in range(0, samples.size(), SAMPLE_STRIDE):
			var sample_time := samples[sample_index]
			if now - sample_time > WINDOW_MSEC:
				continue
			var elapsed := maxi(0, samples[sample_index + 1])
			total_usec += elapsed
			peak_usec = maxi(peak_usec, elapsed)
			last_usec = elapsed
			valid_count += 1
		if valid_count <= 0:
			continue
		ranked.append({
			"name": str(scope_name),
			"peak_ms": float(peak_usec) / 1000.0,
			"average_ms": float(total_usec) / float(valid_count) / 1000.0,
			"last_ms": float(last_usec) / 1000.0,
			"samples": valid_count,
		})
	ranked.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		if not is_equal_approx(float(first.get("peak_ms", 0.0)), float(second.get("peak_ms", 0.0))):
			return float(first.get("peak_ms", 0.0)) > float(second.get("peak_ms", 0.0))
		return float(first.get("average_ms", 0.0)) > float(second.get("average_ms", 0.0))
	)
	var result: Array[Dictionary] = []
	for index in range(mini(maxi(0, max_count), ranked.size())):
		result.append(ranked[index])
	return result


func clear() -> void:
	_samples_by_scope.clear()

