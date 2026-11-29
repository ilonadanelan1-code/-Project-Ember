extends RefCounted
class_name HeroAbilityLayout

const LANDSCAPE_BUTTON_WIDTH_DP: float = 80.0
const BUTTON_HEIGHT_DP: float = 48.0
const BUTTON_GAP_DP: float = 6.0
const PANEL_PADDING_DP: float = 4.0
const RESOURCE_HEIGHT_DP: float = 18.0
const CONTENT_GAP_DP: float = 4.0
const PORTRAIT_GRID_WIDTH_DP: float = 260.0
const QUICK_DOCK_TOP_OFFSET_DP: float = 86.0
const QUICK_DOCK_LEFT_RIGHT_DP: float = 8.0
const QUICK_DOCK_HEIGHT_DP: float = 78.0


static func calculate(viewport_size: Vector2, ui_scale: float = 1.0) -> Dictionary:
	var scale := maxf(0.1, ui_scale)
	var width := maxf(1.0, viewport_size.x)
	var height := maxf(1.0, viewport_size.y)
	var padding := PANEL_PADDING_DP * scale
	var button_height := BUTTON_HEIGHT_DP * scale
	var gap := BUTTON_GAP_DP * scale
	var resource_height := RESOURCE_HEIGHT_DP * scale
	var content_gap := CONTENT_GAP_DP * scale
	var resource_rect := Rect2()
	var button_rects: Array[Rect2] = []
	var dock_rect := Rect2()
	var columns := 1
	var is_landscape := width >= height

	if is_landscape:
		var button_width := LANDSCAPE_BUTTON_WIDTH_DP * scale
		var grid_height := button_height * 4.0 + gap * 3.0
		var dock_width := button_width + padding * 2.0
		var dock_height := padding * 2.0 + resource_height + content_gap + grid_height
		var top_limit := 70.0 * scale
		var bottom_limit := height - 94.0 * scale
		var dock_x := width - QUICK_DOCK_LEFT_RIGHT_DP * scale - dock_width
		var dock_y := (top_limit + bottom_limit - dock_height) * 0.5
		dock_y = maxf(top_limit, dock_y)
		if dock_y + dock_height > bottom_limit:
			dock_y = maxf(0.0, bottom_limit - dock_height)
		dock_rect = Rect2(Vector2(dock_x, dock_y), Vector2(dock_width, dock_height))
		resource_rect = Rect2(Vector2(dock_x + padding, dock_y + padding), Vector2(button_width, resource_height))
		for index in range(4):
			var button_y := dock_y + padding + resource_height + content_gap + float(index) * (button_height + gap)
			button_rects.append(Rect2(Vector2(dock_x + padding, button_y), Vector2(button_width, button_height)))
	else:
		columns = 2
		var grid_width := minf(PORTRAIT_GRID_WIDTH_DP * scale, maxf(scale, width - 24.0 * scale))
		var button_width := maxf(1.0, (grid_width - gap) * 0.5)
		var grid_height := button_height * 2.0 + gap
		var dock_width := grid_width + padding * 2.0
		var dock_height := padding * 2.0 + resource_height + content_gap + grid_height
		var dock_x := (width - dock_width) * 0.5
		var dock_y := height - (QUICK_DOCK_TOP_OFFSET_DP + QUICK_DOCK_LEFT_RIGHT_DP) * scale - dock_height
		dock_rect = Rect2(Vector2(dock_x, dock_y), Vector2(dock_width, dock_height))
		resource_rect = Rect2(Vector2(dock_x + padding, dock_y + padding), Vector2(grid_width, resource_height))
		var grid_top := dock_y + padding + resource_height + content_gap
		for index in range(4):
			var column := index % 2
			var row := int(index / 2)
			var button_x := dock_x + padding + float(column) * (button_width + gap)
			var button_y := grid_top + float(row) * (button_height + gap)
			button_rects.append(Rect2(Vector2(button_x, button_y), Vector2(button_width, button_height)))

	var quick_dock_rect := Rect2(
		Vector2(QUICK_DOCK_LEFT_RIGHT_DP * scale, height - QUICK_DOCK_TOP_OFFSET_DP * scale),
		Vector2(maxf(1.0, width - QUICK_DOCK_LEFT_RIGHT_DP * 2.0 * scale), QUICK_DOCK_HEIGHT_DP * scale)
	)
	return {
		"is_landscape": is_landscape,
		"columns": columns,
		"dock_rect": dock_rect,
		"resource_rect": resource_rect,
		"button_rects": button_rects,
		"quick_dock_rect": quick_dock_rect,
	}
