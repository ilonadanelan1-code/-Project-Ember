extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const BattleEstimatorScript = preload("res://scripts/battle_estimator.gd")
const BattleAutoResolverScript = preload("res://scripts/battle_auto_resolver.gd")
const BattlefieldBiomesScript = preload("res://scripts/battlefield_biomes.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const Catalog = preload("res://scripts/hero_ability_catalog.gd")

const WORLD_PROFILES: Array[Dictionary] = [
	{"id":"small", "radius":72},
	{"id":"standard", "radius":81},
	{"id":"large", "radius":89},
]
const SEEDS: Array[int] = [
	842173, 1, 17, 1902407, 3, 42, 314159, 27182818,
	20261129, 8675309, 123456789, 987654321,
	42424242, 31415926, 2718281, 654321,
]
const ALL_SKILLS := {"leadership":3, "tactics":2, "might":2}
const RALLY_ONLY := {"leadership":1}

# Each profile is paired with abilities OFF and ON for every map/seed pair.
# This deliberately varies army size, role mix, health, veterancy and unlocks.
const LOADOUTS: Array[Dictionary] = [
	{
		"id":"small_infantry_no_skills",
		"player_roles":["melee","melee","melee"],
		"enemy_roles":["melee","melee","melee"],
		"player_skills":{}, "enemy_skills":{},
		"player_health":1.0, "enemy_health":1.0,
		"player_xp":0, "enemy_xp":0,
	},
	{
		"id":"infantry_swarm_rally_only",
		"player_roles":["melee","melee","melee","melee","melee","melee","melee","melee","melee","melee"],
		"enemy_roles":["melee","melee","melee","spear"],
		"player_skills":RALLY_ONLY, "enemy_skills":{},
		"player_health":1.0, "enemy_health":1.0,
		"player_xp":40, "enemy_xp":0,
	},
	{
		"id":"archer_line_all_vs_none",
		"player_roles":["ranged","ranged","ranged","ranged","ranged","melee","melee","melee"],
		"enemy_roles":["melee","melee","melee","melee","spear","spear"],
		"player_skills":ALL_SKILLS, "enemy_skills":{},
		"player_health":1.0, "enemy_health":0.92,
		"player_xp":80, "enemy_xp":0,
	},
	{
		"id":"cavalry_vs_spears_all_vs_rally",
		"player_roles":["cavalry","cavalry","cavalry","cavalry","cavalry","cavalry","melee","melee"],
		"enemy_roles":["spear","spear","spear","spear","spear","spear","melee","melee"],
		"player_skills":ALL_SKILLS, "enemy_skills":RALLY_ONLY,
		"player_health":0.94, "enemy_health":1.0,
		"player_xp":100, "enemy_xp":40,
	},
	{
		"id":"mixed_no_skills_vs_full",
		"player_roles":["melee","melee","ranged","ranged","spear","cavalry"],
		"enemy_roles":["melee","melee","melee","ranged","ranged","spear","cavalry","cavalry"],
		"player_skills":{}, "enemy_skills":ALL_SKILLS,
		"player_health":1.0, "enemy_health":1.0,
		"player_xp":0, "enemy_xp":140,
	},
	{
		"id":"weak_small_vs_strong_full",
		"player_roles":["melee","melee","ranged"],
		"enemy_roles":["melee","melee","melee","melee","melee","melee","spear","spear","ranged","ranged","cavalry","cavalry"],
		"player_skills":RALLY_ONLY, "enemy_skills":ALL_SKILLS,
		"player_health":0.55, "enemy_health":1.0,
		"player_xp":0, "enemy_xp":180,
	},
]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		push_error("TEST FAILED: " + label)


func _run() -> void:
	var state = CampaignStateScript.new()
	root.add_child(state)
	var scenario_count := 0
	var campaign_count := 0
	var summaries: Dictionary = {}
	var distinct_deltas: Dictionary = {}
	var distinct_profile_deltas: Dictionary = {}
	for loadout in LOADOUTS:
		var profile_id := str(loadout["id"])
		summaries[profile_id] = {
			"off_sum":0.0, "on_sum":0.0, "delta_min":INF, "delta_max":-INF,
			"player_uses":0, "enemy_uses":0, "pairs":0,
		}

	print("HERO_ABILITY_REGRESSION_START|seeds=%d|world_sizes=3|difficulty=standard|loadouts=%d|pairs=%d" % [
		SEEDS.size(), LOADOUTS.size(), SEEDS.size() * WORLD_PROFILES.size() * LOADOUTS.size()
	])

	for world in WORLD_PROFILES:
		var world_id := str(world["id"])
		var radius := int(world["radius"])
		for seed_value in SEEDS:
			state.prepare_new_campaign(false, world_id, "standard", seed_value)
			var faction_ok: bool = state.apply_player_faction(FactionCatalogScript.get_default_selection())
			state._prevent_save_overwrite = true
			_check(faction_ok, "%s seed %d: Standard campaign initializes" % [world_id, seed_value])
			if not faction_ok:
				continue
			campaign_count += 1
			var biome_id := _get_player_biome(state)

			for loadout in LOADOUTS:
				var profile_id := str(loadout["id"])
				var player_roles: Array = loadout["player_roles"]
				var enemy_roles: Array = loadout["enemy_roles"]
				var player_skills: Dictionary = loadout["player_skills"]
				var enemy_skills: Dictionary = loadout["enemy_skills"]
				var player_units := _build_units(player_roles, float(loadout["player_health"]), int(loadout["player_xp"]))
				var enemy_units := _build_units(enemy_roles, float(loadout["enemy_health"]), int(loadout["enemy_xp"]))
				var player_hero := _hero_with_test_skills(
					state.player_hero, "b2-player-%s-%s-%d" % [world_id, profile_id, seed_value],
					player_skills, float(loadout["player_health"])
				)
				var default_enemy_hero: Dictionary = state.call("_make_hero_record", "Воевода", "B2 " + profile_id)
				var enemy_hero := _hero_with_test_skills(
					default_enemy_hero, "b2-enemy-%s-%s-%d" % [world_id, profile_id, seed_value],
					enemy_skills, float(loadout["enemy_health"])
				)
				var player_stats: Dictionary = state.get_hero_combat_stats(player_hero)
				var enemy_stats: Dictionary = state.get_hero_combat_stats(enemy_hero)
				var zero_upgrades := {"melee":0, "ranged":0, "spear":0, "cavalry":0}
				var player_before := player_units.duplicate(true)
				var enemy_before := enemy_units.duplicate(true)

				var off := _resolve_pair(
					player_units, enemy_units, player_hero, enemy_hero,
					player_stats, enemy_stats, zero_upgrades, zero_upgrades,
					biome_id, false
				)
				var on := _resolve_pair(
					player_units, enemy_units, player_hero, enemy_hero,
					player_stats, enemy_stats, zero_upgrades, zero_upgrades,
					biome_id, true
				)
				var off_estimate: Dictionary = off.get("estimate", {})
				var on_estimate: Dictionary = on.get("estimate", {})
				var off_resolution: Dictionary = off.get("resolution", {})
				var on_resolution: Dictionary = on.get("resolution", {})
				_check(bool(off_estimate.get("valid", false)) and bool(on_estimate.get("valid", false)),
					"%s/%s/%d: paired forecasts are valid" % [world_id, profile_id, seed_value])
				_check(bool(off_resolution.get("valid", false)) and bool(on_resolution.get("valid", false)),
					"%s/%s/%d: paired auto-resolutions are valid" % [world_id, profile_id, seed_value])
				var off_p: Dictionary = off_estimate.get("player_ability_profile", {})
				var off_e: Dictionary = off_estimate.get("enemy_ability_profile", {})
				var on_p: Dictionary = on_estimate.get("player_ability_profile", {})
				var on_e: Dictionary = on_estimate.get("enemy_ability_profile", {})
				_check(int(off_p.get("activation_count", -1)) == 0 and int(off_e.get("activation_count", -1)) == 0,
					"%s/%s/%d: OFF schedules no activations on either side" % [world_id, profile_id, seed_value])
				_check(not bool(off_estimate.get("abilities_enabled", true)) and bool(on_estimate.get("abilities_enabled", false)),
					"%s/%s/%d: estimator feature state matches paired case" % [world_id, profile_id, seed_value])
				_check(not bool(off_resolution.get("stats", {}).get("abilities_enabled", true))
					and bool(on_resolution.get("stats", {}).get("abilities_enabled", false)),
					"%s/%s/%d: resolver consumes the matching forecast state" % [world_id, profile_id, seed_value])
				_check(player_units == player_before and enemy_units == enemy_before,
					"%s/%s/%d: paired calculations do not mutate source armies" % [world_id, profile_id, seed_value])

				var player_unlocked := Catalog.get_unlocked_ids(player_hero)
				var enemy_unlocked := Catalog.get_unlocked_ids(enemy_hero)
				if profile_id == "small_infantry_no_skills" or profile_id == "mixed_no_skills_vs_full":
					_check(player_unlocked.is_empty(), "%s: player hero has no unlocked abilities" % profile_id)
				if profile_id == "infantry_swarm_rally_only":
					_check(player_unlocked.size() == 1 and player_unlocked[0] == Catalog.ABILITY_RALLY,
						"%s: player unlocks only Battle Cry" % profile_id)
					_check(on_p.get("used_abilities", {}).has(Catalog.ABILITY_RALLY),
						"%s: Battle Cry activates with ten infantry" % profile_id)
					_check(not on_p.get("used_abilities", {}).has(Catalog.ABILITY_HEAL)
						and not on_p.get("used_abilities", {}).has(Catalog.ABILITY_FEAR)
						and not on_p.get("used_abilities", {}).has(Catalog.ABILITY_BREAKTHROUGH),
						"%s: locked abilities remain unavailable" % profile_id)
				if profile_id == "archer_line_all_vs_none":
					_check(player_unlocked.size() == 4, "%s: player unlocks all four abilities" % profile_id)
				if profile_id == "weak_small_vs_strong_full":
					_check(enemy_unlocked.size() == 4 and int(on_e.get("activation_count", 0)) > 0,
						"%s: stronger enemy unlocks and uses the full ability set" % profile_id)

				var off_chance := float(off_estimate.get("player_win_chance", 50.0))
				var on_chance := float(on_estimate.get("player_win_chance", 50.0))
				var delta := on_chance - off_chance
				var bucket: Dictionary = summaries[profile_id]
				bucket["off_sum"] = float(bucket["off_sum"]) + off_chance
				bucket["on_sum"] = float(bucket["on_sum"]) + on_chance
				bucket["delta_min"] = minf(float(bucket["delta_min"]), delta)
				bucket["delta_max"] = maxf(float(bucket["delta_max"]), delta)
				bucket["player_uses"] = int(bucket["player_uses"]) + int(on_p.get("activation_count", 0))
				bucket["enemy_uses"] = int(bucket["enemy_uses"]) + int(on_e.get("activation_count", 0))
				bucket["pairs"] = int(bucket["pairs"]) + 1
				summaries[profile_id] = bucket
				distinct_deltas["%.2f" % delta] = true
				print("HERO_ABILITY_SCENARIO|world=%s|radius=%d|seed=%d|profile=%s|difficulty=standard|off_player_chance=%.2f|on_player_chance=%.2f|delta_chance=%+.2f|off_player_uses=%s|on_player_uses=%s|on_enemy_uses=%s|player_healing=%.2f|enemy_healing=%.2f|off_victory=%s|on_victory=%s" % [
					world_id, radius, seed_value, profile_id,
					off_chance, on_chance, delta,
					JSON.stringify(off_p.get("used_abilities", {})),
					JSON.stringify(on_p.get("used_abilities", {})),
					JSON.stringify(on_e.get("used_abilities", {})),
					float(on_p.get("expected_healing", 0.0)),
					float(on_e.get("expected_healing", 0.0)),
					str(bool(off_resolution.get("victory", false))),
					str(bool(on_resolution.get("victory", false))),
				])
				scenario_count += 1

	for loadout in LOADOUTS:
		var profile_id := str(loadout["id"])
		var bucket: Dictionary = summaries[profile_id]
		var count := int(bucket["pairs"])
		var average_off := float(bucket["off_sum"]) / float(maxi(count, 1))
		var average_on := float(bucket["on_sum"]) / float(maxi(count, 1))
		var average_delta := average_on - average_off
		distinct_profile_deltas["%.2f" % average_delta] = true
		_check(count == SEEDS.size() * WORLD_PROFILES.size(),
			"%s: all 48 map/seed pairs completed" % profile_id)
		print("HERO_ABILITY_PROFILE|id=%s|pairs=%d|avg_off=%.2f|avg_on=%.2f|avg_delta=%+.2f|min_delta=%+.2f|max_delta=%+.2f|player_uses=%d|enemy_uses=%d" % [
			profile_id, count, average_off, average_on, average_delta,
			float(bucket["delta_min"]), float(bucket["delta_max"]),
			int(bucket["player_uses"]), int(bucket["enemy_uses"]),
		])

	_check(campaign_count == 48, "16 seeds × 3 map sizes were generated on Standard")
	_check(scenario_count == 288, "288 paired scenarios cover six distinct army/hero profiles")
	_check(distinct_deltas.size() >= 3, "ability-on forecast produces at least three distinct per-pair deltas")
	_check(distinct_profile_deltas.size() >= 3, "the six profile-average forecast deltas are not all identical")
	state.queue_free()
	await process_frame
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	print("HERO_ABILITY_REGRESSION_COMPLETE|scenarios=%d|paired=%d|estimators=%d|auto_resolutions=%d|loadouts=%d|campaigns=%d|difficulty=standard|abilities=off,on|checks=%d|failures=%d" % [
		scenario_count, scenario_count, scenario_count * 2, scenario_count * 2,
		LOADOUTS.size(), campaign_count, _checks, _failures,
	])
	quit(0 if _failures == 0 and scenario_count == 288 and distinct_deltas.size() >= 3 and distinct_profile_deltas.size() >= 3 else 1)


func _build_units(roles: Array, health_ratio: float, experience: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for role_value in roles:
		var role := str(role_value)
		var data := UnitCatalog.get_data(role)
		var maximum := maxf(1.0, float(data.get("max_health", 1.0)))
		result.append({"role":role, "health":maximum * clampf(health_ratio, 0.01, 1.0), "experience":experience})
	return result


func _hero_with_test_skills(source: Dictionary, hero_id: String, skills: Dictionary, health_ratio: float) -> Dictionary:
	var result := source.duplicate(true)
	result["id"] = hero_id
	result["health"] = maxf(1.0, float(result.get("health", 210.0)) * clampf(health_ratio, 0.01, 1.0))
	result["skills"] = skills.duplicate(true)
	return result


func _get_player_biome(state) -> String:
	var terrain_map: Dictionary = {}
	for offset in WorldGeneratorScript.neighbors():
		var neighbor: Vector2i = state.player_cell + offset
		terrain_map[neighbor] = state.get_world_terrain(neighbor)
	return BattlefieldBiomesScript.resolve_from_terrain_map(terrain_map, state.player_cell)


func _resolve_pair(
		player_units: Array,
		enemy_units: Array,
		player_hero: Dictionary,
		enemy_hero: Dictionary,
		player_stats: Dictionary,
		enemy_stats: Dictionary,
		player_upgrades: Dictionary,
		enemy_upgrades: Dictionary,
		biome_id: String,
		abilities_enabled: bool
) -> Dictionary:
	var estimate := BattleEstimatorScript.estimate(
		player_units, enemy_units, player_hero, enemy_hero,
		player_stats, enemy_stats, player_upgrades, enemy_upgrades,
		biome_id, 0.0, abilities_enabled
	)
	var resolution := BattleAutoResolverScript.resolve(
		player_units, enemy_units, player_hero, enemy_hero,
		player_stats, enemy_stats, estimate, true
	)
	return {"estimate":estimate, "resolution":resolution}
