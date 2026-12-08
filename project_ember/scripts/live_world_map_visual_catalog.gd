extends RefCounted
class_name LiveWorldMapVisualCatalog

## Presentation-only thresholds and helpers for the Live World map.
## This catalog never reads or mutates campaign/save data.

const ZOOM_SHOW_CITY_DETAILS := 0.42
const ZOOM_SHOW_CITY_LABELS := 0.40
const ZOOM_SHOW_ARMY_DETAILS := 0.42
const ZOOM_SHOW_OUTPOSTS := 0.42
const ZOOM_SHOW_OUTPOST_FLAGS := 0.42
const ZOOM_SHOW_EVENT_BADGES := 0.42
const ZOOM_SHOW_PROVINCE_IMPROVEMENTS := 0.42
const ZOOM_SHOW_NEUTRAL_LOCATIONS := 0.42
const MIN_LARGE_ARMY_UNITS := 4
const CITY_LABEL_ZOOM_REBUILD_EPSILON := 0.025

const REALM_PATTERN_COUNT := 11
const INVALID_CELL := Vector2i(9999, 9999)


static func is_capital_city(
	city_record: Dictionary,
	city_index: int,
	player_owned: bool = false,
	player_capital_cell: Vector2i = INVALID_CELL
) -> bool:
	if player_owned:
		var cell_value: Variant = city_record.get("cell", [])
		var cell := INVALID_CELL
		if cell_value is Vector2i:
			cell = cell_value
		elif cell_value is Array and cell_value.size() >= 2:
			cell = Vector2i(int(cell_value[0]), int(cell_value[1]))
		return cell == player_capital_cell and cell != INVALID_CELL
	return bool(city_record.get("is_capital", city_index == 0))


static func get_realm_pattern_id(owner_index: int) -> int:
	return posmod(owner_index, REALM_PATTERN_COUNT) + 1


static func get_realm_plaque_motif_segments(pattern_id: int, rect: Rect2) -> PackedVector2Array:
	var left := rect.position.x
	var top := rect.position.y
	var right := rect.end.x
	var bottom := rect.end.y
	var center := rect.get_center()
	var segments := PackedVector2Array()
	match clampi(pattern_id, 1, REALM_PATTERN_COUNT):
		1:
			segments = PackedVector2Array([Vector2(left, top + 3.0), Vector2(right, top + 3.0), Vector2(left, bottom - 3.0), Vector2(right, bottom - 3.0)])
		2:
			segments = PackedVector2Array([Vector2(left + 3.0, top), Vector2(left + 3.0, bottom), Vector2(right - 3.0, top), Vector2(right - 3.0, bottom)])
		3:
			segments = PackedVector2Array([Vector2(left, bottom), Vector2(right, top), Vector2(left + 3.0, bottom), Vector2(right, top + 3.0)])
		4:
			segments = PackedVector2Array([Vector2(left, top), Vector2(right, bottom), Vector2(left + 3.0, top), Vector2(right, bottom - 3.0)])
		5:
			segments = PackedVector2Array([Vector2(left, top), Vector2(right, bottom), Vector2(left, bottom), Vector2(right, top)])
		6:
			var radius := 1.2
			var dot_centers: Array[Vector2] = [
				Vector2(left + 3.0, top + 3.0),
				Vector2(right - 3.0, top + 3.0),
				Vector2(left + 3.0, bottom - 3.0),
				Vector2(right - 3.0, bottom - 3.0),
			]
			for dot_center: Vector2 in dot_centers:
				var top_point: Vector2 = dot_center + Vector2(0.0, -radius)
				var right_point: Vector2 = dot_center + Vector2(radius, 0.0)
				var bottom_point: Vector2 = dot_center + Vector2(0.0, radius)
				var left_point: Vector2 = dot_center + Vector2(-radius, 0.0)
				segments.append_array(PackedVector2Array([top_point, right_point, right_point, bottom_point, bottom_point, left_point, left_point, top_point]))
		7:
			segments = PackedVector2Array([Vector2(left, top + 4.0), center, center, Vector2(right, top + 4.0), Vector2(left, bottom - 4.0), center, center, Vector2(right, bottom - 4.0)])
		8:
			segments = PackedVector2Array([Vector2(left + 4.0, top), center, center, Vector2(left + 4.0, bottom), Vector2(right - 4.0, top), center, center, Vector2(right - 4.0, bottom)])
		9:
			segments = PackedVector2Array([Vector2(left, top), Vector2(right, top), Vector2(left, bottom), Vector2(right, bottom), Vector2(left, top), Vector2(left, bottom), Vector2(right, top), Vector2(right, bottom)])
		10:
			segments = PackedVector2Array([Vector2(left, top), center, center, Vector2(right, top), Vector2(right, top), Vector2(right, bottom), Vector2(right, bottom), Vector2(left, bottom), Vector2(left, bottom), Vector2(left, top)])
		_:
			segments = PackedVector2Array([Vector2(left, top), center, Vector2(right, top), center, Vector2(left, bottom), center, Vector2(right, bottom), center])
	return segments


static func resolve_city_label_visibility(candidates: Array[Dictionary]) -> Dictionary:
	var ordered: Array[Dictionary] = []
	for candidate in candidates:
		ordered.append(candidate)
	ordered.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		var first_capital := bool(first.get("is_capital", false))
		var second_capital := bool(second.get("is_capital", false))
		if first_capital != second_capital:
			return first_capital
		var first_player := bool(first.get("is_player", false))
		var second_player := bool(second.get("is_player", false))
		if first_player != second_player:
			return first_player
		var first_level := int(first.get("development_level", 1))
		var second_level := int(second.get("development_level", 1))
		if first_level != second_level:
			return first_level > second_level
		return int(first.get("source_order", 0)) < int(second.get("source_order", 0))
	)
	var occupied_rects: Array[Rect2] = []
	var visible_keys: Dictionary = {}
	for candidate in ordered:
		var label_rect: Rect2 = candidate.get("rect", Rect2())
		if label_rect.size.x <= 0.0 or label_rect.size.y <= 0.0:
			continue
		var overlaps := false
		for occupied in occupied_rects:
			if label_rect.intersects(occupied):
				overlaps = true
				break
		if overlaps:
			continue
		var key := str(candidate.get("key", ""))
		if key.is_empty():
			continue
		visible_keys[key] = true
		occupied_rects.append(label_rect)
	return visible_keys


static func get_live_world_layer_legend_rect(
		safe_rect: Rect2,
		row_count: int,
		navigation_rect: Rect2 = Rect2(),
		event_feed_rect: Rect2 = Rect2()
	) -> Rect2:
	if safe_rect.size.x < 260.0 or safe_rect.size.y < 240.0 or row_count <= 0:
		return Rect2()
	var panel_width := clampf(safe_rect.size.x * 0.34, 190.0, 248.0)
	var panel_height := 39.0 + 20.0 * float(row_count)
	const EDGE_GAP := 8.0
	const TOOLBAR_CLEARANCE := 88.0
	if panel_width + EDGE_GAP * 2.0 > safe_rect.size.x or panel_height + TOOLBAR_CLEARANCE + EDGE_GAP > safe_rect.size.y:
		return Rect2()

	# Search the horizontal gaps around the two HUD panels. A fixed corner slot
	# can cover the event feed on compact landscape displays.
	var x_candidates: Array[float] = [
		safe_rect.position.x + EDGE_GAP,
		safe_rect.end.x - panel_width - EDGE_GAP,
	]
	if event_feed_rect.size.x > 0.0 and event_feed_rect.size.y > 0.0:
		x_candidates.append(event_feed_rect.end.x + EDGE_GAP)
		x_candidates.append(event_feed_rect.position.x - panel_width - EDGE_GAP)
	if navigation_rect.size.x > 0.0 and navigation_rect.size.y > 0.0:
		x_candidates.append(navigation_rect.position.x - panel_width - EDGE_GAP)
		x_candidates.append(navigation_rect.end.x + EDGE_GAP)

	var y_candidates: Array[float] = [
		safe_rect.position.y + TOOLBAR_CLEARANCE,
		safe_rect.end.y - panel_height - EDGE_GAP,
		safe_rect.position.y + (safe_rect.size.y - panel_height) * 0.5,
	]
	for y in y_candidates:
		for x in x_candidates:
			var candidate := Rect2(Vector2(x, y), Vector2(panel_width, panel_height))
			if candidate.position.x < safe_rect.position.x + EDGE_GAP or candidate.end.x > safe_rect.end.x - EDGE_GAP:
				continue
			if candidate.position.y < safe_rect.position.y + EDGE_GAP or candidate.end.y > safe_rect.end.y - EDGE_GAP:
				continue
			if navigation_rect.size.x > 0.0 and navigation_rect.size.y > 0.0 and candidate.intersects(navigation_rect):
				continue
			if event_feed_rect.size.x > 0.0 and event_feed_rect.size.y > 0.0 and candidate.intersects(event_feed_rect):
				continue
			return candidate
	return Rect2()

static func landscape_panels_overlap(viewport_size: Vector2, safe_rect: Rect2) -> bool:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0 or safe_rect.size.x <= 0.0:
		return false
	var event_rect := Rect2(
		Vector2(safe_rect.position.x + safe_rect.size.x * 0.02, safe_rect.position.y + safe_rect.size.y * 0.16),
		Vector2(safe_rect.size.x * 0.28, safe_rect.size.y * 0.32)
	)
	var legend_width := clampf(safe_rect.size.x * 0.34, 190.0, 248.0)
	var legend_height := 31.0 + 20.0 * 6.0 + 8.0
	var legend_position := Vector2(safe_rect.end.x - legend_width - 10.0, safe_rect.position.y + safe_rect.size.y * 0.145)
	if legend_position.y + legend_height > safe_rect.position.y + safe_rect.size.y * 0.56:
		legend_position.y = maxf(safe_rect.position.y + 100.0, safe_rect.end.y - legend_height - 82.0)
	var legend_rect := Rect2(legend_position, Vector2(legend_width, legend_height))
	return event_rect.intersects(legend_rect)
