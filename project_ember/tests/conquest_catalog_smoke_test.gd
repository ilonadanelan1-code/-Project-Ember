extends SceneTree

const ConquestCatalogScript = preload("res://scripts/conquest_catalog.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")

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
	_check(ConquestCatalogScript.GARRISON_CAPACITY == 12, "city garrison capacity is centrally configured at twelve squads")
	_check(ConquestCatalogScript.GARRISON_UPKEEP_MULTIPLIER == 1.0, "garrison upkeep uses the same full-rate maintenance as field armies")
	_check(ConquestCatalogScript.normalize_garrison(null).is_empty(), "missing legacy garrison data safely normalizes to an empty roster")
	_check(ConquestCatalogScript.normalize_garrison({"role": "melee"}).is_empty(), "non-array garrison data is rejected without creating units")

	var original_unit: Dictionary = {
		"role": UnitCatalogScript.ROLE_MELEE,
		"health": 81.0,
		"experience": 42,
		"metadata": {"marks": [1, 2]},
	}
	var normalized := ConquestCatalogScript.normalize_garrison([original_unit, null, {"role": "unknown"}, {"role": "ranged"}])
	_check(normalized.size() == 2, "normalization keeps valid unit records and skips malformed or unknown roles")
	_check(float(normalized[0].get("health", 0.0)) == 81.0 and int(normalized[0].get("experience", 0)) == 42, "normalization preserves current health and veterancy data")
	normalized[0]["metadata"]["marks"][0] = 99
	_check(original_unit["metadata"]["marks"][0] == 1, "normalized unit records are deep copies and cannot mutate save-source data")

	var oversized: Array = []
	for index in range(ConquestCatalogScript.GARRISON_CAPACITY + 4):
		oversized.append({"role": UnitCatalogScript.ROLE_MELEE, "test_id": index})
	var normalized_oversized := ConquestCatalogScript.normalize_garrison(oversized)
	_check(normalized_oversized.size() == ConquestCatalogScript.GARRISON_CAPACITY, "normalization enforces the hard garrison capacity")
	_check(ConquestCatalogScript.get_garrison_remaining_capacity(oversized) == 0, "an at-capacity garrison reports no free slots")
	_check(not ConquestCatalogScript.can_transfer_to_garrison(oversized, 1), "an at-capacity garrison rejects additional squads")
	_check(ConquestCatalogScript.can_transfer_to_garrison([], 1), "an empty garrison accepts one squad")
	_check(not ConquestCatalogScript.can_transfer_to_garrison([], 0), "zero-sized transfer requests are rejected")
	_check(not ConquestCatalogScript.can_transfer_to_garrison([], -1), "negative transfer requests are rejected")

	var upkeep_roster: Array = [
		{"role": UnitCatalogScript.ROLE_MELEE},
		{"role": UnitCatalogScript.ROLE_RANGED},
		{"role": UnitCatalogScript.ROLE_CAVALRY},
	]
	_check(
		ConquestCatalogScript.get_garrison_upkeep(upkeep_roster) == UnitCatalogScript.get_army_upkeep(upkeep_roster),
		"garrison maintenance matches the existing unit-catalog army upkeep calculation"
	)

	var army: Array = [
		{"role": UnitCatalogScript.ROLE_MELEE, "health": 125.0, "experience": 0},
		{"role": UnitCatalogScript.ROLE_RANGED, "health": 60.0, "experience": 40},
		{"role": UnitCatalogScript.ROLE_CAVALRY, "health": 155.0, "experience": 100},
	]
	var transfer := ConquestCatalogScript.transfer_to_garrison(army, [{"role": UnitCatalogScript.ROLE_SPEAR}], [0, 2])
	var transferred_army: Array = transfer.get("source_units", [])
	var transferred_garrison: Array = transfer.get("destination_units", [])
	var moved_units: Array = transfer.get("moved_units", [])
	_check(bool(transfer.get("success", false)), "selected existing army squads can be transferred into a city garrison")
	_check(transferred_army.size() == 1 and transferred_garrison.size() == 3, "transfer removes selected squads from the army and appends them to the garrison")
	_check(moved_units.size() == 2 and str(moved_units[0].get("role", "")) == UnitCatalogScript.ROLE_MELEE and str(moved_units[1].get("role", "")) == UnitCatalogScript.ROLE_CAVALRY, "multi-selection keeps the original army order")
	_check(army.size() == 3 and float(army[0].get("health", 0.0)) == 125.0, "transferring squads does not mutate the source army")

	var deployment := ConquestCatalogScript.transfer_from_garrison(transferred_garrison, transferred_army, [1], 24)
	var deployed_garrison: Array = deployment.get("source_units", [])
	var deployed_army: Array = deployment.get("destination_units", [])
	_check(bool(deployment.get("success", false)), "selected garrison squads can be transferred back into the field army")
	_check(deployed_garrison.size() == 2 and deployed_army.size() == 2, "deployment removes the selected squad from the garrison and restores it to the army")

	var capacity_failure := ConquestCatalogScript.transfer_to_garrison(army, oversized, [0])
	_check(not bool(capacity_failure.get("success", true)) and str(capacity_failure.get("error", "")) == "capacity_exceeded", "a transfer that would exceed the garrison cap fails atomically")
	_check(army.size() == 3 and oversized.size() == ConquestCatalogScript.GARRISON_CAPACITY + 4, "failed capacity checks leave both caller arrays unchanged")

	var invalid_selection := ConquestCatalogScript.transfer_to_garrison(army, [], [0, 99])
	_check(not bool(invalid_selection.get("success", true)) and str(invalid_selection.get("error", "")) == "invalid_index", "invalid multi-selection fails without a partial transfer")
	var duplicate_selection := ConquestCatalogScript.transfer_to_garrison(army, [], [1, 1])
	_check(not bool(duplicate_selection.get("success", true)) and str(duplicate_selection.get("error", "")) == "invalid_index", "duplicate source indices are rejected")
	var empty_selection := ConquestCatalogScript.transfer_to_garrison(army, [], [])
	_check(not bool(empty_selection.get("success", true)) and str(empty_selection.get("error", "")) == "empty_selection", "an empty selection does not create a transfer")
	var malformed_army: Array = [{"role": "unknown"}]
	var malformed_transfer := ConquestCatalogScript.transfer_to_garrison(malformed_army, [], [0])
	_check(not bool(malformed_transfer.get("success", true)) and str(malformed_transfer.get("error", "")) == "invalid_unit", "unit records with unknown stable roles cannot enter a garrison")

	if _failures == 0:
		print("All %d conquest catalog checks passed." % _checks)
		quit(0)
	else:
		push_error("Conquest catalog smoke test failed: %d/%d checks." % [_failures, _checks])
		quit(1)
