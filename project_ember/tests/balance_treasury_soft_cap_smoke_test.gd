extends SceneTree

const CityDevelopment = preload("res://scripts/city_development_catalog.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run()


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	_check(CityDevelopment.get_city_treasury_income(100, 25) == 25, "city income is unchanged below the soft treasury threshold")
	_check(CityDevelopment.get_city_treasury_income(499, 1) == 1, "income that remains below the threshold is not reduced")
	_check(CityDevelopment.get_city_treasury_income(500, 20) == 10, "surplus city income is halved at the soft threshold")
	_check(CityDevelopment.get_city_treasury_income(750, 20) == 5, "surplus city income progressively diminishes above the soft threshold")
	_check(CityDevelopment.get_city_treasury_income(CityDevelopment.CITY_TREASURY_HARD_CAP, 50) == 0, "city income stops at the upper treasury boundary")

	var city_gold := 0
	for _turn in range(500):
		city_gold += CityDevelopment.get_city_treasury_income(city_gold, 25)
	_check(city_gold <= CityDevelopment.CITY_TREASURY_HARD_CAP, "city treasury remains bounded over 500 turns")
	var city_gold_after_500 := city_gold
	for _turn in range(100):
		city_gold += CityDevelopment.get_city_treasury_income(city_gold, 25)
	_check(city_gold == city_gold_after_500, "city treasury reaches a stable integer plateau instead of growing indefinitely")

	var kingdom_gold := 0
	for _turn in range(500):
		for _city_index in range(4):
			kingdom_gold += CityDevelopment.get_ai_kingdom_treasury_income(kingdom_gold, 18)
	_check(kingdom_gold <= CityDevelopment.AI_KINGDOM_TREASURY_HARD_CAP, "AI realm treasury remains bounded over 500 turns across four cities")
	var kingdom_gold_after_500 := kingdom_gold
	for _turn in range(100):
		for _city_index in range(4):
			kingdom_gold += CityDevelopment.get_ai_kingdom_treasury_income(kingdom_gold, 18)
	_check(kingdom_gold == kingdom_gold_after_500, "AI realm treasury reaches a stable integer plateau")
	_check(CityDevelopment.TREASURY_SURPLUS_MAX_MULTIPLIER == 0.5, "surplus income coefficient is centralized and deterministic")

	# Integration check: run the real AI turn processor for 500 turns, not only
	# the shared cap helper. Other kingdoms are disabled to isolate one realm.
	var ai_kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(555123)
	for kingdom_index in range(1, ai_kingdoms.size()):
		var inactive_kingdom: Dictionary = ai_kingdoms[kingdom_index]
		inactive_kingdom["alive"] = false
		inactive_kingdom["army"] = []
		ai_kingdoms[kingdom_index] = inactive_kingdom
	var active_kingdom: Dictionary = ai_kingdoms[0]
	active_kingdom["army"] = []
	active_kingdom["outposts"] = []
	ai_kingdoms[0] = active_kingdom
	var no_cells: Array[Vector2i] = []
	for turn_number in range(1, 501):
		KingdomAI.process_turns(ai_kingdoms, turn_number, Vector2i(0, 0), no_cells, 555123, 1, no_cells, {}, [], no_cells, [], "auto", "normal", [])
	var actual_realm_gold := _get_kingdom_treasury_gold(ai_kingdoms[0])
	_check(actual_realm_gold <= CityDevelopment.AI_KINGDOM_TREASURY_HARD_CAP, "actual KingdomAI.process_turns treasury stays bounded through 500 turns")
	for turn_number in range(501, 601):
		KingdomAI.process_turns(ai_kingdoms, turn_number, Vector2i(0, 0), no_cells, 555123, 1, no_cells, {}, [], no_cells, [], "auto", "normal", [])
	actual_realm_gold = _get_kingdom_treasury_gold(ai_kingdoms[0])
	_check(actual_realm_gold <= CityDevelopment.AI_KINGDOM_TREASURY_HARD_CAP, "actual AI treasury remains bounded for 100 additional turns")

	if _failures == 0:
		print("All %d treasury soft-cap checks passed. City 500-turn gold=%d; AI helper 500-turn gold=%d; actual AI 600-turn gold=%d." % [_checks, city_gold_after_500, kingdom_gold_after_500, actual_realm_gold])
		quit(0)
	else:
		push_error("Treasury soft-cap tests failed: %d/%d checks." % [_failures, _checks])
		quit(1)


func _get_kingdom_treasury_gold(kingdom: Dictionary) -> int:
	var total := 0
	for city_value in kingdom.get("cities", []):
		if city_value is Dictionary:
			total += maxi(0, int(city_value.get("gold", 0)))
	for outpost_value in kingdom.get("outposts", []):
		if outpost_value is Dictionary:
			total += maxi(0, int(outpost_value.get("gold", 0)))
	return total
