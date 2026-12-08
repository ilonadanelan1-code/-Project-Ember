extends SceneTree

const VisualCatalogScript = preload("res://scripts/live_world_map_visual_catalog.gd")
const CachedMapLayerScript = preload("res://scripts/live_world_cached_map_layer.gd")
const SafeAreaContainerScript = preload("res://scripts/safe_area_container.gd")

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_realm_pattern_identity()
	_test_realm_plaque_motifs()
	_test_zoom_lod_thresholds()
	_test_capital_identity()
	_test_city_label_priority()
	_test_landscape_panels()
	await _test_safe_area()
	_test_batched_fill_draw_calls()
	print("MOBILE READABILITY SMOKE TEST: %d checks passed / %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS · %s" % label)
	else:
		_failed += 1
		push_error("FAIL · %s" % label)


func _test_realm_pattern_identity() -> void:
	var pattern_ids: Dictionary = {}
	for owner_index in range(11):
		pattern_ids[VisualCatalogScript.get_realm_pattern_id(owner_index)] = true
	_check(pattern_ids.size() == 11 and pattern_ids.has(1) and pattern_ids.has(11), "11 гербовых узоров имеют разные идентификаторы")
	var turquoise_pattern := VisualCatalogScript.get_realm_pattern_id(2)
	var pink_pattern := VisualCatalogScript.get_realm_pattern_id(5)
	_check(turquoise_pattern != pink_pattern, "бирюзовая и розовая державы имеют разные узоры")


func _test_realm_plaque_motifs() -> void:
	var rect := Rect2(Vector2(0.0, 0.0), Vector2(14.0, 14.0))
	var signatures: Dictionary = {}
	var every_segment_visible := true
	for pattern_id in range(1, VisualCatalogScript.REALM_PATTERN_COUNT + 1):
		var segments := VisualCatalogScript.get_realm_plaque_motif_segments(pattern_id, rect)
		var valid := segments.size() >= 2 and segments.size() % 2 == 0
		for index in range(0, segments.size(), 2):
			if segments[index].distance_to(segments[index + 1]) <= 0.1:
				valid = false
		every_segment_visible = every_segment_visible and valid
		signatures[str(segments)] = true
	_check(every_segment_visible, "все 11 гербовых значков содержат видимые линии")
	_check(signatures.size() == VisualCatalogScript.REALM_PATTERN_COUNT, "все 11 гербовых значков геометрически различаются")
	var pink_segments := VisualCatalogScript.get_realm_plaque_motif_segments(
		VisualCatalogScript.get_realm_pattern_id(5),
		rect
	)
	_check(pink_segments.size() >= 16, "узор розовой державы отображает четыре раздельных точечных ромба")


func _test_zoom_lod_thresholds() -> void:
	_check(is_equal_approx(VisualCatalogScript.ZOOM_SHOW_CITY_DETAILS, 0.42), "подробные значки и флаги городов скрыты на дальнем масштабе")
	_check(is_equal_approx(VisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS, 0.42), "армейские флаги и буквы скрыты до порога среднего зума")
	_check(is_equal_approx(VisualCatalogScript.ZOOM_SHOW_OUTPOSTS, 0.42) and is_equal_approx(VisualCatalogScript.ZOOM_SHOW_EVENT_BADGES, 0.42), "малые заставы и значки событий скрыты на дальнем масштабе")
	_check(is_equal_approx(VisualCatalogScript.ZOOM_SHOW_PROVINCE_IMPROVEMENTS, 0.42) and is_equal_approx(VisualCatalogScript.ZOOM_SHOW_NEUTRAL_LOCATIONS, 0.42), "мелкие объекты провинций скрыты на дальнем масштабе")
	_check(VisualCatalogScript.MIN_LARGE_ARMY_UNITS == 4, "крупной считается армия от четырёх отрядов")


func _test_capital_identity() -> void:
	var reindexed_ai_cities: Array[Dictionary] = [
		{"id": 0, "cell": [4, 2], "is_capital": false},
		{"id": 1, "cell": [8, 2], "is_capital": true},
	]
	_check(
		not VisualCatalogScript.is_capital_city(reindexed_ai_cities[0], 0),
		"reindexed ordinary AI settlement does not become a capital"
	)
	_check(
		VisualCatalogScript.is_capital_city(reindexed_ai_cities[1], 1),
		"AI capital remains identified after its city index changes"
	)
	_check(
		VisualCatalogScript.is_capital_city({"id": 0, "cell": [4, 2]}, 0),
		"legacy AI records without a capital flag retain the first-city fallback until normalized"
	)
	var player_capital := Vector2i(12, -3)
	var reindexed_player_cities: Array[Dictionary] = [
		{"id": 0, "cell": [9, -3]},
		{"id": 1, "cell": [12, -3]},
	]
	_check(
		not VisualCatalogScript.is_capital_city(reindexed_player_cities[0], 0, true, player_capital),
		"ordinary player settlement is not mislabeled after the original capital is lost"
	)
	_check(
		VisualCatalogScript.is_capital_city(reindexed_player_cities[1], 1, true, player_capital),
		"player capital is identified by its saved world coordinate, not array order"
	)
	_check(
		VisualCatalogScript.is_capital_city({"id": 3, "cell": player_capital}, 3, true, player_capital),
		"player capital resolver accepts an already-typed Vector2i cell"
	)
	_check(
		not VisualCatalogScript.is_capital_city({"id": 0, "cell": [9, -3]}, 0, true, Vector2i(12, -3)),
		"missing player capital cell does not promote the first surviving settlement"
	)


func _test_city_label_priority() -> void:
	var same_rect := Rect2(Vector2(100.0, 100.0), Vector2(90.0, 22.0))
	var candidates: Array[Dictionary] = [
		{"key": "ordinary", "rect": same_rect, "development_level": 1, "source_order": 0},
		{"key": "player", "rect": same_rect, "is_player": true, "development_level": 3, "source_order": 1},
		{"key": "capital", "rect": same_rect, "is_capital": true, "development_level": 1, "source_order": 2},
	]
	var visible := VisualCatalogScript.resolve_city_label_visibility(candidates)
	_check(visible.has("capital") and visible.size() == 1, "столица имеет приоритет над городом игрока и обычным городом")
	candidates = [
		{"key": "high_level", "rect": same_rect, "development_level": 3, "source_order": 0},
		{"key": "player", "rect": same_rect, "is_player": true, "development_level": 1, "source_order": 1},
	]
	visible = VisualCatalogScript.resolve_city_label_visibility(candidates)
	_check(visible.has("player") and visible.size() == 1, "город игрока имеет приоритет над более развитым чужим городом")
	candidates = [
		{"key": "low_level", "rect": same_rect, "development_level": 1, "source_order": 0},
		{"key": "high_level", "rect": same_rect, "development_level": 3, "source_order": 1},
	]
	visible = VisualCatalogScript.resolve_city_label_visibility(candidates)
	_check(visible.has("high_level") and visible.size() == 1, "при равных остальных условиях приоритет у города более высокого уровня")
	candidates = [
		{"key": "first", "rect": same_rect, "development_level": 1, "source_order": 0},
		{"key": "separate", "rect": Rect2(Vector2(240.0, 100.0), Vector2(90.0, 22.0)), "development_level": 1, "source_order": 1},
	]
	visible = VisualCatalogScript.resolve_city_label_visibility(candidates)
	_check(visible.size() == 2, "непересекающиеся подписи остаются видимыми")


func _test_landscape_panels() -> void:
	var viewport_widths := [1280.0, 1560.0, 1600.0]
	for viewport_width in viewport_widths:
		var viewport_size := Vector2(viewport_width, 720.0)
		var safe_rect := Rect2(Vector2(24.0, 18.0), viewport_size - Vector2(48.0, 36.0))
		_check(not VisualCatalogScript.landscape_panels_overlap(viewport_size, safe_rect), "лента событий и легенда не пересекаются при %.1f:9" % (viewport_width / 720.0 * 9.0))
		var event_rect := Rect2(safe_rect.position + Vector2(safe_rect.size.x * 0.02, safe_rect.size.y * 0.145), Vector2(safe_rect.size.x * 0.28, safe_rect.size.y * 0.33))
		var navigation_position := safe_rect.position + Vector2(safe_rect.size.x * 0.72, safe_rect.size.y * 0.145)
		var normal_navigation := Rect2(navigation_position, Vector2(safe_rect.size.x * 0.26, safe_rect.size.y * 0.36))
		var normal_legend := VisualCatalogScript.get_live_world_layer_legend_rect(safe_rect, 6, normal_navigation, event_rect)
		_check(normal_legend.size.x > 0.0 and not normal_legend.intersects(event_rect) and not normal_legend.intersects(normal_navigation), "легенда не перекрывает HUD на пропорции %.1f:9" % (viewport_width / 720.0 * 9.0))
		var expanded_navigation := Rect2(navigation_position, Vector2(safe_rect.size.x * 0.26, safe_rect.size.y * 0.52))
		var expanded_legend := VisualCatalogScript.get_live_world_layer_legend_rect(safe_rect, 7, expanded_navigation, event_rect)
		_check(expanded_legend.size.x > 0.0 and not expanded_legend.intersects(event_rect) and not expanded_legend.intersects(expanded_navigation), "легенда не перекрывает раскрытый HUD на пропорции %.1f:9" % (viewport_width / 720.0 * 9.0))
	var safe_rect := Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))
	var expanded_navigation := Rect2(Vector2(920.0, 115.0), Vector2(330.0, 360.0))
	var event_feed := Rect2(Vector2(24.0, 115.0), Vector2(360.0, 230.0))
	var expanded_legend := VisualCatalogScript.get_live_world_layer_legend_rect(safe_rect, 7, expanded_navigation, event_feed)
	_check(expanded_legend.size.x > 0.0 and not expanded_legend.intersects(expanded_navigation), "легенда уходит из-под расширенной панели навигации")
	_check(not expanded_legend.intersects(event_feed), "перемещённая легенда не перекрывает ленту событий")
	var ordinary_navigation := Rect2(Vector2(920.0, 115.0), Vector2(330.0, 245.0))
	var ordinary_legend := VisualCatalogScript.get_live_world_layer_legend_rect(safe_rect, 6, ordinary_navigation, event_feed)
	_check(ordinary_legend.size.x > 0.0 and not ordinary_legend.intersects(ordinary_navigation), "легенда не перекрывает обычную панель навигации")
	var compact_safe_rect := Rect2(Vector2(8.0, 8.0), Vector2(624.0, 344.0))
	var compact_navigation := Rect2(Vector2(460.0, 58.0), Vector2(166.0, 206.0))
	var compact_event_feed := Rect2(Vector2(20.0, 58.0), Vector2(174.0, 110.0))
	var compact_legend := VisualCatalogScript.get_live_world_layer_legend_rect(compact_safe_rect, 7, compact_navigation, compact_event_feed)
	_check(compact_legend.size.x > 0.0 and not compact_legend.intersects(compact_navigation) and not compact_legend.intersects(compact_event_feed), "легенда помещается между панелями на компактном ландшафтном 16:9")


func _test_safe_area() -> void:
	var container := SafeAreaContainerScript.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(container)
	await process_frame
	var safe_rect: Rect2 = container.get_safe_viewport_rect()
	var viewport_rect := Rect2(Vector2.ZERO, root.get_viewport().get_visible_rect().size)
	_check(safe_rect.size.x > 0.0 and safe_rect.size.y > 0.0, "Safe Area возвращает непустую область")
	_check(viewport_rect.encloses(safe_rect), "Safe Area находится внутри viewport")
	_check(safe_rect.position.x >= 5.0 and safe_rect.position.y >= 5.0, "учтён отступ от скруглённых углов")
	container.queue_free()
	await process_frame


func _test_batched_fill_draw_calls() -> void:
	var layer: Node2D = CachedMapLayerScript.new()
	root.add_child(layer)
	var fill := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	fill.fill(Color(0.2, 0.4, 0.6, 0.3))
	var patterns := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	patterns.fill(Color(3.0 / 255.0, 0.0, 0.0, 1.0))
	layer.call("set_fill_texture", fill, 2, 30.0, Vector2(120.0, 120.0), 25)
	layer.call("set_pattern_texture", patterns, true)
	_check(int(layer.call("get_fill_draw_call_count")) == 1, "маска узоров использует существующий один Sprite2D/draw call")
	var sprite := layer.get_child(0) as Sprite2D
	_check(is_instance_valid(sprite) and sprite.material is ShaderMaterial, "заливка остаётся одним спрайтом с материалом")
	var material := sprite.material as ShaderMaterial
	_check(bool(material.get_shader_parameter("pattern_enabled")), "шейдер получил включённую маску узора")
	layer.queue_free()
	await process_frame
