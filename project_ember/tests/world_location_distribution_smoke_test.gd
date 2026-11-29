extends SceneTree

const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")

const WORLD_PROFILES: Array[Dictionary] = [
	{"id": "small", "radius": 72},
	{"id": "standard", "radius": 81},
	{"id": "large", "radius": 89},
]
const MATCHED_SEEDS: Array[int] = [842173, 1, 17, 1902407, 3, 42, 314159, 27182818]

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
	var scenario_count := 0
	var total_nexuses := 0
	var total_locations := 0
	for profile in WORLD_PROFILES:
		var world_id := str(profile.get("id", "unknown"))
		var radius := int(profile.get("radius", WorldGeneratorScript.WORLD_RADIUS))
		WorldGeneratorScript.set_active_world_radius(radius)
		var profile_nexuses := 0
		var profile_locations := 0
		for seed_value in MATCHED_SEEDS:
			var locations := WorldLocationCatalogScript.generate_locations(
				seed_value,
				WorldGeneratorScript.WORLD_GENERATION_VERSION
			)
			var nexus_distances: Array[int] = []
			var nexus_count := 0
			var unique_cells: Dictionary = {}
			var all_inside := true
			var all_spaced := true
			var all_nexuses_clear := true
			for index in range(locations.size()):
				var location: Dictionary = locations[index]
				var cell := WorldGeneratorScript.array_to_cell(location.get("cell", []), Vector2i(9999, 9999))
				all_inside = all_inside and WorldGeneratorScript.is_inside_world(cell)
				var cell_key := "%d:%d" % [cell.x, cell.y]
				if unique_cells.has(cell_key):
					all_spaced = false
				unique_cells[cell_key] = true
				for other_index in range(index + 1, locations.size()):
					var other_cell := WorldGeneratorScript.array_to_cell(
						locations[other_index].get("cell", []),
						Vector2i(9999, 9999)
					)
					if WorldGeneratorScript.hex_distance(cell, other_cell) < WorldLocationCatalogScript.MIN_LOCATION_DISTANCE:
						all_spaced = false
				if str(location.get("type", "")) != "leyline_nexus":
					continue
				nexus_count += 1
				var nearest_capital_distance := WorldLocationCatalogScript.get_nearest_capital_distance(cell)
				var minimum_clearance := WorldLocationCatalogScript.get_minimum_leyline_capital_distance(radius)
				all_nexuses_clear = all_nexuses_clear and nearest_capital_distance >= minimum_clearance
				nexus_distances.append(nearest_capital_distance)

			_check(locations.size() <= WorldLocationCatalogScript.MAX_LOCATIONS, "%s seed %d: POI limit respected" % [world_id, seed_value])
			_check(nexus_count >= 2, "%s seed %d: at least two leyline nexuses generated" % [world_id, seed_value])
			_check(all_inside, "%s seed %d: every POI is inside the selected world" % [world_id, seed_value])
			_check(all_spaced, "%s seed %d: POIs are unique and respect minimum spacing" % [world_id, seed_value])
			_check(all_nexuses_clear, "%s seed %d: v4 nexuses meet the 0.20 clearance from all ten capitals" % [world_id, seed_value])
			print(
				"PLACEMENT|world=%s|radius=%d|seed=%d|locations=%d|nexuses=%d|nearest_capital_distances=%s"
				% [world_id, radius, seed_value, locations.size(), nexus_count, JSON.stringify(nexus_distances)]
			)
			profile_nexuses += nexus_count
			profile_locations += locations.size()
			total_nexuses += nexus_count
			total_locations += locations.size()
			scenario_count += 1
		print(
			"PLACEMENT_SUMMARY|world=%s|scenarios=%d|average_locations=%.2f|average_nexuses=%.2f"
			% [
				world_id,
				MATCHED_SEEDS.size(),
				float(profile_locations) / float(MATCHED_SEEDS.size()),
				float(profile_nexuses) / float(MATCHED_SEEDS.size())
			]
		)
	_check(scenario_count == 24, "all 8 matched seeds are tested on all 3 world sizes")
	print(
		"PLACEMENT_TOTAL|scenarios=%d|locations=%d|nexuses=%d"
		% [scenario_count, total_locations, total_nexuses]
	)
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	if _failures == 0:
		print("All %d world location distribution checks passed." % _checks)
	else:
		push_error("World location distribution checks failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
