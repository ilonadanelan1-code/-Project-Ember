extends SceneTree

const TerritoryScript = preload("res://scripts/territory_catalog.gd")
const CampaignStateScript = preload("res://scripts/campaign_state.gd")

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
	var no_army_cell := Vector2i(9999, 9999)
	var no_army: Array[Dictionary] = []
	var no_kingdoms: Array[Dictionary] = []
	var campaign_state := CampaignStateScript.new()
	campaign_state.player_capital_cell = Vector2i(20, 0)
	var remaining_player_city: Dictionary = campaign_state._make_city_record(
		1, "Оставшийся город после потери столицы", Vector2i(0, 0), 8, 0, 0, 0, [], []
	)
	_check(
		not bool(remaining_player_city.get("is_capital", true)),
		"CampaignState marks a reindexed non-capital by its saved historical capital coordinate"
	)
	var former_capital_lost: Array[Dictionary] = [remaining_player_city]
	var former_capital_lookup := TerritoryScript.build_owner_lookup(
		[Vector2i(7, 0)], former_capital_lost, no_army_cell, no_army, no_kingdoms
	)
	_check(
		int(former_capital_lookup.get(Vector2i(7, 0), TerritoryScript.OWNER_UNCLAIMED)) == TerritoryScript.OWNER_UNCLAIMED,
		"the surviving non-capital at array index zero does not inherit the lost capital's extra influence radius"
	)

	var ordinary_player_city: Dictionary = campaign_state._make_city_record(
		0, "Обычный город", Vector2i(-20, 0), 8, 0, 0, 0, [], []
	)
	var retained_player_capital: Dictionary = campaign_state._make_city_record(
		2, "Сохранившаяся столица", Vector2i(20, 0), 8, 0, 0, 0, [], []
	)
	var capital_not_at_zero: Array[Dictionary] = [ordinary_player_city, retained_player_capital]
	var retained_capital_lookup := TerritoryScript.build_owner_lookup(
		[Vector2i(27, 0)], capital_not_at_zero, no_army_cell, no_army, no_kingdoms
	)
	_check(
		int(retained_capital_lookup.get(Vector2i(27, 0), TerritoryScript.OWNER_UNCLAIMED)) == TerritoryScript.OWNER_PLAYER,
		"an explicitly flagged capital keeps its extra influence radius after its city index shifts"
	)

	var ai_kingdoms: Array[Dictionary] = [{
		"id": 0,
		"alive": true,
		"cities": [former_capital_lost[0].duplicate(true)],
		"outposts": [],
		"army": [],
		"army_cell": [9999, 9999],
	}]
	var ai_lookup := TerritoryScript.build_owner_lookup(
		[Vector2i(7, 0)], [], no_army_cell, no_army, ai_kingdoms
	)
	_check(
		int(ai_lookup.get(Vector2i(7, 0), TerritoryScript.OWNER_UNCLAIMED)) == TerritoryScript.OWNER_UNCLAIMED,
		"AI realm's surviving non-capital at array index zero does not gain a false capital influence radius"
	)

	campaign_state.free()
	if _failures == 0:
		print("Pass58 territorial capital flag smoke test passed: %d checks." % _checks)
		quit(0)
	else:
		printerr("Pass58 territorial capital flag smoke test failed: %d / %d." % [_failures, _checks])
		quit(1)
