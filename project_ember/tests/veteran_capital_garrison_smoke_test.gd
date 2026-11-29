extends SceneTree

const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const ConquestCatalog = preload("res://scripts/conquest_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const CampaignStateScript = preload("res://scripts/campaign_state.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)

func _capital_roles(kingdoms: Array[Dictionary], kingdom_id: int = 0) -> Array[String]:
	var cities: Array = kingdoms[kingdom_id].get("cities", [])
	var garrison: Array = cities[0].get("garrison", []) if not cities.is_empty() else []
	var result: Array[String] = []
	for unit in garrison:
		result.append(str(unit.get("role", "")))
	return result

func _run() -> void:
	var seed_value := 842173
	var expected_base: Array[String] = [UnitCatalog.ROLE_MELEE, UnitCatalog.ROLE_SPEAR]
	var expected_veteran: Array[String] = [UnitCatalog.ROLE_MELEE, UnitCatalog.ROLE_SPEAR, UnitCatalog.ROLE_RANGED]
	var story_kingdoms := KingdomAI.create_initial_kingdoms(seed_value, "story")
	var standard_kingdoms := KingdomAI.create_initial_kingdoms(seed_value, "standard")
	var veteran_kingdoms := KingdomAI.create_initial_kingdoms(seed_value, "veteran")
	_check(_capital_roles(story_kingdoms) == expected_base, "Story preserves the original two-unit capital garrison")
	_check(_capital_roles(standard_kingdoms) == expected_base, "Standard preserves the original two-unit capital garrison")
	_check(_capital_roles(veteran_kingdoms) == expected_veteran, "Veteran starts each AI capital with swordsman, spearman and archer")
	_check(ConquestCatalog.get_starting_capital_garrison("story").size() == 2, "Story profile remains at two defenders")
	_check(ConquestCatalog.get_starting_capital_garrison("standard").size() == 2, "Standard profile remains at two defenders")
	_check(ConquestCatalog.get_starting_capital_garrison("veteran").size() == 3, "Veteran profile has exactly three defenders")
	var all_veteran_capitals_valid := true
	for kingdom in veteran_kingdoms:
		var cities: Array = kingdom.get("cities", [])
		if cities.is_empty():
			all_veteran_capitals_valid = false
			continue
		var garrison: Array = cities[0].get("garrison", [])
		if garrison.size() != 3:
			all_veteran_capitals_valid = false
		for unit in garrison:
			if float(unit.get("health", 0.0)) < UnitCatalog.get_max_health(str(unit.get("role", ""))):
				all_veteran_capitals_valid = false
	_check(all_veteran_capitals_valid, "all nine Veteran capitals receive three full-health defenders")
	var relations: Dictionary = {}
	KingdomAI.process_turns(veteran_kingdoms, 2, Vector2i(-2, 0), [], seed_value, 4, [], relations, [])
	_check(_capital_roles(veteran_kingdoms) == expected_veteran, "ordinary AI turn processing does not transfer capital defenders into the field army")
	_check(int(veteran_kingdoms[0].get("army", []).size()) > 0, "Veteran field army remains a separate force")
	_check(CampaignStateScript.SAVE_VERSION == 1, "capital garrison profiles do not change the campaign save version")
	if _failures == 0:
		print("All %d Veteran capital garrison checks passed." % _checks)
	else:
		push_error("Veteran capital garrison tests failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
