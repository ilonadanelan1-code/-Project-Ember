extends SceneTree

const CampaignSetupCatalogScript = preload("res://scripts/campaign_setup_catalog.gd")
const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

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
	_check(
		CampaignSetupCatalogScript.get_world_radius("small") == 72
		and CampaignSetupCatalogScript.get_world_hex_count("small") == 15769,
		"compact world uses a 72-hex radius and 15,769 playable cells"
	)
	_check(
		CampaignSetupCatalogScript.get_world_radius("standard") == 81
		and CampaignSetupCatalogScript.get_world_hex_count("standard") == 19927,
		"standard world uses an 81-hex radius and 19,927 playable cells"
	)
	_check(
		CampaignSetupCatalogScript.get_world_radius("large") == 89
		and CampaignSetupCatalogScript.get_world_hex_count("large") == 24031,
		"large world preserves the original 89-hex radius and 24,031 playable cells"
	)
	_check(
		CampaignSetupCatalogScript.normalize_world_size_id("old_or_invalid") == CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID,
		"unknown or legacy world-size values safely normalize to the original large world"
	)
	_check(
		CampaignSetupCatalogScript.normalize_difficulty_id("old_or_invalid") == CampaignSetupCatalogScript.DEFAULT_DIFFICULTY_ID,
		"unknown or legacy difficulty values safely normalize to standard difficulty"
	)
	_check(
		is_equal_approx(CampaignSetupCatalogScript.get_ai_income_multiplier("story"), 0.90)
		and is_equal_approx(CampaignSetupCatalogScript.get_ai_upkeep_multiplier("story"), 1.15),
		"story difficulty reduces AI income and increases its military upkeep"
	)
	_check(
		is_equal_approx(CampaignSetupCatalogScript.get_ai_income_multiplier("standard"), 1.0)
		and is_equal_approx(CampaignSetupCatalogScript.get_ai_upkeep_multiplier("standard"), 1.0),
		"standard difficulty preserves existing AI economy and upkeep"
	)
	_check(
		CampaignSetupCatalogScript.get_ai_income_multiplier("veteran") > 1.0
		and CampaignSetupCatalogScript.get_ai_upkeep_multiplier("veteran") < 1.0,
		"veteran difficulty strengthens AI income and lowers its military upkeep"
	)

	var encoded_test_cell := Vector2i(-11, 0)
	for size_id in CampaignSetupCatalogScript.world_size_ids():
		WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius(size_id))
		var radius := WorldGeneratorScript.get_active_world_radius()
		_check(
			WorldGeneratorScript.get_active_world_hex_count() == CampaignSetupCatalogScript.get_world_hex_count(size_id),
			"%s active world reports the correct playable hex count" % size_id
		)
		_check(
			WorldGeneratorScript.is_inside_world(Vector2i(radius, 0))
			and not WorldGeneratorScript.is_inside_world(Vector2i(radius + 1, 0)),
			"%s enforces its selected world boundary" % size_id
		)
		var capitals := WorldGeneratorScript.kingdom_capital_cells()
		var unique_capitals: Dictionary = {}
		var all_inside := capitals.size() == WorldGeneratorScript.KINGDOM_COUNT
		for capital in capitals:
			all_inside = all_inside and WorldGeneratorScript.is_inside_world(capital)
			unique_capitals[str(capital.x) + ":" + str(capital.y)] = true
		_check(
			all_inside and unique_capitals.size() == WorldGeneratorScript.KINGDOM_COUNT,
			"%s keeps all nine AI capitals inside the world with unique cells" % size_id
		)
		var encoded := WorldGeneratorScript.encode_cell(encoded_test_cell)
		_check(
			WorldGeneratorScript.decode_cell(encoded) == encoded_test_cell,
			"fog coordinates retain the same max-grid encoding in %s worlds" % size_id
		)

	var state := CampaignStateScript.new()
	# Keep this isolated fixture detached: adding it to the SceneTree starts the
	# production asynchronous startup loader and races the synchronous setup assertions.
	state.prepare_new_campaign(false, "small", "story")
	_check(state.world_size_id == "small" and state.difficulty_id == "story", "new campaign stores both selected setup options")
	_check(WorldGeneratorScript.get_active_world_radius() == 72, "selected world size is applied before campaign generation")
	_check(state.kingdoms.size() == CampaignStateScript.KINGDOM_COUNT, "smaller world sizes retain all nine AI kingdoms")
	var all_kingdoms_inside := true
	for kingdom in state.kingdoms:
		var capital := WorldGeneratorScript.array_to_cell(kingdom.get("capital_cell", []))
		var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []))
		all_kingdoms_inside = all_kingdoms_inside and WorldGeneratorScript.is_inside_world(capital)
		all_kingdoms_inside = all_kingdoms_inside and WorldGeneratorScript.is_inside_world(army_cell)
	_check(all_kingdoms_inside, "all AI capitals and starting armies are generated inside the compact world")

	var faction_selection := FactionCatalogScript.get_default_selection()
	var expected_resources := FactionCatalogScript.apply_starting_bonus(
		faction_selection,
		{"food": state.city_food, "gold": state.city_gold, "production": state.city_production_bank},
		state.player_units.duplicate(true)
	)
	var expected_gold := int(expected_resources.get("gold", state.city_gold)) + 80
	var expected_food := int(expected_resources.get("food", state.city_food)) + 10
	_check(state.apply_player_faction(faction_selection), "valid starter faction can complete a story-difficulty campaign setup")
	_check(state.city_gold == expected_gold and state.city_food == expected_food, "story difficulty applies its player starting reserves exactly once")
	_check(not state.tutorial_completed, "a new campaign is marked for first-run tutorial until it is completed")

	state.tutorial_completed = true
	state._prevent_save_overwrite = false
	_check(state.save_campaign(), "campaign setup and tutorial completion save successfully")
	var restored := CampaignStateScript.new()
	var restored_load_ok := restored.load_campaign()
	_check(restored_load_ok, "campaign setup save can be loaded by a detached state fixture")
	_check(
		restored.world_size_id == "small"
		and restored.difficulty_id == "story"
		and restored.tutorial_completed,
		"world size, difficulty and tutorial completion survive save/load"
	)
	_check(CampaignStateScript.SAVE_VERSION == 1, "campaign setup uses optional fields without changing SAVE_VERSION")
	_check(CampaignSetupCatalogScript.normalize_world_size_id("") == "large", "a pre-setup save without a world-size field remains on the original map")
	_check(CampaignSetupCatalogScript.normalize_difficulty_id("") == "standard", "a pre-setup save without difficulty remains at standard balance")

	restored.free()
	state.free()
	WorldGeneratorScript.set_active_world_radius(WorldGeneratorScript.WORLD_RADIUS)
	if _failures == 0:
		print("All %d campaign setup checks passed." % _checks)
	else:
		push_error("Campaign setup checks failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
