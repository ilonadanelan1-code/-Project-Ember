extends SceneTree

const MapDetailsScript = preload("res://scripts/strategic_map_details.gd")
const WorldScript = preload("res://scripts/world_generator.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	var start := Vector2i(-9, 3)
	var finish := Vector2i(4, -8)
	var route := MapDetailsScript.axial_line(start, finish)
	var expected_distance := MapDetailsScript.axial_distance(start, finish)
	_check(route.size() == expected_distance + 1, "axial road route contains one cell per hex step")
	_check(not route.is_empty() and route[0] == start and route[route.size() - 1] == finish, "axial road route preserves both city endpoints")
	var route_is_contiguous := true
	for index in range(1, route.size()):
		if WorldScript.hex_distance(route[index - 1], route[index]) != 1:
			route_is_contiguous = false
	_check(route_is_contiguous, "road route advances only through adjacent hexes")
	_check(MapDetailsScript.axial_line(start, start) == [start], "road route safely handles a city connected to itself")

	var seed_value := 842173
	var sample_cell := Vector2i(-17, 23)
	_check(
		MapDetailsScript.landmark_roll(sample_cell, seed_value) == MapDetailsScript.landmark_roll(sample_cell, seed_value),
		"natural landmark placement is stable for a fixed world seed"
	)
	_check(
		MapDetailsScript.landmark_roll(sample_cell, seed_value) != MapDetailsScript.landmark_roll(sample_cell, seed_value + 1),
		"natural landmark placement responds to a different world seed"
	)

	var expected_features := {
		"hills": "peak",
		"forest": "elder_tree",
		"water": "islet",
		"plain": "standing_stone",
	}
	for terrain_kind in expected_features:
		var found_feature := false
		for q in range(-35, 36):
			for r in range(-35, 36):
				if MapDetailsScript.landmark_kind(Vector2i(q, r), terrain_kind, seed_value) == str(expected_features[terrain_kind]):
					found_feature = true
					break
			if found_feature:
				break
		_check(found_feature, "%s terrain has a deterministic natural landmark variant" % terrain_kind)
	_check(MapDetailsScript.landmark_kind(sample_cell, "void", seed_value).is_empty(), "unknown terrain never receives a natural landmark")
	_check(MapDetailsScript.should_show_city_labels(0.72), "city labels activate at readable strategic zoom")
	_check(not MapDetailsScript.should_show_city_labels(0.71), "city labels stay hidden when the map is too distant")
	_check(MapDetailsScript.should_show_settlement_detail(0.30, true), "Live World settlement detail appears at the close map zoom threshold")
	_check(not MapDetailsScript.should_show_settlement_detail(0.29, true), "Live World settlement detail stays simplified below the close zoom threshold")
	_check(MapDetailsScript.should_show_settlement_detail(0.46, false), "campaign settlement detail appears at its close map zoom threshold")
	_check(not MapDetailsScript.should_show_settlement_detail(0.45, false), "campaign settlement detail stays simplified below its close zoom threshold")	
	var settlement_level_one := MapDetailsScript.get_settlement_visual_profile(1)
	var settlement_level_two := MapDetailsScript.get_settlement_visual_profile(8)
	var settlement_level_three := MapDetailsScript.get_settlement_visual_profile(14)
	_check(int(settlement_level_one.get("level", 0)) == 1 and str(settlement_level_one.get("name", "")) == "Поселение", "population one maps to the settlement visual profile")
	_check(int(settlement_level_two.get("level", 0)) == 2 and int(settlement_level_two.get("next_population", 0)) == 14, "population eight maps to a city with the existing level-three threshold")
	_check(int(settlement_level_three.get("level", 0)) == 3 and int(settlement_level_three.get("next_population", -1)) == 0, "population fourteen maps to a metropolitan profile with no further threshold")
	_check(int(settlement_level_two.get("population_to_next", -1)) == 6 and int(settlement_level_three.get("population_to_next", -1)) == 0, "settlement profile reports bounded progress to the next existing population threshold")
	_check(MapDetailsScript.get_improvement_visual_stage(0) == 1 and MapDetailsScript.get_improvement_visual_stage(2) == 2 and MapDetailsScript.get_improvement_visual_stage(9) == 3, "improvement visual stages clamp to the three existing city tiers")

	if _failures > 0:
		printerr("Strategic map art tests failed: %d" % _failures)
		quit(1)
	else:
		print("All strategic map art smoke tests passed.")
		quit(0)
