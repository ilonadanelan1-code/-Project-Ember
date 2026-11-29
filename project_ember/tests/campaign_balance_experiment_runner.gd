extends RefCounted
class_name EmberCampaignBalanceExperimentRunner

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")
const ArcaneVictoryCatalogScript = preload("res://scripts/arcane_victory_catalog.gd")

const WORLD_PROFILES: Array[Dictionary] = [
	{"id": "small", "radius": 72},
	{"id": "standard", "radius": 81},
	{"id": "large", "radius": 89},
]
const REQUESTED_TURNS := 180


static func run(tree: SceneTree, cohort_id: String, coefficient: float, seeds: Array[int]) -> void:
	var failures: Array[String] = []
	var scenario_count := 0
	var actual_turns := 0
	var wins_by_world: Dictionary = {"small": 0, "standard": 0, "large": 0}
	var winning_turns: Dictionary = {"small": [], "standard": [], "large": []}
	var state = CampaignStateScript.new()
	tree.root.add_child(state)

	for profile in WORLD_PROFILES:
		var world_id := str(profile["id"])
		var radius := int(profile["radius"])
		for seed_value in seeds:
			state.prepare_new_campaign(false, world_id, "standard", seed_value)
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
				"BALANCE_SIMULATION|cohort=after_%s_%s|world=%s|radius=%d|seed=%d|turn=%d|end_state=%s|winner_id=%d|winner=%s|magic_victory=%s|winner_arcane_progress=%d|nexuses=%d|all_capitals_clear=%s"
				% [
					str(coefficient), cohort_id, world_id, radius, seed_value, played_turns,
					end_state, winner_id, winner_name, str(is_ai_magic_victory),
					winner_arcane_progress, nexus_count, str(all_nexuses_clear),
				]
			)
			scenario_count += 1

	for world_id in ["small", "standard", "large"]:
		print("BALANCE_WIN_TURNS|cohort=after_%s_%s|world=%s|wins=%d/8|turns=%s" % [
			str(coefficient), cohort_id, world_id,
			int(wins_by_world[world_id]), JSON.stringify(winning_turns[world_id])
		])
	if scenario_count != 24:
		failures.append("expected 24 scenarios, got %d" % scenario_count)
	print("BALANCE_COHORT_SUMMARY|cohort=after_%s_%s|scenarios=%d|actual_turns=%d|compact_magic_wins=%d/8|standard_magic_wins=%d/8|large_magic_wins=%d/8" % [
		str(coefficient), cohort_id, scenario_count, actual_turns,
		int(wins_by_world["small"]), int(wins_by_world["standard"]), int(wins_by_world["large"])
	])
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	state.free()
	if failures.is_empty():
		print("All %d balance experiment checks passed for coefficient %s / %s." % [scenario_count, str(coefficient), cohort_id])
		tree.quit(0)
	else:
		for failure in failures:
			push_error("TEST FAILED: " + failure)
		tree.quit(1)
