extends RefCounted
class_name EmberConquestCatalog

const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")

## A city can hold up to half of the current 24-squad field-army capacity.
## Garrisoned units pay the same upkeep as field units; moving troops into a
## city must never become a way to avoid military maintenance.
const GARRISON_CAPACITY := 12
const GARRISON_UPKEEP_MULTIPLIER := 1.0

## Conquest victory is reached by holding every AI capital or at least this
## share of all currently existing world cities.
const CONQUEST_VICTORY_CITY_SHARE_PERCENT := 75.0
const CONQUEST_VICTORY_MIN_WORLD_CITIES := 1


static func is_city_share_victory(owned_cities: int, total_world_cities: int) -> bool:
	if total_world_cities < CONQUEST_VICTORY_MIN_WORLD_CITIES:
		return false
	var safe_total := maxi(1, total_world_cities)
	var safe_owned := clampi(owned_cities, 0, safe_total)
	return float(safe_owned) / float(safe_total) * 100.0 >= CONQUEST_VICTORY_CITY_SHARE_PERCENT


static func owns_all_capitals(player_cities: Array, capital_cells: Array) -> bool:
	if capital_cells.is_empty():
		return false
	var owned_cells: Dictionary = {}
	for city_value in player_cities:
		if not city_value is Dictionary:
			continue
		var cell_value: Variant = city_value.get("cell", [])
		if not cell_value is Array or cell_value.size() < 2:
			continue
		owned_cells["%d:%d" % [int(cell_value[0]), int(cell_value[1])]] = true
	for capital_value in capital_cells:
		if typeof(capital_value) != TYPE_VECTOR2I:
			continue
		var capital: Vector2i = capital_value
		if not owned_cells.has("%d:%d" % [capital.x, capital.y]):
			return false
	return true

## Conquest victory is reached by holding every AI capital or at least this
## share of all currently existing world cities.
const CONQUEST_VICTORY_CITY_SHARE_PERCENT := 75.0
const CONQUEST_VICTORY_MIN_WORLD_CITIES := 1


static func is_city_share_victory(owned_cities: int, total_world_cities: int) -> bool:
	if total_world_cities < CONQUEST_VICTORY_MIN_WORLD_CITIES:
		return false
	var safe_total := maxi(1, total_world_cities)
	var safe_owned := clampi(owned_cities, 0, safe_total)
	return float(safe_owned) / float(safe_total) * 100.0 >= CONQUEST_VICTORY_CITY_SHARE_PERCENT


static func owns_all_capitals(player_cities: Array, capital_cells: Array) -> bool:
	if capital_cells.is_empty():
		return false
	var owned_cells: Dictionary = {}
	for city_value in player_cities:
		if not city_value is Dictionary:
			continue
		var cell_value: Variant = city_value.get("cell", [])
		if not cell_value is Array or cell_value.size() < 2:
			continue
		owned_cells["%d:%d" % [int(cell_value[0]), int(cell_value[1])]] = true
	for capital_value in capital_cells:
		if typeof(capital_value) != TYPE_VECTOR2I:
			continue
		var capital: Vector2i = capital_value
		if not owned_cells.has("%d:%d" % [capital.x, capital.y]):
			return false
	return true


static func normalize_garrison(raw_garrison: Variant) -> Array[Dictionary]:
	var normalized: Array[Dictionary] = []
	if not raw_garrison is Array:
		return normalized

	for raw_unit in raw_garrison:
		if normalized.size() >= GARRISON_CAPACITY:
			break
		if not raw_unit is Dictionary:
			continue
		var unit: Dictionary = raw_unit.duplicate(true)
		var role_id := str(unit.get("role", ""))
		if not UnitCatalogScript.is_valid_role(role_id):
			continue
		normalized.append(unit)
	return normalized


static func get_garrison_remaining_capacity(raw_garrison: Variant) -> int:
	return maxi(0, GARRISON_CAPACITY - normalize_garrison(raw_garrison).size())


static func can_transfer_to_garrison(raw_garrison: Variant, requested_count: int) -> bool:
	if requested_count <= 0:
		return false
	return get_garrison_remaining_capacity(raw_garrison) >= requested_count


static func get_garrison_upkeep(raw_garrison: Variant) -> int:
	var upkeep := 0.0
	for unit in normalize_garrison(raw_garrison):
		var role_id := str(unit.get("role", ""))
		var unit_data := UnitCatalogScript.get_data(role_id)
		upkeep += maxf(0.0, float(unit_data.get("upkeep", 0.0)))
	return ceili(upkeep * GARRISON_UPKEEP_MULTIPLIER)


static func transfer_to_garrison(
		army_units: Array,
		raw_garrison: Variant,
		selected_indices: Array
) -> Dictionary:
	return transfer_units(
		army_units,
		normalize_garrison(raw_garrison),
		selected_indices,
		GARRISON_CAPACITY
	)


static func transfer_from_garrison(
		raw_garrison: Variant,
		army_units: Array,
		selected_indices: Array,
		army_capacity: int = -1
) -> Dictionary:
	return transfer_units(
		normalize_garrison(raw_garrison),
		army_units,
		selected_indices,
		army_capacity
	)


## Returns new arrays and never mutates the arrays supplied by the caller.
## A negative destination capacity means that the destination has no extra cap.
static func transfer_units(
		source_units: Array,
		destination_units: Array,
		selected_indices: Array,
		destination_capacity: int = -1
) -> Dictionary:
	var source_copy: Array = source_units.duplicate(true)
	var destination_copy: Array = destination_units.duplicate(true)
	var result: Dictionary = {
		"success": false,
		"source_units": source_copy,
		"destination_units": destination_copy,
		"moved_units": [],
		"error": "",
	}

	if destination_capacity < -1:
		result["error"] = "invalid_capacity"
		return result
	if selected_indices.is_empty():
		result["error"] = "empty_selection"
		return result

	var selected: Array[int] = []
	for raw_index in selected_indices:
		if not raw_index is int:
			result["error"] = "invalid_index"
			return result
		var index := int(raw_index)
		if index < 0 or index >= source_copy.size() or selected.has(index):
			result["error"] = "invalid_index"
			return result
		if not source_copy[index] is Dictionary:
			result["error"] = "invalid_unit"
			return result
		var role_id := str(source_copy[index].get("role", ""))
		if not UnitCatalogScript.is_valid_role(role_id):
			result["error"] = "invalid_unit"
			return result
		selected.append(index)

	if destination_capacity >= 0 and destination_copy.size() + selected.size() > destination_capacity:
		result["error"] = "capacity_exceeded"
		return result

	selected.sort()
	var moved_units: Array[Dictionary] = []
	for index in selected:
		var unit: Dictionary = source_copy[index]
		moved_units.append(unit.duplicate(true))

	var removal_indices: Array[int] = []
	for index in selected:
		removal_indices.append(index)
	removal_indices.reverse()
	for index in removal_indices:
		source_copy.remove_at(index)

	for unit in moved_units:
		destination_copy.append(unit.duplicate(true))

	result["success"] = true
	result["source_units"] = source_copy
	result["destination_units"] = destination_copy
	result["moved_units"] = moved_units
	return result
