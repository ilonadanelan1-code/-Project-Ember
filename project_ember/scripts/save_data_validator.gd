extends RefCounted
class_name SaveDataValidator

## Shared, scene-free guards for JSON-backed campaign and Live World saves.
## Missing optional fields are handled by each caller's normalization defaults.

const MAX_TREE_DEPTH := 64
const MAX_TREE_VALUES := 500000
const MAX_COORDINATE_ABS := 1000000
const MAX_SUPPORTED_TURN_NUMBER := 100000000


static func is_safe_json_tree(value: Variant) -> bool:
	var remaining_values: Array[int] = [MAX_TREE_VALUES]
	return _inspect_json_value(value, 0, remaining_values)


static func _inspect_json_value(value: Variant, depth: int, remaining_values: Array[int]) -> bool:
	if depth > MAX_TREE_DEPTH or remaining_values.is_empty():
		return false
	remaining_values[0] -= 1
	if remaining_values[0] < 0:
		return false

	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return true
		TYPE_FLOAT:
			return is_finite(float(value))
		TYPE_ARRAY:
			for child_value in value:
				if not _inspect_json_value(child_value, depth + 1, remaining_values):
					return false
			return true
		TYPE_DICTIONARY:
			for key in value:
				if typeof(key) != TYPE_STRING:
					return false
				if not _inspect_json_value(value[key], depth + 1, remaining_values):
					return false
			return true
		_:
			return false


static func is_finite_number(value: Variant) -> bool:
	var value_type := typeof(value)
	if value_type == TYPE_INT:
		return true
	return value_type == TYPE_FLOAT and is_finite(float(value))


static func is_integer_number(value: Variant) -> bool:
	if not is_finite_number(value):
		return false
	return floorf(float(value)) == float(value)


static func is_valid_cell_array(value: Variant) -> bool:
	if not value is Array:
		return false
	var cell_values: Array = value
	if cell_values.size() != 2:
		return false
	if not is_integer_number(cell_values[0]) or not is_integer_number(cell_values[1]):
		return false
	return absf(float(cell_values[0])) <= MAX_COORDINATE_ABS and absf(float(cell_values[1])) <= MAX_COORDINATE_ABS


static func is_integer_number_array(value: Variant) -> bool:
	if not value is Array:
		return false
	var values: Array = value
	for item in values:
		if not is_integer_number(item):
			return false
	return true


static func has_expected_optional_field_types(
		data: Dictionary,
		array_fields: Array[String] = [],
		dictionary_fields: Array[String] = [],
		boolean_fields: Array[String] = [],
		string_fields: Array[String] = [],
		integer_fields: Array[String] = []
) -> bool:
	for field_name in array_fields:
		if data.has(field_name) and not data[field_name] is Array:
			return false
	for field_name in dictionary_fields:
		if data.has(field_name) and not data[field_name] is Dictionary:
			return false
	for field_name in boolean_fields:
		if data.has(field_name) and typeof(data[field_name]) != TYPE_BOOL:
			return false
	for field_name in string_fields:
		if data.has(field_name) and typeof(data[field_name]) != TYPE_STRING:
			return false
	for field_name in integer_fields:
		if data.has(field_name) and not is_integer_number(data[field_name]):
			return false
	return true


static func is_dictionary_array(value: Variant) -> bool:
	if not value is Array:
		return false
	var values: Array = value
	for item in values:
		if not item is Dictionary:
			return false
	return true


static func is_string_array(value: Variant) -> bool:
	if not value is Array:
		return false
	var values: Array = value
	for item in values:
		if typeof(item) != TYPE_STRING:
			return false
	return true
