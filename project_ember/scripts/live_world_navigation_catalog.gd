extends RefCounted

const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

const MAX_BOOKMARKS := 8
const CAMERA_FLIGHT_SECONDS := 0.45
const CAMERA_TARGET_ZOOM := 0.30
const MIN_CAMERA_ZOOM := 0.035
const MAX_CAMERA_ZOOM := 0.56
const BOOKMARK_NAME_MAX_CHARS := 28
const NAVIGATION_TOAST_SECONDS := 2.0
const FRONT_DISTANCE_SCORE := 100.0
const FRONT_CITY_TARGET_BONUS := 12.0
const FRONT_SIEGE_STATE_BONUS := 25.0
const FRONT_ACTIVE_SIEGE_BONUS := 35.0
const FRONT_SIEGE_PROGRESS_SCALE := 0.2
const BOOKMARK_COLORS: Array[String] = [
	"#e6b85c",
	"#d96f5f",
	"#6fb3d2",
	"#85bd79",
	"#b28ad6",
	"#e58bb5",
]
const DEFAULT_BOOKMARK_COLOR := "#e6b85c"

const QUICK_NAVIGATION_LABELS := {
	"capital": "СТОЛИЦА",
	"front": "ФРОНТ",
	"heroes": "ГЕРОИ",
	"events": "СОБЫТИЯ",
}

static func normalize_bookmarks(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	var used_ids: Dictionary = {}
	for item_value in value:
		if result.size() >= MAX_BOOKMARKS:
			break
		if not item_value is Dictionary:
			continue
		var item: Dictionary = item_value
		var raw_cell: Variant = item.get("cell", [])
		if not raw_cell is Array or (raw_cell as Array).size() < 2:
			continue
		var cell := Vector2i(int(raw_cell[0]), int(raw_cell[1]))
		if not WorldGeneratorScript.is_inside_world(cell):
			continue
		var bookmark_id := str(item.get("id", "")).strip_edges()
		if bookmark_id.is_empty() or used_ids.has(bookmark_id):
			bookmark_id = "bookmark_%d" % (result.size() + 1)
		while used_ids.has(bookmark_id):
			bookmark_id += "_"
		used_ids[bookmark_id] = true
		var bookmark_name := str(item.get("name", "Закладка %d" % (result.size() + 1))).strip_edges()
		if bookmark_name.is_empty():
			bookmark_name = "Закладка %d" % (result.size() + 1)
		bookmark_name = bookmark_name.substr(0, BOOKMARK_NAME_MAX_CHARS)
		var color_text := str(item.get("color", DEFAULT_BOOKMARK_COLOR))
		if not BOOKMARK_COLORS.has(color_text):
			color_text = DEFAULT_BOOKMARK_COLOR
		result.append({
			"id": bookmark_id,
			"name": bookmark_name,
			"cell": [cell.x, cell.y],
			"color": color_text,
		})
	return result

static func get_bookmark_color(index: int) -> String:
	return BOOKMARK_COLORS[posmod(index, BOOKMARK_COLORS.size())]
