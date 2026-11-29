extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const BattleEstimatorScript = preload("res://scripts/battle_estimator.gd")
const BattleAutoResolverScript = preload("res://scripts/battle_auto_resolver.gd")
const BattlefieldBiomesScript = preload("res://scripts/battlefield_biomes.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const Catalog = preload("res://scripts/hero_ability_catalog.gd")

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
const TEST_SKILLS := {"leadership": 3, "tactics": 2, "might": 2}
const ENEMY_TEST_SKILLS := {"leadership": 1, "tactics": 0, "might": 0}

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
	var totals := {
		"small": {"off": 0.0, "on": 0.0, "activations": 0},
		"standard": {"off": 0.0, "on": 0.0, "activations": 0},
		"large": {"off": 0.0, "on": 0.0, "activations": 0},
	}
	print("HERO_ABILITY_REGRESSION_START|seeds=%d|world_sizes=3|difficulty=standard|pairs=48" % SEEDS.size())

	for profile in WORLD_PROFILES:
		var world_id := str(profile["id"])
		var radius := int(profile["radius"])
		for seed_value in SEEDS:
			state.prepare_new_campaign(false, world_id, "standard", seed_value)
			var faction_ok: bool = state.apply_player_faction(FactionCatalogScript.get_default_selection())
			state._prevent_save_overwrite = true
			_check(faction_ok, "%s seed %d: Standard campaign initializes" % [world_id, seed_value])
			if not faction_ok:
				continue

			var player_units: Array = state.player_units.duplicate(true)
			var enemy_kingdom: Dictionary = _choose_enemy_kingdom(state)
			var enemy_units: Array = state.call("_read_unit_records", enemy_kingdom.get("army", []))
			if enemy_units.is_empty():
				enemy_units = player_units.duplicate(true)
			while enemy_units.size() < 4 and not player_units.is_empty():
				enemy_units.append(player_units[enemy_units.size() % player_units.size()].duplicate(true))

			var player_hero: Dictionary = _hero_with_test_skills(state.player_hero, "b2-player-%s-%d" % [world_id, seed_value])
			var default_enemy_hero: Dictionary = state.call(
				"_make_hero_record",
				str(enemy_kingdom.get("ruler", "Воевода")),
				"Регрессионный противник"
			)
			var enemy_hero: Dictionary = _hero_with_test_skills(
				state.call("_read_hero_record", enemy_kingdom.get("hero", default_enemy_hero), default_enemy_hero),
				"b2-enemy-%s-%d" % [world_id, seed_value],
				ENEMY_TEST_SKILLS
			)
			var player_stats: Dictionary = state.get_hero_combat_stats(player_hero)
			var enemy_stats: Dictionary = state.get_hero_combat_stats(enemy_hero)
			var enemy_upgrades: Dictionary = state.call("_read_army_upgrades", enemy_kingdom.get("army_upgrades", {}))
			var biome_id := _get_player_biome(state)
			var player_before := player_units.duplicate(true)
			var enemy_before := enemy_units.duplicate(true)

			var off := _resolve_pair(
				player_units, enemy_units, player_hero, enemy_hero,
				player_stats, enemy_stats, state.army_upgrades, enemy_upgrades,
				biome_id, false
			)
			var on := _resolve_pair(
				player_units, enemy_units, player_hero, enemy_hero,
				player_stats, enemy_stats, state.army_upgrades, enemy_upgrades,
				biome_id, true
			)
			var off_estimate: Dictionary = off.get("estimate", {})
			var on_estimate: Dictionary = on.get("estimate", {})
			var off_resolution: Dictionary = off.get("resolution", {})
			var on_resolution: Dictionary = on.get("resolution", {})
			_check(bool(off_estimate.get("valid", false)) and bool(on_estimate.get("valid", false)),
				"%s seed %d: both forecasts are valid" % [world_id, seed_value])
			_check(bool(off_resolution.get("valid", false)) and bool(on_resolution.get("valid", false)),
				"%s seed %d: both automatic resolutions are valid" % [world_id, seed_value])
			var off_player_profile: Dictionary = off_estimate.get("player_ability_profile", {})
			var off_enemy_profile: Dictionary = off_estimate.get("enemy_ability_profile", {})
			var on_player_profile: Dictionary = on_estimate.get("player_ability_profile", {})
			var on_enemy_profile: Dictionary = on_estimate.get("enemy_ability_profile", {})
			_check(int(off_player_profile.get("activation_count", -1)) == 0
				and int(off_enemy_profile.get("activation_count", -1)) == 0,
				"%s seed %d: disabled mode schedules no abilities for either side" % [world_id, seed_value])
			_check(int(on_player_profile.get("activation_count", 0)) > 0
				and int(on_enemy_profile.get("activation_count", 0)) > 0,
				"%s seed %d: enabled mode schedules abilities for both sides" % [world_id, seed_value])
			_check(on_player_profile.get("used_abilities", {}).has(Catalog.ABILITY_HEAL)
				and not on_enemy_profile.get("used_abilities", {}).has(Catalog.ABILITY_HEAL),
				"%s seed %d: higher-ranked player commander unlocks Heal while Standard AI commander does not" % [world_id, seed_value])
			_check(float(on_player_profile.get("expected_healing", 0.0)) > 0.0
				and is_zero_approx(float(on_enemy_profile.get("expected_healing", 0.0))),
				"%s seed %d: expected healing is asymmetric and tied to the commander's unlocked skill" % [world_id, seed_value])
			_check(not bool(off_estimate.get("abilities_enabled", true))
				and bool(on_estimate.get("abilities_enabled", false)),
				"%s seed %d: estimator feature state matches the paired case" % [world_id, seed_value])
			_check(not bool(off_resolution.get("stats", {}).get("abilities_enabled", true))
				and bool(on_resolution.get("stats", {}).get("abilities_enabled", false)),
				"%s seed %d: auto-resolver consumes the matching forecast state" % [world_id, seed_value])
			_check(player_units == player_before and enemy_units == enemy_before,
				"%s seed %d: forecast and resolution do not mutate source campaign armies" % [world_id, seed_value])

			var off_chance := float(off_estimate.get("player_win_chance", 50.0))
			var on_chance := float(on_estimate.get("player_win_chance", 50.0))
			var activation_total := int(on_player_profile.get("activation_count", 0)) + int(on_enemy_profile.get("activation_count", 0))
			totals[world_id]["off"] = float(totals[world_id]["off"]) + off_chance
			totals[world_id]["on"] = float(totals[world_id]["on"]) + on_chance
			totals[world_id]["activations"] = int(totals[world_id]["activations"]) + activation_total
			print("HERO_ABILITY_SCENARIO|world=%s|radius=%d|seed=%d|difficulty=standard|off_player_chance=%.2f|on_player_chance=%.2f|delta_chance=%+.2f|off_player_uses=%s|on_player_uses=%s|on_enemy_uses=%s|on_player_healing=%.2f|on_enemy_healing=%.2f|on_player_dps_multiplier=%.4f|on_enemy_dps_multiplier=%.4f|off_victory=%s|on_victory=%s" % [
				world_id, radius, seed_value, off_chance, on_chance, on_chance - off_chance,
				JSON.stringify(off_player_profile.get("used_abilities", {})),
				JSON.stringify(on_player_profile.get("used_abilities", {})),
				JSON.stringify(on_enemy_profile.get("used_abilities", {})),
				float(on_player_profile.get("expected_healing", 0.0)),
				float(on_enemy_profile.get("expected_healing", 0.0)),
				float(on_player_profile.get("outgoing_dps_multiplier", 1.0)),
				float(on_enemy_profile.get("outgoing_dps_multiplier", 1.0)),
				str(bool(off_resolution.get("victory", false))),
				str(bool(on_resolution.get("victory", false))),
			])
			scenario_count += 1

	for world_id in ["small", "standard", "large"]:
		var world_totals: Dictionary = totals[world_id]
		print("HERO_ABILITY_REGRESSION_WORLD|world=%s|scenarios=%d|avg_off_player_chance=%.2f|avg_on_player_chance=%.2f|avg_delta=%+.2f|total_on_activations=%d" % [
			world_id, SEEDS.size(),
			float(world_totals["off"]) / float(SEEDS.size()),
			float(world_totals["on"]) / float(SEEDS.size()),
			(float(world_totals["on"]) - float(world_totals["off"])) / float(SEEDS.size()),
			int(world_totals["activations"]),
		])
	_check(scenario_count == 48, "exactly 48 paired Standard campaign scenarios completed")
	state.queue_free()
	await process_frame
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	print("HERO_ABILITY_REGRESSION_COMPLETE|scenarios=%d|paired=%d|estimators=%d|auto_resolutions=%d|difficulty=standard|abilities=off,on|checks=%d|failures=%d" % [
		scenario_count, scenario_count, scenario_count * 2, scenario_count * 2, _checks, _failures,
	])
	quit(0 if _failures == 0 and scenario_count == 48 else 1)


func _hero_with_test_skills(source: Dictionary, hero_id: String, skills: Dictionary = TEST_SKILLS) -> Dictionary:
	var result := source.duplicate(true)
	result["id"] = hero_id
	result["health"] = maxf(1.0, float(result.get("health", 210.0)))
	result["skills"] = skills.duplicate(true)
	return result


func _choose_enemy_kingdom(state) -> Dictionary:
	var selected: Dictionary = {}
	var largest_army := -1
	for kingdom_value in state.kingdoms:
		if not kingdom_value is Dictionary:
			continue
		var kingdom: Dictionary = kingdom_value
		if not bool(kingdom.get("alive", true)):
			continue
		var units: Array = state.call("_read_unit_records", kingdom.get("army", []))
		if units.size() > largest_army:
			largest_army = units.size()
			selected = kingdom.duplicate(true)
	return selected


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
		player_stats, enemy_stats, estimate
	)
	return {"estimate": estimate, "resolution": resolution}
