extends SceneTree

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
const VALIDATION_SEEDS: Array[int] = [
	20261129, 8675309, 123456789, 987654321,
	42424242, 31415926, 2718281, 654321,
]
const REQUESTED_TURNS := 180

var _checks: int = 0
var _failures: int = 0
var _actual_turns: int = 0
var _magic_wins_by_world: Dictionary = {"small": 0, "standard": 0, "large": 0}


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
	var state = CampaignStateScript.new()
	root.add_child(state)
	var scenario_count := 0

	for profile in WORLD_PROFILES:
		var world_id := str(profile["id"])
		var radius := int(profile["radius"])
		for seed_value in VALIDATION_SEEDS:
			state.prepare_new_campaign(false, world_id, "standard", seed_value)
			# This fixture is the v0.41 BEFORE baseline; do not inherit new-campaign v4 placement.
			state.world_generation_version = 3
			state.neutral_locations = WorldLocationCatalogScript.generate_locations(seed_value, 3)
			var faction_ok: bool = state.apply_player_faction(FactionCatalogScript.get_default_selection())
			state._prevent_save_overwrite = true

			var starting_turn := int(state.turn_number)
			for _turn in range(REQUESTED_TURNS):
				if state.is_campaign_finished():
					break
				var previous_turn := int(state.turn_number)
				state.advance_campaign_turn()
				if int(state.turn_number) <= previous_turn:
					break

			var played_turns := maxi(0, int(state.turn_number) - starting_turn)
			_actual_turns += played_turns
			var winner_id := int(state.campaign_winner_id)
			var winner_arcane_progress := 0
			var is_ai_magic_victory := false
			if winner_id >= 0 and winner_id < state.kingdoms.size():
				winner_arcane_progress = int(state.kingdoms[winner_id].get("arcane_victory_progress", 0))
				is_ai_magic_victory = winner_arcane_progress >= ArcaneVictoryCatalogScript.VICTORY_THRESHOLD
			if is_ai_magic_victory:
				_magic_wins_by_world[world_id] = int(_magic_wins_by_world[world_id]) + 1

			var ai_leader_id := -1
			var ai_leader_progress := 0
			for kingdom_id in range(state.kingdoms.size()):
				var kingdom: Dictionary = state.kingdoms[kingdom_id]
				if not bool(kingdom.get("alive", true)):
					continue
				var progress := int(kingdom.get("arcane_victory_progress", 0))
				if progress > ai_leader_progress:
					ai_leader_progress = progress
					ai_leader_id = kingdom_id

			var nexus_count := 0
			for location_value in state.neutral_locations:
				if location_value is Dictionary and str(location_value.get("type", "")) == "leyline_nexus":
					nexus_count += 1

			_check(faction_ok, "%s seed %d: default player faction is accepted" % [world_id, seed_value])
			_check(state.kingdoms.size() == CampaignStateScript.KINGDOM_COUNT, "%s seed %d: all nine AI slots remain present" % [world_id, seed_value])
			_check(nexus_count >= 2, "%s seed %d: at least two leyline nexuses remain" % [world_id, seed_value])
			_check(int(state.world_generation_version) == 3, "%s seed %d: baseline uses unchanged world-generation v3" % [world_id, seed_value])

			print(
				"BALANCE_SIMULATION|cohort=validation_before_v3|world=%s|radius=%d|seed=%d|turn=%d|end_state=%s|winner_id=%d|winner=%s|reason=%s|magic_victory=%s|winner_arcane_progress=%d|leader_id=%d|leader_progress=%d|nexuses=%d"
				% [
					world_id, radius, seed_value, played_turns,
					"defeat" if bool(state.campaign_lost) else ("victory" if winner_id != -2 else "ongoing"),
					winner_id, state.get_campaign_winner_name().replace("|", "/"),
					str(state.campaign_end_reason).replace("|", "/"),
					str(is_ai_magic_victory), winner_arcane_progress,
					ai_leader_id, ai_leader_progress, nexus_count,
				]
			)
			scenario_count += 1

	_check(scenario_count == 24, "held-out baseline covers eight new seeds on all three map sizes")
	print("BALANCE_COHORT_SUMMARY|cohort=validation_before_v3|scenarios=%d|actual_turns=%d|compact_magic_wins=%d/8|standard_magic_wins=%d/8|large_magic_wins=%d/8" % [
		scenario_count, _actual_turns,
		int(_magic_wins_by_world["small"]),
		int(_magic_wins_by_world["standard"]),
		int(_magic_wins_by_world["large"]),
	])

	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	if _failures == 0:
		print("All %d held-out baseline checks passed." % _checks)
	else:
		push_error("Held-out baseline checks failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
