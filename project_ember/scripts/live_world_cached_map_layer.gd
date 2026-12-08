extends Node2D
class_name LiveWorldCachedMapLayer

## Retained CanvasItem layers for Live World. Political fill is a single low-resolution
## axial ownership texture expanded into hexes by one Sprite2D shader quad. Other map
## details are stored as batched line groups and rebuilt only when their source/coverage changes.

const FILL_SHADER_CODE := """
shader_type canvas_item;
render_mode blend_mix;

uniform vec2 world_half_extent = vec2(1.0, 1.0);
uniform float world_radius = 1.0;
uniform float hex_size = 30.0;
uniform sampler2D pattern_texture : filter_nearest, repeat_disable;
uniform bool pattern_enabled = false;

float pattern_line(float value, float frequency, float width) {
    return 1.0 - step(width, abs(fract(value * frequency + 0.5) - 0.5));
}

void fragment() {
    vec2 world_position = (UV - vec2(0.5)) * world_half_extent * 2.0;
    float axial_r = (2.0 / 3.0) * world_position.y / hex_size;
    float axial_q = world_position.x / (1.73205080757 * hex_size) - axial_r * 0.5;

    vec3 cube = vec3(axial_q, -axial_q - axial_r, axial_r);
    vec3 rounded = floor(cube + vec3(0.5));
    vec3 rounding_error = abs(rounded - cube);
    if (rounding_error.x > rounding_error.y && rounding_error.x > rounding_error.z) {
        rounded.x = -rounded.y - rounded.z;
    } else if (rounding_error.y > rounding_error.z) {
        rounded.y = -rounded.x - rounded.z;
    } else {
        rounded.z = -rounded.x - rounded.y;
    }

    vec2 axial_cell = vec2(rounded.x, rounded.z);
    if (abs(axial_cell.x) > world_radius || abs(axial_cell.y) > world_radius || abs(axial_cell.x + axial_cell.y) > world_radius) {
        COLOR = vec4(0.0);
    } else {
        float texture_size = world_radius * 2.0 + 1.0;
        vec2 texture_uv = (axial_cell + vec2(world_radius + 0.5)) / texture_size;
        vec4 base_color = texture(TEXTURE, texture_uv);
        if (pattern_enabled && base_color.a > 0.0) {
            float pattern_id = floor(texture(pattern_texture, texture_uv).r * 255.0 + 0.5);
            vec2 axial_center = vec2(
                (axial_cell.x + axial_cell.y * 0.5) * 1.73205080757 * hex_size,
                axial_cell.y * 1.5 * hex_size
            );
            vec2 local = (world_position - axial_center) / hex_size;
            float mask = 0.0;
            if (pattern_id < 1.5) {
                mask = pattern_line(local.y, 1.65, 0.075);
            } else if (pattern_id < 2.5) {
                mask = pattern_line(local.x, 1.65, 0.075);
            } else if (pattern_id < 3.5) {
                mask = pattern_line(local.x + local.y, 1.15, 0.075);
            } else if (pattern_id < 4.5) {
                mask = pattern_line(local.x - local.y, 1.15, 0.075);
            } else if (pattern_id < 5.5) {
                mask = max(
                    pattern_line(local.x + local.y, 1.15, 0.075),
                    pattern_line(local.x - local.y, 1.15, 0.075)
                );
            } else if (pattern_id < 6.5) {
                mask = 1.0 - step(0.19, length(fract((local + vec2(1.0)) * 1.35) - vec2(0.5)));
            } else if (pattern_id < 7.5) {
                mask = pattern_line(local.y, 1.65, 0.075) * step(0.20, fract((local.x + 1.0) * 1.4));
            } else if (pattern_id < 8.5) {
                mask = pattern_line(local.x, 1.65, 0.075) * step(0.20, fract((local.y + 1.0) * 1.4));
            } else if (pattern_id < 9.5) {
                mask = max(
                    pattern_line(local.y, 1.65, 0.075),
                    pattern_line(local.x, 1.65, 0.075)
                );
            } else if (pattern_id < 10.5) {
                float diamond = abs(abs(fract((local.x + local.y + 2.0) * 0.80) - 0.5) - 0.24);
                mask = 1.0 - step(0.055, diamond);
            } else {
                float chevron = abs(fract((local.y - abs(local.x) * 0.55 + 1.0) * 1.25) - 0.5);
                mask = 1.0 - step(0.055, chevron);
            }
            float luminance = dot(base_color.rgb, vec3(0.2126, 0.7152, 0.0722));
            vec3 ink = luminance > 0.48 ? vec3(0.055, 0.065, 0.075) : vec3(0.90, 0.87, 0.78);
            base_color.rgb = mix(base_color.rgb, ink, mask * 0.20);
        }
        COLOR = base_color;
    }
}
"""

var _fill_sprite: Sprite2D
var _fill_material: ShaderMaterial
var _pattern_texture: ImageTexture
var _fill_cell_count: int = 0
var _fill_texture_size: Vector2i = Vector2i.ZERO
var _line_groups: Array[Dictionary] = []
var _circle_markers: Array[Dictionary] = []
var _line_vertex_count: int = 0
var _geometry_revision: int = 0
var _camera_zoom: float = 1.0
var _drawn_zoom: float = 1.0
var _pattern_requested_enabled: bool = false
var _pattern_active: bool = false


func _record_performance_sample(scope_name: String, started_usec: int) -> void:
    var parent := get_parent()
    if is_instance_valid(parent) and parent.has_method("get_performance_cost_tracker"):
        var tracker_value: Variant = parent.call("get_performance_cost_tracker")
        if is_instance_valid(tracker_value) and tracker_value.has_method("record_usec"):
            tracker_value.call("record_usec", scope_name, Time.get_ticks_usec() - started_usec)


func _apply_pattern_visibility() -> void:
    var should_be_active := _pattern_requested_enabled and is_instance_valid(_pattern_texture) and _camera_zoom >= 0.42
    if should_be_active == _pattern_active:
        return
    _pattern_active = should_be_active
    if is_instance_valid(_fill_material):
        _fill_material.set_shader_parameter("pattern_enabled", _pattern_active)
    queue_redraw()


func _ensure_fill_sprite() -> void:
    if is_instance_valid(_fill_sprite):
        return
    _fill_sprite = Sprite2D.new()
    _fill_sprite.name = "PoliticalOwnershipTexture"
    _fill_sprite.centered = true
    _fill_sprite.position = Vector2.ZERO
    _fill_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    var shader := Shader.new()
    shader.code = FILL_SHADER_CODE
    _fill_material = ShaderMaterial.new()
    _fill_material.shader = shader
    _fill_sprite.material = _fill_material
    add_child(_fill_sprite)


func set_fill_texture(
        image: Image,
        world_radius_value: int,
        hex_size_value: float,
        world_half_extent: Vector2,
        painted_cell_count: int
) -> void:
    if image == null or image.is_empty() or image.get_width() != image.get_height():
        clear_fill_texture()
        return
    _ensure_fill_sprite()
    var texture := _fill_sprite.texture as ImageTexture
    if is_instance_valid(texture) and texture.get_width() == image.get_width() and texture.get_height() == image.get_height():
        # Ownership is refreshed after a completed world turn. Keep the same
        # GPU texture/RID when the world dimensions are unchanged instead of
        # allocating a replacement ImageTexture on every ownership rebuild.
        var texture_update_started_usec := Time.get_ticks_usec()
        texture.update(image)
        _record_performance_sample("ownership_image_texture_update", texture_update_started_usec)
    else:
        texture = ImageTexture.create_from_image(image)
        _fill_sprite.texture = texture
    _fill_sprite.scale = Vector2(
        (world_half_extent.x * 2.0) / float(image.get_width()),
        (world_half_extent.y * 2.0) / float(image.get_height())
    )
    _fill_material.set_shader_parameter("world_half_extent", world_half_extent)
    _fill_material.set_shader_parameter("world_radius", float(world_radius_value))
    _fill_material.set_shader_parameter("hex_size", maxf(0.001, hex_size_value))
    _fill_cell_count = maxi(0, painted_cell_count)
    _fill_texture_size = Vector2i(image.get_width(), image.get_height())
    _geometry_revision += 1
    queue_redraw()


func set_pattern_texture(image: Image, enabled: bool) -> void:
    if not is_instance_valid(_fill_material):
        return
    _pattern_requested_enabled = enabled and image != null and not image.is_empty() and image.get_width() == image.get_height()
    if not _pattern_requested_enabled:
        _apply_pattern_visibility()
        return
    if is_instance_valid(_pattern_texture) and _pattern_texture.get_width() == image.get_width() and _pattern_texture.get_height() == image.get_height():
        var texture_update_started_usec := Time.get_ticks_usec()
        _pattern_texture.update(image)
        _record_performance_sample("ownership_pattern_texture_update", texture_update_started_usec)
    else:
        _pattern_texture = ImageTexture.create_from_image(image)
    _fill_material.set_shader_parameter("pattern_texture", _pattern_texture)
    _apply_pattern_visibility()


func clear_fill_texture() -> void:
    if is_instance_valid(_fill_sprite):
        _fill_sprite.texture = null
    _pattern_requested_enabled = false
    _pattern_active = false
    if is_instance_valid(_fill_material):
        _fill_material.set_shader_parameter("pattern_enabled", false)
    _fill_cell_count = 0
    _fill_texture_size = Vector2i.ZERO
    _geometry_revision += 1
    queue_redraw()


func set_line_geometry(groups: Array[Dictionary], circle_markers: Array[Dictionary] = []) -> void:
    _line_groups.clear()
    _circle_markers.clear()
    for marker_value in circle_markers:
        if marker_value is Dictionary:
            _circle_markers.append(marker_value.duplicate(true))
    _line_vertex_count = 0
    for group_value in groups:
        if not group_value is Dictionary:
            continue
        var group: Dictionary = group_value
        var points_value: Variant = group.get("points", PackedVector2Array())
        if not points_value is PackedVector2Array or points_value.size() < 2:
            continue
        var stored: Dictionary = {
            "points": points_value,
            "width": maxf(0.1, float(group.get("width", 1.0))),
            "min_screen_width": maxf(0.1, float(group.get("min_screen_width", group.get("width", 1.0)))),
            "zoom_width_factor": maxf(0.0, float(group.get("zoom_width_factor", 0.0))),
            "antialiased": bool(group.get("antialiased", false)),
        }
        var colors_value: Variant = group.get("colors", PackedColorArray())
        if colors_value is PackedColorArray:
            if colors_value.size() == 1:
                stored["colors"] = colors_value
            elif points_value.size() % 2 == 0 and colors_value.size() == points_value.size():
                var segment_colors := PackedColorArray()
                for color_index in range(0, colors_value.size(), 2):
                    segment_colors.append(colors_value[color_index])
                stored["colors"] = segment_colors
            elif points_value.size() % 2 == 0 and colors_value.size() == points_value.size() / 2:
                stored["colors"] = colors_value
            else:
                stored["color"] = group.get("color", Color.WHITE)
        else:
            stored["color"] = group.get("color", Color.WHITE)
        _line_groups.append(stored)
        _line_vertex_count += points_value.size()
    _geometry_revision += 1
    queue_redraw()


func set_camera_zoom(value: float) -> void:
    var next_zoom := maxf(0.001, value)
    if absf(next_zoom - _camera_zoom) < 0.0005:
        return
    _camera_zoom = next_zoom
    _apply_pattern_visibility()
    # Re-tessellating every line each pinch tick froze the phone. Line widths
    # only need refreshing after the zoom changed noticeably (>=18%).
    if _line_groups.is_empty() and _circle_markers.is_empty():
        return
    if absf(_camera_zoom / maxf(_drawn_zoom, 0.0001) - 1.0) >= 0.18:
        queue_redraw()


func clear_geometry() -> void:
    clear_fill_texture()
    _line_groups.clear()
    _circle_markers.clear()
    _line_vertex_count = 0
    _geometry_revision += 1
    queue_redraw()


func get_polygon_count() -> int:
    # The fill no longer emits per-cell polygons. Kept for older diagnostics.
    return 0


func get_fill_cell_count() -> int:
    return _fill_cell_count


func get_fill_texture_size() -> Vector2i:
    return _fill_texture_size


func get_fill_draw_call_count() -> int:
    return 1 if is_instance_valid(_fill_sprite) and is_instance_valid(_fill_sprite.texture) else 0


func get_line_vertex_count() -> int:
    return _line_vertex_count


func get_line_group_count() -> int:
    return _line_groups.size()


func get_antialiased_line_group_count() -> int:
    var count := 0
    for group in _line_groups:
        if bool(group.get("antialiased", false)):
            count += 1
    return count


func get_geometry_revision() -> int:
    return _geometry_revision


func get_circle_marker_count() -> int:
    return _circle_markers.size()


func _draw() -> void:
    _drawn_zoom = _camera_zoom
    for group in _line_groups:
        var points: PackedVector2Array = group.get("points", PackedVector2Array())
        var min_screen_width := float(group.get("min_screen_width", group.get("width", 1.0)))
        var zoom_width_factor := float(group.get("zoom_width_factor", 0.0))
        var screen_width := maxf(min_screen_width, zoom_width_factor * _camera_zoom)
        var width := screen_width / _camera_zoom
        var antialiased := bool(group.get("antialiased", false))
        if group.has("colors"):
            var colors: PackedColorArray = group["colors"]
            draw_multiline_colors(points, colors, width, antialiased)
        else:
            draw_multiline(points, group.get("color", Color.WHITE), width, antialiased)
    for marker in _circle_markers:
        var center: Vector2 = marker.get("center", Vector2.ZERO)
        var fill_color: Color = marker.get("fill_color", Color.WHITE)
        var ring_color: Color = marker.get("ring_color", Color.WHITE)
        var fill_radius := maxf(
            float(marker.get("fill_min_screen_radius", 0.0)),
            float(marker.get("fill_zoom_radius_factor", 0.0)) * _camera_zoom
        ) / _camera_zoom
        draw_circle(center, fill_radius, fill_color)
        var ring_radius := maxf(
            float(marker.get("ring_min_screen_radius", 0.0)),
            float(marker.get("ring_zoom_radius_factor", 0.0)) * _camera_zoom
        ) / _camera_zoom
        var ring_width := maxf(
            float(marker.get("ring_min_screen_width", 0.1)),
            float(marker.get("ring_zoom_width_factor", 0.0)) * _camera_zoom
        ) / _camera_zoom
        draw_arc(center, ring_radius, 0.0, TAU, 16, ring_color, ring_width, false)
