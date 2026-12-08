extends SceneTree

const PerformanceReportScript = preload("res://scripts/performance_report.gd")


func _initialize() -> void:
	var report := PerformanceReportScript.build_report({
		"build": "Project Ember test build",
		"timestamp": "2026-11-24 12:00:00",
		"godot_version": "4.3.stable",
		"platform": "Android",
		"os_version": "Android test",
		"viewport": Vector2i(2400, 1080),
		"fps_current": 58.0,
		"fps_average": 55.5,
		"fps_min": 42.0,
		"fps_max": 60.0,
		"sample_count": 40,
		"frame_ms_current": 16.67,
		"frame_ms_min": 12.5,
		"frame_ms_max": 33.3,
		"frame_sample_count": 300,
		"time_process_current_ms": 8.0,
		"time_process_average_ms": 9.2,
		"time_process_max_ms": 14.0,
		"live_world_turn_ms": 21.5,
		"live_world_turn_max_5s_ms": 37.2,
		"live_world_fill_texture_width": 177,
		"live_world_fill_texture_height": 177,
		"live_world_fill_cell_count": 20947,
		"live_world_fill_draw_calls": 1,
		"live_world_border_vertices": 720,
		"live_world_border_groups": 2,
		"live_world_border_antialiased_groups": 2,
		"live_world_border_circle_markers": 0,
		"live_world_visible_cache_cells": 1089,
		"draw_calls": 12,
		"render_objects": 100,
		"primitives": 5000,
		"node_count": 250,
		"ram_static_bytes": 104857600,
		"video_memory_bytes": 52428800,
		"map_available": true,
		"map_summary": "Map: explored 900 | terrain 120 | instances 24 | LOD 6x | zoom 0.15",
		"terrain_cache_source_cells": 120,
		"terrain_cache_rendered_tiles": 24,
		"terrain_cache_covers_view": true,
		"terrain_cached_lod_windows": 2,
		"terrain_visible_ground_layers": 1,
		"terrain_visible_feature_layers": 1,
		"terrain_visible_tilemap_layers": 2,
		"terrain_active_lod_step": 1,
		"terrain_requested_lod_step": 1,
		"live_world_map_available": true,
		"live_world_full_draw_ms": 13.2,
		"live_world_cache_rebuild_ms": 0.0,
		"live_world_polygon_count": 0,
		"live_world_cell_count": 20947,
		"live_world_visible_cells": 397,
		"live_world_fast_draw_count": 20,
		"live_world_fast_cells": 0,
		"live_world_camera_updates": 22,
		"live_world_cache_rebuilds": 1,
		"live_world_last_draw_ms": 1.8,
	})

	var required_fragments := [
		"PROJECT EMBER — PERFORMANCE REPORT",
		"FPS current / avg / min / max (5s): 58.0 / 55.5 / 42.0 / 60.0",
		"Frame ms current / min / max (5s): 16.67 / 12.50 / 33.30",
		"Live World full _draw ms: 13.200 | cache rebuild ms: 0.000",
		"Live World turn processing ms last / max (5s): 21.50 / 37.20",
		"Live World fill texture: 177 x 177 | cells: 20947 | fill draw calls: 1",
		"Live World borders: vertices 720 | batches 2 | antialiased 2 | circle markers 0",
		"Live World terrain cache: 120 source cells -> 24 ground tiles | covers current view true | cached LOD windows 2",
		"Live World terrain layers: visible ground 1 | visible features 1 | total visible 2 | active/requested LOD 1x/1x",
		"Live World polygons emitted: 0 | visible map cells: 397 | full-world overlay cache cells: 1089",
		"Live World fast draw calls: 20 | fast polygons: 0 | camera frame applies: 22",
		"Engine TIME_PROCESS frame monitor ms current / avg / max: 8.00 / 9.20 / 14.00",
		"draw calls 12",
		"RAM static: 100.0 MB",
		"video memory: 50.0 MB",
		"LOD 6x",
	]

	for fragment in required_fragments:
		if not report.contains(fragment):
			push_error("Performance report is missing: %s" % fragment)
			quit(1)
			return

	if report.contains("@gmail.com") or report.contains("token="):
		push_error("Performance report must not contain account secrets or personal email.")
		quit(1)
		return

	print("All performance report smoke tests passed.")
	quit()
