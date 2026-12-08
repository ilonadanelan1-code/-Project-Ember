extends RefCounted
class_name GameIconCatalog

const VisualAssetCatalogScript = preload("res://scripts/visual_asset_catalog.gd")

## One place for all supplied strategy-game icon packs.
## UI uses the Gridwright 2x set; map settlements use the high-resolution
## Pixel Fantasy set while compact button icons use its 32x32 sprites.

const _PIXEL_UI_ROOT := "res://assets/icons/pixel_fantasy/PNG/32x32/"

const _RESOURCE_GOLD: Texture2D = preload("res://assets/icons/gridwright/PNG/2x/icons_resource_16/gold.png")
const _RESOURCE_FOOD: Texture2D = preload("res://assets/icons/gridwright/PNG/2x/icons_resource_16/food.png")
const _COMMAND_ATTACK: Texture2D = preload("res://assets/icons/gridwright/PNG/2x/icons_command_16/attack.png")
const _COMMAND_BUILD: Texture2D = preload("res://assets/icons/gridwright/PNG/2x/icons_command_16/build.png")
const _UNIT_INFANTRY: Texture2D = preload("res://assets/icons/gridwright/PNG/2x/icons_unit_16/infantry.png")
const _UNIT_ARCHER: Texture2D = preload("res://assets/icons/gridwright/PNG/2x/icons_unit_16/archer.png")
const _UNIT_CAVALRY: Texture2D = preload("res://assets/icons/gridwright/PNG/2x/icons_unit_16/cavalry.png")
const _UNIT_WORKER: Texture2D = preload("res://assets/icons/gridwright/PNG/2x/icons_unit_16/worker.png")

const _MAP_CASTLE_BLUE: Texture2D = preload("res://assets/icons/pixel_fantasy/PNG/128x128_x4/settlements/castle_blue.png")
const _MAP_CASTLE_RED: Texture2D = preload("res://assets/icons/pixel_fantasy/PNG/128x128_x4/settlements/castle_red.png")
const _MAP_TOWN: Texture2D = preload("res://assets/icons/pixel_fantasy/PNG/128x128_x4/settlements/town.png")
const _MAP_VILLAGE: Texture2D = preload("res://assets/icons/pixel_fantasy/PNG/128x128_x4/settlements/village.png")
const _MAP_CROSSED_SWORDS: Texture2D = preload("res://assets/icons/pixel_fantasy/PNG/128x128_x4/markers/crossed_swords.png")

# All faction buildings, heraldic standards and strategic POI markers are packed
# into one lossless WebP atlas. AtlasTexture regions retain exact source dimensions.
const _FACTION_MAP_ATLAS: Texture2D = preload("res://assets/faction_biomes/faction_map_atlas.webp")
const _FACTION_MAP_MANIFEST_PATH := "res://assets/faction_biomes/asset_manifest.json"
static var _faction_map_data_loaded: bool = false
static var _faction_map_data: Dictionary = {}
static var _faction_map_sprite_cache: Dictionary = {}



static func resource_icon(icon_id: String) -> Texture2D:
	match icon_id:
		"gold":
			return _RESOURCE_GOLD
		"food":
			return _RESOURCE_FOOD
		"production":
			return _COMMAND_BUILD
	return null


static func command_icon(icon_id: String) -> Texture2D:
	match icon_id:
		"attack":
			return _COMMAND_ATTACK
		"build":
			return _COMMAND_BUILD
	return null


static func unit_icon(role_id: String) -> Texture2D:
	var medieval_icon_id := ""
	match role_id:
		"melee": medieval_icon_id = "knight"
		"ranged": medieval_icon_id = "archer"
		"spear": medieval_icon_id = "guard"
		"cavalry": medieval_icon_id = "horse"
		"worker", "settler": medieval_icon_id = "peasant"
	if not medieval_icon_id.is_empty():
		var medieval_icon := VisualAssetCatalogScript.get_frame("castle", medieval_icon_id)
		if is_instance_valid(medieval_icon):
			return medieval_icon
	match role_id:
		"melee":
			return _UNIT_INFANTRY
		"ranged":
			return _UNIT_ARCHER
		"spear":
			return _UNIT_INFANTRY
		"cavalry":
			return _UNIT_CAVALRY
		"worker", "settler":
			return _UNIT_WORKER
	return null


static func settlement_icon(settlement_id: String, high_resolution: bool = false) -> Texture2D:
	if high_resolution:
		match settlement_id:
			"castle_blue":
				return _MAP_CASTLE_BLUE
			"castle_red":
				return _MAP_CASTLE_RED
			"town":
				return _MAP_TOWN
			"village":
				return _MAP_VILLAGE
	else:
		var path := _PIXEL_UI_ROOT + "settlements/" + settlement_id + ".png"
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


static func medieval_prop_icon(prop_id: String) -> Texture2D:
	return VisualAssetCatalogScript.get_frame("castle", prop_id)


static func faction_banner_icon(faction_index: int) -> Texture2D:
	return VisualAssetCatalogScript.get_faction_banner(faction_index)


static func faction_settlement_icon(people_id: String, is_capital: bool) -> Texture2D:
	var data := _get_faction_map_data()
	var factions_value: Variant = data.get("factions", {})
	if not factions_value is Dictionary:
		return null
	var people_value: Variant = factions_value.get(people_id, {})
	if not people_value is Dictionary:
		people_value = factions_value.get("stoneborn", {})
	if not people_value is Dictionary:
		return null
	return _get_faction_map_sprite(str(people_value.get("capital" if is_capital else "town", "")))


static func faction_standard_icon(people_id: String) -> Texture2D:
	var data := _get_faction_map_data()
	var factions_value: Variant = data.get("factions", {})
	if not factions_value is Dictionary:
		return null
	var people_value: Variant = factions_value.get(people_id, {})
	if not people_value is Dictionary:
		people_value = factions_value.get("stoneborn", {})
	if not people_value is Dictionary:
		return null
	return _get_faction_map_sprite(str(people_value.get("banner", "")))


static func kingdom_standard_icon(kingdom_index: int) -> Texture2D:
	var entries_value: Variant = _get_faction_map_data().get("ai_kingdom_banners", [])
	if not entries_value is Array or entries_value.is_empty():
		return null
	var wanted_index := posmod(kingdom_index, entries_value.size())
	for entry in entries_value:
		if entry is Dictionary and int(entry.get("kingdom_index", -1)) == wanted_index:
			return _get_faction_map_sprite(str(entry.get("sprite", "")))
	return null


static func world_location_icon(type_id: String) -> Texture2D:
	var entries_value: Variant = _get_faction_map_data().get("world_locations", {})
	if not entries_value is Dictionary:
		return null
	return _get_faction_map_sprite(str(entries_value.get(type_id, "")))


static func province_improvement_icon(improvement_id: String) -> Texture2D:
	var entries_value: Variant = _get_faction_map_data().get("province_improvements", {})
	if not entries_value is Dictionary:
		return null
	return _get_faction_map_sprite(str(entries_value.get(improvement_id, "")))


static func _get_faction_map_data() -> Dictionary:
	if _faction_map_data_loaded:
		return _faction_map_data
	_faction_map_data_loaded = true
	if not FileAccess.file_exists(_FACTION_MAP_MANIFEST_PATH):
		EmberDiagnostics.record_warning_once("faction-map-manifest-missing", "Не найдены данные гербов и значков фракций. Для отсутствующих значков будут использованы штатные пустые состояния.", "GameIconCatalog._get_faction_map_data", true)
		push_warning("GameIconCatalog: faction map manifest is missing.")
		return _faction_map_data
	var file := FileAccess.open(_FACTION_MAP_MANIFEST_PATH, FileAccess.READ)
	if file == null:
		EmberDiagnostics.record_warning_once("faction-map-manifest-open", "Не удалось прочитать данные гербов фракций. Игра продолжит работу без соответствующих значков.", "GameIconCatalog._get_faction_map_data", true)
		push_warning("GameIconCatalog: faction map manifest could not be opened.")
		return _faction_map_data
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_faction_map_data = parsed
	else:
		EmberDiagnostics.record_warning_once("faction-map-manifest-invalid", "Файл данных гербов фракций повреждён. Игра продолжит работу без соответствующих значков.", "GameIconCatalog._get_faction_map_data", true)
		push_warning("GameIconCatalog: faction map manifest contains invalid JSON.")
	return _faction_map_data


static func _get_faction_map_sprite(sprite_id: String) -> Texture2D:
	if sprite_id.is_empty():
		return null
	if _faction_map_sprite_cache.has(sprite_id):
		return _faction_map_sprite_cache[sprite_id] as Texture2D
	if not is_instance_valid(_FACTION_MAP_ATLAS):
		EmberDiagnostics.record_warning_once("faction-map-atlas-missing", "Не удалось загрузить атлас значков фракций. Карта и игровые правила останутся доступны.", "GameIconCatalog._get_faction_map_sprite", true)
		push_warning("GameIconCatalog: faction map atlas failed to load.")
		return null
	var sprites_value: Variant = _get_faction_map_data().get("sprites", {})
	if not sprites_value is Dictionary:
		return null
	var sprite_value: Variant = sprites_value.get(sprite_id, {})
	if not sprite_value is Dictionary:
		return null
	var region_value: Variant = sprite_value.get("region", [])
	if not region_value is Array or region_value.size() != 4:
		return null
	var region := Rect2(
		float(region_value[0]),
		float(region_value[1]),
		float(region_value[2]),
		float(region_value[3])
	)
	if region.size.x <= 0.0 or region.size.y <= 0.0:
		return null
	var texture := AtlasTexture.new()
	texture.atlas = _FACTION_MAP_ATLAS
	texture.region = region
	texture.filter_clip = true
	_faction_map_sprite_cache[sprite_id] = texture
	return texture


static func neutral_guard_icon(type_id: String) -> Texture2D:
	var monster_id := ""
	match type_id:
		"ancient_ruins": monster_id = "skeleton"
		"monster_lair": monster_id = "demon"
		"abandoned_mine": monster_id = "golem"
		"forgotten_shrine": monster_id = "lich"
		"mercenary_camp": monster_id = "red_knight"
		"leyline_nexus": monster_id = "storm_elemental"
	if monster_id.is_empty():
		return null
	var frames: SpriteFrames
	if monster_id == "red_knight":
		frames = VisualAssetCatalogScript.get_red_knight_frames()
	else:
		frames = VisualAssetCatalogScript.get_monster_frames(monster_id)
	if not is_instance_valid(frames) or not frames.has_animation("idle") or frames.get_frame_count("idle") <= 0:
		return null
	return frames.get_frame_texture("idle", 0)


static func map_marker_icon(marker_id: String) -> Texture2D:
	if marker_id == "crossed_swords":
		return _MAP_CROSSED_SWORDS
	return null


static func building_icon(building_id: String) -> Texture2D:
	var medieval_icon_id := ""
	match building_id:
		"farm":
			medieval_icon_id = "cottage"
		"market":
			medieval_icon_id = "market_stall"
		"workshop":
			medieval_icon_id = "windmill"
		"barracks":
			medieval_icon_id = "castle_tower"
		"archery_range":
			medieval_icon_id = "archer"
		"stable":
			medieval_icon_id = "horse"
	var medieval_icon := VisualAssetCatalogScript.get_frame("castle", medieval_icon_id) if not medieval_icon_id.is_empty() else null
	if is_instance_valid(medieval_icon):
		return medieval_icon
	var icon_id := ""
	match building_id:
		"farm":
			icon_id = "farm"
		"market":
			icon_id = "market"
		"workshop":
			icon_id = "windmill"
		"barracks":
			icon_id = "fort"
		"archery_range":
			icon_id = "tower"
		"stable":
			icon_id = "camp"
	if icon_id.is_empty():
		return null
	return settlement_icon(icon_id)
