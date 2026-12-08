extends Node2D
class_name LiveWorldArmyMotionLayer

const Palette = preload("res://scripts/art_palette.gd")
const GameIconCatalogScript = preload("res://scripts/game_icon_catalog.gd")
const LiveWorldMapVisualCatalogScript = preload("res://scripts/live_world_map_visual_catalog.gd")
const HEX_CORNER_OFFSETS: Array[Vector2] = [
	Vector2(25.980762, -15.0), Vector2(25.980762, 15.0),
	Vector2(0.0, 30.0), Vector2(-25.980762, 15.0),
	Vector2(-25.980762, -15.0), Vector2(0.0, -30.0),
]

var _map: Node2D
var _army_icon: Texture2D
var _front_pulse_phase: float = 0.0
var _route_line_points: PackedVector2Array = PackedVector2Array()
var _route_line_colors: PackedColorArray = PackedColorArray()
var _front_line_points: PackedVector2Array = PackedVector2Array()
var _front_line_colors: PackedColorArray = PackedColorArray()


func set_map(map_node: Node2D) -> void:
	_map = map_node
	_army_icon = GameIconCatalogScript.map_marker_icon("crossed_swords")
	visible = false
	set_process(false)
	queue_redraw()


func refresh_motion() -> void:
	if not is_instance_valid(_map):
		visible = false
		if is_processing():
			set_process(false)
		return
	var has_army_motion := bool(_map.call("has_live_world_army_motion"))
	var has_settlement_flashes := bool(_map.call("_has_live_world_settlement_flashes"))
	var has_military_visuals := bool(_map.call("_has_live_world_military_visuals"))
	visible = has_army_motion or has_settlement_flashes or has_military_visuals
	var camera_in_motion := bool(_map.call("is_live_world_map_in_motion"))
	var animate_fronts := not camera_in_motion and bool(_map.call("_should_animate_live_world_war_fronts"))
	if animate_fronts != is_processing():
		set_process(animate_fronts)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_instance_valid(_map) or not bool(_map.call("_should_animate_live_world_war_fronts")):
		if is_processing():
			set_process(false)
		return
	_front_pulse_phase = fposmod(_front_pulse_phase + delta * 2.8, TAU)
	queue_redraw()


func _draw() -> void:
	if not visible or not is_instance_valid(_map):
		return
	var zoom := float(_map.call("get_live_world_zoom"))
	var camera_in_motion := bool(_map.call("is_live_world_map_in_motion"))
	if not camera_in_motion:
		if bool(_map.call("_has_live_world_military_visuals")):
			_draw_war_fronts(zoom)
			_draw_war_routes(zoom)
			_draw_battle_markers(zoom)
			_flush_route_batch(zoom)
		_draw_settlement_flashes(zoom)
	# Army interpolation remains live during a gesture; static fronts, routes,
	# battle markers and flashes return as soon as the camera settles.
	_draw_moving_armies(zoom)


func _draw_war_fronts(zoom: float) -> void:
	var cells_value: Variant = _map.call("_get_live_world_war_front_cells")
	var colors_value: Variant = _map.call("_get_live_world_war_front_colors")
	if not cells_value is Array or not colors_value is Array:
		return
	var cells: Array = cells_value
	var colors: Array = colors_value
	var province_count := mini(cells.size(), colors.size())
	if province_count <= 0:
		return
	_front_line_points.clear()
	_front_line_colors.clear()
	var pulse_alpha := 0.10 + 0.20 * (0.5 + 0.5 * sin(_front_pulse_phase))
	var cell_step := maxi(1, int(_map.call("_live_world_draw_cell_step")))
	var radius_scale := zoom * float(cell_step) * 0.94
	for province_index in range(province_count):
		var cell: Vector2i = cells[province_index]
		var center: Vector2 = _map.call("_hex_center", cell)
		if not _map.call("_point_is_visible", center, 32.0 * zoom * float(cell_step)):
			continue
		var line_color: Color = colors[province_index]
		line_color.a = pulse_alpha
		for corner_index in range(6):
			var start_point := center + HEX_CORNER_OFFSETS[corner_index] * radius_scale
			var finish_point := center + HEX_CORNER_OFFSETS[(corner_index + 1) % 6] * radius_scale
			_append_line_segment(
				_front_line_points,
				_front_line_colors,
				start_point,
				finish_point,
				line_color
			)
	if not _front_line_points.is_empty():
		draw_multiline_colors(_front_line_points, _front_line_colors, maxf(1.0, 1.8 * zoom), true)

func _draw_war_routes(zoom: float) -> void:
	_route_line_points.clear()
	_route_line_colors.clear()
	var records_value: Variant = _map.call("_get_live_world_military_route_records")
	if not records_value is Array:
		return
	var records: Array = records_value
	if records.is_empty():
		return
	var viewport_rect := get_viewport_rect()
	for record_value in records:
		if not record_value is Dictionary:
			continue
		var record: Dictionary = record_value
		var army_size := int(record.get("army_size", 0))
		if zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS and army_size < LiveWorldMapVisualCatalogScript.MIN_LARGE_ARMY_UNITS:
			continue
		var start_cell: Vector2i = record.get("start_cell", Vector2i(9999, 9999))
		var target_cell: Vector2i = record.get("target_cell", Vector2i(9999, 9999))
		var army_key := str(record.get("key", ""))
		if army_key.is_empty():
			continue
		var start_point: Vector2 = _map.call("_get_live_world_army_display_center", army_key, start_cell)
		var finish_point: Vector2 = _map.call("_hex_center", target_cell)
		var clipped_parameters := _clip_route_segment_to_viewport(start_point, finish_point, viewport_rect, 16.0)
		if clipped_parameters.x < 0.0:
			continue
		var route_delta := finish_point - start_point
		var visible_start := start_point + route_delta * clipped_parameters.x
		var visible_finish := start_point + route_delta * clipped_parameters.y
		var route_color: Color = record.get("faction_color", Color("#d95d4f"))
		var movement_status := str(record.get("movement_status", "marching"))
		if movement_status == "blocked":
			route_color = route_color.darkened(0.16)
		route_color.a = 0.88
		_append_dashed_line(visible_start, visible_finish, route_color, 7.0, 5.0)
		var direction := route_delta.normalized()
		if direction.length_squared() <= 0.0001:
			continue
		var arrow_center := start_point.lerp(finish_point, 0.72)
		if not _map.call("_point_is_visible", arrow_center, 16.0):
			continue
		var side := Vector2(-direction.y, direction.x)
		var arrow_length := clampf(8.0 + zoom * 7.0, 8.0, 12.0)
		var arrow_half_width := clampf(4.5 + zoom * 3.0, 4.5, 7.0)
		var arrow_tip := arrow_center + direction * arrow_length
		var arrow_base := arrow_center - direction * arrow_length * 0.72
		_append_line_segment(_route_line_points, _route_line_colors, arrow_tip, arrow_base + side * arrow_half_width, route_color)
		_append_line_segment(_route_line_points, _route_line_colors, arrow_tip, arrow_base - side * arrow_half_width, route_color)

func _draw_battle_markers(_zoom: float) -> void:
	if _zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS:
		return
	var records_value: Variant = _map.call("_get_live_world_battle_marker_records")
	if not records_value is Array:
		return
	var records: Array = records_value
	for record_value in records:
		if not record_value is Dictionary:
			continue
		var record: Dictionary = record_value
		var start_cell: Vector2i = record.get("start_cell", Vector2i(9999, 9999))
		var target_cell: Vector2i = record.get("target_cell", Vector2i(9999, 9999))
		var key := str(record.get("key", ""))
		var start_point: Vector2 = _map.call("_get_live_world_army_display_center", key, start_cell)
		var target_point: Vector2 = _map.call("_hex_center", target_cell)
		var battle_center := (start_point + target_point) * 0.5
		if not _map.call("_point_is_visible", battle_center, 24.0):
			continue
		var marker_color: Color = record.get("color", Color("#f1d49a"))
		marker_color = marker_color.lightened(0.42)
		marker_color.a = 1.0
		var sword_length := 7.0
		var diagonal := Vector2(sword_length, sword_length)
		_append_line_segment(_route_line_points, _route_line_colors, battle_center - diagonal, battle_center + diagonal, marker_color)
		_append_line_segment(_route_line_points, _route_line_colors, battle_center + Vector2(-sword_length, sword_length), battle_center + Vector2(sword_length, -sword_length), marker_color)


func _flush_route_batch(zoom: float) -> void:
	if not _route_line_points.is_empty():
		draw_multiline_colors(_route_line_points, _route_line_colors, maxf(1.7, 2.4 * zoom), true)


func _draw_moving_armies(zoom: float) -> void:
	var records_value: Variant = _map.call("_get_live_world_army_motion_draw_records")
	if not records_value is Array:
		return
	var records: Array = records_value
	for record_value in records:
		if not record_value is Dictionary:
			continue
		var record: Dictionary = record_value
		var key := str(record.get("key", ""))
		var cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
		var center: Vector2 = _map.call("_get_live_world_army_display_center", key, cell)
		if not _map.call("_is_map_cell_visible", cell) or not _map.call("_point_is_visible", center, 30.0 * zoom):
			continue
		var army_size := int(record.get("army_size", 0))
		if zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS:
			if army_size >= LiveWorldMapVisualCatalogScript.MIN_LARGE_ARMY_UNITS:
				draw_circle(center, maxf(0.8, 8.0 * zoom), record.get("color", Palette.PLAYER_TEAM))
			continue
		_draw_army_marker(
			center,
			record.get("color", Palette.PLAYER_TEAM),
			str(record.get("letter", "1")),
			record.get("standard") as Texture2D,
			zoom
		)


func _draw_settlement_flashes(zoom: float) -> void:
	var records_value: Variant = _map.call("_get_live_world_settlement_flash_draw_records")
	if not records_value is Array:
		return
	var records: Array = records_value
	var detailed_marker := bool(_map.call("_should_show_live_world_settlement_detail"))
	for record_value in records:
		if not record_value is Dictionary:
			continue
		var record: Dictionary = record_value
		var key := str(record.get("key", ""))
		var cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
		var center: Vector2 = _map.call("_hex_center", cell)
		if not _map.call("_point_is_visible", center, 80.0 * zoom):
			continue
		var strength := float(_map.call("_get_settlement_level_flash_strength", key))
		if strength <= 0.0:
			continue
		var marker_scale := zoom * float(record.get("base_marker_scale", 1.0))
		_draw_settlement_flash(center, strength, detailed_marker, marker_scale)


func _clip_route_segment_to_viewport(start_point: Vector2, finish_point: Vector2, viewport_rect: Rect2, margin: float) -> Vector2:
	var minimum := viewport_rect.position - Vector2.ONE * margin
	var maximum := viewport_rect.position + viewport_rect.size + Vector2.ONE * margin
	var delta := finish_point - start_point
	var start_t := 0.0
	var finish_t := 1.0
	var p := -delta.x
	var q := start_point.x - minimum.x
	if absf(p) < 0.000001:
		if q < 0.0:
			return Vector2(-1.0, -1.0)
	else:
		var ratio := q / p
		if p < 0.0:
			start_t = maxf(start_t, ratio)
		else:
			finish_t = minf(finish_t, ratio)
	p = delta.x
	q = maximum.x - start_point.x
	if absf(p) < 0.000001:
		if q < 0.0:
			return Vector2(-1.0, -1.0)
	else:
		var ratio := q / p
		if p < 0.0:
			start_t = maxf(start_t, ratio)
		else:
			finish_t = minf(finish_t, ratio)
	p = -delta.y
	q = start_point.y - minimum.y
	if absf(p) < 0.000001:
		if q < 0.0:
			return Vector2(-1.0, -1.0)
	else:
		var ratio := q / p
		if p < 0.0:
			start_t = maxf(start_t, ratio)
		else:
			finish_t = minf(finish_t, ratio)
	p = delta.y
	q = maximum.y - start_point.y
	if absf(p) < 0.000001:
		if q < 0.0:
			return Vector2(-1.0, -1.0)
	else:
		var ratio := q / p
		if p < 0.0:
			start_t = maxf(start_t, ratio)
		else:
			finish_t = minf(finish_t, ratio)
	if start_t > finish_t:
		return Vector2(-1.0, -1.0)
	return Vector2(start_t, finish_t)


func _append_dashed_line(start_point: Vector2, finish_point: Vector2, line_color: Color, dash_length: float, gap_length: float) -> void:
	var delta := finish_point - start_point
	var distance := delta.length()
	if distance <= 0.001:
		return
	var direction := delta / distance
	var cursor := 0.0
	while cursor < distance:
		var segment_end := minf(distance, cursor + dash_length)
		_append_line_segment(
			_route_line_points,
			_route_line_colors,
			start_point + direction * cursor,
			start_point + direction * segment_end,
			line_color
		)
		cursor += dash_length + gap_length


func _append_line_segment(points: PackedVector2Array, colors: PackedColorArray, start_point: Vector2, finish_point: Vector2, line_color: Color) -> void:
	points.append(start_point)
	points.append(finish_point)
	colors.append(line_color)


func _draw_settlement_flash(center: Vector2, strength: float, detailed_marker: bool, marker_scale: float) -> void:
	if strength <= 0.0:
		return
	var pulse_strength := clampf(strength, 0.0, 1.0)
	if not detailed_marker:
		draw_arc(center, 16.0, 0.0, TAU, 28, Color(1.0, 0.86, 0.52, 0.55 * pulse_strength), 2.0, false)
		return
	draw_circle(center, maxf(22.0, 48.0 * marker_scale), Color(1.0, 0.80, 0.40, 0.14 * pulse_strength))
	draw_arc(center, maxf(28.0, 60.0 * marker_scale), 0.0, TAU, 28, Color(1.0, 0.88, 0.58, 0.75 * pulse_strength), maxf(1.4, 2.4 * marker_scale), false)


func _draw_army_marker(center: Vector2, marker_color: Color, letter: String, standard: Texture2D, zoom: float) -> void:
	if zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS:
		draw_circle(center, maxf(0.8, 8.0 * zoom), marker_color)
		return
	draw_circle(center + Vector2(0.0, 4.0 * zoom), 19.0 * zoom, Palette.MAP_ARMY_SHADOW)
	draw_circle(center, 16.0 * zoom, marker_color.darkened(0.28))
	if is_instance_valid(_army_icon):
		var icon_size := Vector2.ONE * 30.0 * zoom
		draw_texture_rect(_army_icon, Rect2(center - icon_size * 0.5, icon_size), false, Color.WHITE)
	if is_instance_valid(standard):
		var flag_size := Vector2(12.0, 24.0) * zoom
		var flag_position := center + Vector2(13.0, -22.0) * zoom
		var pole_x := flag_position.x - 0.9 * zoom
		draw_line(Vector2(pole_x, flag_position.y + flag_size.y), Vector2(pole_x, flag_position.y - 2.0 * zoom), Palette.MAP_CITY_FLAG_POLE, maxf(0.8, zoom))
		draw_texture_rect(standard, Rect2(flag_position, flag_size), false, Color.WHITE)
	draw_string(
		ThemeDB.fallback_font,
		center + Vector2(-4.0, 23.0) * zoom,
		letter,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		maxi(8, roundi(10.0 * zoom)),
		Palette.MAP_ARMY_TEXT
	)
