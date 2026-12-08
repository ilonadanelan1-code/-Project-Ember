extends RefCounted
class_name PerformanceReport


static func build_report(snapshot: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append("PROJECT EMBER — PERFORMANCE REPORT")
	lines.append("Build: %s" % str(snapshot.get("build", "unknown")))
	lines.append("Captured: %s" % str(snapshot.get("timestamp", "unknown")))
	lines.append("Engine: Godot %s" % str(snapshot.get("godot_version", "unknown")))
	lines.append("Platform: %s | OS: %s" % [
		str(snapshot.get("platform", "unknown")),
		str(snapshot.get("os_version", "unknown")),
	])

	var viewport: Vector2i = snapshot.get("viewport", Vector2i.ZERO)
	lines.append("Viewport: %d x %d" % [viewport.x, viewport.y])
	lines.append("FPS current / avg / min / max (5s): %.1f / %.1f / %.1f / %.1f" % [
		float(snapshot.get("fps_current", 0.0)),
		float(snapshot.get("fps_average", 0.0)),
		float(snapshot.get("fps_min", 0.0)),
		float(snapshot.get("fps_max", 0.0)),
	])
	lines.append("Samples in 5s window: %d" % int(snapshot.get("sample_count", 0)))
	lines.append("Frame ms current / min / max (5s): %.2f / %.2f / %.2f" % [
		float(snapshot.get("frame_ms_current", 0.0)),
		float(snapshot.get("frame_ms_min", 0.0)),
		float(snapshot.get("frame_ms_max", 0.0)),
	])
	lines.append("Frame samples in 5s window: %d" % int(snapshot.get("frame_sample_count", 0)))
	lines.append("Engine TIME_PROCESS frame monitor ms current / avg / max: %.2f / %.2f / %.2f" % [
		float(snapshot.get("time_process_current_ms", 0.0)),
		float(snapshot.get("time_process_average_ms", 0.0)),
		float(snapshot.get("time_process_max_ms", 0.0)),
	])
	lines.append("Live World turn processing ms last / max (5s): %.2f / %.2f" % [
		float(snapshot.get("live_world_turn_ms", 0.0)),
		float(snapshot.get("live_world_turn_max_5s_ms", 0.0)),
	])
	lines.append("Rendering: draw calls %d | objects %d | primitives %d" % [
		int(snapshot.get("draw_calls", 0)),
		int(snapshot.get("render_objects", 0)),
		int(snapshot.get("primitives", 0)),
	])
	lines.append("Scene nodes: %d" % int(snapshot.get("node_count", 0)))
	lines.append("Engine RAM Static current/start/peak: %s / %s / %s" % [
		format_bytes(int(snapshot.get("ram_static_bytes", 0))),
		format_bytes(int(snapshot.get("ram_static_start_bytes", 0))),
		format_bytes(int(snapshot.get("ram_static_peak_bytes", 0))),
	])
	lines.append("GPU video memory current/start/peak: %s / %s / %s" % [
		format_bytes(int(snapshot.get("video_memory_bytes", 0))),
		format_bytes(int(snapshot.get("video_memory_start_bytes", 0))),
		format_bytes(int(snapshot.get("video_memory_peak_bytes", 0))),
	])
	# Keep compact labels used by earlier QA/report consumers.
	lines.append("RAM static: %s" % format_bytes(int(snapshot.get("ram_static_bytes", 0))))
	lines.append("video memory: %s" % format_bytes(int(snapshot.get("video_memory_bytes", 0))))
	lines.append("GPU textures current/start/peak: %s / %s / %s | buffers: %s / %s / %s" % [
		format_bytes(int(snapshot.get("texture_memory_bytes", 0))),
		format_bytes(int(snapshot.get("texture_memory_start_bytes", 0))),
		format_bytes(int(snapshot.get("texture_memory_peak_bytes", 0))),
		format_bytes(int(snapshot.get("buffer_memory_bytes", 0))),
		format_bytes(int(snapshot.get("buffer_memory_start_bytes", 0))),
		format_bytes(int(snapshot.get("buffer_memory_peak_bytes", 0))),
	])
	lines.append("Objects current/start/peak: %d / %d / %d | resources: %d / %d / %d" % [
		int(snapshot.get("object_count", 0)),
		int(snapshot.get("object_count_start", 0)),
		int(snapshot.get("object_count_peak", 0)),
		int(snapshot.get("resource_count", 0)),
		int(snapshot.get("resource_count_start", 0)),
		int(snapshot.get("resource_count_peak", 0)),
	])
	lines.append("Nodes current/start/peak: %d / %d / %d | orphan nodes current/start/peak: %d / %d / %d" % [
		int(snapshot.get("node_count", 0)),
		int(snapshot.get("node_count_start", 0)),
		int(snapshot.get("node_count_peak", 0)),
		int(snapshot.get("orphan_node_count", 0)),
		int(snapshot.get("orphan_node_count_start", 0)),
		int(snapshot.get("orphan_node_count_peak", 0)),
	])
	lines.append("Memory monitoring session elapsed: %.1f seconds" % float(snapshot.get("memory_session_elapsed_seconds", 0.0)))
	lines.append("Memory checkpoints (1 / 5 / 10 minutes):")
	var memory_checkpoints: Array = snapshot.get("memory_checkpoints", [])
	if memory_checkpoints.is_empty():
		lines.append("  No checkpoints captured yet")
	else:
		for checkpoint_value in memory_checkpoints:
			if not checkpoint_value is Dictionary:
				continue
			var checkpoint: Dictionary = checkpoint_value
			var target_minutes := int(checkpoint.get("target_minutes", 0))
			var elapsed_seconds := float(checkpoint.get("elapsed_seconds", 0.0))
			if not bool(checkpoint.get("captured", false)):
				lines.append("  %d min: missed (first memory poll at %.1f min)" % [target_minutes, elapsed_seconds / 60.0])
				continue
			lines.append("  %d min (sampled at %.1f s): RAM %s | GPU %s | textures %s | buffers %s | objects %d | resources %d | nodes %d | orphan nodes %d" % [
				target_minutes, elapsed_seconds,
				format_bytes(int(checkpoint.get("ram_static_bytes", 0))),
				format_bytes(int(checkpoint.get("video_memory_bytes", 0))),
				format_bytes(int(checkpoint.get("texture_memory_bytes", 0))),
				format_bytes(int(checkpoint.get("buffer_memory_bytes", 0))),
				int(checkpoint.get("object_count", 0)),
				int(checkpoint.get("resource_count", 0)),
				int(checkpoint.get("node_count", 0)),
				int(checkpoint.get("orphan_node_count", 0)),
			])

	if bool(snapshot.get("map_available", false)):
		lines.append(str(snapshot.get("map_summary", "Map: available")))
		lines.append("Live World terrain startup: first preview %.0f ms (LOD %dx) | requested LOD ready %.0f ms | last window bake %.1f ms | rebuilding %s" % [
			float(snapshot.get("terrain_initial_preview_ms", 0.0)),
			int(snapshot.get("terrain_initial_preview_lod_step", 0)),
			float(snapshot.get("terrain_initial_requested_lod_ms", 0.0)),
			float(snapshot.get("terrain_last_rebuild_ms", 0.0)),
			str(bool(snapshot.get("terrain_rebuild_running", false))).to_lower(),
		])
		lines.append("Live World terrain cache: %d source cells -> %d ground tiles | covers current view %s | cached LOD windows %d" % [
			int(snapshot.get("terrain_cache_source_cells", 0)),
			int(snapshot.get("terrain_cache_rendered_tiles", 0)),
			str(bool(snapshot.get("terrain_cache_covers_view", false))).to_lower(),
			int(snapshot.get("terrain_cached_lod_windows", 0)),
		])
		lines.append("Live World terrain layers: visible ground %d | visible features %d | total visible %d | active/requested LOD %dx/%dx" % [
			int(snapshot.get("terrain_visible_ground_layers", 0)),
			int(snapshot.get("terrain_visible_feature_layers", 0)),
			int(snapshot.get("terrain_visible_tilemap_layers", 0)),
			int(snapshot.get("terrain_active_lod_step", 0)),
			int(snapshot.get("terrain_requested_lod_step", 0)),
		])
	else:
		lines.append("Map: no active strategic map renderer")

	if bool(snapshot.get("live_world_map_available", false)):
		lines.append("Live World state bootstrap: %.0f ms" % float(snapshot.get("live_world_world_state_bootstrap_ms", 0.0)))
		lines.append("Live World full _draw ms: %.3f | cache rebuild ms: %.3f" % [
			float(snapshot.get("live_world_full_draw_ms", 0.0)),
			float(snapshot.get("live_world_cache_rebuild_ms", 0.0)),
		])
		lines.append("Live World fill texture: %d x %d | cells: %d | fill draw calls: %d" % [
			int(snapshot.get("live_world_fill_texture_width", 0)),
			int(snapshot.get("live_world_fill_texture_height", 0)),
			int(snapshot.get("live_world_fill_cell_count", 0)),
			int(snapshot.get("live_world_fill_draw_calls", 0)),
		])
		lines.append("Live World polygons emitted: %d | visible map cells: %d | full-world overlay cache cells: %d" % [
			int(snapshot.get("live_world_polygon_count", 0)),
			int(snapshot.get("live_world_visible_cells", 0)),
			int(snapshot.get("live_world_visible_cache_cells", 0)),
		])
		lines.append("Live World fast draw calls: %d | fast polygons: %d | camera frame applies: %d" % [
			int(snapshot.get("live_world_fast_draw_count", 0)),
			int(snapshot.get("live_world_fast_cells", 0)),
			int(snapshot.get("live_world_camera_updates", 0)),
		])
		lines.append("Live World static cache rebuilds: %d | last dynamic draw ms: %.3f" % [
			int(snapshot.get("live_world_cache_rebuilds", 0)),
			float(snapshot.get("live_world_last_draw_ms", 0.0)),
		])
		lines.append("Live World borders: vertices %d | batches %d | antialiased %d | circle markers %d" % [
			int(snapshot.get("live_world_border_vertices", 0)),
			int(snapshot.get("live_world_border_groups", 0)),
			int(snapshot.get("live_world_border_antialiased_groups", 0)),
			int(snapshot.get("live_world_border_circle_markers", 0)),
		])
		lines.append("Live World dynamic state redraw revision: %d" % int(snapshot.get("live_world_dynamic_state_revision", 0)))
		lines.append("Live World detail draw-cache records: %d | visible: %d | rebuilding: %s" % [
			int(snapshot.get("detail_cache_records", 0)),
			int(snapshot.get("live_world_visible_detail_records", 0)),
			str(bool(snapshot.get("live_world_detail_cache_building", false))),
		])
		lines.append("Live World detail markers: improvements %d | neutral %d | cities %d | outposts %d | armies %d" % [
			int(snapshot.get("live_world_improvement_markers", 0)),
			int(snapshot.get("live_world_neutral_markers", 0)),
			int(snapshot.get("live_world_city_markers", 0)),
			int(snapshot.get("live_world_outpost_markers", 0)),
			int(snapshot.get("live_world_army_markers", 0)),
		])
		lines.append("Live World moving army visuals: active transitions %d" % int(snapshot.get("live_world_army_motion_active", 0)))
		var top5: Array = snapshot.get("performance_top5", [])
		lines.append("ТОП-5 УЗКИХ МЕСТ (пик / среднее / последнее, мс):")
		if top5.is_empty():
			lines.append("  Замеры ещё не накоплены.")
		else:
			for index in range(mini(5, top5.size())):
				var entry: Dictionary = top5[index]
				lines.append("  %d. %s — %.3f / %.3f / %.3f ms (%d samples)" % [
					index + 1,
					str(entry.get("name", "unknown")),
					float(entry.get("peak_ms", 0.0)),
					float(entry.get("average_ms", 0.0)),
					float(entry.get("last_ms", 0.0)),
					int(entry.get("samples", 0)),
				])

	lines.append("Note: frame delta is wall-clock time between process callbacks. Engine TIME_PROCESS is the engine per-frame time monitor and may lag by up to 1 second; it is not CPU utilization. Turn time is measured around the complete Live World turn update.")
	lines.append("Memory note: MEMORY_STATIC and OBJECT_ORPHAN_NODE_COUNT are not available in Release builds and can show 0/n/a. Use Android dumpsys meminfo for process PSS/RSS; RenderingServer video/texture/buffer values are engine-side estimates.")
	return "\n".join(lines) + "\n"


static func format_bytes(byte_count: int) -> String:
	if byte_count <= 0:
		return "n/a"
	return "%.1f MB" % (float(byte_count) / 1048576.0)
