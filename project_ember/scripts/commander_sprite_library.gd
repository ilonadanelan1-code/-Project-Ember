extends RefCounted
class_name CommanderSpriteLibrary

## Runtime SpriteFrames builder for the Project Ember commander art pack.
## Each source is a horizontal 96x96 RGBA strip; both factions share timing.
const ROOT := "res://assets/combat/commanders/"
const CELL_SIZE := Vector2i(96, 96)

const ANIMATION_SPECS := {
	"idle": {"frames": 8, "fps": 8.0, "loop": true},
	"run": {"frames": 6, "fps": 8.0, "loop": true},
	"strike": {"frames": 4, "fps": 12.0, "loop": false},
	"super_attack": {"frames": 8, "fps": 12.0, "loop": false},
	"guard": {"frames": 6, "fps": 8.0, "loop": true},
	"magic_cast": {"frames": 8, "fps": 10.0, "loop": false},
}

const ABILITY_ANIMATIONS := {
	"hero_rally": &"magic_cast",
	"hero_heal": &"magic_cast",
	"hero_breakthrough": &"super_attack",
	"hero_fear": &"super_attack",
}

static var _frames_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}
static var _missing_warning_printed: bool = false


static func has_assets(team: int = 0) -> bool:
	var team_name := _team_name(team)
	for animation_name in ANIMATION_SPECS.keys():
		var path := _texture_path(team_name, animation_name)
		# Import sidecars are not the licensed animation strips themselves.
		if not FileAccess.file_exists(path):
			return false
	return true


static func get_frames(team: int) -> SpriteFrames:
	var team_name := _team_name(team)
	if not has_assets(team):
		if not _missing_warning_printed:
			push_warning("CommanderSpriteLibrary: one or more commander animation strips are missing for %s." % team_name)
			_missing_warning_printed = true
		return null

	if _frames_cache.has(team_name):
		return _frames_cache[team_name] as SpriteFrames

	var result := SpriteFrames.new()
	if result.has_animation("default"):
		result.remove_animation("default")

	for animation_name in ANIMATION_SPECS.keys():
		var spec: Dictionary = ANIMATION_SPECS[animation_name]
		var texture := _load_strip(_texture_path(team_name, animation_name), int(spec["frames"]))
		if not is_instance_valid(texture):
			return null

		var animation := StringName(animation_name)
		result.add_animation(animation)
		result.set_animation_speed(animation, float(spec["fps"]))
		result.set_animation_loop(animation, bool(spec["loop"]))
		for frame_index in range(int(spec["frames"])):
			var atlas_frame := AtlasTexture.new()
			atlas_frame.atlas = texture
			atlas_frame.region = Rect2(
				float(frame_index * CELL_SIZE.x),
				0.0,
				float(CELL_SIZE.x),
				float(CELL_SIZE.y)
			)
			result.add_frame(animation, atlas_frame)

	_frames_cache[team_name] = result
	return result


static func get_ability_animation(ability_id: String) -> StringName:
	return ABILITY_ANIMATIONS.get(ability_id, &"")


static func get_animation_duration(frames: SpriteFrames, animation_name: StringName) -> float:
	if not is_instance_valid(frames) or not frames.has_animation(animation_name):
		return 0.0
	var frame_count := maxi(1, frames.get_frame_count(animation_name))
	var speed := maxf(1.0, frames.get_animation_speed(animation_name))
	return float(frame_count) / speed


static func get_animation_names() -> Array[StringName]:
	var result: Array[StringName] = []
	for animation_name in ANIMATION_SPECS.keys():
		result.append(StringName(animation_name))
	return result


static func _team_name(team: int) -> String:
	return "red" if team == 1 else "blue"


static func _texture_path(team_name: String, animation_name: String) -> String:
	return ROOT + "%s_commander_%s.png" % [team_name, animation_name]


static func _load_strip(path: String, expected_frames: int) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D
	var texture := load(path) as Texture2D
	if not is_instance_valid(texture):
		push_error("CommanderSpriteLibrary: unable to load %s" % path)
		return null
	var expected_width := expected_frames * CELL_SIZE.x
	if texture.get_width() != expected_width or texture.get_height() != CELL_SIZE.y:
		push_error(
			"CommanderSpriteLibrary: invalid strip size for %s (expected %dx%d, got %dx%d)." % [
				path,
				expected_width,
				CELL_SIZE.y,
				texture.get_width(),
				texture.get_height(),
			]
		)
		return null
	_texture_cache[path] = texture
	return texture
