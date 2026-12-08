extends Control

const GRID_COLOR := Color(0.82, 0.78, 0.68, 0.18)
const POPULATION_COLOR := Color("#65b9e8")
const CITY_COLOR := Color("#e8b65f")
const PANEL_COLOR := Color(0.035, 0.045, 0.055, 0.88)

var _population_values := PackedFloat32Array()
var _city_values := PackedFloat32Array()
var _population_points := PackedVector2Array()
var _city_points := PackedVector2Array()
var _max_population: float = 1.0
var _max_cities: float = 1.0
var _first_turn: int = 0
var _last_turn: int = 0


func set_history(records: Array, kingdom_id: int) -> void:
	_population_values.clear()
	_city_values.clear()
	_max_population = 1.0
	_max_cities = 1.0
	_first_turn = 0
	_last_turn = 0
	for record_value in records:
		if not record_value is Dictionary:
			continue
		var record: Dictionary = record_value
		var populations_value: Variant = record.get("population", [])
		var cities_value: Variant = record.get("cities", [])
		if not populations_value is Array or not cities_value is Array:
			continue
		var populations: Array = populations_value
		var cities: Array = cities_value
		if kingdom_id < 0 or kingdom_id >= populations.size() or kingdom_id >= cities.size():
			continue
		var population := maxf(0.0, float(populations[kingdom_id]))
		var city_count := maxf(0.0, float(cities[kingdom_id]))
		_population_values.append(population)
		_city_values.append(city_count)
		_max_population = maxf(_max_population, population)
		_max_cities = maxf(_max_cities, city_count)
		var turn := int(record.get("turn", 0))
		if _first_turn == 0:
			_first_turn = turn
		_last_turn = turn
	while _population_values.size() > 100:
		_population_values.remove_at(0)
		_city_values.remove_at(0)
	_rebuild_points()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_rebuild_points()


func _rebuild_points() -> void:
	_population_points.clear()
	_city_points.clear()
	if _population_values.is_empty() or size.x <= 8.0 or size.y <= 8.0:
		return
	var chart_rect := Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0))
	var plot := Rect2(chart_rect.position + Vector2(8.0, 8.0), chart_rect.size - Vector2(16.0, 16.0))
	if plot.size.x <= 0.0 or plot.size.y <= 0.0:
		return
	var last_index := maxi(1, _population_values.size() - 1)
	for index in range(_population_values.size()):
		var x := plot.position.x + plot.size.x * float(index) / float(last_index)
		var population_y := plot.end.y - plot.size.y * (_population_values[index] / _max_population)
		var city_y := plot.end.y - plot.size.y * (_city_values[index] / _max_cities)
		_population_points.append(Vector2(x, population_y))
		_city_points.append(Vector2(x, city_y))


func _draw() -> void:
	var chart_rect := Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0))
	if chart_rect.size.x <= 8.0 or chart_rect.size.y <= 8.0:
		return
	draw_rect(chart_rect, PANEL_COLOR, true)
	var plot := Rect2(chart_rect.position + Vector2(8.0, 8.0), chart_rect.size - Vector2(16.0, 16.0))
	for grid_index in range(1, 4):
		var y := plot.position.y + plot.size.y * float(grid_index) / 4.0
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), GRID_COLOR, 1.0, false)
	draw_rect(chart_rect, GRID_COLOR, false, 1.0)
	if _population_values.is_empty():
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(font, plot.position + Vector2(3.0, plot.size.y * 0.56), "История начнёт строиться со следующего хода", HORIZONTAL_ALIGNMENT_LEFT, plot.size.x - 6.0, 12, Color("#b9b2a5"))
		return
	if _population_points.size() == 1:
		draw_circle(_population_points[0], 3.0, POPULATION_COLOR)
		draw_circle(_city_points[0], 3.0, CITY_COLOR)
	elif _population_points.size() > 1:
		draw_polyline(_population_points, POPULATION_COLOR, 2.2, true)
		draw_polyline(_city_points, CITY_COLOR, 2.2, true)
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(plot.position.x, chart_rect.end.y - 2.0), "Ходы %d–%d · %d точек" % [_first_turn, _last_turn, _population_values.size()], HORIZONTAL_ALIGNMENT_LEFT, plot.size.x, 12, Color("#b9b2a5"))
