extends RefCounted
class_name EmberCampaignBalanceExperimentRunner

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")
const ArcaneVictoryCatalogScript = preload("res://scripts/arcane_victory_catalog.gd")
const HeroAbilityCatalogScript = preload("res://scripts/hero_ability_catalog.gd")

const WORLD_PROFILES: Array[Dictionary] = [
	{"id": "small", "radius": 72},
	{"id": "standard", "radius": 81},
	{"id": "large", "radius": 89},
]
const REQUESTED_TURNS := 180
const AI_MOVE_INTERVAL_BASE := 2


static func run(
		tree: SceneTree,
		cohort_id: String,
		coefficient: float,
		seeds: Array[int],
		difficulty_id: String = "standard",
		quit_tree: bool = true,
		abilities_enabled: bool = false
) -> Dictionary:
	var previous_feature_setting := bool(ProjectSettings.get_setting(HeroAbilityCatalogScript.FEATURE_SETTING, false))
	var game_settings_node := tree.root.get_node_or_null("GameSettings")
	var has_game_settings_autoload := is_instance_valid(game_settings_node)
	var previous_autoload_preference := bool(game_settings_node.get("hero_abilities_enabled")) if has_game_settings_autoload else false
	var settings_config := ConfigFile.new()
	var settings_config_exists := settings_config.load("user://settings.cfg") == OK
	var had_saved_ability_preference := settings_config.has_section_key("gameplay", "hero_abilities_enabled_v2")
	var previous_saved_ability_preference := bool(settings_config.get_value("gameplay", "hero_abilities_enabled_v2", false))
	settings_config.set_value("gameplay", "hero_abilities_enabled_v2", abilities_enabled)
	var settings_save_error := settings_config.save("user://settings.cfg")
	if settings_save_error != OK:
		push_error("Unable to set the isolated B2 campaign test preference: %s" % error_string(settings_save_error))
		return {}
	ProjectSettings.set_setting(HeroAbilityCatalogScript.FEATURE_SETTING, abilities_enabled)
	if has_game_settings_autoload:
		game_settings_node.call("set_hero_abilities_enabled", abilities_enabled)
	var failures: Array[String] = []
	var scenario_count := 0
	var actual_turns := 0
	var wins_by_world: Dictionary = {"small": 0, "standard": 0, "large": 0}
	var winning_turns: Dictionary = {"small": [], "standard": [], "large": []}
	var gold_total_by_world: Dictionary = {"small": 0, "standard": 0, "large": 0}
	var gold_per_living_realm_by_world: Dictionary = {"small": 0.0, "standard": 0.0, "large": 0.0}
	var nexus_clears_by_world: Dictionary = {"small": 0, "standard": 0, "large": 0}
	var poi_clears_by_world: Dictionary = {"small": 0, "standard": 0, "large": 0}
	var state = CampaignStateScript.new()
	tree.root.add_child(state)

	for profile in WORLD_PROFILES:
		var world_id := str(profile["id"])
		var radius := int(profile["radius"])
		for seed_value in seeds:
			state.prepare_new_campaign(false, world_id, difficulty_id, seed_value)
			var faction_ok: bool = state.apply_player_faction(FactionCatalogScript.get_default_selection())
			state._prevent_save_overwrite = true
			# Isolate placement only: terrain v4 is byte-for-byte the v3 terrain field.
			state.world_generation_version = 4
			state.neutral_locations = WorldLocationCatalogScript.generate_locations(seed_value, 4, coefficient)

			var starting_turn := int(state.turn_number)
			for _turn in range(REQUESTED_TURNS):
				if state.is_campaign_finished():
					break
				var previous_turn := int(state.turn_number)
				state.advance_campaign_turn()
				if int(state.turn_number) <= previous_turn:
					break

			var played_turns := maxi(0, int(state.turn_number) - starting_turn)
			actual_turns += played_turns
			var winner_id := int(state.campaign_winner_id)
			var is_ai_magic_victory := false
			var winner_arcane_progress := 0
			if winner_id >= 0 and winner_id < state.kingdoms.size():
				winner_arcane_progress = int(state.kingdoms[winner_id].get("arcane_victory_progress", 0))
				is_ai_magic_victory = winner_arcane_progress >= ArcaneVictoryCatalogScript.VICTORY_THRESHOLD
			if is_ai_magic_victory:
				wins_by_world[world_id] = int(wins_by_world[world_id]) + 1
				winning_turns[world_id].append(played_turns)
				var victory_detail := _get_winner_arcane_diagnostic(state, winner_id)
				print("ARCANE_VICTORY_DETAIL|world=%s|radius=%d|seed=%d|turn=%d|winner_id=%d|winner=%s|owned_nexus_nodes=%d|nexus_power=%d|conduits=%d|conduit_power=%d|dominant_affinity=%s|affinity_power=%d|raw_power=%d|effective_turn_power=%d|ai_move_interval=%d|city_path_report=%s|nearest_any_path_turns=%d|nearest_unclaimed_path_turns=%d" % [
					world_id, radius, seed_value, played_turns, winner_id,
					state.get_campaign_winner_name().replace("|", "/"),
					int(victory_detail.get("owned_nexus_nodes", 0)), int(victory_detail.get("nexus_power", 0)),
					int(victory_detail.get("conduit_count", 0)), int(victory_detail.get("conduit_power", 0)),
					str(victory_detail.get("dominant_affinity", "order")), int(victory_detail.get("affinity_power", 0)),
					int(victory_detail.get("raw_power", 0)), int(victory_detail.get("effective_turn_power", 0)),
					int(victory_detail.get("ai_move_interval", 0)), str(victory_detail.get("city_path_report", "none")),
					int(victory_detail.get("nearest_any_path_turns", -1)),
					int(victory_detail.get("nearest_unclaimed_path_turns", -1)),
				])

			var scenario_ai_gold := _get_total_ai_gold(state.kingdoms)
			var scenario_alive_kingdoms := _get_alive_ai_kingdom_count(state.kingdoms)
			var scenario_gold_per_alive_realm := float(scenario_ai_gold) / float(maxi(1, scenario_alive_kingdoms))
			var scenario_ai_nexus_clears := _count_ai_cleared_nexuses(state.neutral_locations)
			var scenario_ai_poi_clears := _count_ai_cleared_pois(state.neutral_locations)
			gold_total_by_world[world_id] = int(gold_total_by_world[world_id]) + scenario_ai_gold
			gold_per_living_realm_by_world[world_id] = float(gold_per_living_realm_by_world[world_id]) + scenario_gold_per_alive_realm
			nexus_clears_by_world[world_id] = int(nexus_clears_by_world[world_id]) + scenario_ai_nexus_clears
			poi_clears_by_world[world_id] = int(poi_clears_by_world[world_id]) + scenario_ai_poi_clears

			var nexus_count := 0
			var all_nexuses_clear := true
			for location_value in state.neutral_locations:
				if not location_value is Dictionary:
					continue
				var location: Dictionary = location_value
				if str(location.get("type", "")) != "leyline_nexus":
					continue
				nexus_count += 1
				var cell := WorldGeneratorScript.array_to_cell(location.get("cell", []))
				if WorldLocationCatalogScript.get_nearest_capital_distance(cell) < WorldLocationCatalogScript.get_minimum_leyline_capital_distance(radius, coefficient):
					all_nexuses_clear = false

			if not faction_ok:
				failures.append("%s seed %d: default player faction rejected" % [world_id, seed_value])
			if state.kingdoms.size() != CampaignStateScript.KINGDOM_COUNT:
				failures.append("%s seed %d: AI slot count changed" % [world_id, seed_value])
			if nexus_count < 2:
				failures.append("%s seed %d: fewer than two leyline nexuses" % [world_id, seed_value])
			if state.neutral_locations.size() > WorldLocationCatalogScript.MAX_LOCATIONS:
				failures.append("%s seed %d: POI cap exceeded" % [world_id, seed_value])
			if not all_nexuses_clear:
				failures.append("%s seed %d: a nexus violates all-capital clearance" % [world_id, seed_value])
			if int(state.world_generation_version) != 4:
				failures.append("%s seed %d: test campaign did not use placement generation v4" % [world_id, seed_value])
	
			var winner_name := state.get_campaign_winner_name().replace("|", "/")
			var end_state := "defeat" if bool(state.campaign_lost) else ("victory" if winner_id != -2 else "ongoing")
			print(
				"BALANCE_SIMULATION|cohort=%s|difficulty=%s|world=%s|radius=%d|seed=%d|turn=%d|end_state=%s|winner_id=%d|winner=%s|magic_victory=%s|winner_arcane_progress=%d|nexuses=%d|all_capitals_clear=%s|ai_gold_total=%d|ai_gold_per_living_realm=%.2f|ai_cleared_nexuses=%d|ai_cleared_pois=%d"
				% [
					cohort_id, difficulty_id, world_id, radius, seed_value, played_turns,
					end_state, winner_id, winner_name, str(is_ai_magic_victory),
					winner_arcane_progress, nexus_count, str(all_nexuses_clear),
					scenario_ai_gold, scenario_gold_per_alive_realm, scenario_ai_nexus_clears, scenario_ai_poi_clears,
				]
			)
			scenario_count += 1

	for world_id in ["small", "standard", "large"]:
		print("BALANCE_WIN_TURNS|cohort=%s|difficulty=%s|world=%s|wins=%d/%d|turns=%s" % [
			cohort_id, difficulty_id, world_id,
			int(wins_by_world[world_id]), seeds.size(), JSON.stringify(winning_turns[world_id])
		])
		print("GARRISON_BALANCE_WORLD|cohort=%s|difficulty=%s|world=%s|magic_wins=%d/%d|avg_ai_gold_total=%.2f|avg_ai_gold_per_living_realm=%.2f|avg_ai_cleared_nexuses=%.2f|avg_ai_cleared_pois=%.2f" % [
			cohort_id, difficulty_id, world_id,
			int(wins_by_world[world_id]), seeds.size(),
			float(gold_total_by_world[world_id]) / float(maxi(1, seeds.size())),
			float(gold_per_living_realm_by_world[world_id]) / float(maxi(1, seeds.size())),
			float(nexus_clears_by_world[world_id]) / float(maxi(1, seeds.size())),
			float(poi_clears_by_world[world_id]) / float(maxi(1, seeds.size())),
		])
	var expected_scenarios := seeds.size() * WORLD_PROFILES.size()
	if scenario_count != expected_scenarios:
		failures.append("expected %d scenarios, got %d" % [expected_scenarios, scenario_count])
	print("BALANCE_COHORT_SUMMARY|cohort=%s|difficulty=%s|scenarios=%d|actual_turns=%d|compact_magic_wins=%d/%d|standard_magic_wins=%d/%d|large_magic_wins=%d/%d" % [
		cohort_id, difficulty_id, scenario_count, actual_turns,
		int(wins_by_world["small"]), seeds.size(), int(wins_by_world["standard"]), seeds.size(), int(wins_by_world["large"]), seeds.size()
	])
	print("BALANCE_DIAGNOSTIC_COMPLETE|coefficient=%s|cohort=%s|difficulty=%s|abilities=%s|scenarios=%d|compact=%d/%d|standard=%d/%d|large=%d/%d" % [str(coefficient), cohort_id, difficulty_id, str(abilities_enabled), scenario_count, int(wins_by_world["small"]), seeds.size(), int(wins_by_world["standard"]), seeds.size(), int(wins_by_world["large"]), seeds.size()])
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	state.free()
	ProjectSettings.set_setting(HeroAbilityCatalogScript.FEATURE_SETTING, previous_feature_setting)
	if has_game_settings_autoload:
		game_settings_node.call("set_hero_abilities_enabled", previous_autoload_preference)
	var restore_settings := ConfigFile.new()
	var restore_error := restore_settings.load("user://settings.cfg")
	if restore_error != OK:
		restore_settings = ConfigFile.new()
	if had_saved_ability_preference:
		restore_settings.set_value("gameplay", "hero_abilities_enabled_v2", previous_saved_ability_preference)
	else:
		restore_settings.erase_section_key("gameplay", "hero_abilities_enabled_v2")
	if restore_settings.save("user://settings.cfg") != OK:
		push_error("Unable to restore the isolated B2 campaign test preference.")
	var summary := {
		"success": failures.is_empty() and scenario_count == expected_scenarios,
		"difficulty_id": difficulty_id,
		"abilities_enabled": abilities_enabled,
		"scenario_count": scenario_count,
		"actual_turns": actual_turns,
		"wins_by_world": wins_by_world.duplicate(true),
		"gold_total_by_world": gold_total_by_world.duplicate(true),
		"gold_per_living_realm_by_world": gold_per_living_realm_by_world.duplicate(true),
		"nexus_clears_by_world": nexus_clears_by_world.duplicate(true),
		"poi_clears_by_world": poi_clears_by_world.duplicate(true),
	}
	if failures.is_empty():
		print("All %d balance experiment checks passed for coefficient %s / %s / %s." % [scenario_count, str(coefficient), cohort_id, difficulty_id])
		if quit_tree:
			tree.quit(0)
	else:
		for failure in failures:
			push_error("TEST FAILED: " + failure)
		if quit_tree:
			tree.quit(1)
	return summary



static func _get_total_ai_gold(kingdoms: Array[Dictionary]) -> int:
	var total := 0
	for kingdom in kingdoms:
		for city_value in kingdom.get("cities", []):
			if city_value is Dictionary:
				total += maxi(0, int(city_value.get("gold", 0)))
		for outpost_value in kingdom.get("outposts", []):
			if outpost_value is Dictionary:
				total += maxi(0, int(outpost_value.get("gold", 0)))
	return total


static func _get_alive_ai_kingdom_count(kingdoms: Array[Dictionary]) -> int:
	var total := 0
	for kingdom in kingdoms:
		if bool(kingdom.get("alive", true)):
			total += 1
	return total


static func _count_ai_cleared_nexuses(locations: Array[Dictionary]) -> int:
	var total := 0
	for location in locations:
		if str(location.get("type", "")) == "leyline_nexus" and bool(location.get("cleared", false)) and int(location.get("cleared_by", -1)) >= 0:
			total += 1
	return total


static func _count_ai_cleared_pois(locations: Array[Dictionary]) -> int:
	var total := 0
	for location in locations:
		if bool(location.get("cleared", false)) and int(location.get("cleared_by", -1)) >= 0:
			total += 1
	return total


static func _get_winner_arcane_diagnostic(state, kingdom_id: int) -> Dictionary:
	if kingdom_id < 0 or kingdom_id >= state.kingdoms.size():
		return {}
	var kingdom: Dictionary = state.kingdoms[kingdom_id]
	var cities_value: Variant = kingdom.get("cities", [])
	var cities: Array = cities_value if cities_value is Array else []
	var outposts_value: Variant = kingdom.get("outposts", [])
	var outposts: Array = outposts_value if outposts_value is Array else []
	var profile_value: Variant = kingdom.get("diplomacy_profile", {})
	var profile: Dictionary = profile_value if profile_value is Dictionary else {}
	var owned_nexus_nodes := ArcaneVictoryCatalogScript.count_controlled_nexuses(state.neutral_locations, kingdom_id)
	var conduit_count := ArcaneVictoryCatalogScript.count_arcane_conduits(cities, outposts)
	var affinity_power := ArcaneVictoryCatalogScript.get_affinity_power(profile)
	var nexus_power := owned_nexus_nodes * ArcaneVictoryCatalogScript.NEXUS_POWER_PER_TURN
	var conduit_power := conduit_count * ArcaneVictoryCatalogScript.CONDUIT_POWER_PER_TURN
	var raw_power := nexus_power + conduit_power + affinity_power
	var effective_turn_power := ArcaneVictoryCatalogScript.calculate_turn_power(state.neutral_locations, cities, profile, kingdom_id, outposts)
	var ai_move_interval := AI_MOVE_INTERVAL_BASE + posmod(kingdom_id, 3)
	var city_path_reports: Array[String] = []
	var nearest_any_path_turns := 999999
	var nearest_unclaimed_path_turns := 999999
	for city_value in cities:
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		var city_name := str(city.get("name", "City")).replace("|", "/")
		var city_cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
		var any_path := _find_nearest_nexus_land_path(state, city_cell, false)
		var unclaimed_path := _find_nearest_nexus_land_path(state, city_cell, true)
		var any_steps := int(any_path.get("steps", -1))
		var unclaimed_steps := int(unclaimed_path.get("steps", -1))
		var any_turns := any_steps * ai_move_interval if any_steps >= 0 else -1
		var unclaimed_turns := unclaimed_steps * ai_move_interval if unclaimed_steps >= 0 else -1
		if any_turns >= 0:
			nearest_any_path_turns = mini(nearest_any_path_turns, any_turns)
		if unclaimed_turns >= 0:
			nearest_unclaimed_path_turns = mini(nearest_unclaimed_path_turns, unclaimed_turns)
		city_path_reports.append("%s:any=%dsteps/%dturns(%s);unclaimed=%dsteps/%dturns(%s)" % [
			city_name, any_steps, any_turns, str(any_path.get("location_id", "none")),
			unclaimed_steps, unclaimed_turns, str(unclaimed_path.get("location_id", "none")),
		])
	return {
		"owned_nexus_nodes": owned_nexus_nodes,
		"nexus_power": nexus_power,
		"conduit_count": conduit_count,
		"conduit_power": conduit_power,
		"dominant_affinity": ArcaneVictoryCatalogScript.get_dominant_affinity(profile),
		"affinity_power": affinity_power,
		"raw_power": raw_power,
		"effective_turn_power": effective_turn_power,
		"ai_move_interval": ai_move_interval,
		"city_path_report": ";".join(city_path_reports),
		"nearest_any_path_turns": nearest_any_path_turns if nearest_any_path_turns < 999999 else -1,
		"nearest_unclaimed_path_turns": nearest_unclaimed_path_turns if nearest_unclaimed_path_turns < 999999 else -1,
	}


static func _find_nearest_nexus_land_path(state, start_cell: Vector2i, only_unclaimed: bool) -> Dictionary:
	var targets: Array[Dictionary] = []
	for location_value in state.neutral_locations:
		if not location_value is Dictionary:
			continue
		var location: Dictionary = location_value
		if str(location.get("type", "")) != "leyline_nexus":
			continue
		if only_unclaimed and bool(location.get("cleared", false)):
			continue
		targets.append({"id": str(location.get("id", "")), "cell": WorldGeneratorScript.array_to_cell(location.get("cell", []), Vector2i(9999, 9999))})
	if targets.is_empty():
		return {"steps": -1, "location_id": ""}
	for target in targets:
		var target_cell: Vector2i = target["cell"]
		if WorldGeneratorScript.hex_distance(start_cell, target_cell) <= 1:
			return {"steps": 0, "location_id": str(target["id"])}
	var queue: Array[Vector2i] = [start_cell]
	var distance_by_key: Dictionary = {"%d:%d" % [start_cell.x, start_cell.y]: 0}
	var queue_index := 0
	while queue_index < queue.size():
		var current: Vector2i = queue[queue_index]
		queue_index += 1
		var current_key := "%d:%d" % [current.x, current.y]
		var next_distance := int(distance_by_key[current_key]) + 1
		for offset in WorldGeneratorScript.neighbors():
			var next_cell := current + offset
			if not WorldGeneratorScript.is_inside_world(next_cell):
				continue
			var terrain := WorldGeneratorScript.terrain_at(next_cell, state.world_seed, state.world_generation_version)
			if terrain == "water" or terrain == "void":
				continue
			var next_key := "%d:%d" % [next_cell.x, next_cell.y]
			if distance_by_key.has(next_key):
				continue
			distance_by_key[next_key] = next_distance
			for target in targets:
				var target_cell: Vector2i = target["cell"]
				if WorldGeneratorScript.hex_distance(next_cell, target_cell) <= 1:
					return {"steps": next_distance, "location_id": str(target["id"])}
			queue.append(next_cell)
	return {"steps": -1, "location_id": ""}
