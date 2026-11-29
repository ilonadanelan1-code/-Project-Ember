extends SceneTree

const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")

const WORLD_PROFILES: Array[Dictionary] = [
	{"id": "small", "radius": 72},
	{"id": "standard", "radius": 81},
	{"id": "large", "radius": 89},
]
const SEEDS: Array[int] = [
	842173, 1, 17, 1902407, 3, 42, 314159, 27182818,
	20261129, 8675309, 123456789, 987654321,
	42424242, 31415926, 2718281, 654321,
]
const COEFFICIENTS: Array[float] = [0.15, 0.20, 0.25]

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	var tested_world_coefficient_pairs := 0
	var minimum_candidate_counts := {"0.15": 999999, "0.20": 999999, "0.25": 999999}

	for profile in WORLD_PROFILES:
		var world_id := str(profile["id"])
		var radius := int(profile["radius"])
		WorldGeneratorScript.set_active_world_radius(radius)
		for coefficient in COEFFICIENTS:
			var threshold := ceili(float(radius) * coefficient)
			var coefficient_key := "%.2f" % coefficient
			for seed_value in SEEDS:
				# Measure the existing deterministic 72-POI pool. The nearest-capital
				# helper resolves all nine scaled AI capitals plus the player capital
				# using this profile's active radius.
				var locations := WorldLocationCatalogScript.generate_locations(seed_value, 3)
				var eligible := 0
				for location_value in locations:
					var cell := WorldGeneratorScript.array_to_cell(location_value.get("cell", []))
					var nearest_capital := WorldLocationCatalogScript.get_nearest_capital_distance(cell)
					if nearest_capital >= threshold:
						eligible += 1
				minimum_candidate_counts[coefficient_key] = mini(int(minimum_candidate_counts[coefficient_key]), eligible)
				_check(eligible >= 2, "%s seed %d coefficient %s has at least two eligible cells (found %d, required %d)" % [
					world_id, seed_value, coefficient_key, eligible, threshold
				])
				_check(locations.size() == WorldLocationCatalogScript.MAX_LOCATIONS, "%s seed %d keeps the full 72-POI candidate pool" % [world_id, seed_value])
				print("CLEARANCE_CANDIDATES|world=%s|radius=%d|seed=%d|coefficient=%s|min_distance=%d|eligible=%d|poi_count=%d" % [
					world_id, radius, seed_value, coefficient_key, threshold, eligible, locations.size()
				])
			tested_world_coefficient_pairs += 1

	_check(
		tested_world_coefficient_pairs == WORLD_PROFILES.size() * COEFFICIENTS.size(),
		"all three map sizes were measured for each of the three coefficients"
	)
	print("CLEARANCE_CANDIDATE_SUMMARY|min_eligible_015=%d|min_eligible_020=%d|min_eligible_025=%d|seed_count=%d|world_count=%d|world_coefficient_pairs=%d" % [
		int(minimum_candidate_counts["0.15"]),
		int(minimum_candidate_counts["0.20"]),
		int(minimum_candidate_counts["0.25"]),
		SEEDS.size(),
		WORLD_PROFILES.size(),
		tested_world_coefficient_pairs,
	])
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	if _failures == 0:
		print("All %d leyline clearance candidate checks passed." % _checks)
	else:
		push_error("Leyline clearance candidate checks failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
