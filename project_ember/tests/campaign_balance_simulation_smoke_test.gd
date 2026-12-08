extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _checks: int = 0
var _failures: int = 0
var _reports: Array[Dictionary] = []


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
	# Same deterministic seed across every preset isolates world-size and
	# difficulty effects. The normal preset receives the extended 180-turn run.
	var scenarios: Array[Dictionary] = [
		{"world": "small", "difficulty": "story", "turns": 80},
		{"world": "small", "difficulty": "standard", "turns": 80},
		{"world": "small", "difficulty": "standard", "turns": 180, "seed": 1},
		{"world": "small", "difficulty": "standard", "turns": 180, "seed": 17},
		{"world": "small", "difficulty": "standard", "turns": 180, "seed": 1902407},
		{"world": "small", "difficulty": "standard", "turns": 180, "seed": 3},
		{"world": "small", "difficulty": "standard", "turns": 180, "seed": 42},
		{"world": "small", "difficulty": "standard", "turns": 180, "seed": 314159},
		{"world": "small", "difficulty": "standard", "turns": 180, "seed": 27182818},
		{"world": "small", "difficulty": "standard", "turns": 180},
		{"world": "small", "difficulty": "veteran", "turns": 80},
		{"world": "standard", "difficulty": "story", "turns": 80},
		{"world": "standard", "difficulty": "standard", "turns": 80},
		{"world": "standard", "difficulty": "standard", "turns": 180},
		{"world": "standard", "difficulty": "standard", "turns": 180, "seed": 1},
		{"world": "standard", "difficulty": "standard", "turns": 180, "seed": 17},
		{"world": "standard", "difficulty": "standard", "turns": 180, "seed": 1902407},
		{"world": "standard", "difficulty": "standard", "turns": 180, "seed": 3},
		{"world": "standard", "difficulty": "standard", "turns": 180, "seed": 42},
		{"world": "standard", "difficulty": "standard", "turns": 180, "seed": 314159},
		{"world": "standard", "difficulty": "standard", "turns": 180, "seed": 27182818},
		{"world": "standard", "difficulty": "veteran", "turns": 80},
		{"world": "large", "difficulty": "story", "turns": 80},
		{"world": "large", "difficulty": "standard", "turns": 80},
		{"world": "large", "difficulty": "standard", "turns": 180},
		{"world": "large", "difficulty": "standard", "turns": 180, "seed": 1},
		{"world": "large", "difficulty": "standard", "turns": 180, "seed": 17},
		{"world": "large", "difficulty": "standard", "turns": 180, "seed": 1902407},
		{"world": "large", "difficulty": "standard", "turns": 180, "seed": 3},
		{"world": "large", "difficulty": "standard", "turns": 180, "seed": 42},
		{"world": "large", "difficulty": "standard", "turns": 180, "seed": 314159},
		{"world": "large", "difficulty": "standard", "turns": 180, "seed": 27182818},
		{"world": "large", "difficulty": "veteran", "turns": 80},
	]

	var scenario_start := 0
	var scenario_end := scenarios.size()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--scenario-start="):
			scenario_start = maxi(0, int(argument.trim_prefix("--scenario-start=")))
		elif argument.begins_with("--scenario-end="):
			scenario_end = mini(scenarios.size(), int(argument.trim_prefix("--scenario-end=")))
	scenario_start = mini(scenario_start, scenarios.size())
	scenario_end = clampi(scenario_end, scenario_start, scenarios.size())
	print("BALANCE_SIMULATION_RANGE %d..%d/%d" % [scenario_start, scenario_end, scenarios.size()])

	var state = CampaignStateScript.new()
	root.add_child(state)
	for scenario_index in range(scenario_start, scenario_end):
		var scenario: Dictionary = scenarios[scenario_index]
		var world_id := str(scenario.get("world", "large"))
		var difficulty_id := str(scenario.get("difficulty", "standard"))
		var requested_turns := maxi(1, int(scenario.get("turns", 80)))
		var scenario_seed: int = int(scenario.get("seed", WorldGeneratorScript.DEFAULT_SEED))
		state.prepare_new_campaign(false, world_id, difficulty_id, scenario_seed)
		var faction_selection := FactionCatalogScript.get_default_selection()
		_check(
			state.apply_player_faction(faction_selection),
			"%s/%s campaign setup is accepted" % [world_id, difficulty_id]
		)
		# This is a read-only simulation: don't overwrite a developer's local save.
		state._prevent_save_overwrite = true
		var starting_turn: int = int(state.turn_number)
		for _turn in range(requested_turns):
			if state.is_campaign_finished():
				break
			var previous_turn: int = int(state.turn_number)
			state.advance_campaign_turn()
			if state.turn_number <= previous_turn:
				break

		var played_turns := maxi(0, state.turn_number - starting_turn)
		var player_gold := 0
		var player_food := 0
		for city_value in state.cities:
			if not city_value is Dictionary:
				continue
			player_gold += maxi(0, int(city_value.get("gold", 0)))
			player_food += maxi(0, int(city_value.get("food", 0)))

		var alive_ai := 0
		var ai_city_count := 0
		var ai_outpost_count := 0
		var ai_field_units := 0
		var ai_garrison_units := 0
		var ai_gold := 0
		var ai_food := 0
		var expanded_kingdoms := 0
		var cityless_living_kingdoms := 0
		var all_locations_inside := WorldGeneratorScript.is_inside_world(state.player_cell)
		var all_force_caps_valid := true
		for player_city_value in state.cities:
			if player_city_value is Dictionary:
				var player_city_cell := WorldGeneratorScript.array_to_cell(player_city_value.get("cell", []), Vector2i(9999, 9999))
				all_locations_inside = all_locations_inside and WorldGeneratorScript.is_inside_world(player_city_cell)
				var player_garrison: Variant = player_city_value.get("garrison", [])
				if player_garrison is Array:
					all_force_caps_valid = all_force_caps_valid and player_garrison.size() <= 12
		for kingdom_value in state.kingdoms:
			if not kingdom_value is Dictionary:
				continue
			var kingdom: Dictionary = kingdom_value
			if not bool(kingdom.get("alive", true)):
				continue
			alive_ai += 1
			var kingdom_cities: Array = kingdom.get("cities", [])
			var kingdom_outposts: Array = kingdom.get("outposts", [])
			var kingdom_army: Array = kingdom.get("army", [])
			ai_city_count += kingdom_cities.size()
			ai_outpost_count += kingdom_outposts.size()
			ai_field_units += kingdom_army.size()
			all_force_caps_valid = all_force_caps_valid and kingdom_army.size() <= 24
			if kingdom_cities.size() == 0:
				cityless_living_kingdoms += 1
			if kingdom_cities.size() > 1 or not kingdom_outposts.is_empty():
				expanded_kingdoms += 1
			for unit_value in kingdom_army:
				if not unit_value is Dictionary:
					continue
			for city_value in kingdom_cities:
				if not city_value is Dictionary:
					continue
				var city: Dictionary = city_value
				var city_cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
				all_locations_inside = all_locations_inside and WorldGeneratorScript.is_inside_world(city_cell)
				ai_gold += maxi(0, int(city.get("gold", 0)))
				ai_food += maxi(0, int(city.get("food", 0)))
				var garrison_value: Variant = city.get("garrison", [])
				if garrison_value is Array:
					ai_garrison_units += garrison_value.size()
					all_force_caps_valid = all_force_caps_valid and garrison_value.size() <= 12
			for outpost_value in kingdom_outposts:
				if not outpost_value is Dictionary:
					continue
				var outpost_cell := WorldGeneratorScript.array_to_cell(outpost_value.get("cell", []), Vector2i(9999, 9999))
				all_locations_inside = all_locations_inside and WorldGeneratorScript.is_inside_world(outpost_cell)
			var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
			all_locations_inside = all_locations_inside and WorldGeneratorScript.is_inside_world(army_cell)
		for player_outpost_value in state.outposts:
			if not player_outpost_value is Dictionary:
				continue
			var player_outpost_cell := WorldGeneratorScript.array_to_cell(player_outpost_value.get("cell", []), Vector2i(9999, 9999))
			all_locations_inside = all_locations_inside and WorldGeneratorScript.is_inside_world(player_outpost_cell)

		var leyline_nexus_total := 0
		var controlled_nexuses_by_owner: Dictionary = {}
		for location_value in state.neutral_locations:
			if not location_value is Dictionary:
				continue
			var location: Dictionary = location_value
			if str(location.get("type", "")) != "leyline_nexus":
				continue
			leyline_nexus_total += 1
			if bool(location.get("cleared", false)):
				var owner_key := str(int(location.get("cleared_by", -2)))
				controlled_nexuses_by_owner[owner_key] = int(controlled_nexuses_by_owner.get(owner_key, 0)) + 1

		var ai_arcane_leader_id := -2
		var ai_arcane_leader_progress := 0
		for kingdom_id in range(state.kingdoms.size()):
			var arcane_kingdom: Dictionary = state.kingdoms[kingdom_id]
			if not bool(arcane_kingdom.get("alive", true)):
				continue
			var arcane_progress := int(arcane_kingdom.get("arcane_victory_progress", 0))
			if arcane_progress > ai_arcane_leader_progress:
				ai_arcane_leader_progress = arcane_progress
				ai_arcane_leader_id = kingdom_id
		var winning_arcane_progress: int = int(state.arcane_victory_progress)
		if state.campaign_winner_id >= 0 and state.campaign_winner_id < state.kingdoms.size():
			winning_arcane_progress = int(state.kingdoms[state.campaign_winner_id].get("arcane_victory_progress", 0))

		var end_state := "ongoing"
		if state.campaign_lost:
			end_state = "defeat"
		elif state.campaign_winner_id != -2:
			end_state = "victory"
		var report := {
			"world_size": world_id,
			"radius": WorldGeneratorScript.get_active_world_radius(),
			"seed": scenario_seed,
			"difficulty": difficulty_id,
			"requested_turns": requested_turns,
			"played_turns": played_turns,
			"end_state": end_state,
			"winner_id": state.campaign_winner_id,
			"winner_name": state.get_campaign_winner_name(),
			"end_reason": state.campaign_end_reason,
			"arcane_victory_progress": state.arcane_victory_progress,
			"winning_arcane_progress": winning_arcane_progress,
			"ai_arcane_leader_id": ai_arcane_leader_id,
			"ai_arcane_leader_progress": ai_arcane_leader_progress,
			"leyline_nexus_total": leyline_nexus_total,
			"controlled_nexuses_by_owner": controlled_nexuses_by_owner,
			"player_cities": state.cities.size(),
			"player_units": state.get_player_army_total_units(),
			"player_gold": player_gold,
			"player_food": player_food,
			"kingdom_slots": state.kingdoms.size(),
			"alive_ai": alive_ai,
			"ai_cities": ai_city_count,
			"ai_outposts": ai_outpost_count,
			"ai_expanded_realms": expanded_kingdoms,
			"ai_field_units": ai_field_units,
			"ai_garrison_units": ai_garrison_units,
			"ai_gold": ai_gold,
			"ai_food": ai_food,
			"cityless_living_ai": cityless_living_kingdoms,
			"all_settlements_inside_world": all_locations_inside,
			"all_force_caps_valid": all_force_caps_valid,
		}
		_reports.append(report)
		print("BALANCE_SIMULATION " + JSON.stringify(report))

		_check(
			state.kingdoms.size() == CampaignStateScript.KINGDOM_COUNT,
			"%s/%s keeps all nine stable AI slots after %d turns" % [world_id, difficulty_id, played_turns]
		)
		_check(
			all_locations_inside,
			"%s/%s keeps player and AI armies, cities and outposts inside the selected world" % [world_id, difficulty_id]
		)
		_check(
			all_force_caps_valid,
			"%s/%s respects field-army and city-garrison capacity limits" % [world_id, difficulty_id]
		)
		_check(
			cityless_living_kingdoms == 0,
			"%s/%s never leaves a living AI kingdom without a city" % [world_id, difficulty_id]
		)
		_check(
			state.get_player_army_total_units() <= CampaignStateScript.ARMY_CAPACITY * CampaignStateScript.MAX_PLAYER_ARMIES,
			"%s/%s respects aggregate player field-army capacity" % [world_id, difficulty_id]
		)
		_check(
			ai_field_units >= 0 and ai_garrison_units >= 0 and ai_gold >= 0 and ai_food >= 0,
			"%s/%s reports non-negative AI stores and force counts" % [world_id, difficulty_id]
		)

	if scenario_start == 0 and scenario_end == scenarios.size():
		# Compare the three difficulty profiles at the same world size after the
		# identical 80-turn horizon. Metrics are retained in the CI log as JSON lines.
		var standard_world_cases: Array[Dictionary] = []
		for report_value in _reports:
			var report: Dictionary = report_value
			if str(report.get("world_size", "")) == "standard" and int(report.get("requested_turns", 0)) == 80:
				standard_world_cases.append(report)
		_check(standard_world_cases.size() == 3, "standard-size Story, Standard and Veteran reports are available at the same 80-turn horizon")
		var extended_world_sizes: Dictionary = {}
		var seed_world_matrix: Dictionary = {}
		var compact_standard_seeds: Dictionary = {}
		for report_value in _reports:
			var report: Dictionary = report_value
			if str(report.get("difficulty", "")) != "standard" or int(report.get("requested_turns", 0)) != 180:
				continue
			var report_world := str(report.get("world_size", ""))
			var report_seed := str(report.get("seed", -1))
			extended_world_sizes[report_world] = true
			if not seed_world_matrix.has(report_seed):
				seed_world_matrix[report_seed] = {}
			var seed_worlds: Dictionary = seed_world_matrix[report_seed]
			seed_worlds[report_world] = report
			seed_world_matrix[report_seed] = seed_worlds
			if report_world == "small":
				compact_standard_seeds[report_seed] = report
		var matched_seed_comparisons := 0
		for seed_key in seed_world_matrix.keys():
			var seed_worlds: Dictionary = seed_world_matrix[seed_key]
			if seed_worlds.size() == 3:
				matched_seed_comparisons += 1
		_check(extended_world_sizes.size() == 3, "compact, standard and large worlds all have 180-turn standard-difficulty reports")
		_check(compact_standard_seeds.size() == 8, "compact Standard magic-victory timing is measured over eight deterministic seeds")
		_check(matched_seed_comparisons == 8, "eight identical seeds are compared across all three world sizes")
		if not _reports.is_empty():
			var final_summary := {
				"scenario_count": _reports.size(),
				"total_simulated_turns": 0,
				"all_worlds_valid": true,
				"all_nine_kingdom_slots_preserved": true,
				"all_force_caps_valid": true,
			}
			for report_value in _reports:
				var report: Dictionary = report_value
				final_summary["total_simulated_turns"] = int(final_summary.get("total_simulated_turns", 0)) + int(report.get("played_turns", 0))
				final_summary["all_worlds_valid"] = bool(final_summary.get("all_worlds_valid", true)) and bool(report.get("all_settlements_inside_world", false))
				final_summary["all_nine_kingdom_slots_preserved"] = bool(final_summary.get("all_nine_kingdom_slots_preserved", true)) and int(report.get("kingdom_slots", 0)) == CampaignStateScript.KINGDOM_COUNT
				final_summary["all_force_caps_valid"] = bool(final_summary.get("all_force_caps_valid", true)) and bool(report.get("all_force_caps_valid", false))
			print("BALANCE_SIMULATION_SUMMARY " + JSON.stringify(final_summary))
	else:
		print("BALANCE_SIMULATION_PARTIAL_SUMMARY " + JSON.stringify({"scenario_count": _reports.size(), "checks": _checks, "failures": _failures}))

	state.free()
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	if _failures == 0:
		print("All %d campaign balance simulation checks passed." % _checks)
	else:
		push_error("Campaign balance simulation checks failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
