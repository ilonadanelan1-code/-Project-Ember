extends Node2D

const UiThemeScript = preload("res://scripts/ui_theme.gd")
const SettingsPanelScript = preload("res://scripts/settings_panel.gd")
const PerfOverlayScript = preload("res://scripts/perf_overlay.gd")
const Palette = preload("res://scripts/art_palette.gd")
const BattlefieldBiomesScript = preload("res://scripts/battlefield_biomes.gd")
const SafeAreaContainerScript = preload("res://scripts/safe_area_container.gd")
const TouchGestureRouterScript = preload("res://scripts/touch_gesture_router.gd")
const ToastManagerScript = preload("res://scripts/toast_manager.gd")
const ConfirmDialogScript = preload("res://scripts/confirm_dialog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const MapGeometryCatalogScript = preload("res://scripts/map_geometry_catalog.gd")
const CityDevelopmentCatalogScript = preload("res://scripts/city_development_catalog.gd")
const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")
const HeroAbilityCatalogScript = preload("res://scripts/hero_ability_catalog.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const CampaignSetupCatalogScript = preload("res://scripts/campaign_setup_catalog.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const TerritoryCatalogScript = preload("res://scripts/territory_catalog.gd")
const HexTerrainTileMapRendererScript = preload("res://scripts/hex_terrain_tilemap_renderer.gd")
const LiveWorldCachedMapLayerScript = preload("res://scripts/live_world_cached_map_layer.gd")
const LiveWorldArmyMotionLayerScript = preload("res://scripts/live_world_army_motion_layer.gd")
const PerformanceCostTrackerScript = preload("res://scripts/performance_cost_tracker.gd")
const StrategicMapDetailsScript = preload("res://scripts/strategic_map_details.gd")
const GameIconCatalogScript = preload("res://scripts/game_icon_catalog.gd")
const LordCatalogScript = preload("res://scripts/lord_catalog.gd")
const ItemCatalogScript = preload("res://scripts/item_catalog.gd")
const SettlementCatalogScript = preload("res://scripts/settlement_catalog.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")
const ConquestCatalogScript = preload("res://scripts/conquest_catalog.gd")
const RandomEventCatalogScript = preload("res://scripts/world_random_event_catalog.gd")
const CitySiegeCatalogScript = preload("res://scripts/city_siege_catalog.gd")
const LiveWorldMapVisualCatalogScript = preload("res://scripts/live_world_map_visual_catalog.gd")

## Explored-world strategic map: fog of war, viewport streaming and AI kingdom markers.

const MAP_RADIUS := WorldGeneratorScript.WORLD_RADIUS
const HEX_SIZE := MapGeometryCatalogScript.HEX_SIZE
const MAP_ZOOM_MIN := 0.075
const MAP_ZOOM_MAX := 1.25
const LIVE_WORLD_ZOOM_MIN := 0.035
const LIVE_WORLD_ZOOM_MAX := 0.56
# While the camera is moving, keep the map legible but defer expensive cartographic overlays.
const MAP_MOTION_DETAIL_COOLDOWN_MS := 250
const LIVE_WORLD_CACHE_SLICE_USEC := 2200
const LIVE_WORLD_CACHE_CHECK_INTERVAL := 24
const MAX_VISIBLE_EVENT_BADGES := 48
const HEX_CORNER_OFFSETS: Array[Vector2] = [
	Vector2(25.980762, -15.0), Vector2(25.980762, 15.0),
	Vector2(0.0, 30.0), Vector2(-25.980762, 15.0),
	Vector2(-25.980762, -15.0), Vector2(0.0, -30.0),
]
const TUTORIAL_STEPS := [
	{
		"title": "Исследуй земли",
		"body": "Синяя армия принадлежит тебе. Выбери её на карте и коснись соседнего открытого гекса, чтобы переместиться. Неизведанные области скрыты туманом войны.",
	},
	{
		"title": "Развивай столицу",
		"body": "Открой панель города. Строй фермы, рынки и казармы, пополняй армию и следи за едой, золотом и содержанием войск.",
	},
	{
		"title": "Выбирай способ боя",
		"body": "Подойди к вражеской армии и открой прогноз. Можно вступить в тактический бой вручную или разрешить его автоматически. Автобой опирается на стратегическую оценку сил.",
	},
	{
		"title": "Управляй ходами",
		"body": "После твоего хода действуют AI-державы. Следи за границами, дипломатией, гарнизонами и несколькими армиями. Не оставляй города без защиты.",
	},
	{
		"title": "Добейся победы",
		"body": "Захвати все столицы AI или контролируй не менее 75% городов мира. Потеря исходной столицы означает поражение. Другие города и полевая армия дают шанс продолжить борьбу.",
	},
]
const PLAYER_TEAM_COLOR := Palette.PLAYER_TEAM
const ENEMY_TEAM_COLOR := Palette.ENEMY_TEAM
const LIVE_WORLD_REALM_COLORS := [
	Color("#d95d4f"), Color("#d59b32"), Color("#3d9b83"), Color("#477fbd"),
	Color("#8b68b4"), Color("#c65e87"), Color("#8a9b42"), Color("#bd7945"),
	Color("#4d9cae"), Color("#9b795d"),
]
const LIVE_WORLD_POLITICAL_ALPHA := 0.30
const LIVE_WORLD_DIPLOMATIC_ALPHA := 0.64
const LIVE_WORLD_ECONOMIC_ALPHA := 0.76

const NEIGHBOR_OFFSETS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

const LIVE_WORLD_DETAIL_PEOPLE_IDS: Array[String] = ["riverfolk", "stoneborn", "steppe_clans", "woodland_kin"]

var _cells: Array[Vector2i] = []
var _performance_tracker: RefCounted
var _last_known_player_hero_level: int = -1
var _campaign_end_audio_played: bool = false
var _map_motion_active: bool = false
var _map_motion_last_input_msec: int = 0
var _live_world_army_motion: Dictionary = {}
var _live_world_army_motion_layer: Node2D
var _live_world_army_motion_completed_keys: Array[String] = []
var _live_world_army_motion_draw_records_cache: Array[Dictionary] = []
var _live_world_army_motion_draw_records_dirty: bool = true
var _live_world_military_route_records: Array[Dictionary] = []
var _live_world_battle_marker_records: Array[Dictionary] = []
var _live_world_war_pair_lookup: Dictionary = {}
var _live_world_war_front_cells: Array[Vector2i] = []
var _live_world_war_front_colors: Array[Color] = []
var _live_world_war_front_cell_lookup: Dictionary = {}
var _live_world_war_front_cache_dirty: bool = false
var _player_faction_people_id_cache: String = "stoneborn"
var _player_faction_standard_texture: Texture2D
var _faction_standard_texture_cache: Dictionary = {}
var _kingdom_standard_texture_cache: Dictionary = {}
var _faction_settlement_texture_cache: Dictionary = {}
var _army_marker_icon_cache: Texture2D
var _hex_tileset_renderer: HexTerrainTileMapRenderer
var _owner_lookup: Dictionary = {}
var _live_world_visual_owner_lookup: Dictionary = {}
var _live_world_visual_owner_distance: PackedInt32Array = PackedInt32Array()
var _live_world_owner_source_keys: PackedStringArray = PackedStringArray()
var _live_world_owner_source_cells: Array[Vector2i] = []
var _live_world_owner_source_ids: PackedInt32Array = PackedInt32Array()
var _live_world_visual_owner_world_signature: String = ""
var _live_world_map_layer: String = "political"
var _live_world_economy_colors: Dictionary = {}
var _live_world_visual_cache_signature: String = ""
var _live_world_economy_cache_signature: String = ""
var _live_world_fast_motion_draw_count: int = 0
var _live_world_fast_cell_draw_count: int = 0
var _live_world_full_draw_count: int = 0
var _live_world_cached_cell_step: int = 1
var _live_world_last_draw_usec: int = 0
var _live_world_last_visible_cell_count: int = 0
var _live_world_last_full_draw_usec: int = 0
var _live_world_last_cache_rebuild_usec: int = 0
var _live_world_last_full_polygon_count: int = 0
var _live_world_static_cache_rebuild_count: int = 0
var _live_world_dynamic_state_revision: int = 0
var _live_world_motion_frame_apply_count: int = 0
var _live_world_static_cache_signature: String = ""
var _live_world_fill_image_cache: Image
var _live_world_pattern_image_cache: Image
var _live_world_fill_image_radius: int = -1
var _live_world_fill_image_layer: String = ""
var _live_world_border_cache_signature: String = ""
var _live_world_road_cache_signature: String = ""
var _live_world_coast_cache_signature: String = ""
var _live_world_diplomacy_cache_signature: String = ""
var _live_world_cached_polygon_count: int = 0
var _live_world_cached_fill_cell_count: int = 0
var _live_world_visible_cache_cell_count: int = 0
var _live_world_last_province_improvement_count: int = 0
var _live_world_last_neutral_location_count: int = 0
var _live_world_last_city_marker_count: int = 0
var _live_world_last_outpost_marker_count: int = 0
var _live_world_last_army_marker_count: int = 0
var _live_world_detail_draw_cache_dirty: bool = true
var _live_world_detail_draw_cache_building: bool = false
var _live_world_detail_draw_cache_generation: int = 0
var _live_world_detail_sources_revision: int = 0
var _live_world_detail_cache_revision: int = -1
var _live_world_detail_cache_active_generation: int = -1
var _live_world_detail_cache_phase: int = 0
var _live_world_detail_cache_player_city_index: int = 0
var _live_world_detail_cache_player_improvement_index: int = 0
var _live_world_detail_cache_player_outpost_index: int = 0
var _live_world_detail_cache_kingdom_index: int = 0
var _live_world_detail_cache_kingdom_city_index: int = 0
var _live_world_detail_cache_kingdom_improvement_index: int = 0
var _live_world_detail_cache_kingdom_outpost_index: int = 0
var _live_world_detail_cache_neutral_index: int = 0
var _live_world_detail_cache_current_city: Dictionary = {}
var _live_world_detail_cache_current_improvements: Array = []
var _live_world_detail_cache_current_kingdom: Dictionary = {}
var _live_world_detail_cache_current_kingdom_cities: Array = []
var _live_world_detail_cache_current_kingdom_outposts: Array = []
var _live_world_detail_cache_current_people_id: String = "stoneborn"
var _live_world_detail_cache_player_people_id: String = "stoneborn"
var _live_world_detail_cache_next_improvements: Array[Dictionary] = []
var _live_world_detail_cache_next_neutral: Array[Dictionary] = []
var _live_world_detail_cache_next_cities: Array[Dictionary] = []
var _live_world_detail_cache_next_outposts: Array[Dictionary] = []
var _live_world_detail_visibility_building: bool = false
var _live_world_detail_visibility_generation: int = 0
var _live_world_detail_visibility_active_generation: int = -1
var _live_world_detail_visibility_phase: int = 0
var _live_world_detail_visibility_index: int = 0
var _live_world_detail_visibility_signature_building: String = ""
var _live_world_detail_visibility_half_extent: Vector2 = Vector2.ZERO
var _live_world_detail_visibility_next_city_indices: Array[int] = []
var _live_world_detail_visibility_next_outpost_indices: Array[int] = []
var _live_world_detail_visibility_next_improvement_indices: Array[int] = []
var _live_world_detail_visibility_next_neutral_indices: Array[int] = []
var _live_world_cache_build_running: bool = false
var _live_world_cache_build_generation: int = 0
var _live_world_cache_build_request_signature: String = ""
var _live_world_cache_build_restart_requested: bool = false
var _live_world_static_cache_request_pending: bool = false
var _live_world_static_cache_not_before_msec: int = 0
var _live_world_cache_build_last_started_msec: int = 0
var _live_world_heavy_cache_last_started_msec: int = 0
var _live_world_detail_cache_not_before_msec: int = 0
var _live_world_detail_cache_last_started_msec: int = 0
var _live_world_detail_cache_build_source_revision: int = -1
var _live_world_detail_visibility_build_source_revision: int = -1
var _live_world_detail_visibility_source_revision: int = -1
var _live_world_detail_visibility_pending_revision: bool = false
var _live_world_simulation_speed_multiplier: float = 1.0
var _live_world_turn_commit_active: bool = false
var _live_world_last_notified_cities_revision: int = -1
var _live_world_last_notified_outposts_revision: int = -1
var _live_world_last_notified_ownership_revision: int = -1
var _live_world_last_notified_geometry_revision: int = -1
var _live_world_last_notified_neutral_revision: int = -1
var _live_world_last_notified_armies_revision: int = -1
var _live_world_last_notified_diplomacy_revision: int = -1
var _live_world_last_notified_trade_routes_revision: int = -1
var _live_world_last_notified_economy_revision: int = -1
var _live_world_heavy_cache_work_window_started_msec: int = 0
var _live_world_heavy_cache_work_window_usec: int = 0
var _live_world_improvement_draw_records: Array[Dictionary] = []
var _live_world_neutral_draw_records: Array[Dictionary] = []
var _live_world_city_draw_records: Array[Dictionary] = []
var _live_world_city_draw_record_indices: Dictionary = {}
var _live_world_detail_cache_next_city_record_indices: Dictionary = {}
var _live_world_outpost_draw_records: Array[Dictionary] = []
var _live_world_visible_improvement_indices: Array[int] = []
var _live_world_visible_neutral_indices: Array[int] = []
var _live_world_visible_city_indices: Array[int] = []
var _live_world_visible_outpost_indices: Array[int] = []
var _live_world_settlement_level_snapshot: Dictionary = {}
var _live_world_settlement_level_snapshot_initialized: bool = false
var _live_world_settlement_flash_deadlines_usec: Dictionary = {}
var _live_world_settlement_flash_keys: Array[String] = []
var _live_world_settlement_flash_draw_records_cache: Array[Dictionary] = []
var _live_world_settlement_flash_draw_records_dirty: bool = true
var _live_world_detail_visibility_signature: String = ""
var _live_world_detail_visibility_dirty: bool = true
var _province_improvement_line_points: PackedVector2Array = PackedVector2Array()
var _province_improvement_line_colors: PackedColorArray = PackedColorArray()
var _neutral_location_line_points: PackedVector2Array = PackedVector2Array()
var _neutral_location_line_colors: PackedColorArray = PackedColorArray()
var _neutral_diamond_points: PackedVector2Array = PackedVector2Array()
var _outpost_outer_diamond_points: PackedVector2Array = PackedVector2Array()
var _outpost_inner_diamond_points: PackedVector2Array = PackedVector2Array()
var _city_flag_triangle_points: PackedVector2Array = PackedVector2Array()
var _closed_polygon_buffer: PackedVector2Array = PackedVector2Array()
var _selected_hex_points_buffer: PackedVector2Array = PackedVector2Array()
var _movement_hex_points_buffer: PackedVector2Array = PackedVector2Array()
var _hex_grid_segments_buffer: PackedVector2Array = PackedVector2Array()
var _hex_grid_cell_points_buffer: PackedVector2Array = PackedVector2Array()
var _live_world_legend_cache_layer: String = ""
var _live_world_legend_rows_cache: Array[Dictionary] = []
var _live_world_legend_visible: bool = false
var _live_world_city_label_render_cache: Array[Dictionary] = []
var _live_world_realm_label_layout_cache: Array[Dictionary] = []
var _live_world_realm_label_layout_dirty: bool = true
var _live_world_realm_label_last_zoom: float = -1.0
var _live_world_realm_label_last_safe_rect: Rect2 = Rect2()
var _live_world_city_label_visibility_cache: Dictionary = {}
var _live_world_city_label_layout_dirty: bool = true
var _live_world_city_label_last_zoom: float = -1.0
var _live_world_city_label_last_safe_rect: Rect2 = Rect2()
var _safe_area_container_cache: Control
var _live_world_navigation_panel_cache: Control
var _live_world_event_panel_cache: Control
var _live_world_realm_label_records: Array[Dictionary] = []
var _live_world_pending_pan: Vector2 = Vector2.ZERO
var _live_world_pending_zoom_factor: float = 1.0
var _live_world_pending_zoom_anchor: Vector2 = Vector2.ZERO
var _live_world_has_pending_zoom: bool = false
var _live_world_pending_double_tap: bool = false
var _live_world_pending_double_tap_position: Vector2 = Vector2.ZERO
var _live_world_force_camera_apply: bool = false
var _live_world_camera_flight_active: bool = false
var _live_world_camera_flight_elapsed: float = 0.0
var _live_world_camera_flight_duration: float = 0.45
var _live_world_camera_flight_start_center: Vector2 = Vector2.ZERO
var _live_world_camera_flight_target_center: Vector2 = Vector2.ZERO
var _live_world_camera_flight_start_zoom: float = 0.26
var _live_world_camera_flight_target_zoom: float = 0.30
var _live_world_fill_layer: Node2D
var _live_world_border_layer: Node2D
var _live_world_road_layer: Node2D
var _live_world_coast_layer: Node2D
var _live_world_diplomacy_layer: Node2D
var _live_world_selected_cell: Vector2i = Vector2i(9999, 9999)
var _camera_center_world: Vector2 = Vector2.ZERO
var _map_zoom: float = 1.08
var _map_mouse_pan: bool = false
var _application_backgrounded: bool = false
var _kingdoms_panel: PanelContainer
var _kingdoms_list: VBoxContainer
var _arcane_race_leader_label: Label
var _arcane_race_progress_bar: ProgressBar
var _arcane_race_player_label: Label
var _arcane_race_hint_label: Label
var _kingdoms_button: Button
var _diplomacy_panel: PanelContainer
var _diplomacy_summary_label: Label
var _diplomacy_actions_list: VBoxContainer
var _diplomacy_selected_kingdom_id: int = -1
var _selected_kingdom_id: int = -1
var _army_selected: bool = false
var _status_label: Label
var _message_label: Label
var _hud_resource_labels: Dictionary = {}
var _city_resource_labels: Dictionary = {}
var _attack_button: Button
var _battle_estimate_panel: PanelContainer
var _battle_estimate_title_label: Label
var _battle_estimate_body_label: Label
var _battle_estimate_start_button: Button
var _battle_estimate_auto_button: Button
var _pending_battle_kingdom_id: int = -1
var _split_army_button: Button
var _turn_button: Button
var _selection_button: Button
var _city_button: Button
var _city_panel: PanelContainer
var _outpost_panel: PanelContainer
var _outpost_overview_label: Label
var _outpost_title_label: Label
var _outpost_collect_button: Button
var _outpost_merge_button: Button
var _outpost_upgrade_button: Button
var _selected_outpost_id: int = -1
var _settings_panel: SettingsPanel
var _city_overview_label: Label
var _city_garrison_summary_label: Label
var _city_garrison_container: VBoxContainer
var _leyline_garrison_panel: PanelContainer
var _leyline_garrison_title_label: Label
var _leyline_garrison_summary_label: Label
var _leyline_garrison_container: VBoxContainer
var _selected_leyline_garrison_id: String = ""
var _city_title_label: Label
var _city_list_title_label: Label
var _city_list_container: GridContainer
var _trade_route_target_selector: OptionButton
var _trade_route_build_button: Button
var _trade_routes_label: Label
var _trade_route_hint_label: Label
var _settler_button: Button
var _found_city_button: Button
var _settler_selected: bool = false
var _city_income_label: Label
var _city_food_hint_label: Label
var _city_queue_label: Label
var _hero_overview_label: Label
var _hero_ability_summary_container: VBoxContainer
var _hero_ability_summary_label: Label
var _hero_roster_label: Label
var _hero_selector: OptionButton
var _hero_switch_button: Button
var _equipment_summary_label: Label
var _equipment_slot_selector: OptionButton
var _equipment_inventory_selector: OptionButton
var _equipment_comparison_label: Label
var _equipment_equip_button: Button
var _equipment_unequip_button: Button
var _hero_skill_buttons: Dictionary = {}
var _equipment_selected_slot: String = "weapon"
var _lord_recruit_buttons: Dictionary = {}
var _city_building_buttons: Dictionary = {}
var _city_recruit_buttons: Dictionary = {}
var _city_upgrade_buttons: Dictionary = {}
var _city_specialization_buttons: Dictionary = {}
var _city_province_buttons: Dictionary = {}
var _city_building_upgrade_buttons: Dictionary = {}
var _city_development_label: Label
var _city_upkeep_label: Label
var _message_text: String = "P — твоя армия. Неизведанные земли скрыты туманом войны."
var _safe_area: SafeAreaContainer
var _gesture_router: TouchGestureRouter
var _toast_manager: ToastManager
var _restart_confirm_dialog: ConfirmDialog
var _exit_confirm_dialog: ConfirmDialog
var _map_more_panel: PanelContainer
var _map_more_button: Button
var _world_event_panel: PanelContainer
var _world_event_title_label: Label
var _world_event_body_label: Label
var _world_event_choice_buttons: Array[Button] = []
var _faction_setup_panel: PanelContainer
var _faction_people_option: OptionButton
var _faction_culture_option: OptionButton
var _faction_trait_a_option: OptionButton
var _faction_trait_b_option: OptionButton
var _faction_people_description: Label
var _faction_culture_description: Label
var _faction_traits_description: Label
var _faction_summary_label: Label
var _faction_name_edit: LineEdit
var _faction_auto_name: String = ""
var _faction_confirm_button: Button
var _bottom_panel: PanelContainer
var _defeat_overlay: ColorRect
var _defeat_title_label: Label
var _defeat_body_label: Label
var _defeat_stats_label: Label
var _main_menu_overlay: ColorRect
var _start_menu_overlay: ColorRect
var _start_world_size_option: OptionButton
var _start_difficulty_option: OptionButton
var _start_world_size_description: Label
var _start_difficulty_description: Label
var _start_continue_button: Button
var _start_menu_force_new: bool = false
var _tutorial_overlay: ColorRect
var _tutorial_step_label: Label
var _tutorial_title_label: Label
var _tutorial_body_label: Label
var _tutorial_next_button: Button
var _tutorial_step_index: int = 0


func _set_map_process_enabled(enabled: bool) -> void:
	if is_processing() != enabled:
		set_process(enabled)


func _get_cached_faction_standard_texture(people_id: String) -> Texture2D:
	var cache_key := people_id if not people_id.is_empty() else "stoneborn"
	if _faction_standard_texture_cache.has(cache_key):
		return _faction_standard_texture_cache[cache_key] as Texture2D
	var texture := GameIconCatalogScript.faction_standard_icon(cache_key)
	_faction_standard_texture_cache[cache_key] = texture
	return texture


func _get_cached_kingdom_standard_texture(kingdom_id: int) -> Texture2D:
	if _kingdom_standard_texture_cache.has(kingdom_id):
		return _kingdom_standard_texture_cache[kingdom_id] as Texture2D
	var texture := GameIconCatalogScript.kingdom_standard_icon(kingdom_id)
	_kingdom_standard_texture_cache[kingdom_id] = texture
	return texture


func _get_cached_army_marker_icon() -> Texture2D:
	if not is_instance_valid(_army_marker_icon_cache):
		_army_marker_icon_cache = GameIconCatalogScript.map_marker_icon("crossed_swords")
	return _army_marker_icon_cache


func _get_cached_faction_settlement_texture(people_id: String, is_capital: bool) -> Texture2D:
	var cache_key := "%s:%s" % [people_id, "capital" if is_capital else "settlement"]
	if _faction_settlement_texture_cache.has(cache_key):
		return _faction_settlement_texture_cache[cache_key] as Texture2D
	var texture := GameIconCatalogScript.faction_settlement_icon(people_id, is_capital)
	_faction_settlement_texture_cache[cache_key] = texture
	return texture


func _refresh_player_faction_draw_cache() -> void:
	var faction_value: Variant = CampaignState.player_faction
	var faction: Dictionary = faction_value if faction_value is Dictionary else {}
	_player_faction_people_id_cache = str(faction.get("people_id", "stoneborn"))
	_player_faction_standard_texture = _get_cached_faction_standard_texture(_player_faction_people_id_cache)


func _ready() -> void:
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_state", "map_world")
	_performance_tracker = PerformanceCostTrackerScript.new()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)
	get_tree().set_auto_accept_quit(false)
	if not CampaignState.campaign_started:
		CampaignState.prepare_new_campaign(false)
	_last_known_player_hero_level = int(CampaignState.player_hero.get("level", 1))
	_refresh_player_faction_draw_cache()
	_build_map()
	_camera_center_world = _hex_world_position(CampaignState.player_cell)
	_hex_tileset_renderer = HexTerrainTileMapRendererScript.new()
	_hex_tileset_renderer.name = "HexTerrainTileMapRenderer"
	if AppSession.live_world_mode:
		# Preserve the authored pixel-art palette; political ownership is a separate translucent layer.
		_hex_tileset_renderer.modulate = Color.WHITE
	add_child(_hex_tileset_renderer)
	if AppSession.live_world_mode:
		# Frame the observer map for the device orientation rather than forcing
		# the entire world into a tiny square inside a wide landscape viewport.
		_camera_center_world = Vector2.ZERO
		var viewport_size := get_viewport_rect().size
		var active_radius := WorldGeneratorScript.get_active_world_radius()
		var world_span_x := 2.0 * sqrt(3.0) * HEX_SIZE * float(active_radius) + HEX_SIZE * 2.0
		var world_span_y := 3.0 * HEX_SIZE * float(active_radius) + HEX_SIZE * 2.0
		var fit_x := viewport_size.x * 0.94 / maxf(1.0, world_span_x)
		var fit_y := viewport_size.y * 0.94 / maxf(1.0, world_span_y)
		# Use the device's long axis for the initial observer framing. On a
		# landscape phone this fills the width; on portrait it fills the height.
		# The Overview button always restores the complete-world fit.
		var primary_fit := fit_x if viewport_size.x >= viewport_size.y else fit_y
		_map_zoom = clampf(primary_fit * 0.90, LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
		add_to_group("live_world_strategy_map")
		_create_live_world_cached_layers()
		_live_world_last_notified_cities_revision = CampaignState.live_world_revision_cities
		_live_world_last_notified_outposts_revision = CampaignState.live_world_revision_outposts
		_live_world_last_notified_ownership_revision = CampaignState.live_world_revision_ownership
		_live_world_last_notified_geometry_revision = CampaignState.live_world_revision_detail_geometry
		_live_world_last_notified_neutral_revision = CampaignState.live_world_revision_neutral_locations
		_live_world_last_notified_armies_revision = CampaignState.live_world_revision_armies
		_live_world_last_notified_diplomacy_revision = CampaignState.live_world_revision_diplomacy
		_live_world_last_notified_trade_routes_revision = CampaignState.live_world_revision_trade_routes
		_live_world_last_notified_economy_revision = CampaignState.live_world_revision_economy
		if is_instance_valid(_hex_tileset_renderer) and _hex_tileset_renderer.has_method("set_live_world_camera"):
			_hex_tileset_renderer.call("set_live_world_camera", _map_zoom, _camera_center_world, get_viewport_rect().size)
		_cells = _get_visible_map_cells()
		_live_world_last_visible_cell_count = _cells.size()
		_refresh_live_world_static_layers_if_needed(true)
		_update_live_world_camera_layers()
		set_process(true)
		var live_perf_overlay := PerfOverlayScript.new()
		live_perf_overlay.name = "LiveWorldPerformanceOverlay"
		live_perf_overlay.call("set_live_world_mode", true)
		add_child(live_perf_overlay)
		_create_touch_gesture_router(self, null)
		if live_perf_overlay.has_method("set_performance_tracker"):
			live_perf_overlay.call("set_performance_tracker", _performance_tracker)
		if is_instance_valid(_gesture_router) and _gesture_router.has_method("set_performance_tracker"):
			_gesture_router.call("set_performance_tracker", _performance_tracker)
		if is_instance_valid(_gesture_router) and live_perf_overlay.has_method("get_touch_ui_controls"):
			var overlay_controls: Array[Control] = live_perf_overlay.call("get_touch_ui_controls")
			for overlay_control in overlay_controls:
				_gesture_router.add_ui_root(overlay_control)
		queue_redraw()
		return
	_create_ui()
	var perf_overlay := PerfOverlayScript.new()
	perf_overlay.name = "CampaignPerformanceOverlay"
	perf_overlay.call("set_performance_tracker", _performance_tracker)
	add_child(perf_overlay)
	if is_instance_valid(_gesture_router) and perf_overlay.has_method("get_touch_ui_controls"):
		var overlay_controls: Array[Control] = perf_overlay.call("get_touch_ui_controls")
		for overlay_control in overlay_controls:
			_gesture_router.add_ui_root(overlay_control)
	if CampaignState.last_battle_report_pending:
		_show_last_battle_report()
	_refresh_ui()
	_refresh_world_event_panel()
	queue_redraw()
	if CampaignState.is_campaign_finished():
		call_deferred("_show_campaign_end_screen")


func _create_live_world_cached_layers() -> void:
	_live_world_fill_layer = LiveWorldCachedMapLayerScript.new()
	_live_world_fill_layer.name = "LiveWorldPoliticalFillCache"
	_live_world_fill_layer.z_index = -1
	add_child(_live_world_fill_layer)

	_live_world_coast_layer = LiveWorldCachedMapLayerScript.new()
	_live_world_coast_layer.name = "LiveWorldCoastlineCache"
	_live_world_coast_layer.z_index = -1
	add_child(_live_world_coast_layer)

	_live_world_road_layer = LiveWorldCachedMapLayerScript.new()
	_live_world_road_layer.name = "LiveWorldRoadCache"
	_live_world_road_layer.z_index = -1
	add_child(_live_world_road_layer)

	_live_world_diplomacy_layer = LiveWorldCachedMapLayerScript.new()
	_live_world_diplomacy_layer.name = "LiveWorldDiplomacyCache"
	_live_world_diplomacy_layer.z_index = -1
	add_child(_live_world_diplomacy_layer)

	_live_world_border_layer = LiveWorldCachedMapLayerScript.new()
	_live_world_border_layer.name = "LiveWorldTerritoryBorderCache"

	_live_world_army_motion_layer = LiveWorldArmyMotionLayerScript.new()
	_live_world_army_motion_layer.name = "LiveWorldArmyMotionLayer"
	_live_world_army_motion_layer.z_index = 2
	_live_world_army_motion_layer.call("set_map", self)
	add_child(_live_world_army_motion_layer)
	call_deferred("_refresh_live_world_military_visual_cache")
	_live_world_border_layer.z_index = -1
	add_child(_live_world_border_layer)


func _all_live_world_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var radius := WorldGeneratorScript.get_active_world_radius()
	for q in range(-radius, radius + 1):
		for r in range(-radius, radius + 1):
			var cell := Vector2i(q, r)
			if WorldGeneratorScript.is_inside_world(cell):
				cells.append(cell)
	return cells


func _live_world_hex_points_world(cell: Vector2i) -> PackedVector2Array:
	var center := _hex_world_position(cell)
	var points := PackedVector2Array()
	for index in range(6):
		var angle := deg_to_rad(-30.0 + 60.0 * float(index))
		points.append(center + Vector2(cos(angle), sin(angle)) * HEX_SIZE)
	return points


func _append_live_world_line(
		points: PackedVector2Array,
		colors: PackedColorArray,
		start_point: Vector2,
		finish_point: Vector2,
		color: Color
) -> void:
	points.append(start_point)
	points.append(finish_point)
	colors.append(color)
	colors.append(color)


func _append_live_world_segment(points: PackedVector2Array, start_point: Vector2, finish_point: Vector2) -> void:
	points.append(start_point)
	points.append(finish_point)


func _append_live_world_joined_segment(
		points: PackedVector2Array,
		start_point: Vector2,
		finish_point: Vector2,
		overlap: float
) -> void:
	var delta := finish_point - start_point
	var segment_length := delta.length()
	if segment_length <= 0.001:
		return
	var extension := minf(maxf(0.0, overlap), segment_length * 0.12)
	var direction := delta / segment_length
	points.append(start_point - direction * extension)
	points.append(finish_point + direction * extension)


func _append_live_world_joined_line(
		points: PackedVector2Array,
		colors: PackedColorArray,
		start_point: Vector2,
		finish_point: Vector2,
		color: Color,
		overlap: float
) -> void:
	var delta := finish_point - start_point
	var segment_length := delta.length()
	if segment_length <= 0.001:
		return
	var extension := minf(maxf(0.0, overlap), segment_length * 0.12)
	var direction := delta / segment_length
	var joined_start := start_point - direction * extension
	var joined_finish := finish_point + direction * extension
	_append_live_world_line(points, colors, joined_start, joined_finish, color)


func _live_world_boundary_color(owner_a: int, owner_b: int) -> Color:
	if owner_a == TerritoryCatalogScript.OWNER_DISPUTED or owner_b == TerritoryCatalogScript.OWNER_DISPUTED:
		return Color("#efad54", 0.98)
	if owner_a == TerritoryCatalogScript.OWNER_PLAYER or owner_b == TerritoryCatalogScript.OWNER_PLAYER:
		# Player borders use the same cool identity as the player's realm, not a
		# generic gold highlight that can be confused with settlement markers.
		return Color("#a8d8ff", 0.98) if _live_world_map_layer == "political" else Color("#85b9e8", 0.96)
	if owner_a == TerritoryCatalogScript.OWNER_UNCLAIMED or owner_b == TerritoryCatalogScript.OWNER_UNCLAIMED:
		return Color("#b9c5cc", 0.88)
	var color_a := _live_world_layer_border_color(owner_a)
	var color_b := _live_world_layer_border_color(owner_b)
	var result := color_a.lerp(color_b, 0.5).lightened(0.12)
	result.a = 0.92
	return result


func _make_live_world_line_group(
		points: PackedVector2Array,
		color: Color,
		min_screen_width: float,
		zoom_width_factor: float,
		antialiased: bool = false
) -> Dictionary:
	return {
		"points": points,
		"color": color,
		"min_screen_width": min_screen_width,
		"zoom_width_factor": zoom_width_factor,
		"antialiased": antialiased,
	}


func _build_live_world_fill_image() -> Dictionary:
	var radius := WorldGeneratorScript.get_active_world_radius()
	var texture_size := radius * 2 + 1
	var image := Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var painted_cells := 0
	for cell in _all_live_world_cells():
		if CampaignState.get_world_terrain(cell) == "water":
			continue
		var owner_id := int(_live_world_visual_owner_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
		var fill_color := _get_owner_overlay_color(owner_id)
		if fill_color.a <= 0.0:
			continue
		# One RGBA texel per axial hex. The fill-layer shader expands that texel
		# over the exact nearest-hex footprint, avoiding one polygon per cell.
		image.set_pixel(cell.x + radius, cell.y + radius, fill_color)
		painted_cells += 1
	var world_half_extent := Vector2(
		sqrt(3.0) * HEX_SIZE * float(radius) + HEX_SIZE,
		1.5 * HEX_SIZE * float(radius) + HEX_SIZE
	)
	return {
		"image": image,
		"radius": radius,
		"world_half_extent": world_half_extent,
		"painted_cells": painted_cells,
	}


func _refresh_live_world_static_layers_if_needed(force: bool = false) -> void:
	if not AppSession.live_world_mode or not is_instance_valid(_live_world_fill_layer):
		return
	if _live_world_map_layer == "economic":
		_refresh_live_world_economy_colors_if_needed()

	var world_signature := "%d:%d:%d" % [
		CampaignState.world_seed,
		CampaignState.world_generation_version,
		WorldGeneratorScript.get_active_world_radius(),
	]
	var owner_signature := _live_world_visual_sources_signature() + "|W:" + world_signature
	var diplomacy_signature := str(CampaignState.live_world_revision_diplomacy) if _live_world_map_layer == "diplomatic" else ""
	var economy_signature := str(CampaignState.live_world_revision_economy) if _live_world_map_layer == "economic" else ""
	var diplomacy_fill_signature := diplomacy_signature if _live_world_map_layer == "diplomatic" else ""
	var fill_signature := "%s|L:%s|E:%s|D:%s" % [
		owner_signature, _live_world_map_layer, economy_signature, diplomacy_fill_signature,
	]
	var border_signature := owner_signature
	var road_signature := owner_signature + "|T:" + str(CampaignState.live_world_revision_trade_routes)
	var coast_signature := world_signature
	var diplomacy_cache_signature := diplomacy_signature + "|O:" + owner_signature if _live_world_map_layer == "diplomatic" else ""

	var options := {
		"radius": WorldGeneratorScript.get_active_world_radius(),
		"force": force,
		"owner_signature": owner_signature,
		"world_signature": world_signature,
		"fill_signature": fill_signature,
		"border_signature": border_signature,
		"road_signature": road_signature,
		"coast_signature": coast_signature,
		"diplomacy_cache_signature": diplomacy_cache_signature,
		"need_owner": force or owner_signature != _live_world_visual_cache_signature or _live_world_visual_owner_lookup.is_empty(),
		"need_fill": force or fill_signature != _live_world_static_cache_signature,
		"need_border": force or border_signature != _live_world_border_cache_signature,
		"need_roads": force or road_signature != _live_world_road_cache_signature,
		"need_coast": force or coast_signature != _live_world_coast_cache_signature,
		"need_diplomacy": _live_world_map_layer == "diplomatic" and (force or diplomacy_cache_signature != _live_world_diplomacy_cache_signature),
	}
	options["need_cells"] = bool(options["need_owner"]) or bool(options["need_fill"]) or bool(options["need_border"]) or bool(options["need_coast"])
	var needs_rebuild := (
		bool(options["need_owner"]) or bool(options["need_fill"]) or bool(options["need_border"])
		or bool(options["need_roads"]) or bool(options["need_coast"]) or bool(options["need_diplomacy"])
	)
	_live_world_road_layer.visible = _map_zoom >= 0.32
	_live_world_coast_layer.visible = _map_zoom >= 0.28
	_live_world_diplomacy_layer.visible = _live_world_map_layer == "diplomatic"
	if not needs_rebuild:
		_live_world_static_cache_request_pending = false
		return

	var request_signature := "%s|%s|%s|%s|%s|%s" % [
		owner_signature, fill_signature, border_signature, road_signature,
		coast_signature, diplomacy_cache_signature,
	]
	if _live_world_cache_build_running:
		# A repeated mutation only changes the queued target; it never restarts
		# the active generation. If the state returns to the active signature,
		# clear the redundant follow-up request.
		_live_world_cache_build_restart_requested = request_signature != _live_world_cache_build_request_signature
		return
	var now_msec := Time.get_ticks_msec()
	var minimum_interval_msec := 1500 if _live_world_simulation_speed_multiplier >= 2.0 else 300
	var another_heavy_build_active := _live_world_detail_draw_cache_building or _live_world_detail_visibility_building
	if _map_motion_active or _live_world_turn_commit_active or another_heavy_build_active or now_msec < _live_world_static_cache_not_before_msec or now_msec - _live_world_heavy_cache_last_started_msec < minimum_interval_msec:
		_live_world_static_cache_request_pending = true
		_live_world_static_cache_not_before_msec = maxi(_live_world_static_cache_not_before_msec, now_msec + 250)
		_set_map_process_enabled(true)
		return

	_live_world_cache_build_generation += 1
	var generation := _live_world_cache_build_generation
	_live_world_cache_build_request_signature = request_signature
	_live_world_cache_build_restart_requested = false
	_live_world_static_cache_request_pending = false
	_live_world_cache_build_running = true
	_live_world_cache_build_last_started_msec = now_msec
	_live_world_heavy_cache_last_started_msec = now_msec
	call_deferred("_run_live_world_static_cache_builder", generation, options)


func _abort_live_world_cache_build(generation: int) -> void:
	if generation == _live_world_cache_build_generation:
		return
	_live_world_cache_build_running = false
	_live_world_static_cache_request_pending = true
	_live_world_static_cache_not_before_msec = maxi(_live_world_static_cache_not_before_msec, Time.get_ticks_msec() + 250)
	_set_map_process_enabled(true)


func _run_live_world_static_cache_builder(generation: int, options: Dictionary) -> void:
	var slice_started_usec := Time.get_ticks_usec()
	var radius := int(options.get("radius", WorldGeneratorScript.get_active_world_radius()))
	var cells: Array[Vector2i] = []
	var work_counter := 0

	# Full-world list is created in small slices; viewport coverage is not part of any signature.
	if bool(options.get("need_cells", false)):
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				if (absi(q) + absi(r) + absi(q + r)) / 2 <= radius:
					cells.append(Vector2i(q, r))
				work_counter += 1
				if work_counter % LIVE_WORLD_CACHE_CHECK_INTERVAL == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_CACHE_SLICE_USEC:
					_record_performance_sample("Карта · кэш, фрагмент", slice_started_usec)
					await get_tree().process_frame
					if not is_instance_valid(self):
						return
					if generation != _live_world_cache_build_generation or not is_inside_tree():
						_abort_live_world_cache_build(generation)
						return
					slice_started_usec = Time.get_ticks_usec()
		_live_world_visible_cache_cell_count = cells.size()

	var next_owner_lookup: Dictionary = _live_world_visual_owner_lookup
	var next_owner_distances: PackedInt32Array = _live_world_visual_owner_distance
	var next_owner_source_keys: PackedStringArray = _live_world_owner_source_keys
	var next_owner_source_cells: Array[Vector2i] = _live_world_owner_source_cells
	var next_owner_source_ids: PackedInt32Array = _live_world_owner_source_ids
	if bool(options.get("need_owner", false)):
		var owner_sources: Array[Vector2i] = []
		var owner_source_ids: PackedInt32Array = PackedInt32Array()
		var owner_source_keys: PackedStringArray = PackedStringArray()
		for city_value in CampaignState.cities:
			if not city_value is Dictionary:
				continue
			var player_cell: Vector2i = WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.is_inside_world(player_cell):
				owner_sources.append(player_cell)
				owner_source_ids.append(TerritoryCatalogScript.OWNER_PLAYER)
				owner_source_keys.append("%d:%d:%d" % [TerritoryCatalogScript.OWNER_PLAYER, player_cell.x, player_cell.y])
		for kingdom_index in range(CampaignState.kingdoms.size()):
			var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
			if not bool(kingdom.get("alive", true)):
				continue
			for city_value in kingdom.get("cities", []):
				if not city_value is Dictionary:
					continue
				var city_cell: Vector2i = WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
				if WorldGeneratorScript.is_inside_world(city_cell):
					owner_sources.append(city_cell)
					owner_source_ids.append(kingdom_index)
					owner_source_keys.append("%d:%d:%d" % [kingdom_index, city_cell.x, city_cell.y])

		var owner_world_signature := str(options.get("world_signature", ""))
		var distance_width := radius * 2 + 1
		var has_previous_owner_map := (
			_live_world_visual_owner_world_signature == owner_world_signature
			and _live_world_visual_owner_distance.size() == distance_width * distance_width
			and not _live_world_visual_owner_lookup.is_empty()
		)
		var can_incrementally_add := has_previous_owner_map
		for previous_key in _live_world_owner_source_keys:
			if not owner_source_keys.has(previous_key):
				can_incrementally_add = false
				break
		var added_source_cells: Array[Vector2i] = []
		var added_source_ids: PackedInt32Array = PackedInt32Array()
		if can_incrementally_add:
			for source_index in range(owner_sources.size()):
				if not _live_world_owner_source_keys.has(owner_source_keys[source_index]):
					added_source_cells.append(owner_sources[source_index])
					added_source_ids.append(owner_source_ids[source_index])
		else:
			can_incrementally_add = false

		if can_incrementally_add and not added_source_cells.is_empty():
			# A newly-founded city can only steal cells where it is closer than
			# the previous nearest source. Re-evaluate one candidate distance per
			# cell instead of a distance against every realm for every cell.
			next_owner_lookup = _live_world_visual_owner_lookup.duplicate()
			next_owner_distances = _live_world_visual_owner_distance.duplicate()
			for cell_index in range(cells.size()):
				var cell: Vector2i = cells[cell_index]
				if CampaignState.get_world_terrain(cell) == "water":
					continue
				var distance_index := (cell.x + radius) * distance_width + cell.y + radius
				var best_distance := int(next_owner_distances[distance_index])
				var best_owner := int(next_owner_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
				for added_index in range(added_source_cells.size()):
					var added_distance := WorldGeneratorScript.hex_distance(cell, added_source_cells[added_index])
					var added_owner := added_source_ids[added_index]
					if added_distance < best_distance:
						best_distance = added_distance
						best_owner = added_owner
					elif added_distance == best_distance and added_owner != best_owner:
						best_owner = TerritoryCatalogScript.OWNER_DISPUTED
				if best_distance < 2147483647:
					next_owner_distances[distance_index] = best_distance
					next_owner_lookup[cell] = best_owner
				if cell_index % LIVE_WORLD_CACHE_CHECK_INTERVAL == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_CACHE_SLICE_USEC:
					_record_performance_sample("Карта · кэш владения, фрагмент", slice_started_usec)
					await get_tree().process_frame
					if not is_instance_valid(self):
						return
					if generation != _live_world_cache_build_generation or not is_inside_tree():
						_abort_live_world_cache_build(generation)
						return
					slice_started_usec = Time.get_ticks_usec()
		elif not can_incrementally_add:
			# Initial generation, removals and moved cities use the deterministic
			# full Voronoi pass, but it is still sliced across frames.
			next_owner_lookup = {}
			next_owner_distances = PackedInt32Array()
			next_owner_distances.resize(distance_width * distance_width)
			next_owner_distances.fill(2147483647)
			for cell_index in range(cells.size()):
				var cell: Vector2i = cells[cell_index]
				var distance_index := (cell.x + radius) * distance_width + cell.y + radius
				if CampaignState.get_world_terrain(cell) == "water":
					next_owner_lookup[cell] = TerritoryCatalogScript.OWNER_UNCLAIMED
				else:
					var best_distance := 2147483647
					var best_owner := TerritoryCatalogScript.OWNER_UNCLAIMED
					var contested := false
					for source_index in range(owner_sources.size()):
						var distance := WorldGeneratorScript.hex_distance(cell, owner_sources[source_index])
						var owner_id := owner_source_ids[source_index]
						if distance < best_distance:
							best_distance = distance
							best_owner = owner_id
							contested = false
						elif distance == best_distance and owner_id != best_owner:
							contested = true
					next_owner_distances[distance_index] = best_distance
					if best_owner != TerritoryCatalogScript.OWNER_UNCLAIMED:
						next_owner_lookup[cell] = TerritoryCatalogScript.OWNER_DISPUTED if contested else best_owner
				if cell_index % LIVE_WORLD_CACHE_CHECK_INTERVAL == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_CACHE_SLICE_USEC:
					_record_performance_sample("Карта · кэш владения, фрагмент", slice_started_usec)
					await get_tree().process_frame
					if not is_instance_valid(self):
						return
					if generation != _live_world_cache_build_generation or not is_inside_tree():
						_abort_live_world_cache_build(generation)
						return
					slice_started_usec = Time.get_ticks_usec()
		next_owner_source_cells = owner_sources
		next_owner_source_ids = owner_source_ids
		next_owner_source_keys = owner_source_keys

	var owner_lookup_for_build: Dictionary = next_owner_lookup
	var next_realm_labels: Array[Dictionary] = _live_world_realm_label_records
	if bool(options.get("need_owner", false)):
		next_realm_labels = await _build_live_world_realm_label_records(cells, owner_lookup_for_build, generation)
		if not is_instance_valid(self):
			return
		if generation != _live_world_cache_build_generation or not is_inside_tree():
			_abort_live_world_cache_build(generation)
			return
	var need_fill := bool(options.get("need_fill", false))
	var need_border := bool(options.get("need_border", false))
	var need_coast := bool(options.get("need_coast", false))
	var fill_image: Image
	var pattern_image: Image
	var pattern_enabled := _live_world_map_layer == "political"
	var painted_cells := 0
	var fill_full_repaint := false
	if need_fill:
		var texture_size := radius * 2 + 1
		var reusable_image := is_instance_valid(_live_world_fill_image_cache) and _live_world_fill_image_radius == radius and _live_world_fill_image_cache.get_width() == texture_size
		var reusable_pattern := is_instance_valid(_live_world_pattern_image_cache) and _live_world_fill_image_radius == radius and _live_world_pattern_image_cache.get_width() == texture_size
		fill_full_repaint = bool(options.get("force", false)) or not reusable_image or not reusable_pattern or _live_world_fill_image_layer != _live_world_map_layer or _live_world_visual_owner_lookup.is_empty() or str(options.get("world_signature", "")) != _live_world_visual_owner_world_signature or _live_world_map_layer in ["economic", "diplomatic"]
		if reusable_image:
			fill_image = _live_world_fill_image_cache.duplicate() as Image
		else:
			fill_image = Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
			fill_image.fill(Color(0.0, 0.0, 0.0, 0.0))
		if reusable_pattern:
			pattern_image = _live_world_pattern_image_cache.duplicate() as Image
		else:
			pattern_image = Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
			pattern_image.fill(Color(0.0, 0.0, 0.0, 0.0))
		if fill_full_repaint:
			fill_image.fill(Color(0.0, 0.0, 0.0, 0.0))
			pattern_image.fill(Color(0.0, 0.0, 0.0, 0.0))

	var border_shadow := PackedVector2Array()
	var border_points := PackedVector2Array()
	var border_colors := PackedColorArray()
	var coastline_points := PackedVector2Array()
	if need_fill or need_border or need_coast:
		for cell_index in range(cells.size()):
			var cell: Vector2i = cells[cell_index]
			var is_water := CampaignState.get_world_terrain(cell) == "water"
			var center := _hex_world_position(cell)
			if not is_water:
				if need_fill:
					var owner_id := int(owner_lookup_for_build.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
					var fill_color := _get_owner_overlay_color(owner_id)
					var previous_owner_id := int(_live_world_visual_owner_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
					var owner_texel_changed := fill_full_repaint or (bool(options.get("need_owner", false)) and owner_id != previous_owner_id)
					if owner_texel_changed:
						# Clear as well as paint: an owner can become unclaimed or a cell
						# can lose its overlay. The staged Image is swapped only at commit.
						fill_image.set_pixel(cell.x + radius, cell.y + radius, fill_color)
						var pattern_color := Color(0.0, 0.0, 0.0, 0.0)
						if pattern_enabled and fill_color.a > 0.0 and owner_id != TerritoryCatalogScript.OWNER_DISPUTED:
							var owner_index := _get_live_world_owner_index(owner_id)
							if owner_index >= 0:
								var pattern_id := LiveWorldMapVisualCatalogScript.get_realm_pattern_id(owner_index)
								pattern_color = Color(float(pattern_id) / 255.0, 0.0, 0.0, 1.0)
						pattern_image.set_pixel(cell.x + radius, cell.y + radius, pattern_color)
					if fill_color.a > 0.0:
						painted_cells += 1
				if need_border:
					var cell_owner := int(owner_lookup_for_build.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
					for direction_index in range(3):
						var neighbor: Vector2i = cell + NEIGHBOR_OFFSETS[direction_index]
						if not WorldGeneratorScript.is_inside_world(neighbor) or CampaignState.get_world_terrain(neighbor) == "water":
							continue
						var neighbor_owner := int(owner_lookup_for_build.get(neighbor, TerritoryCatalogScript.OWNER_UNCLAIMED))
						if cell_owner == neighbor_owner:
							continue
						var edge_index := posmod(-direction_index, 6)
						var edge_start := center + HEX_CORNER_OFFSETS[edge_index]
						var edge_finish := center + HEX_CORNER_OFFSETS[(edge_index + 1) % 6]
						var line_color := _live_world_boundary_color(cell_owner, neighbor_owner)
						# Adjacent hex-edge segments are stored as independent pairs for one
						# batched draw. A small world-space overlap prevents raster gaps at
						# corners, which previously made borders look like dotted beads.
						_append_live_world_joined_segment(border_shadow, edge_start, edge_finish, 1.6)
						_append_live_world_joined_line(border_points, border_colors, edge_start, edge_finish, line_color, 1.6)
			if need_coast and is_water:
				for direction_index in range(3):
					var coast_neighbor: Vector2i = cell + NEIGHBOR_OFFSETS[direction_index]
					if not WorldGeneratorScript.is_inside_world(coast_neighbor) or CampaignState.get_world_terrain(coast_neighbor) == "water":
						continue
					var coast_edge_index := posmod(-direction_index, 6)
					coastline_points.append(center + HEX_CORNER_OFFSETS[coast_edge_index])
					coastline_points.append(center + HEX_CORNER_OFFSETS[(coast_edge_index + 1) % 6])
			if cell_index % LIVE_WORLD_CACHE_CHECK_INTERVAL == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_CACHE_SLICE_USEC:
				_record_performance_sample("Карта · кэш, фрагмент", slice_started_usec)
				await get_tree().process_frame
				if not is_instance_valid(self):
					return
				if generation != _live_world_cache_build_generation or not is_inside_tree():
					_abort_live_world_cache_build(generation)
					return
				slice_started_usec = Time.get_ticks_usec()

	var road_shadow := PackedVector2Array()
	var road_light := PackedVector2Array()
	var route_groups: Array[Dictionary] = []
	if bool(options.get("need_roads", false)):
		var settlement_lists: Array[Dictionary] = [
			{"cities": CampaignState.cities, "player_owned": true},
		]
		for kingdom_value in CampaignState.kingdoms:
			if kingdom_value is Dictionary:
				settlement_lists.append({"cities": kingdom_value.get("cities", []), "player_owned": false})
		var route_work := 0
		for settlement_data in settlement_lists:
			var cities_value: Variant = settlement_data.get("cities", [])
			if not cities_value is Array:
				continue
			var cities: Array = cities_value
			if cities.size() < 2:
				continue
			var capital_cell := _get_city_capital_anchor_cell(cities, bool(settlement_data.get("player_owned", false)))
			if not WorldGeneratorScript.is_inside_world(capital_cell):
				continue
			for city_index in range(cities.size()):
				var city_value: Variant = cities[city_index]
				if not city_value is Dictionary:
					continue
				var destination := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
				if destination == capital_cell:
					continue
				var route: Array[Vector2i] = StrategicMapDetailsScript.axial_line(capital_cell, destination)
				for step in range(route.size() - 1):
					var start_cell := route[step]
					var finish_cell := route[step + 1]
					if not _is_map_cell_explored(start_cell) or not _is_map_cell_explored(finish_cell):
						continue
					if CampaignState.get_world_terrain(start_cell) == "water" or CampaignState.get_world_terrain(finish_cell) == "water":
						continue
					var start_point := _hex_world_position(start_cell)
					var finish_point := _hex_world_position(finish_cell)
					var direction := (finish_point - start_point).normalized()
					if step == 0:
						start_point += direction * 12.0
					if step == route.size() - 2:
						finish_point -= direction * 12.0
					if start_point.distance_to(finish_point) < 3.0:
						continue
					_append_live_world_segment(road_shadow, start_point, finish_point)
					_append_live_world_segment(road_light, start_point, finish_point)
					route_work += 1
					if route_work % 32 == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_CACHE_SLICE_USEC:
						_record_performance_sample("Карта · кэш, фрагмент", slice_started_usec)
						await get_tree().process_frame
						if not is_instance_valid(self):
							return
						if generation != _live_world_cache_build_generation or not is_inside_tree():
							_abort_live_world_cache_build(generation)
							return
						slice_started_usec = Time.get_ticks_usec()
		for route_value in CampaignState.trade_routes:
			if not route_value is Dictionary:
				continue
			var route_cells_value: Variant = route_value.get("cells", [])
			if not route_cells_value is Array or route_cells_value.size() < 2:
				continue
			var trade_points := PackedVector2Array()
			for index in range(route_cells_value.size() - 1):
				var start_cell := WorldGeneratorScript.array_to_cell(route_cells_value[index], Vector2i(9999, 9999))
				var finish_cell := WorldGeneratorScript.array_to_cell(route_cells_value[index + 1], Vector2i(9999, 9999))
				if not _is_map_cell_explored(start_cell) or not _is_map_cell_explored(finish_cell):
					continue
				var segment_start := _hex_world_position(start_cell)
				var segment_finish := _hex_world_position(finish_cell)
				_append_live_world_segment(road_shadow, segment_start, segment_finish)
				trade_points.append(segment_start)
				trade_points.append(segment_finish)
				if index % LIVE_WORLD_CACHE_CHECK_INTERVAL == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_CACHE_SLICE_USEC:
					_record_performance_sample("Карта · кэш, фрагмент", slice_started_usec)
					await get_tree().process_frame
					if not is_instance_valid(self):
						return
					if generation != _live_world_cache_build_generation or not is_inside_tree():
						_abort_live_world_cache_build(generation)
						return
					slice_started_usec = Time.get_ticks_usec()
			if not trade_points.is_empty():
				var route_open := CampaignState.is_trade_route_operational(route_value)
				var route_color := Color("#e8ae4a", 0.96) if route_open else Color("#8c7057", 0.82)
				route_groups.append(_make_live_world_line_group(trade_points, route_color, 1.2, 2.6))

	var diplomacy_groups: Array[Dictionary] = []
	var diplomacy_markers: Array[Dictionary] = []
	if bool(options.get("need_diplomacy", false)) and not CampaignState.cities.is_empty():
		var observer_capital := _get_city_capital_anchor_cell(CampaignState.cities, true)
		if WorldGeneratorScript.is_inside_world(observer_capital):
			var origin := _hex_world_position(observer_capital)
			var shadow_points := PackedVector2Array()
			var relation_points := PackedVector2Array()
			var relation_colors := PackedColorArray()
			var observer_id := CampaignState.kingdoms.size()
			for kingdom_index in range(CampaignState.kingdoms.size()):
				var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
				if not bool(kingdom.get("alive", true)):
					continue
				var cities: Array = kingdom.get("cities", [])
				if cities.is_empty():
					continue
				var relation := DiplomacyCatalogScript.get_record(CampaignState.diplomacy_relations, observer_id, kingdom_index)
				if not _should_show_live_world_diplomatic_link(relation):
					continue
				var target_cell := _get_city_capital_anchor_cell(cities)
				if not WorldGeneratorScript.is_inside_world(target_cell):
					continue
				var target := _hex_world_position(target_cell)
				_append_live_world_segment(shadow_points, origin, target)
				var relation_color := _get_live_world_diplomacy_color(kingdom_index)
				_append_live_world_dashed_line(relation_points, relation_colors, origin, target, relation_color.lightened(0.28), 14.0)
				diplomacy_markers.append({
					"center": target,
					"fill_color": Color("#111820", 0.92),
					"fill_min_screen_radius": 4.5,
					"fill_zoom_radius_factor": 6.0,
					"ring_color": relation_color.lightened(0.35),
					"ring_min_screen_radius": 6.0,
					"ring_zoom_radius_factor": 8.0,
					"ring_min_screen_width": 2.0,
					"ring_zoom_width_factor": 2.5,
				})
			diplomacy_groups.append(_make_live_world_line_group(shadow_points, Color("#111820", 0.58), 1.8, 2.4))
			diplomacy_groups.append({
				"points": relation_points,
				"colors": relation_colors,
				"min_screen_width": 2.1,
				"zoom_width_factor": 3.0,
			})

	if generation != _live_world_cache_build_generation or not is_inside_tree():
		_abort_live_world_cache_build(generation)
		return

	if bool(options.get("need_owner", false)):
		_live_world_visual_owner_lookup = next_owner_lookup
		_live_world_visual_owner_distance = next_owner_distances
		_live_world_owner_source_keys = next_owner_source_keys
		_live_world_owner_source_cells = next_owner_source_cells
		_live_world_owner_source_ids = next_owner_source_ids
		_live_world_visual_owner_world_signature = str(options.get("world_signature", ""))
		_live_world_visual_cache_signature = str(options.get("owner_signature", ""))
		_live_world_realm_label_records = next_realm_labels
		_live_world_realm_label_layout_dirty = true
		if _live_world_map_layer == "military":
			_refresh_live_world_war_front_edges()
			if is_instance_valid(_live_world_army_motion_layer):
				_live_world_army_motion_layer.call("refresh_motion")
	if need_fill:
		var world_half_extent := Vector2(
			sqrt(3.0) * HEX_SIZE * float(radius) + HEX_SIZE,
			1.5 * HEX_SIZE * float(radius) + HEX_SIZE
		)
		# Keep the CPU-side ownership/pattern images for cell-level diff updates on
		# the next successful build. The visible ImageTexture is updated only here.
		_live_world_fill_image_cache = fill_image
		_live_world_pattern_image_cache = pattern_image
		_live_world_fill_image_radius = radius
		_live_world_fill_image_layer = _live_world_map_layer
		_live_world_fill_layer.call("set_fill_texture", fill_image, radius, HEX_SIZE, world_half_extent, painted_cells)
		_live_world_fill_layer.call("set_pattern_texture", pattern_image, pattern_enabled)
		_live_world_cached_polygon_count = 0
		_live_world_cached_fill_cell_count = painted_cells
		_live_world_last_full_polygon_count = 0
		_live_world_static_cache_signature = str(options.get("fill_signature", ""))
	if need_border:
		var border_groups: Array[Dictionary] = [
			_make_live_world_line_group(border_shadow, Color("#111b27", 0.90), 1.5, 2.8, true),
			{
				"points": border_points,
				"colors": border_colors,
				"min_screen_width": 0.9,
				"zoom_width_factor": 1.55,
				"antialiased": true,
			},
		]
		_live_world_border_layer.call("set_line_geometry", border_groups)
		_live_world_border_cache_signature = str(options.get("border_signature", ""))
	if bool(options.get("need_roads", false)):
		var road_groups: Array[Dictionary] = [
			_make_live_world_line_group(road_shadow, Palette.MAP_ROAD_SHADOW, 1.1, 4.2),
			_make_live_world_line_group(road_light, Palette.MAP_ROAD_LIGHT, 0.7, 1.8),
		]
		road_groups.append_array(route_groups)
		_live_world_road_layer.call("set_line_geometry", road_groups)
		_live_world_road_cache_signature = str(options.get("road_signature", ""))
	if need_coast:
		var coastline_groups: Array[Dictionary] = [
			_make_live_world_line_group(coastline_points, Palette.MAP_COASTLINE, 0.7, 1.1),
		]
		_live_world_coast_layer.call("set_line_geometry", coastline_groups)
		_live_world_coast_cache_signature = str(options.get("coast_signature", ""))
	if bool(options.get("need_diplomacy", false)):
		_live_world_diplomacy_layer.call("set_line_geometry", diplomacy_groups, diplomacy_markers)
		_live_world_diplomacy_cache_signature = str(options.get("diplomacy_cache_signature", ""))

	_live_world_road_layer.visible = _map_zoom >= 0.32
	_live_world_coast_layer.visible = _map_zoom >= 0.28
	_live_world_diplomacy_layer.visible = _live_world_map_layer == "diplomatic"
	_live_world_static_cache_rebuild_count += 1
	_live_world_cache_build_running = false
	if _live_world_cache_build_restart_requested:
		_live_world_cache_build_restart_requested = false
		_live_world_static_cache_request_pending = true
		var minimum_interval_msec := 1500 if _live_world_simulation_speed_multiplier >= 2.0 else 300
		_live_world_static_cache_not_before_msec = maxi(
			Time.get_ticks_msec() + 250,
			_live_world_cache_build_last_started_msec + minimum_interval_msec
		)
		_set_map_process_enabled(true)
	_record_performance_sample("Карта · кэш, фрагмент", slice_started_usec)
	queue_redraw()

func _build_live_world_realm_label_records(
		cells: Array[Vector2i],
		owner_lookup: Dictionary,
		generation: int
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var kingdom_count := CampaignState.kingdoms.size()
	var realm_count := kingdom_count + 1
	var position_sums: Array[Vector2] = []
	position_sums.resize(realm_count)
	var cell_counts := PackedInt32Array()
	cell_counts.resize(realm_count)
	var slice_started_usec := Time.get_ticks_usec()

	for cell_index in range(cells.size()):
		var cell: Vector2i = cells[cell_index]
		var owner_id := int(owner_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
		var label_index := kingdom_count if owner_id == TerritoryCatalogScript.OWNER_PLAYER else owner_id
		if label_index >= 0 and label_index < realm_count:
			position_sums[label_index] += _hex_world_position(cell)
			cell_counts[label_index] += 1
		if cell_index % LIVE_WORLD_CACHE_CHECK_INTERVAL == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_CACHE_SLICE_USEC:
			await get_tree().process_frame
			if not is_instance_valid(self):
				return result
			if generation != _live_world_cache_build_generation or not is_inside_tree():
				return result
			slice_started_usec = Time.get_ticks_usec()

	var average_positions := PackedVector2Array()
	average_positions.resize(realm_count)
	var best_cells: Array[Vector2i] = []
	best_cells.resize(realm_count)
	var best_distances := PackedFloat32Array()
	best_distances.resize(realm_count)
	best_distances.fill(INF)
	for realm_index in range(realm_count):
		if cell_counts[realm_index] > 0:
			average_positions[realm_index] = position_sums[realm_index] / float(cell_counts[realm_index])

	for cell_index in range(cells.size()):
		var cell: Vector2i = cells[cell_index]
		var owner_id := int(owner_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
		var label_index := kingdom_count if owner_id == TerritoryCatalogScript.OWNER_PLAYER else owner_id
		if label_index < 0 or label_index >= realm_count or cell_counts[label_index] < 48:
			continue
		var distance := _hex_world_position(cell).distance_squared_to(average_positions[label_index])
		if distance < best_distances[label_index]:
			best_distances[label_index] = distance
			best_cells[label_index] = cell
		if cell_index % LIVE_WORLD_CACHE_CHECK_INTERVAL == 0 and Time.get_ticks_usec() - slice_started_usec >= LIVE_WORLD_CACHE_SLICE_USEC:
			await get_tree().process_frame
			if not is_instance_valid(self):
				return result
			if generation != _live_world_cache_build_generation or not is_inside_tree():
				return result
			slice_started_usec = Time.get_ticks_usec()

	for realm_index in range(realm_count):
		if cell_counts[realm_index] < 48:
			continue
		var realm_name := ""
		var standard: Texture2D
		var is_player := realm_index == kingdom_count
		if is_player:
			realm_name = str(CampaignState.player_faction.get("kingdom_name", "Твоя держава"))
			if realm_name.strip_edges().is_empty():
				realm_name = "Твоя держава"
			standard = _player_faction_standard_texture
		else:
			if realm_index >= CampaignState.kingdoms.size():
				continue
			var kingdom: Dictionary = CampaignState.kingdoms[realm_index]
			if not bool(kingdom.get("alive", true)):
				continue
			realm_name = str(kingdom.get("name", "Держава %d" % (realm_index + 1)))
			standard = GameIconCatalogScript.kingdom_standard_icon(realm_index)
		if realm_name.strip_edges().is_empty():
			continue
		result.append({
			"owner_index": realm_index,
			"name": realm_name,
			"cell": best_cells[realm_index],
			"color": _get_live_world_faction_color(realm_index),
			"standard": standard,
			"is_player": is_player,
			"territory_cells": cell_counts[realm_index],
		})
	# Larger realms get first choice of non-overlapping label positions.
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("territory_cells", 0)) > int(b.get("territory_cells", 0))
	)
	return result


func _append_live_world_dashed_line(
		points: PackedVector2Array,
		colors: PackedColorArray,
		start_point: Vector2,
		finish_point: Vector2,
		color: Color,
		dash_length: float
) -> void:
	var delta := finish_point - start_point
	var distance := delta.length()
	if distance <= 0.001:
		return
	var direction := delta / distance
	var cursor := 0.0
	while cursor < distance:
		var segment_end := minf(distance, cursor + dash_length * 0.58)
		_append_live_world_line(points, colors, start_point + direction * cursor, start_point + direction * segment_end, color)
		cursor += dash_length


func _append_live_world_circle(
		points: PackedVector2Array,
		colors: PackedColorArray,
		center: Vector2,
		radius: float,
		color: Color
) -> void:
	var previous := center + Vector2(radius, 0.0)
	for index in range(1, 25):
		var angle := TAU * float(index) / 24.0
		var next := center + Vector2(cos(angle), sin(angle)) * radius
		_append_live_world_line(points, colors, previous, next, color)
		previous = next


func _update_live_world_camera_layers() -> void:
	_update_live_world_camera_layers_internal(true)


func _update_live_world_camera_layers_for_flight() -> void:
	_update_live_world_camera_layers_internal(false)


func _update_live_world_camera_layers_internal(allow_cache_updates: bool, force_detail_cache: bool = false) -> void:
	if not AppSession.live_world_mode:
		return
	var viewport_size := get_viewport_rect().size
	var screen_origin := viewport_size * 0.5 - _camera_center_world * _map_zoom
	var camera_scale := Vector2.ONE * _map_zoom
	# These are five stable retained layers. Do not construct a temporary Array
	# while applying pan/zoom every frame.
	if is_instance_valid(_live_world_fill_layer):
		_live_world_fill_layer.position = screen_origin
		_live_world_fill_layer.scale = camera_scale
		_live_world_fill_layer.call("set_camera_zoom", _map_zoom)
	if is_instance_valid(_live_world_border_layer):
		_live_world_border_layer.position = screen_origin
		_live_world_border_layer.scale = camera_scale
		_live_world_border_layer.call("set_camera_zoom", _map_zoom)
	if is_instance_valid(_live_world_road_layer):
		_live_world_road_layer.position = screen_origin
		_live_world_road_layer.scale = camera_scale
		_live_world_road_layer.call("set_camera_zoom", _map_zoom)
	if is_instance_valid(_live_world_coast_layer):
		_live_world_coast_layer.position = screen_origin
		_live_world_coast_layer.scale = camera_scale
		_live_world_coast_layer.call("set_camera_zoom", _map_zoom)
	if is_instance_valid(_live_world_diplomacy_layer):
		_live_world_diplomacy_layer.position = screen_origin
		_live_world_diplomacy_layer.scale = camera_scale
		_live_world_diplomacy_layer.call("set_camera_zoom", _map_zoom)
	if allow_cache_updates and _live_world_map_layer == "military":
		_invalidate_live_world_war_front_cache()
	if is_instance_valid(_live_world_army_motion_layer):
		if allow_cache_updates:
			_live_world_army_motion_layer.call("refresh_motion")
		else:
			_live_world_army_motion_layer.queue_redraw()
	if is_instance_valid(_live_world_road_layer):
		_live_world_road_layer.visible = _map_zoom >= 0.32
	if is_instance_valid(_live_world_coast_layer):
		_live_world_coast_layer.visible = _map_zoom >= 0.28
	if is_instance_valid(_live_world_diplomacy_layer):
		_live_world_diplomacy_layer.visible = _live_world_map_layer == "diplomatic"
	if is_instance_valid(_hex_tileset_renderer):
		if allow_cache_updates and _hex_tileset_renderer.has_method("set_live_world_camera"):
			_hex_tileset_renderer.call("set_live_world_camera", _map_zoom, _camera_center_world, viewport_size)
		elif not allow_cache_updates and _hex_tileset_renderer.has_method("set_live_world_camera_transform_only"):
			_hex_tileset_renderer.call("set_live_world_camera_transform_only", _map_zoom, _camera_center_world, viewport_size)
	if allow_cache_updates and not _live_world_turn_commit_active:
		_refresh_live_world_detail_visibility_cache(force_detail_cache)


func _settlement_visual_key(owner_id: int, cell: Vector2i) -> String:
	return "%d:%d:%d" % [owner_id, cell.x, cell.y]


func _track_live_world_settlement_level_changes() -> void:
	var now_usec := Time.get_ticks_usec()
	if not _live_world_settlement_level_snapshot_initialized:
		for city_value in CampaignState.cities:
			if not city_value is Dictionary:
				continue
			var cell := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
			var key := _settlement_visual_key(-1, cell)
			_live_world_settlement_level_snapshot[key] = CityDevelopmentCatalogScript.get_city_level(int(city_value.get("population", 1)))
		for kingdom_index in range(CampaignState.kingdoms.size()):
			var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
			for city_value in kingdom.get("cities", []):
				if not city_value is Dictionary:
					continue
				var cell := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
				var key := _settlement_visual_key(kingdom_index, cell)
				_live_world_settlement_level_snapshot[key] = CityDevelopmentCatalogScript.get_city_level(int(city_value.get("population", 1)))
		_live_world_settlement_level_snapshot_initialized = true
		return

	for city_value in CampaignState.cities:
		if not city_value is Dictionary:
			continue
		var cell := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
		var key := _settlement_visual_key(-1, cell)
		_register_live_world_settlement_level(key, CityDevelopmentCatalogScript.get_city_level(int(city_value.get("population", 1))), now_usec)
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		for city_value in kingdom.get("cities", []):
			if not city_value is Dictionary:
				continue
			var cell := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
			var key := _settlement_visual_key(kingdom_index, cell)
			_register_live_world_settlement_level(key, CityDevelopmentCatalogScript.get_city_level(int(city_value.get("population", 1))), now_usec)


func _register_live_world_settlement_level(key: String, level: int, now_usec: int) -> void:
	var previous_level := int(_live_world_settlement_level_snapshot.get(key, 0))
	if previous_level > 0 and level > previous_level:
		if not _live_world_settlement_flash_deadlines_usec.has(key):
			_live_world_settlement_flash_keys.append(key)
		_live_world_settlement_flash_deadlines_usec[key] = now_usec + 700000
		_live_world_settlement_flash_draw_records_dirty = true
		_set_map_process_enabled(true)
		if is_instance_valid(_live_world_army_motion_layer):
			_live_world_army_motion_layer.call("refresh_motion")
	_live_world_settlement_level_snapshot[key] = level


func _get_settlement_level_flash_strength(key: String) -> float:
	if key.is_empty() or not _live_world_settlement_flash_deadlines_usec.has(key):
		return 0.0
	var remaining_usec := int(_live_world_settlement_flash_deadlines_usec[key]) - Time.get_ticks_usec()
	return clampf(float(remaining_usec) / 700000.0, 0.0, 1.0)


func _update_live_world_settlement_flashes() -> bool:
	if _live_world_settlement_flash_keys.is_empty():
		return false
	var now_usec := Time.get_ticks_usec()
	var index := 0
	var active := false
	var expired := false
	while index < _live_world_settlement_flash_keys.size():
		var key := _live_world_settlement_flash_keys[index]
		if now_usec >= int(_live_world_settlement_flash_deadlines_usec.get(key, 0)):
			_live_world_settlement_flash_deadlines_usec.erase(key)
			_live_world_settlement_flash_keys.remove_at(index)
			_live_world_settlement_flash_draw_records_dirty = true
			expired = true
		else:
			active = true
			index += 1
	if expired and is_instance_valid(_live_world_army_motion_layer):
		_live_world_army_motion_layer.call("refresh_motion")
	return active


func _live_world_detail_sources_signature() -> int:
	# A committed observer turn is the authoritative detail-source revision.
	# This avoids building a long string by walking every city and improvement.
	return _live_world_detail_sources_revision


func set_live_world_army_motion_transitions(previous_positions: Dictionary, next_positions: Dictionary, duration_seconds: float) -> void:
	if not AppSession.live_world_mode:
		return
	var now_usec := Time.get_ticks_usec()
	var expired_keys: Array[String] = []
	for existing_key in _live_world_army_motion.keys():
		if not next_positions.has(existing_key):
			expired_keys.append(str(existing_key))
	for key in expired_keys:
		_live_world_army_motion.erase(key)
	var duration_usec := maxi(120000, roundi(clampf(duration_seconds, 0.12, 2.0) * 1000000.0))
	var motion_changed := not expired_keys.is_empty()
	for key_value in next_positions.keys():
		var key := str(key_value)
		var next_cell_value: Variant = next_positions[key_value]
		if not next_cell_value is Vector2i:
			continue
		var next_cell: Vector2i = next_cell_value
		var previous_cell_value: Variant = previous_positions.get(key, next_cell)
		if not previous_cell_value is Vector2i:
			continue
		var previous_cell: Vector2i = previous_cell_value
		if previous_cell == next_cell:
			# A preceding animation may still be in flight when a no-move turn
			# commits. Keep it running rather than snapping to the logical cell.
			continue
		var from_world := _hex_world_position(previous_cell)
		if _live_world_army_motion.has(key):
			from_world = _get_live_world_army_world_position(key, previous_cell)
		var to_world := _hex_world_position(next_cell)
		if from_world.distance_squared_to(to_world) <= 0.0001:
			continue
		_live_world_army_motion[key] = {
			"from_world": from_world,
			"to_world": to_world,
			"start_usec": now_usec,
			"duration_usec": duration_usec,
		}
		motion_changed = true
	if motion_changed:
		_live_world_army_motion_draw_records_dirty = true
		# Start one lightweight processing loop; it will stop itself only after
		# all animation and cache work has completed.
		_set_map_process_enabled(true)
		if is_instance_valid(_live_world_army_motion_layer):
			_live_world_army_motion_layer.call("refresh_motion")
		queue_redraw()


func _get_live_world_army_world_position(key: String, fallback_cell: Vector2i) -> Vector2:
	if not _live_world_army_motion.has(key):
		return _hex_world_position(fallback_cell)
	var motion: Dictionary = _live_world_army_motion[key]
	var from_world: Vector2 = motion.get("from_world", _hex_world_position(fallback_cell))
	var to_world: Vector2 = motion.get("to_world", _hex_world_position(fallback_cell))
	var duration_usec := maxi(1, int(motion.get("duration_usec", 1)))
	var elapsed_usec := maxi(0, Time.get_ticks_usec() - int(motion.get("start_usec", 0)))
	var progress := clampf(float(elapsed_usec) / float(duration_usec), 0.0, 1.0)
	# Smoothstep eases acceleration and arrival while leaving the campaign's
	# authoritative hex position untouched.
	var eased_progress := progress * progress * (3.0 - 2.0 * progress)
	return from_world.lerp(to_world, eased_progress)


func _get_live_world_army_display_center(key: String, logical_cell: Vector2i) -> Vector2:
	var world_position := _get_live_world_army_world_position(key, logical_cell)
	return get_viewport_rect().size * 0.5 + (world_position - _camera_center_world) * _map_zoom


func _update_live_world_army_motion() -> bool:
	if _live_world_army_motion.is_empty():
		return false
	var now_usec := Time.get_ticks_usec()
	_live_world_army_motion_completed_keys.clear()
	for key_value in _live_world_army_motion:
		var motion: Dictionary = _live_world_army_motion[key_value]
		var duration_usec := maxi(1, int(motion.get("duration_usec", 1)))
		if now_usec - int(motion.get("start_usec", 0)) >= duration_usec:
			_live_world_army_motion_completed_keys.append(str(key_value))
	for key in _live_world_army_motion_completed_keys:
		_live_world_army_motion.erase(key)
	if not _live_world_army_motion_completed_keys.is_empty():
		_live_world_army_motion_draw_records_dirty = true
		if is_instance_valid(_live_world_army_motion_layer):
			_live_world_army_motion_layer.call("refresh_motion")
		# One base-map redraw restores completed armies at their authoritative cells.
		queue_redraw()
	return not _live_world_army_motion.is_empty()


func has_live_world_army_motion() -> bool:
	return not _live_world_army_motion.is_empty()


func _get_live_world_army_motion_draw_records() -> Array[Dictionary]:
	if _live_world_army_motion_draw_records_dirty:
		_rebuild_live_world_army_motion_draw_records()
	return _live_world_army_motion_draw_records_cache


func _rebuild_live_world_army_motion_draw_records() -> void:
	_live_world_army_motion_draw_records_cache.clear()
	_live_world_army_motion_draw_records_dirty = false
	if not AppSession.live_world_mode or _live_world_army_motion.is_empty():
		return
	for key_value in _live_world_army_motion:
		var key := str(key_value)
		if key.begins_with("kingdom:"):
			var kingdom_index := int(key.trim_prefix("kingdom:"))
			if kingdom_index < 0 or kingdom_index >= CampaignState.kingdoms.size():
				continue
			var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
			var army_value: Variant = kingdom.get("army", [])
			if not bool(kingdom.get("alive", true)) or not army_value is Array or (army_value as Array).is_empty():
				continue
			var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
			if not WorldGeneratorScript.is_inside_world(army_cell):
				continue
			_live_world_army_motion_draw_records_cache.append({
				"key": key,
				"cell": army_cell,
				"color": _kingdom_color(kingdom_index),
				"letter": str(kingdom_index + 1),
				"standard": _get_cached_kingdom_standard_texture(kingdom_index),
				"army_size": army_value.size(),
			})
		elif key.begins_with("player:"):
			var army_id := key.trim_prefix("player:")
			for army_index in range(CampaignState.player_armies.size()):
				var army_record: Dictionary = CampaignState.player_armies[army_index]
				if str(army_record.get("id", "player_%d" % army_index)) != army_id:
					continue
				var units_value: Variant = army_record.get("units", [])
				if not units_value is Array or (units_value as Array).is_empty():
					break
				var army_cell := WorldGeneratorScript.array_to_cell(army_record.get("cell", []), Vector2i(9999, 9999))
				if not WorldGeneratorScript.is_inside_world(army_cell):
					break
				var is_selected := army_id == CampaignState.selected_player_army_id
				_live_world_army_motion_draw_records_cache.append({
					"key": key,
					"cell": army_cell,
					"color": PLAYER_TEAM_COLOR if is_selected else PLAYER_TEAM_COLOR.darkened(0.20),
					"letter": "P" if is_selected else str(army_index + 1),
					"standard": _player_faction_standard_texture,
					"army_size": units_value.size(),
				})
				break


func _has_live_world_settlement_flashes() -> bool:
	return not _live_world_settlement_flash_keys.is_empty()


func _get_live_world_settlement_flash_draw_records() -> Array[Dictionary]:
	if _live_world_settlement_flash_draw_records_dirty:
		_rebuild_live_world_settlement_flash_draw_records()
	return _live_world_settlement_flash_draw_records_cache


func _rebuild_live_world_settlement_flash_draw_records() -> void:
	_live_world_settlement_flash_draw_records_cache.clear()
	_live_world_settlement_flash_draw_records_dirty = false
	if not AppSession.live_world_mode or _live_world_settlement_flash_keys.is_empty():
		return
	for flash_key in _live_world_settlement_flash_keys:
		var record_index := int(_live_world_city_draw_record_indices.get(flash_key, -1))
		if record_index < 0 or record_index >= _live_world_city_draw_records.size():
			continue
		var record: Dictionary = _live_world_city_draw_records[record_index]
		var cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
		if not _is_map_cell_explored(cell):
			continue
		var city_level := int(record.get("development_level", 1))
		var is_capital := bool(record.get("is_capital", false))
		var level_scale := 1.0 if city_level == 1 else (1.16 if city_level == 2 else 1.32)
		_live_world_settlement_flash_draw_records_cache.append({
			"key": flash_key,
			"cell": cell,
			"base_marker_scale": (1.0 if is_capital else 0.84) * level_scale,
		})


func _should_show_live_world_settlement_detail() -> bool:
	return StrategicMapDetailsScript.should_show_settlement_detail(_map_zoom, true)


func notify_live_world_state_changed() -> void:
	if not AppSession.live_world_mode:
		return
	# The world clock advances every turn, but map data revisions advance only
	# when the corresponding visual data differs from the previous committed state.
	var cities_changed := _live_world_last_notified_cities_revision != CampaignState.live_world_revision_cities
	var outposts_changed := _live_world_last_notified_outposts_revision != CampaignState.live_world_revision_outposts
	var ownership_changed := _live_world_last_notified_ownership_revision != CampaignState.live_world_revision_ownership
	var geometry_changed := _live_world_last_notified_geometry_revision != CampaignState.live_world_revision_detail_geometry
	var neutral_changed := _live_world_last_notified_neutral_revision != CampaignState.live_world_revision_neutral_locations
	var armies_changed := _live_world_last_notified_armies_revision != CampaignState.live_world_revision_armies
	var diplomacy_changed := _live_world_last_notified_diplomacy_revision != CampaignState.live_world_revision_diplomacy
	var trade_routes_changed := _live_world_last_notified_trade_routes_revision != CampaignState.live_world_revision_trade_routes
	var economy_changed := _live_world_last_notified_economy_revision != CampaignState.live_world_revision_economy
	if cities_changed or outposts_changed or ownership_changed or geometry_changed or neutral_changed or armies_changed or diplomacy_changed or trade_routes_changed or economy_changed:
		_live_world_dynamic_state_revision += 1

	_live_world_last_notified_cities_revision = CampaignState.live_world_revision_cities
	_live_world_last_notified_outposts_revision = CampaignState.live_world_revision_outposts
	_live_world_last_notified_ownership_revision = CampaignState.live_world_revision_ownership
	_live_world_last_notified_geometry_revision = CampaignState.live_world_revision_detail_geometry
	_live_world_last_notified_neutral_revision = CampaignState.live_world_revision_neutral_locations
	_live_world_last_notified_armies_revision = CampaignState.live_world_revision_armies
	_live_world_last_notified_diplomacy_revision = CampaignState.live_world_revision_diplomacy
	_live_world_last_notified_trade_routes_revision = CampaignState.live_world_revision_trade_routes
	_live_world_last_notified_economy_revision = CampaignState.live_world_revision_economy

	var details_changed := cities_changed or outposts_changed or neutral_changed
	if details_changed:
		_live_world_detail_sources_revision += 1
		_live_world_detail_draw_cache_dirty = true
		_live_world_settlement_flash_draw_records_dirty = true
		if not _live_world_detail_draw_cache_building:
			_live_world_detail_draw_cache_generation += 1
		var now_msec := Time.get_ticks_msec()
		var minimum_interval_msec := 1500 if _live_world_simulation_speed_multiplier >= 2.0 else 300
		_live_world_detail_cache_not_before_msec = maxi(
			_live_world_detail_cache_not_before_msec,
			maxi(now_msec + 250, _live_world_detail_cache_last_started_msec + minimum_interval_msec)
		)
		if cities_changed:
			_track_live_world_settlement_level_changes()
			_live_world_city_label_layout_dirty = true
	if geometry_changed:
		_live_world_detail_visibility_dirty = true
		if _live_world_detail_visibility_building:
			_live_world_detail_visibility_pending_revision = true
		else:
			_live_world_detail_visibility_generation += 1
		var visibility_delay := maxi(Time.get_ticks_msec() + 250, _live_world_detail_cache_last_started_msec + 250)
		_live_world_detail_cache_not_before_msec = maxi(_live_world_detail_cache_not_before_msec, visibility_delay)
	if ownership_changed:
		_live_world_realm_label_layout_dirty = true
	if armies_changed or diplomacy_changed:
		_refresh_live_world_military_visual_cache()
		_invalidate_live_world_war_front_cache()
		if is_instance_valid(_live_world_army_motion_layer):
			_live_world_army_motion_layer.call("refresh_motion")
	_set_map_process_enabled(true)
	# This call compares only revision numbers and queues any static layer that
	# really changed. An active build is never cancelled or restarted here.
	_refresh_live_world_static_layers_if_needed()
	queue_redraw()


func set_live_world_simulation_speed(multiplier: float) -> void:
	_live_world_simulation_speed_multiplier = clampf(multiplier, 1.0, 4.0)


func set_live_world_turn_commit_active(active: bool) -> void:
	_live_world_turn_commit_active = active
	if not active:
		var not_before := Time.get_ticks_msec() + 250
		if _live_world_detail_draw_cache_dirty:
			_live_world_detail_cache_not_before_msec = maxi(_live_world_detail_cache_not_before_msec, not_before)
		if _live_world_static_cache_request_pending:
			_live_world_static_cache_not_before_msec = maxi(_live_world_static_cache_not_before_msec, not_before)
		_set_map_process_enabled(true)


func get_live_world_heavy_cache_recent_work_ms() -> float:
	# Consume the cache CPU accumulated since the previous completed turn. The
	# adaptive scheduler can then charge the real cache cost to that turn once.
	var elapsed_ms := float(_live_world_heavy_cache_work_window_usec) / 1000.0
	_live_world_heavy_cache_work_window_usec = 0
	_live_world_heavy_cache_work_window_started_msec = Time.get_ticks_msec()
	return elapsed_ms


func is_live_world_cache_rebuilding() -> bool:
	# Matches the status label in PerfOverlay: static map or detail draw cache.
	return _live_world_cache_build_running or _live_world_detail_draw_cache_building


func notify_live_world_ownership_changed() -> void:
	# Compatibility alias retained for existing callers and external integrations.
	notify_live_world_state_changed()


func is_live_world_map_in_motion() -> bool:
	return _map_motion_active or _live_world_pending_pan.length_squared() > 0.0001 or _live_world_has_pending_zoom or _live_world_pending_double_tap

func get_performance_cost_tracker() -> RefCounted:
	return _performance_tracker


func _record_performance_sample(scope_name: String, started_usec: int) -> void:
	var elapsed_usec := Time.get_ticks_usec() - started_usec
	if scope_name in [
		"Карта · кэш, фрагмент",
		"Карта · кэш владения, фрагмент",
		"Карта · кэш деталей, фрагмент",
		"Карта · кэш видимости, фрагмент",
	]:
		if _live_world_heavy_cache_work_window_started_msec <= 0:
			_live_world_heavy_cache_work_window_started_msec = Time.get_ticks_msec()
		_live_world_heavy_cache_work_window_usec += elapsed_usec
	if _performance_tracker != null:
		_performance_tracker.call("record_usec", scope_name, elapsed_usec)


func get_live_world_terrain_cache_stats() -> Dictionary:
	if is_instance_valid(_hex_tileset_renderer) and _hex_tileset_renderer.has_method("get_live_world_terrain_cache_stats"):
		var stats_value: Variant = _hex_tileset_renderer.call("get_live_world_terrain_cache_stats")
		if stats_value is Dictionary:
			return stats_value
	return {}


func get_live_world_cached_layer_stats() -> Dictionary:
	return {
		"cached_polygon_count": _live_world_cached_polygon_count,
		"cached_fill_cell_count": _live_world_cached_fill_cell_count,
		"fill_draw_calls": _live_world_fill_layer.call("get_fill_draw_call_count") if is_instance_valid(_live_world_fill_layer) else 0,
		"fill_texture_size": _live_world_fill_layer.call("get_fill_texture_size") if is_instance_valid(_live_world_fill_layer) else Vector2i.ZERO,
		"world_cache_cells": _live_world_visible_cache_cell_count if AppSession.live_world_mode else 0,
		"visible_cache_cells": _live_world_visible_cache_cell_count if AppSession.live_world_mode else 0,
		"static_cache_rebuild_count": _live_world_static_cache_rebuild_count,
		"static_cache_building": _live_world_cache_build_running,
		"dynamic_state_revision": _live_world_dynamic_state_revision,
		"fill_revision": _live_world_fill_layer.call("get_geometry_revision") if is_instance_valid(_live_world_fill_layer) else 0,
		"border_revision": _live_world_border_layer.call("get_geometry_revision") if is_instance_valid(_live_world_border_layer) else 0,
		"road_revision": _live_world_road_layer.call("get_geometry_revision") if is_instance_valid(_live_world_road_layer) else 0,
		"coast_revision": _live_world_coast_layer.call("get_geometry_revision") if is_instance_valid(_live_world_coast_layer) else 0,
		"diplomacy_revision": _live_world_diplomacy_layer.call("get_geometry_revision") if is_instance_valid(_live_world_diplomacy_layer) else 0,
		"border_line_vertices": _live_world_border_layer.call("get_line_vertex_count") if is_instance_valid(_live_world_border_layer) else 0,
		"border_line_groups": _live_world_border_layer.call("get_line_group_count") if is_instance_valid(_live_world_border_layer) else 0,
		"border_antialiased_groups": _live_world_border_layer.call("get_antialiased_line_group_count") if is_instance_valid(_live_world_border_layer) else 0,
		"border_circle_markers": _live_world_border_layer.call("get_circle_marker_count") if is_instance_valid(_live_world_border_layer) else 0,
		"road_line_vertices": _live_world_road_layer.call("get_line_vertex_count") if is_instance_valid(_live_world_road_layer) else 0,
		"coast_line_vertices": _live_world_coast_layer.call("get_line_vertex_count") if is_instance_valid(_live_world_coast_layer) else 0,
		"diplomacy_line_vertices": _live_world_diplomacy_layer.call("get_line_vertex_count") if is_instance_valid(_live_world_diplomacy_layer) else 0,
		"diplomacy_marker_count": _live_world_diplomacy_layer.call("get_circle_marker_count") if is_instance_valid(_live_world_diplomacy_layer) else 0,
	}


func _restore_selection_after_scene_return() -> void:
	# CampaignState keeps the selected army and active city across scene changes.
	# Re-enable map movement after a tactical scene recreates this Node2D.
	var selected_army: Dictionary = CampaignState.get_player_army_at(CampaignState.player_cell)
	_army_selected = not selected_army.is_empty() and not CampaignState.player_units.is_empty()


func _resume_pending_city_defense_if_needed() -> void:
	if CampaignState.is_campaign_finished():
		_show_campaign_end_screen()
		return
	if CampaignState.resume_pending_player_city_defense_battle():
		get_tree().change_scene_to_file("res://scenes/combat_test.tscn")
	elif CampaignState.is_campaign_finished():
		_show_campaign_end_screen()


func _draw() -> void:
	var draw_started_usec: int = Time.get_ticks_usec()
	if not AppSession.live_world_mode:
		# Campaign map redraws are event-driven. Inspect the tier snapshot here so
		# a city promotion also receives its one-shot visual flash outside Live World.
		_track_live_world_settlement_level_changes()
	if AppSession.live_world_mode:
		# Static world layers move by transform. Cached dynamic markers remain
		# visible during gestures, so they do not pop back in after the gesture.
		_live_world_fast_cell_draw_count = 0
		if _map_motion_active:
			_live_world_fast_motion_draw_count += 1
		_live_world_last_visible_cell_count = _live_world_visible_cache_cell_count
		_live_world_full_draw_count += 1
		_live_world_cached_cell_step = _live_world_draw_cell_step()
	else:
		_cells = _get_visible_map_cells()
		_live_world_last_visible_cell_count = _cells.size()
		_refresh_owner_lookup()

	if not AppSession.live_world_mode:
		for cell_value in _cells:
			var cell: Vector2i = cell_value
			var center: Vector2 = _hex_center(cell)
			var owner_id: int = int(_owner_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
			var overlay: Color = _get_campaign_owner_overlay_color(owner_id)
			if not _is_map_cell_visible(cell):
				overlay = Color(0.012, 0.020, 0.025, 0.28)
			if overlay.a > 0.0:
				draw_colored_polygon(_hex_points_scaled(center, 1), overlay)

	if not AppSession.live_world_mode and is_instance_valid(_hex_tileset_renderer):
		_hex_tileset_renderer.set_map_tiles(
			_cells,
			_map_zoom,
			_camera_center_world,
			get_viewport_rect().size
		)

	if not AppSession.live_world_mode:
		_draw_hex_grid()
		_draw_coastlines()
		_draw_roads()
		_draw_province_improvements()
		_draw_neutral_locations()
		_draw_territory_borders()
	else:
		# The high-zoom cell grid remains a viewport detail, so it is drawn only
		# on the settled pass; the retained ownership/border/road/coast layers
		# above it are independent of camera position.
		if _map_zoom >= 1.15:
			_draw_hex_grid()
		if not _map_motion_active and _map_zoom >= LiveWorldMapVisualCatalogScript.ZOOM_SHOW_PROVINCE_IMPROVEMENTS:
			var improvements_started_usec: int = Time.get_ticks_usec()
			_draw_province_improvements()
			_record_performance_sample("Карта · улучшения провинций", improvements_started_usec)
		else:
			_live_world_last_province_improvement_count = 0
		if not _map_motion_active and _map_zoom >= LiveWorldMapVisualCatalogScript.ZOOM_SHOW_NEUTRAL_LOCATIONS:
			var neutral_started_usec: int = Time.get_ticks_usec()
			_draw_neutral_locations()
			_record_performance_sample("Карта · нейтральные объекты", neutral_started_usec)
		else:
			_live_world_last_neutral_location_count = 0

	# Explored cities remain on the map as remembered locations. Enemy armies,
	# unlike cities, are shown only while currently inside the player's sight.
	var marker_pass_started_usec: int = Time.get_ticks_usec()
	var campaign_defense_marker_budget: Dictionary = {"walls": 0, "sieges": 0}
	_live_world_last_city_marker_count = 0
	_live_world_last_outpost_marker_count = 0
	_live_world_last_army_marker_count = 0
	if AppSession.live_world_mode:
		if _map_motion_active:
			_draw_live_world_motion_markers()
		elif _map_zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS:
			_draw_live_world_overview_city_markers()
		else:
			_draw_live_world_cached_city_outpost_markers()
	else:
		for city_index in range(CampaignState.cities.size()):
			var city_data: Dictionary = CampaignState.cities[city_index]
			var cell: Vector2i = WorldGeneratorScript.array_to_cell(city_data.get("cell", []))
			var center := _hex_center(cell)
			if _is_map_cell_explored(cell) and _point_is_visible(center, 156.0 * _map_zoom):
				_live_world_last_city_marker_count += 1
				var player_people_id: String = _player_faction_people_id_cache
				var development_level: int = CityDevelopmentCatalogScript.get_city_level(int(city_data.get("population", 1)))
				_draw_city_marker(center, PLAYER_TEAM_COLOR, LiveWorldMapVisualCatalogScript.is_capital_city(city_data, city_index, true, CampaignState.player_capital_cell), true, 1, player_people_id, development_level)
				_draw_campaign_city_defense_markers(center, city_data, campaign_defense_marker_budget)
				if _should_show_city_labels(city_index, LiveWorldMapVisualCatalogScript.is_capital_city(city_data, city_index, true, CampaignState.player_capital_cell)):
					_draw_city_label(center, str(city_data.get("name", "Поселение")), PLAYER_TEAM_COLOR)

		for outpost_data in CampaignState.outposts:
			var outpost_cell: Vector2i = WorldGeneratorScript.array_to_cell(outpost_data.get("cell", []), Vector2i(9999, 9999))
			var outpost_center: Vector2 = _hex_center(outpost_cell)
			if _is_map_cell_explored(outpost_cell) and _point_is_visible(outpost_center, 30.0 * _map_zoom):
				_live_world_last_outpost_marker_count += 1
				_draw_outpost_marker(
					outpost_center,
					PLAYER_TEAM_COLOR,
					_player_faction_standard_texture
				)
				if not _map_motion_active and _map_zoom >= 0.55:
					_draw_city_label(outpost_center, str(outpost_data.get("name", "Застава")), Color(0.95, 0.78, 0.36))

		for kingdom_index in range(CampaignState.kingdoms.size()):
			var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
			var faction_color: Color = _kingdom_color(kingdom_index)
			var map_faction_value: Variant = kingdom.get("faction", {})
			var map_faction_record: Dictionary = map_faction_value if map_faction_value is Dictionary else {}
			var map_people_id := str(map_faction_record.get("people_id", "stoneborn"))
			var ai_standard_texture := _get_cached_kingdom_standard_texture(kingdom_index)
			var kingdom_cities: Array = kingdom.get("cities", [])
			for city_index in range(kingdom_cities.size()):
				var city_data: Dictionary = kingdom_cities[city_index]
				var cell := WorldGeneratorScript.array_to_cell(city_data.get("cell", []))
				var center: Vector2 = _hex_center(cell)
				if _is_map_cell_explored(cell) and _point_is_visible(center, 156.0 * _map_zoom):
					_live_world_last_city_marker_count += 1
					var remembered_color := faction_color if _is_map_cell_visible(cell) else faction_color.darkened(0.34)
					var development_level := CityDevelopmentCatalogScript.get_city_level(int(city_data.get("population", 1)))
					_draw_city_marker(center, remembered_color, LiveWorldMapVisualCatalogScript.is_capital_city(city_data, city_index), false, kingdom_index + 2, map_people_id, development_level)
					_draw_campaign_city_defense_markers(center, city_data, campaign_defense_marker_budget)
					if _should_show_city_labels(city_index, LiveWorldMapVisualCatalogScript.is_capital_city(city_data, city_index)):
						_draw_city_label(center, str(city_data.get("name", "Поселение")), remembered_color)
			var ai_outposts: Array = kingdom.get("outposts", [])
			for outpost_data in ai_outposts:
				if not outpost_data is Dictionary:
					continue
				var outpost_cell := WorldGeneratorScript.array_to_cell(outpost_data.get("cell", []), Vector2i(9999, 9999))
				var outpost_center := _hex_center(outpost_cell)
				if _is_map_cell_explored(outpost_cell) and _point_is_visible(outpost_center, 30.0 * _map_zoom):
					_live_world_last_outpost_marker_count += 1
					var marker_color := faction_color if _is_map_cell_visible(outpost_cell) else faction_color.darkened(0.34)
					_draw_outpost_marker(
						outpost_center,
						marker_color,
						ai_standard_texture
					)
					if not _map_motion_active and _map_zoom >= 0.55:
						_draw_city_label(outpost_center, str(outpost_data.get("name", "Застава")), marker_color.lightened(0.25))

	# Armies move every turn, so only their static settlement data is cached.
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		var army: Array = kingdom.get("army", [])
		if army.is_empty() or (AppSession.live_world_mode and _map_zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS and army.size() < LiveWorldMapVisualCatalogScript.MIN_LARGE_ARMY_UNITS):
			continue
		var army_key := "kingdom:%d" % kingdom_index
		if not _live_world_army_motion.has(army_key):
			var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []))
			var army_center := _get_live_world_army_display_center(army_key, army_cell)
			if _is_map_cell_visible(army_cell) and _point_is_visible(army_center, 30.0 * _map_zoom):
				_live_world_last_army_marker_count += 1
				if AppSession.live_world_mode and _map_zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS:
					draw_circle(army_center, maxf(2.5, 5.5 * _map_zoom), _kingdom_color(kingdom_index))
				else:
					_draw_army_marker_at(army_center, _kingdom_color(kingdom_index), str(kingdom_index + 1), _get_cached_kingdom_standard_texture(kingdom_index))

	if CampaignState.settler_active:
		var settler_center := _hex_center(CampaignState.settler_cell)
		if _is_map_cell_visible(CampaignState.settler_cell) and _point_is_visible(settler_center, 24.0 * _map_zoom):
			_draw_settler_marker(settler_center)
	for army_index in range(CampaignState.player_armies.size()):
		var army_record: Dictionary = CampaignState.player_armies[army_index]
		var army_units: Variant = army_record.get("units", [])
		if not army_units is Array or army_units.is_empty() or (AppSession.live_world_mode and _map_zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS and (army_units as Array).size() < LiveWorldMapVisualCatalogScript.MIN_LARGE_ARMY_UNITS):
			continue
		var army_cell := WorldGeneratorScript.array_to_cell(army_record.get("cell", []), Vector2i(9999, 9999))
		var army_id := str(army_record.get("id", "player_%d" % army_index))
		var army_key := "player:%s" % army_id
		if not _live_world_army_motion.has(army_key):
			var army_center := _get_live_world_army_display_center(army_key, army_cell)
			if _point_is_visible(army_center, 30.0 * _map_zoom):
				var is_selected := str(army_record.get("id", "")) == CampaignState.selected_player_army_id
				var marker := "P" if is_selected else str(army_index + 1)
				_live_world_last_army_marker_count += 1
				var army_marker_color := PLAYER_TEAM_COLOR if is_selected else PLAYER_TEAM_COLOR.darkened(0.20)
				if AppSession.live_world_mode and _map_zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS:
					draw_circle(army_center, maxf(2.5, 5.5 * _map_zoom), army_marker_color)
				else:
					_draw_army_marker_at(army_center, army_marker_color, marker, _player_faction_standard_texture)

	_record_performance_sample("Карта · маркеры городов и армий", marker_pass_started_usec)
	if AppSession.live_world_mode and not _map_motion_active:
		var realm_labels_started_usec: int = Time.get_ticks_usec()
		_draw_live_world_realm_labels()
		_record_performance_sample("Карта · подписи держав", realm_labels_started_usec)
	if AppSession.live_world_mode and WorldGeneratorScript.is_inside_world(_live_world_selected_cell):
		var selected_center := _hex_center(_live_world_selected_cell)
		_fill_hex_points(selected_center, _selected_hex_points_buffer)
		draw_colored_polygon(_selected_hex_points_buffer, Color(0.96, 0.78, 0.34, 0.10))
		draw_polyline(_closed_polygon(_selected_hex_points_buffer), Color("#f5d17b"), maxf(1.8, 3.2 * _map_zoom), true)

	if _army_selected:
		for offset in NEIGHBOR_OFFSETS:
			var neighbor: Vector2i = CampaignState.player_cell + offset
			if _is_traversable(neighbor) and CampaignState.get_kingdom_index_at_army(neighbor) < 0:
				_fill_hex_points(_hex_center(neighbor), _movement_hex_points_buffer)
				draw_colored_polygon(_movement_hex_points_buffer, Palette.MAP_MOVE_FILL)
				draw_polyline(_closed_polygon(_movement_hex_points_buffer), Palette.MAP_MOVE_BORDER, maxf(1.0, 2.3 * _map_zoom), true)

	if AppSession.live_world_mode and _live_world_legend_visible and not _map_motion_active:
		var legend_started_usec: int = Time.get_ticks_usec()
		_draw_live_world_layer_legend()
		_record_performance_sample("UI · легенда карты", legend_started_usec)
		_live_world_last_draw_usec = Time.get_ticks_usec() - draw_started_usec
		if not _map_motion_active:
			_live_world_last_full_draw_usec = _live_world_last_draw_usec
	else:
		_live_world_last_draw_usec = Time.get_ticks_usec() - draw_started_usec
	_record_performance_sample("Карта · _draw", draw_started_usec)



func _rebuild_live_world_realm_label_layout_cache(safe_rect: Rect2) -> void:
	_live_world_realm_label_layout_cache.clear()
	var font := ThemeDB.fallback_font
	var font_size := 12
	var label_height := 28.0
	var occupied_rects: Array[Rect2] = []
	for record in _live_world_realm_label_records:
		var cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(cell):
			continue
		var center := _hex_center(cell)
		if not _point_is_visible(center, 100.0):
			continue
		var realm_name := String(record.get("name", ""))
		if realm_name.is_empty():
			continue
		var measured := font.get_string_size(realm_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		var standard := record.get("standard") as Texture2D
		var icon_width := 24.0 if is_instance_valid(standard) else 0.0
		var maximum_label_width := maxf(88.0, minf(196.0, safe_rect.size.x * 0.48))
		var label_width := clampf(measured.x + icon_width + 38.0, 84.0, maximum_label_width)
		var label_rect := Rect2(center - Vector2(label_width * 0.5, 28.0), Vector2(label_width, label_height))
		label_rect.position.x = clampf(label_rect.position.x, safe_rect.position.x + 4.0, maxf(safe_rect.position.x + 4.0, safe_rect.end.x - label_width - 4.0))
		label_rect.position.y = clampf(label_rect.position.y, safe_rect.position.y + 4.0, maxf(safe_rect.position.y + 4.0, safe_rect.end.y - label_height - 4.0))
		var overlaps := false
		for occupied in occupied_rects:
			if label_rect.intersects(occupied):
				overlaps = true
				break
		if overlaps:
			var shifted_rect := label_rect
			shifted_rect.position.y += label_height + 3.0
			if shifted_rect.end.y > safe_rect.end.y - 4.0:
				continue
			var shifted_overlaps := false
			for occupied in occupied_rects:
				if shifted_rect.intersects(occupied):
					shifted_overlaps = true
					break
			if shifted_overlaps:
				continue
			label_rect = shifted_rect
		occupied_rects.append(label_rect)
		var text_x := label_rect.position.x + 8.0
		var icon_rect := Rect2()
		if is_instance_valid(standard):
			icon_rect = Rect2(label_rect.position + Vector2(2.0, 2.0), Vector2(24.0, 24.0))
			text_x = icon_rect.end.x + 4.0
		var available_text_width := maxf(0.0, label_rect.end.x - text_x - 24.0)
		var display_name := realm_name
		if measured.x > available_text_width:
			var low := 0
			var high := realm_name.length()
			while low < high:
				var middle := int((low + high + 1) / 2)
				if font.get_string_size(realm_name.substr(0, middle) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= available_text_width:
					low = middle
				else:
					high = middle - 1
			display_name = realm_name.substr(0, low) + "…" if low > 0 else "…"
		var realm_color: Color = record.get("color", Color.WHITE)
		var motif_points := PackedVector2Array()
		var motif_colors := PackedColorArray()
		var pattern_id := LiveWorldMapVisualCatalogScript.get_realm_pattern_id(int(record.get("owner_index", 0)))
		_append_realm_heraldic_motif(pattern_id, Rect2(label_rect.end - Vector2(20.0, 20.0), Vector2(14.0, 14.0)), motif_points, motif_colors, realm_color.lightened(0.45))
		_live_world_realm_label_layout_cache.append({
			"rect": label_rect,
			"color": realm_color,
			"standard": standard,
			"icon_rect": icon_rect,
			"text_position": Vector2(text_x, label_rect.position.y + (label_height + font.get_ascent(font_size)) * 0.5 - 1.0),
			"text_width": available_text_width,
			"text": display_name,
			"motif_points": motif_points,
			"motif_colors": motif_colors,
		})
	_live_world_realm_label_last_zoom = _map_zoom
	_live_world_realm_label_last_safe_rect = safe_rect
	_live_world_realm_label_layout_dirty = false


func _draw_live_world_realm_labels() -> void:
	if _map_motion_active or _live_world_realm_label_records.is_empty() or _map_zoom < 0.075 or _map_zoom > 0.43:
		return
	var safe_rect := _get_map_safe_viewport_rect()
	if safe_rect.size.x <= 0.0 or safe_rect.size.y <= 0.0:
		safe_rect = Rect2(Vector2.ZERO, get_viewport_rect().size)
	var zoom_changed := _live_world_realm_label_last_zoom < 0.0 or absf(_map_zoom - _live_world_realm_label_last_zoom) >= 0.015
	var safe_changed := safe_rect.position.distance_to(_live_world_realm_label_last_safe_rect.position) > 1.0 or safe_rect.size.distance_to(_live_world_realm_label_last_safe_rect.size) > 1.0
	if zoom_changed or safe_changed:
		_live_world_realm_label_layout_dirty = true
	if _live_world_realm_label_layout_dirty:
		_rebuild_live_world_realm_label_layout_cache(safe_rect)
	var font := ThemeDB.fallback_font
	var font_size := 12
	var heraldic_points := PackedVector2Array()
	var heraldic_colors := PackedColorArray()
	for label_record in _live_world_realm_label_layout_cache:
		var label_rect: Rect2 = label_record.get("rect", Rect2())
		var realm_color: Color = label_record.get("color", Color.WHITE)
		draw_rect(label_rect, Color("#0b1420", 0.91), true)
		draw_rect(label_rect, realm_color.lightened(0.25), false, 1.25)
		var standard := label_record.get("standard") as Texture2D
		if is_instance_valid(standard):
			draw_texture_rect(standard, label_record.get("icon_rect", Rect2()), false, Color.WHITE)
		draw_string(font, label_record.get("text_position", Vector2.ZERO), str(label_record.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, float(label_record.get("text_width", 0.0)), font_size, Color("#f4eddd"))
		var record_points: PackedVector2Array = label_record.get("motif_points", PackedVector2Array())
		var record_colors: PackedColorArray = label_record.get("motif_colors", PackedColorArray())
		heraldic_points.append_array(record_points)
		heraldic_colors.append_array(record_colors)
	if not heraldic_points.is_empty():
		draw_multiline_colors(heraldic_points, heraldic_colors, 1.15, false)


func _append_realm_heraldic_motif(pattern_id: int, rect: Rect2, points: PackedVector2Array, colors: PackedColorArray, color: Color) -> void:
	var segments := LiveWorldMapVisualCatalogScript.get_realm_plaque_motif_segments(pattern_id, rect)
	for index in range(0, segments.size(), 2):
		points.append(segments[index])
		points.append(segments[index + 1])
		colors.append(color)

func _draw_live_world_overview_city_markers() -> void:
	# The distant overview keeps every visible settlement recognizable while
	# avoiding per-city atlas/material switches from the detailed pixel markers.
	for record_index in _live_world_visible_city_indices:
		if record_index < 0 or record_index >= _live_world_city_draw_records.size():
			continue
		var record: Dictionary = _live_world_city_draw_records[record_index]
		var cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
		if not _is_map_cell_explored(cell):
			continue
		var center := _hex_center(cell)
		if not _point_is_visible(center, 156.0 * _map_zoom):
			continue
		_live_world_last_city_marker_count += 1
		var marker_color: Color = record.get("color", PLAYER_TEAM_COLOR)
		if not bool(record.get("is_player", false)) and not _is_map_cell_visible(cell):
			marker_color = marker_color.darkened(0.34)
		var marker_radius := maxf(2.0, (6.0 if bool(record.get("is_capital", false)) else 3.8) * _map_zoom)
		draw_circle(center, marker_radius, marker_color)


func _draw_live_world_motion_markers() -> void:
	# During gestures keep capital and field-army anchors visible without
	# rebuilding all labels, outposts, province icons and neutral POIs.
	var marker_radius := maxf(2.0, 6.0 * _map_zoom)
	var overview := _map_zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS
	for player_city_value in CampaignState.cities:
		if not player_city_value is Dictionary:
			continue
		var player_city: Dictionary = player_city_value
		if not LiveWorldMapVisualCatalogScript.is_capital_city(player_city, int(player_city.get("id", -1)), true, CampaignState.player_capital_cell):
			continue
		var player_cell := WorldGeneratorScript.array_to_cell(player_city.get("cell", []), Vector2i(9999, 9999))
		var player_center := _hex_center(player_cell)
		if _point_is_visible(player_center, marker_radius):
			draw_circle(player_center, marker_radius, PLAYER_TEAM_COLOR)
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		if not bool(kingdom.get("alive", true)):
			continue
		var cities: Array = kingdom.get("cities", [])
		for city_index in range(cities.size()):
			var city_value: Variant = cities[city_index]
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			if not LiveWorldMapVisualCatalogScript.is_capital_city(city, city_index):
				continue
			var capital_cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
			var capital_center := _hex_center(capital_cell)
			if _is_map_cell_explored(capital_cell) and _point_is_visible(capital_center, marker_radius):
				draw_circle(capital_center, marker_radius, _kingdom_color(kingdom_index))
		var army: Array = kingdom.get("army", [])
		if not army.is_empty() and (not overview or army.size() >= LiveWorldMapVisualCatalogScript.MIN_LARGE_ARMY_UNITS):
			var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
			var army_center := _get_live_world_army_display_center("kingdom:%d" % kingdom_index, army_cell)
			if _is_map_cell_visible(army_cell) and _point_is_visible(army_center, marker_radius):
				draw_circle(army_center, maxf(2.0, marker_radius * 0.82), Color("#f4e8c8"))

func _refresh_owner_lookup() -> void:
	var lookup_cells: Array[Vector2i] = []
	var lookup_set: Dictionary = {}
	for cell in _cells:
		if not lookup_set.has(cell):
			lookup_set[cell] = true
			lookup_cells.append(cell)
		for offset in NEIGHBOR_OFFSETS:
			var neighbor := cell + offset
			if not lookup_set.has(neighbor):
				lookup_set[neighbor] = true
				lookup_cells.append(neighbor)
	_owner_lookup = TerritoryCatalogScript.build_owner_lookup(
		lookup_cells,
		CampaignState.cities,
		CampaignState.player_cell,
		CampaignState.player_units,
		CampaignState.kingdoms,
		CampaignState.player_armies,
		CampaignState.outposts
	)


func _live_world_visual_sources_signature() -> String:
	# Revisions are advanced when the detached turn result is committed. This
	# replaces repeated per-turn traversal/stringification of settlement data.
	return "%d:%d:%d:%d" % [
		CampaignState.world_seed,
		CampaignState.world_generation_version,
		WorldGeneratorScript.get_active_world_radius(),
		CampaignState.live_world_revision_ownership,
	]


func _refresh_live_world_visual_cache_if_needed() -> void:
	# A tap may request ownership, but it must never synchronously rebuild all 24k cells.
	var world_signature := "%d:%d:%d" % [
		CampaignState.world_seed,
		CampaignState.world_generation_version,
		WorldGeneratorScript.get_active_world_radius(),
	]
	var signature := _live_world_visual_sources_signature() + "|W:" + world_signature
	if signature == _live_world_visual_cache_signature and not _live_world_visual_owner_lookup.is_empty():
		return
	_refresh_live_world_static_layers_if_needed()


func _refresh_live_world_economy_colors_if_needed() -> void:
	var signature := str(CampaignState.live_world_revision_economy)
	if signature == _live_world_economy_cache_signature and not _live_world_economy_colors.is_empty():
		return
	_refresh_live_world_economy_colors()
	_live_world_economy_cache_signature = signature


func _build_live_world_visual_territories(cells: Array[Vector2i]) -> Dictionary:
	# Live World has no permanent province-ownership simulation yet. For the map
	# overlay only, partition land into nearest-realm influence regions. This is
	# visual cartography and never feeds combat, diplomacy, save data or conquest.
	var sources: Array[Dictionary] = []
	for city_value in CampaignState.cities:
		if not city_value is Dictionary:
			continue
		var city_cell := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.is_inside_world(city_cell):
			sources.append({"cell": city_cell, "owner": TerritoryCatalogScript.OWNER_PLAYER})
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		if not bool(kingdom.get("alive", true)):
			continue
		var cities: Array = kingdom.get("cities", [])
		for city_value in cities:
			if not city_value is Dictionary:
				continue
			var city_cell := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.is_inside_world(city_cell):
				sources.append({"cell": city_cell, "owner": kingdom_index})
	var result: Dictionary = {}
	if sources.is_empty():
		return result

	for cell in cells:
		if not WorldGeneratorScript.is_inside_world(cell):
			continue
		if CampaignState.get_world_terrain(cell) == "water":
			result[cell] = TerritoryCatalogScript.OWNER_UNCLAIMED
			continue
		var best_distance := 2147483647
		var best_owner := TerritoryCatalogScript.OWNER_UNCLAIMED
		var contested := false
		for source in sources:
			var source_cell: Vector2i = source.get("cell", Vector2i(9999, 9999))
			var distance := WorldGeneratorScript.hex_distance(cell, source_cell)
			var owner_id := int(source.get("owner", TerritoryCatalogScript.OWNER_UNCLAIMED))
			if distance < best_distance:
				best_distance = distance
				best_owner = owner_id
				contested = false
			elif distance == best_distance and owner_id != best_owner:
				contested = true
		if best_owner != TerritoryCatalogScript.OWNER_UNCLAIMED:
			result[cell] = TerritoryCatalogScript.OWNER_DISPUTED if contested else best_owner
	return result


func _get_campaign_owner_overlay_color(owner_id: int) -> Color:
	if owner_id == TerritoryCatalogScript.OWNER_PLAYER:
		return Color(PLAYER_TEAM_COLOR.r, PLAYER_TEAM_COLOR.g, PLAYER_TEAM_COLOR.b, 0.075)
	if owner_id >= 0:
		var faction_color := _kingdom_color(owner_id)
		return Color(faction_color.r, faction_color.g, faction_color.b, 0.065)
	if owner_id == TerritoryCatalogScript.OWNER_DISPUTED:
		return Color(0.78, 0.52, 0.18, 0.085)
	return Color(0.0, 0.0, 0.0, 0.0)


func _get_live_world_owner_index(owner_id: int) -> int:
	if owner_id == TerritoryCatalogScript.OWNER_PLAYER:
		return CampaignState.kingdoms.size()
	return owner_id


func _get_live_world_faction_color(owner_index: int) -> Color:
	if owner_index == CampaignState.kingdoms.size():
		return Color("#3e91d1")
	if owner_index < 0:
		return Color("#6b6d72")
	return LIVE_WORLD_REALM_COLORS[posmod(owner_index, LIVE_WORLD_REALM_COLORS.size())]


func _get_live_world_diplomacy_color(owner_index: int) -> Color:
	if owner_index == CampaignState.kingdoms.size():
		return Color("#3e91d1", LIVE_WORLD_DIPLOMATIC_ALPHA)
	if owner_index < 0 or owner_index >= CampaignState.kingdoms.size():
		return Color("#6d7177", LIVE_WORLD_DIPLOMATIC_ALPHA)
	var observer_id := CampaignState.kingdoms.size()
	var record := DiplomacyCatalogScript.get_record(CampaignState.diplomacy_relations, observer_id, owner_index)
	var treaty := str(record.get("treaty", "peace"))
	if treaty == "war":
		return Color("#e34843", LIVE_WORLD_DIPLOMATIC_ALPHA)
	if treaty == "alliance":
		return Color("#35b86c", LIVE_WORLD_DIPLOMATIC_ALPHA)
	if treaty == "trade":
		return Color("#398fdb", LIVE_WORLD_DIPLOMATIC_ALPHA)
	var relation := int(record.get("relation", 0))
	if relation <= -50:
		return Color("#c96a45", LIVE_WORLD_DIPLOMATIC_ALPHA)
	if relation >= 45:
		return Color("#80a94c", LIVE_WORLD_DIPLOMATIC_ALPHA)
	return Color("#c9a54c", LIVE_WORLD_DIPLOMATIC_ALPHA)


func _get_owner_overlay_color(owner_id: int) -> Color:
	if owner_id == TerritoryCatalogScript.OWNER_DISPUTED:
		return Color("#ffc04f", 0.74)
	if owner_id < 0 and owner_id != TerritoryCatalogScript.OWNER_PLAYER:
		return Color(0.0, 0.0, 0.0, 0.0)
	var owner_index := _get_live_world_owner_index(owner_id)
	match _live_world_map_layer:
		"political":
			var political_color := _get_live_world_faction_color(owner_index)
			political_color.a = LIVE_WORLD_POLITICAL_ALPHA
			return political_color
		"military":
			return Color("#465463", 0.30)
		"diplomatic":
			return _get_live_world_diplomacy_color(owner_index)
		"economic":
			var economy_color: Color = _live_world_economy_colors.get(owner_index, Color("#c9a54c"))
			economy_color.a = LIVE_WORLD_ECONOMIC_ALPHA
			return economy_color
	return Color(0.0, 0.0, 0.0, 0.0)


func _refresh_live_world_economy_colors() -> void:
	var scores: Dictionary = {}
	for kingdom_index in range(CampaignState.kingdoms.size() + 1):
		var cities: Array = CampaignState.cities if kingdom_index == CampaignState.kingdoms.size() else CampaignState.kingdoms[kingdom_index].get("cities", [])
		var outposts: Array = CampaignState.outposts if kingdom_index == CampaignState.kingdoms.size() else CampaignState.kingdoms[kingdom_index].get("outposts", [])
		var score := 0.0
		for city_value in cities:
			if not city_value is Dictionary:
				continue
			score += float(int(city_value.get("gold", 0)))
			score += float(int(city_value.get("food", 0))) * 0.45
			score += float(int(city_value.get("production_bank", 0))) * 0.60
			score += float(int(city_value.get("population", 1))) * 12.0
			var garrison_value: Variant = city_value.get("garrison", [])
			if garrison_value is Array:
				score += float(garrison_value.size()) * 6.0
		for outpost_value in outposts:
			if outpost_value is Dictionary:
				score += float(int(outpost_value.get("gold", 0))) + float(int(outpost_value.get("food", 0))) * 0.35
		scores[kingdom_index] = score
	_live_world_economy_colors.clear()
	# Use relative rank rather than raw / maximum. Starting realms often have
	# similar resources, so max-normalization compresses nearly every realm into
	# the same yellow-green range and makes the heatmap unreadable.
	var ranked_realms: Array = scores.keys()
	ranked_realms.sort_custom(func(first_id: Variant, second_id: Variant) -> bool:
		return float(scores[first_id]) < float(scores[second_id])
	)
	var last_rank := maxi(1, ranked_realms.size() - 1)
	for rank_index in range(ranked_realms.size()):
		var kingdom_index := int(ranked_realms[rank_index])
		var normalized := float(rank_index) / float(last_rank)
		var color := Color("#c8423e").lerp(Color("#ed933e"), clampf(normalized * 2.0, 0.0, 1.0))
		if normalized > 0.5:
			color = Color("#e8c044").lerp(Color("#28a96b"), (normalized - 0.5) * 2.0)
		color.a = LIVE_WORLD_ECONOMIC_ALPHA
		_live_world_economy_colors[kingdom_index] = color


func _refresh_live_world_military_visual_cache() -> void:
	_live_world_military_route_records.clear()
	_live_world_battle_marker_records.clear()
	_live_world_war_pair_lookup.clear()
	_live_world_war_front_cells.clear()
	_live_world_war_front_colors.clear()
	if not AppSession.live_world_mode:
		if is_instance_valid(_live_world_army_motion_layer):
			_live_world_army_motion_layer.call("refresh_motion")
		return
	var observer_id := CampaignState.kingdoms.size()
	var battle_pair_lookup: Dictionary = {}
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		if not bool(kingdom.get("alive", true)):
			continue
		var army_value: Variant = kingdom.get("army", [])
		if not army_value is Array or (army_value as Array).is_empty():
			continue
		var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(army_cell):
			continue
		var target_id := int(kingdom.get("war_target_kingdom_id", -99))
		var target_kind := str(kingdom.get("war_target_kind", ""))
		if target_id < -1 or target_id > observer_id or target_id == kingdom_index:
			continue
		if target_kind not in ["army", "city", "player"]:
			continue
		var relation := DiplomacyCatalogScript.get_record(CampaignState.diplomacy_relations, kingdom_index, target_id)
		if str(relation.get("treaty", "peace")) != "war":
			continue
		var target_cell := Vector2i(9999, 9999)
		var target_city_index := int(kingdom.get("war_target_city_index", -1))
		if target_kind == "player":
			target_cell = CampaignState.player_cell
		elif target_id == observer_id or target_id == -1:
			if target_kind == "army":
				target_cell = CampaignState.player_cell
			elif target_city_index >= 0 and target_city_index < CampaignState.cities.size():
				var observer_city: Dictionary = CampaignState.cities[target_city_index]
				target_cell = WorldGeneratorScript.array_to_cell(observer_city.get("cell", []), Vector2i(9999, 9999))
		elif target_id >= 0 and target_id < CampaignState.kingdoms.size():
			var target_kingdom: Dictionary = CampaignState.kingdoms[target_id]
			if target_kind == "army":
				target_cell = WorldGeneratorScript.array_to_cell(target_kingdom.get("army_cell", []), Vector2i(9999, 9999))
			elif target_kind == "city":
				var target_cities: Array = target_kingdom.get("cities", [])
				if target_city_index >= 0 and target_city_index < target_cities.size() and target_cities[target_city_index] is Dictionary:
					target_cell = WorldGeneratorScript.array_to_cell(target_cities[target_city_index].get("cell", []), Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(target_cell):
			continue
		var target_owner_index := observer_id if target_id < 0 else target_id
		var pair := Vector2i(mini(kingdom_index, target_owner_index), maxi(kingdom_index, target_owner_index))
		_live_world_war_pair_lookup[pair] = true
		var movement_status := str(kingdom.get("war_movement_status", "marching"))
		var route_record := {
			"key": "kingdom:%d" % kingdom_index,
			"start_cell": army_cell,
			"target_cell": target_cell,
			"faction_color": _get_live_world_faction_color(kingdom_index),
			"army_size": army_value.size(),
			"movement_status": movement_status,
			"target_kind": target_kind,
		}
		_live_world_military_route_records.append(route_record)
		if movement_status == "engaging" and target_kind == "army":
			var battle_key := "%d:%d" % [pair.x, pair.y]
			if not battle_pair_lookup.has(battle_key):
				battle_pair_lookup[battle_key] = true
				_live_world_battle_marker_records.append({
					"key": "kingdom:%d" % kingdom_index,
					"start_cell": army_cell,
					"target_cell": target_cell,
					"color": _get_live_world_faction_color(kingdom_index),
				})
	_live_world_army_motion_draw_records_dirty = true
	_live_world_settlement_flash_draw_records_dirty = true
	_refresh_live_world_war_front_edges()
	if is_instance_valid(_live_world_army_motion_layer):
		_live_world_army_motion_layer.call("refresh_motion")


func _invalidate_live_world_war_front_cache() -> void:
	_live_world_war_front_cache_dirty = true
	_live_world_war_front_cells.clear()
	_live_world_war_front_colors.clear()
	_live_world_war_front_cell_lookup.clear()


func _refresh_live_world_war_front_edges() -> void:
	_live_world_war_front_cache_dirty = false
	_live_world_war_front_cells.clear()
	_live_world_war_front_colors.clear()
	_live_world_war_front_cell_lookup.clear()
	if not AppSession.live_world_mode or _live_world_map_layer != "military":
		return
	if _live_world_war_pair_lookup.is_empty() or _live_world_visual_owner_lookup.is_empty():
		return
	var cells := _get_visible_map_cells()
	var cell_step := _live_world_draw_cell_step()
	for cell in cells:
		if CampaignState.get_world_terrain(cell) == "water":
			continue
		var raw_owner_a := int(_live_world_visual_owner_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
		if raw_owner_a == TerritoryCatalogScript.OWNER_UNCLAIMED or raw_owner_a == TerritoryCatalogScript.OWNER_DISPUTED:
			continue
		var owner_a := _get_live_world_owner_index(raw_owner_a)
		for direction_index in range(3):
			var neighbor: Vector2i = cell + NEIGHBOR_OFFSETS[direction_index] * cell_step
			if not WorldGeneratorScript.is_inside_world(neighbor) or CampaignState.get_world_terrain(neighbor) == "water":
				continue
			var raw_owner_b := int(_live_world_visual_owner_lookup.get(neighbor, TerritoryCatalogScript.OWNER_UNCLAIMED))
			if raw_owner_b == TerritoryCatalogScript.OWNER_UNCLAIMED or raw_owner_b == TerritoryCatalogScript.OWNER_DISPUTED:
				continue
			var owner_b := _get_live_world_owner_index(raw_owner_b)
			if owner_a == owner_b:
				continue
			var pair := Vector2i(mini(owner_a, owner_b), maxi(owner_a, owner_b))
			if not _live_world_war_pair_lookup.has(pair):
				continue
			# Keep one entry per province so the renderer can pulse complete hexes
			# in one retained batch instead of issuing a command per border cell.
			if not _live_world_war_front_cell_lookup.has(cell):
				_live_world_war_front_cell_lookup[cell] = true
				_live_world_war_front_cells.append(cell)
				_live_world_war_front_colors.append(_get_live_world_faction_color(owner_a))
			if not _live_world_war_front_cell_lookup.has(neighbor):
				_live_world_war_front_cell_lookup[neighbor] = true
				_live_world_war_front_cells.append(neighbor)
				_live_world_war_front_colors.append(_get_live_world_faction_color(owner_b))


func _has_live_world_military_visuals() -> bool:
	return AppSession.live_world_mode and _live_world_map_layer == "military" and (
		not _live_world_military_route_records.is_empty()
		or not _live_world_battle_marker_records.is_empty()
		or not _live_world_war_front_cells.is_empty()
	)


func _should_animate_live_world_war_fronts() -> bool:
	return AppSession.live_world_mode and _live_world_map_layer == "military" and not _live_world_war_front_cells.is_empty()


func _get_live_world_military_route_records() -> Array[Dictionary]:
	return _live_world_military_route_records


func _get_live_world_battle_marker_records() -> Array[Dictionary]:
	return _live_world_battle_marker_records


func _get_live_world_war_front_cells() -> Array[Vector2i]:
	return _live_world_war_front_cells


func _get_live_world_war_front_colors() -> Array[Color]:
	return _live_world_war_front_colors


func _live_world_layer_border_color(owner_id: int) -> Color:
	if owner_id == TerritoryCatalogScript.OWNER_DISPUTED:
		return Color("#ffd36b")
	if owner_id == TerritoryCatalogScript.OWNER_UNCLAIMED:
		return Color("#a2aab2")
	if _live_world_map_layer == "military":
		var military_owner_index := _get_live_world_owner_index(owner_id)
		return _get_live_world_faction_color(military_owner_index).lightened(0.25)
	var fill := _get_owner_overlay_color(owner_id)
	fill.a = 1.0
	return fill.lightened(0.24)


func _draw_live_world_territory_borders() -> void:
	if _cells.is_empty():
		return
	var cell_step := _live_world_draw_cell_step()
	var outer_width := maxf(1.4, 2.2 * _map_zoom * float(cell_step))
	var inner_width := maxf(0.9, 1.35 * _map_zoom * float(cell_step))
	for cell in _cells:
		if CampaignState.get_world_terrain(cell) == "water":
			continue
		var cell_owner := int(_live_world_visual_owner_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
		for direction_index in range(3):
			var neighbor: Vector2i = cell + NEIGHBOR_OFFSETS[direction_index] * cell_step
			if not WorldGeneratorScript.is_inside_world(neighbor) or CampaignState.get_world_terrain(neighbor) == "water":
				continue
			var neighbor_owner := int(_live_world_visual_owner_lookup.get(neighbor, TerritoryCatalogScript.OWNER_UNCLAIMED))
			if cell_owner == neighbor_owner:
				continue
			var corners := _hex_points_scaled(_hex_center(cell), cell_step)
			var edge_index := posmod(-direction_index, 6)
			var edge_start := corners[edge_index]
			var edge_finish := corners[(edge_index + 1) % 6]
			if not _point_is_visible((edge_start + edge_finish) * 0.5, 14.0 * _map_zoom * float(cell_step)):
				continue
			var line_color := _live_world_boundary_color(cell_owner, neighbor_owner)
			var delta := edge_finish - edge_start
			var direction := delta.normalized()
			var joined_start := edge_start - direction * 1.6
			var joined_finish := edge_finish + direction * 1.6
			draw_line(joined_start, joined_finish, Color("#111b27", 0.90), outer_width, true)
			draw_line(joined_start, joined_finish, line_color, inner_width, true)


func _should_show_live_world_diplomatic_link(relation: Dictionary) -> bool:
	var treaty := str(relation.get("treaty", "peace"))
	var relation_value := int(relation.get("relation", 0))
	return treaty in ["war", "alliance", "trade"] or relation_value <= -50 or relation_value >= 45


func _draw_live_world_diplomatic_links() -> void:
	if CampaignState.cities.is_empty():
		return
	var observer_capital := _get_city_capital_anchor_cell(CampaignState.cities, true)
	if not WorldGeneratorScript.is_inside_world(observer_capital):
		return
	var origin := _hex_center(observer_capital)
	var observer_id := CampaignState.kingdoms.size()
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		if not bool(kingdom.get("alive", true)):
			continue
		var cities: Array = kingdom.get("cities", [])
		if cities.is_empty():
			continue
		var relation := DiplomacyCatalogScript.get_record(CampaignState.diplomacy_relations, observer_id, kingdom_index)
		# Do not draw a spoke for every neutral realm. Only actual treaties and
		# strong diplomatic positions deserve a connection line on this layer.
		if not _should_show_live_world_diplomatic_link(relation):
			continue
		var target_cell := _get_city_capital_anchor_cell(cities)
		if not WorldGeneratorScript.is_inside_world(target_cell):
			continue
		var target := _hex_center(target_cell)
		if not _point_is_visible(origin, 18.0) and not _point_is_visible(target, 18.0):
			continue
		var relation_color := _get_live_world_diplomacy_color(kingdom_index)
		draw_line(origin, target, Color("#111820", 0.58), maxf(1.8, 2.4 * _map_zoom), true)
		draw_dashed_line(origin, target, relation_color.lightened(0.28), maxf(2.1, 3.0 * _map_zoom), 14.0, true)
		draw_circle(target, maxf(4.5, 6.0 * _map_zoom), Color("#111820", 0.92))
		draw_arc(target, maxf(6.0, 8.0 * _map_zoom), 0.0, TAU, 24, relation_color.lightened(0.35), maxf(2.0, 2.5 * _map_zoom), true)

func _get_live_world_layer_legend_rows() -> Array[Dictionary]:
	if _live_world_legend_cache_layer == _live_world_map_layer and not _live_world_legend_rows_cache.is_empty():
		return _live_world_legend_rows_cache
	_live_world_legend_rows_cache.clear()
	match _live_world_map_layer:
		"political":
			_live_world_legend_rows_cache = [
				{"color": Color("#3e91d1"), "text": "Синяя заливка — наблюдатель"},
				{"color": LIVE_WORLD_REALM_COLORS[0], "text": "Другие цвета — ближайшие столицы"},
				{"color": Color("#f0d17b"), "text": "Контур — визуальная граница"},
				{"color": Color("#ffc04f"), "text": "Золотой — спорная зона"},
			]
		"military":
			_live_world_legend_rows_cache = [
				{"color": Color("#e34843"), "text": "Штриховая стрелка — маршрут"},
				{"color": Color("#f0d17b"), "text": "Пульсирующий контур — фронт"},
				{"color": Color("#3e91d1"), "text": "Цвет — фракция армии"},
				{"color": Color("#f4e3b2"), "text": "Мечи — столкновение армий"},
			]
		"diplomatic":
			_live_world_legend_rows_cache = [
				{"color": Color("#e34843"), "text": "Красный — война"},
				{"color": Color("#35b86c"), "text": "Зелёный — союз"},
				{"color": Color("#398fdb"), "text": "Синий — торговля"},
				{"color": Color("#e08a3d"), "text": "Оранжевый — напряжение"},
				{"color": Color("#80a94c"), "text": "Светло-зелёный — дружба"},
				{"color": Color("#c9a54c"), "text": "Золото — нейтралитет"},
				{"color": Color("#9b795d"), "text": "Линия — активная связь"},
			]
		"economic":
			_live_world_legend_rows_cache = [
				{"color": Color("#c8423e"), "text": "Низкая обеспеченность"},
				{"color": Color("#e08a3d"), "text": "Ниже среднего"},
				{"color": Color("#e0b13d"), "text": "Средняя"},
				{"color": Color("#82ad52"), "text": "Выше среднего"},
				{"color": Color("#28a96b"), "text": "Высокая обеспеченность"},
				{"color": Color("#f1d49a"), "text": "Относительно других держав"},
			]
	_live_world_legend_cache_layer = _live_world_map_layer
	return _live_world_legend_rows_cache


func _draw_live_world_layer_legend() -> void:
	var safe_rect := _get_map_safe_viewport_rect()
	var viewport_size := safe_rect.size
	if viewport_size.x < 260.0 or viewport_size.y < 240.0:
		return
	var rows := _get_live_world_layer_legend_rows()
	if rows.is_empty():
		return
	var navigation_rect := _get_live_world_navigation_panel_rect()
	var event_feed_rect := _get_live_world_event_panel_rect()
	var panel_rect := LiveWorldMapVisualCatalogScript.get_live_world_layer_legend_rect(safe_rect, rows.size(), navigation_rect, event_feed_rect)
	if panel_rect.size.x <= 0.0 or panel_rect.size.y <= 0.0:
		return
	var panel_width := panel_rect.size.x
	var panel_height := panel_rect.size.y
	var panel_position := panel_rect.position
	var row_height := 20.0
	draw_rect(panel_rect, Color("#11151b", 0.94), true)
	draw_rect(panel_rect, Color("#d1a96b", 0.98), false, 1.6)
	var font := ThemeDB.fallback_font
	var font_size := 12
	draw_string(font, panel_position + Vector2(10.0, 19.0), "УСЛОВНЫЕ ОБОЗНАЧЕНИЯ", HORIZONTAL_ALIGNMENT_LEFT, panel_width - 18.0, font_size + 1, Color("#f1d49a"))
	for index in range(rows.size()):
		var row: Dictionary = rows[index]
		var row_y := panel_position.y + 31.0 + row_height * float(index)
		var swatch := Rect2(Vector2(panel_position.x + 10.0, row_y + 2.0), Vector2(13.0, 11.0))
		draw_rect(swatch, row["color"], true)
		draw_rect(swatch, Color("#101318"), false, 0.8)
		draw_string(font, Vector2(panel_position.x + 31.0, row_y + 12.0), str(row.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, panel_width - 39.0, font_size, Color("#f2eee5"))


func _get_live_world_navigation_panel_rect() -> Rect2:
	if not is_instance_valid(_live_world_navigation_panel_cache):
		var navigation_node := get_tree().get_first_node_in_group("ember_live_world_navigation_panel")
		if navigation_node is Control:
			_live_world_navigation_panel_cache = navigation_node as Control
	if is_instance_valid(_live_world_navigation_panel_cache) and _live_world_navigation_panel_cache.is_visible_in_tree():
		return _live_world_navigation_panel_cache.get_global_rect()
	return Rect2()


func _get_live_world_event_panel_rect() -> Rect2:
	if not is_instance_valid(_live_world_event_panel_cache):
		var event_node := get_tree().get_first_node_in_group("ember_live_world_event_panel")
		if event_node is Control:
			_live_world_event_panel_cache = event_node as Control
	if is_instance_valid(_live_world_event_panel_cache) and _live_world_event_panel_cache.is_visible_in_tree():
		return _live_world_event_panel_cache.get_global_rect()
	return Rect2()


func get_live_world_map_layer() -> String:
	return _live_world_map_layer


func set_live_world_legend_visible(value: bool) -> void:
	if not AppSession.live_world_mode:
		return
	if _live_world_legend_visible == value:
		return
	_live_world_legend_visible = value
	queue_redraw()


func is_live_world_legend_visible() -> bool:
	return _live_world_legend_visible


func set_live_world_map_layer(layer_id: String) -> bool:
	if not AppSession.live_world_mode or not ["political", "military", "diplomatic", "economic"].has(layer_id):
		return false
	if layer_id == _live_world_map_layer:
		return true
	_live_world_map_layer = layer_id
	if layer_id == "economic":
		_refresh_live_world_economy_colors_if_needed()
	_refresh_live_world_static_layers_if_needed()
	_invalidate_live_world_war_front_cache()
	if is_instance_valid(_live_world_army_motion_layer):
		_live_world_army_motion_layer.call("refresh_motion")
	_mark_map_motion()
	return true


func get_live_world_entity_at_screen_position(screen_position: Vector2) -> Dictionary:
	return get_live_world_entity_at_cell(_screen_to_cell(screen_position))


func get_live_world_entity_at_cell(cell: Vector2i) -> Dictionary:
	if not AppSession.live_world_mode or not WorldGeneratorScript.is_inside_world(cell):
		return {}
	var observer_id := CampaignState.kingdoms.size()
	for city_index in range(CampaignState.cities.size()):
		var city: Dictionary = CampaignState.cities[city_index]
		if WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999)) == cell:
			return {"kind": "settlement", "owner_id": observer_id, "city_index": city_index, "city": city.duplicate(true), "cell": cell}
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		var cities: Array = kingdom.get("cities", [])
		for city_index in range(cities.size()):
			var city_value: Variant = cities[city_index]
			if city_value is Dictionary and WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999)) == cell:
				return {"kind": "settlement", "owner_id": kingdom_index, "city_index": city_index, "city": city_value.duplicate(true), "cell": cell}
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		var army: Array = kingdom.get("army", [])
		if not army.is_empty() and WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999)) == cell:
			return {"kind": "army", "owner_id": kingdom_index, "units": army.duplicate(true), "cell": cell}
	if not CampaignState.player_units.is_empty() and CampaignState.player_cell == cell:
		return {"kind": "army", "owner_id": observer_id, "units": CampaignState.player_units.duplicate(true), "cell": cell}
	for location_value in CampaignState.neutral_locations:
		if location_value is Dictionary and WorldGeneratorScript.array_to_cell(location_value.get("cell", []), Vector2i(9999, 9999)) == cell:
			return {"kind": "location", "owner_id": int(location_value.get("cleared_by", -1)), "location": location_value.duplicate(true), "cell": cell}
	var owner_id := TerritoryCatalogScript.OWNER_UNCLAIMED
	if AppSession.live_world_mode:
		_refresh_live_world_visual_cache_if_needed()
		if _live_world_visual_owner_lookup.has(cell):
			owner_id = int(_live_world_visual_owner_lookup[cell])
		else:
			var one_cell: Array[Vector2i] = [cell]
			var resolved := _build_live_world_visual_territories(one_cell)
			owner_id = int(resolved.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
	else:
		if _owner_lookup.is_empty():
			_refresh_owner_lookup()
		owner_id = int(_owner_lookup.get(cell, TerritoryCatalogScript.OWNER_UNCLAIMED))
	if owner_id == TerritoryCatalogScript.OWNER_PLAYER:
		owner_id = observer_id
	if owner_id >= 0:
		return {"kind": "territory", "owner_id": owner_id, "cell": cell}
	return {"kind": "terrain", "owner_id": -1, "terrain": CampaignState.get_world_terrain(cell), "cell": cell}


func set_live_world_selected_cell(cell: Vector2i) -> void:
	_live_world_selected_cell = cell if WorldGeneratorScript.is_inside_world(cell) else Vector2i(9999, 9999)
	if AppSession.live_world_mode:
		_mark_map_motion()
	else:
		queue_redraw()


func center_live_world_on_cell(cell: Vector2i, zoom_target: float = 0.26) -> void:
	if not AppSession.live_world_mode or not WorldGeneratorScript.is_inside_world(cell):
		return
	_live_world_camera_flight_active = false
	_camera_center_world = _hex_world_position(cell)
	_map_zoom = clampf(maxf(_map_zoom, zoom_target), LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
	_clamp_live_world_camera()
	_live_world_force_camera_apply = true
	_mark_map_motion()


func animate_live_world_camera_to_cell(
	cell: Vector2i,
	duration_seconds: float = 0.45,
	zoom_target: float = 0.30
) -> bool:
	if not AppSession.live_world_mode or not WorldGeneratorScript.is_inside_world(cell):
		return false
	_live_world_camera_flight_active = true
	_live_world_camera_flight_elapsed = 0.0
	_live_world_camera_flight_duration = clampf(duration_seconds, 0.30, 0.60)
	_live_world_camera_flight_start_center = _camera_center_world
	_live_world_camera_flight_target_center = _hex_world_position(cell)
	_live_world_camera_flight_start_zoom = _map_zoom
	_live_world_camera_flight_target_zoom = clampf(
		maxf(_map_zoom, zoom_target),
		LIVE_WORLD_ZOOM_MIN,
		LIVE_WORLD_ZOOM_MAX
	)
	_live_world_pending_pan = Vector2.ZERO
	_live_world_has_pending_zoom = false
	_live_world_pending_zoom_factor = 1.0
	_live_world_pending_double_tap = false
	_map_motion_active = true
	_map_motion_last_input_msec = Time.get_ticks_msec()
	_set_map_process_enabled(true)
	return true


func _process_live_world_camera_flight(delta: float) -> bool:
	if not _live_world_camera_flight_active:
		return false
	_live_world_camera_flight_elapsed = minf(
		_live_world_camera_flight_elapsed + maxf(delta, 0.0),
		_live_world_camera_flight_duration
	)
	var progress := clampf(
		_live_world_camera_flight_elapsed / maxf(0.001, _live_world_camera_flight_duration),
		0.0,
		1.0
	)
	var eased := progress * progress * (3.0 - 2.0 * progress)
	_camera_center_world = _live_world_camera_flight_start_center.lerp(
		_live_world_camera_flight_target_center,
		eased
	)
	_map_zoom = clampf(
		lerpf(_live_world_camera_flight_start_zoom, _live_world_camera_flight_target_zoom, eased),
		LIVE_WORLD_ZOOM_MIN,
		LIVE_WORLD_ZOOM_MAX
	)
	_clamp_live_world_camera()
	# Keep the normal map-motion cooldown active for the whole flight. This
	# prevents the background cache slices below _process from rebuilding layers
	# before the destination is reached, even on a slow device.
	_map_motion_last_input_msec = Time.get_ticks_msec()
	# Only move/scale the five already-created retained layers. No static-layer
	# invalidation, map geometry rebuild or detail-cache rebuild is permitted
	# while the camera is in flight.
	_update_live_world_camera_layers_for_flight()
	queue_redraw()
	if progress >= 1.0:
		_live_world_camera_flight_active = false
		_map_motion_last_input_msec = Time.get_ticks_msec()
		# Final arrival commits the full camera state once. The terrain renderer
		# may now select/rebuild its LOD window for the destination viewport.
		_update_live_world_camera_layers_internal(true, true)
	return true


func _is_map_cell_explored(cell: Vector2i) -> bool:
	if CampaignState.live_world_observer_mode:
		return WorldGeneratorScript.is_inside_world(cell)
	return CampaignState.is_cell_explored(cell)


func is_live_world_audio_location_visible(cell: Vector2i) -> bool:
	if not WorldGeneratorScript.is_inside_world(cell):
		return false
	# Nearby sounds remain audible even just beyond the current viewport.
	if WorldGeneratorScript.hex_distance(CampaignState.player_cell, cell) <= 3:
		return true
	return _is_map_cell_visible(cell) and _point_is_visible(_hex_center(cell), HEX_SIZE * 0.75)


func _is_map_cell_visible(cell: Vector2i) -> bool:
	if CampaignState.live_world_observer_mode:
		return WorldGeneratorScript.is_inside_world(cell)
	return CampaignState.is_cell_visible(cell)


func _live_world_draw_cell_step() -> int:
	if not AppSession.live_world_mode:
		return 1
	# The terrain TileMap remains full-detail. Strategic tint/borders use at
	# least a 2-cell sample even at max zoom to avoid thousands of redundant
	# per-hex polygon and border calls on mobile GPUs/CPUs.
	return clampi(ceili(0.60 / maxf(_map_zoom, 0.001)), 2, 8)


func get_live_world_performance_snapshot() -> Dictionary:
	return {
		"fast_motion_draw_count": _live_world_fast_motion_draw_count,
		"fast_cell_draw_count": _live_world_fast_cell_draw_count,
		"full_draw_count": _live_world_full_draw_count,
		"last_draw_usec": _live_world_last_draw_usec,
		"last_full_draw_usec": _live_world_last_full_draw_usec,
		"last_cache_rebuild_usec": _live_world_last_cache_rebuild_usec,
		"last_visible_cell_count": _live_world_last_visible_cell_count,
		"drawn_polygon_count": 0,
		"drawn_cell_count": _live_world_cached_fill_cell_count,
		"cached_polygon_count": _live_world_cached_polygon_count,
		"cached_fill_cell_count": _live_world_cached_fill_cell_count,
		"fill_draw_calls": _live_world_fill_layer.call("get_fill_draw_call_count") if is_instance_valid(_live_world_fill_layer) else 0,
		"fill_texture_size": _live_world_fill_layer.call("get_fill_texture_size") if is_instance_valid(_live_world_fill_layer) else Vector2i.ZERO,
		"border_line_vertices": _live_world_border_layer.call("get_line_vertex_count") if is_instance_valid(_live_world_border_layer) else 0,
		"border_line_groups": _live_world_border_layer.call("get_line_group_count") if is_instance_valid(_live_world_border_layer) else 0,
		"border_antialiased_groups": _live_world_border_layer.call("get_antialiased_line_group_count") if is_instance_valid(_live_world_border_layer) else 0,
		"border_circle_markers": _live_world_border_layer.call("get_circle_marker_count") if is_instance_valid(_live_world_border_layer) else 0,
		"static_cache_rebuild_count": _live_world_static_cache_rebuild_count,
		"static_cache_building": _live_world_cache_build_running,
		"dynamic_state_revision": _live_world_dynamic_state_revision,
		"motion_frame_apply_count": _live_world_motion_frame_apply_count,
		"cell_lod_step": _live_world_draw_cell_step(),
		"province_improvement_markers": _live_world_last_province_improvement_count,
		"neutral_location_markers": _live_world_last_neutral_location_count,
		"city_markers": _live_world_last_city_marker_count,
		"outpost_markers": _live_world_last_outpost_marker_count,
		"army_markers": _live_world_last_army_marker_count,
		"army_motion_active": _live_world_army_motion.size(),
		"detail_cache_records": _live_world_improvement_draw_records.size() + _live_world_neutral_draw_records.size() + _live_world_city_draw_records.size() + _live_world_outpost_draw_records.size(),
		"visible_detail_records": _live_world_visible_improvement_indices.size() + _live_world_visible_neutral_indices.size() + _live_world_visible_city_indices.size() + _live_world_visible_outpost_indices.size(),
		"detail_cache_building": _live_world_detail_draw_cache_building,
		"detail_cache_dirty": _live_world_detail_draw_cache_dirty,
		"performance_top5": _performance_tracker.call("get_top_slowest", 5) if _performance_tracker != null else [],
		"cached_layer_stats": get_live_world_cached_layer_stats(),
	}


func _get_visible_map_cells() -> Array[Vector2i]:
	# Reuse the current frame's typed array. Camera motion uses a separate fast
	# path and doesn't request this list until movement settles.
	_cells.clear()
	var result: Array[Vector2i] = _cells
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return result
	var viewport_factor := 0.82 if AppSession.live_world_mode else 0.5
	var half_world := viewport_size * (viewport_factor / _map_zoom) + Vector2(HEX_SIZE * 2.5, HEX_SIZE * 2.5)
	# _world_to_axial() is linear. Projecting the rectangle's half-extents
	# directly is equivalent to transforming four temporary corner vectors.
	var center_axial := _world_to_axial(_camera_center_world)
	var q_extent := (half_world.x / sqrt(3.0) + half_world.y / 3.0) / HEX_SIZE
	var r_extent := (2.0 / 3.0) * half_world.y / HEX_SIZE
	var min_q := center_axial.x - q_extent
	var max_q := center_axial.x + q_extent
	var min_r := center_axial.y - r_extent
	var max_r := center_axial.y + r_extent
	var q_start := maxi(-MAP_RADIUS, floori(min_q) - 2)
	var q_end := mini(MAP_RADIUS, ceili(max_q) + 2)
	var r_start := maxi(-MAP_RADIUS, floori(min_r) - 2)
	var r_end := mini(MAP_RADIUS, ceili(max_r) + 2)
	var rectangle_candidates := maxi(0, q_end - q_start + 1) * maxi(0, r_end - r_start + 1)
	var cell_step := _live_world_draw_cell_step() if AppSession.live_world_mode else 1
	if AppSession.live_world_mode and cell_step > 1:
		q_start = floori(float(q_start) / float(cell_step)) * cell_step
		r_start = floori(float(r_start) / float(cell_step)) * cell_step

	if CampaignState.live_world_observer_mode or rectangle_candidates <= CampaignState.explored_cells.size():
		for q in range(q_start, q_end + 1, cell_step):
			for r in range(r_start, r_end + 1, cell_step):
				var cell := Vector2i(q, r)
				if not WorldGeneratorScript.is_inside_world(cell) or (not CampaignState.live_world_observer_mode and not _is_map_cell_explored(cell)):
					continue
				var world_center := _hex_world_position(cell)
				if absf(world_center.x - _camera_center_world.x) <= half_world.x and absf(world_center.y - _camera_center_world.y) <= half_world.y:
					result.append(cell)
	else:
		for encoded_value in CampaignState.explored_cells:
			var cell := WorldGeneratorScript.decode_cell(int(encoded_value))
			if cell == Vector2i(9999, 9999):
				continue
			var world_center := _hex_world_position(cell)
			if absf(world_center.x - _camera_center_world.x) > half_world.x:
				continue
			if absf(world_center.y - _camera_center_world.y) > half_world.y:
				continue
			result.append(cell)
	return result


func _world_to_axial(world_position: Vector2) -> Vector2:
	var r := (2.0 / 3.0) * world_position.y / HEX_SIZE
	var q := world_position.x / (sqrt(3.0) * HEX_SIZE) - r * 0.5
	return Vector2(q, r)


func _point_is_visible(point: Vector2, margin: float = 0.0) -> bool:
	var size := get_viewport_rect().size
	return point.x >= -margin and point.y >= -margin and point.x <= size.x + margin and point.y <= size.y + margin


func _kingdom_color(index: int) -> Color:
	if AppSession.live_world_mode:
		return _get_live_world_faction_color(index)
	return Color.from_hsv(float(posmod(index, WorldGeneratorScript.KINGDOM_COUNT)) / float(WorldGeneratorScript.KINGDOM_COUNT), 0.68, 0.92, 1.0)


func _draw_outpost_marker(center: Vector2, marker_color: Color, standard: Texture2D = null) -> void:
	var marker_size := maxf(3.0, 8.0 * _map_zoom)
	_outpost_outer_diamond_points.clear()
	_outpost_outer_diamond_points.append(center + Vector2(0.0, -marker_size))
	_outpost_outer_diamond_points.append(center + Vector2(marker_size, 0.0))
	_outpost_outer_diamond_points.append(center + Vector2(0.0, marker_size))
	_outpost_outer_diamond_points.append(center + Vector2(-marker_size, 0.0))
	draw_colored_polygon(_outpost_outer_diamond_points, Palette.MAP_OBJECT_SHADOW)
	var inner_size := marker_size * 0.72
	_outpost_inner_diamond_points.clear()
	_outpost_inner_diamond_points.append(center + Vector2(0.0, -inner_size))
	_outpost_inner_diamond_points.append(center + Vector2(inner_size, 0.0))
	_outpost_inner_diamond_points.append(center + Vector2(0.0, inner_size))
	_outpost_inner_diamond_points.append(center + Vector2(-inner_size, 0.0))
	draw_colored_polygon(_outpost_inner_diamond_points, marker_color)
	draw_line(center + Vector2(-inner_size * 0.55, 0.0), center + Vector2(inner_size * 0.55, 0.0), Color(0.12, 0.10, 0.08), maxf(1.0, 1.3 * _map_zoom), true)
	draw_line(center + Vector2(0.0, -inner_size * 0.55), center + Vector2(0.0, inner_size * 0.55), Color(0.12, 0.10, 0.08), maxf(1.0, 1.3 * _map_zoom), true)
	var show_outpost_flag := _map_zoom >= (LiveWorldMapVisualCatalogScript.ZOOM_SHOW_OUTPOST_FLAGS if AppSession.live_world_mode else 0.42)
	if show_outpost_flag and is_instance_valid(standard):
		var flag_scale := clampf(_map_zoom * 0.52, 0.28, 0.64)
		var flag_size := Vector2(16.0, 32.0) * flag_scale
		var flag_position := center + Vector2(5.5, -17.0) * _map_zoom
		var pole_x := flag_position.x - 0.8 * flag_scale
		draw_line(Vector2(pole_x, flag_position.y + flag_size.y), Vector2(pole_x, flag_position.y - 1.5 * flag_scale), Palette.MAP_CITY_FLAG_POLE, maxf(0.8, 1.0 * flag_scale))
		draw_texture_rect(standard, Rect2(flag_position, flag_size), false, Color.WHITE)


func _draw_campaign_city_defense_markers(center: Vector2, city_data: Dictionary, budget: Dictionary) -> void:
	if _map_zoom < CitySiegeCatalogScript.SIEGE_MARKER_MIN_ZOOM:
		return
	var wall_level := CitySiegeCatalogScript.get_wall_level(city_data)
	var wall_count := int(budget.get("walls", 0))
	if wall_level > 0 and wall_count < CitySiegeCatalogScript.MAX_VISIBLE_SIEGE_MARKERS:
		var wall_radius := maxf(CitySiegeCatalogScript.WALL_MARKER_MIN_RADIUS, CitySiegeCatalogScript.SIEGE_MARKER_RING_RADIUS * _map_zoom)
		var wall_color := Color("#c5aa78").lerp(Color("#e1d5b6"), float(wall_level - 1) / float(CitySiegeCatalogScript.MAX_WALL_LEVEL - 1))
		draw_arc(center, wall_radius, 0.0, TAU, CitySiegeCatalogScript.SIEGE_MARKER_ARC_SEGMENTS, wall_color, maxf(CitySiegeCatalogScript.WALL_MARKER_MIN_WIDTH, CitySiegeCatalogScript.SIEGE_MARKER_RING_WIDTH * _map_zoom), true)
		budget["walls"] = wall_count + 1
	var siege_value: Variant = city_data.get("siege_state", {})
	if not siege_value is Dictionary or siege_value.is_empty():
		return
	var siege_count := int(budget.get("sieges", 0))
	if siege_count >= CitySiegeCatalogScript.MAX_VISIBLE_SIEGE_MARKERS:
		return
	var siege_progress := clampf(float(siege_value.get("progress", 0.0)), 0.0, 100.0)
	var siege_radius := maxf(CitySiegeCatalogScript.SIEGE_MARKER_MIN_RADIUS, (CitySiegeCatalogScript.SIEGE_MARKER_RING_RADIUS + CitySiegeCatalogScript.SIEGE_MARKER_RADIUS_OFFSET) * _map_zoom)
	draw_arc(center, siege_radius, 0.0, TAU, CitySiegeCatalogScript.SIEGE_MARKER_ARC_SEGMENTS, Color("#311d1c", CitySiegeCatalogScript.SIEGE_MARKER_BACKGROUND_ALPHA), maxf(CitySiegeCatalogScript.SIEGE_MARKER_MIN_BACKGROUND_WIDTH, CitySiegeCatalogScript.SIEGE_MARKER_RING_WIDTH * _map_zoom), true)
	if siege_progress > 0.0:
		var progress_end := -PI * 0.5 + TAU * siege_progress / CitySiegeCatalogScript.SIEGE_PERCENT_SCALE
		draw_arc(center, siege_radius, -PI * 0.5, progress_end, CitySiegeCatalogScript.SIEGE_MARKER_ARC_SEGMENTS, Color("#e05a48"), maxf(CitySiegeCatalogScript.SIEGE_MARKER_MIN_PROGRESS_WIDTH, CitySiegeCatalogScript.SIEGE_MARKER_PROGRESS_WIDTH * _map_zoom), true)
	budget["sieges"] = siege_count + 1


func _draw_city_marker(
		center: Vector2,
		banner_color: Color = Palette.MAP_CITY_FLAG,
		is_capital: bool = false,
		is_player_city: bool = false,
		faction_index: int = -1,
		faction_people_id: String = "stoneborn",
		development_level: int = 1,
		flash_strength: float = 0.0
) -> void:
	var city_level := clampi(development_level, 1, 3)
	var detailed_marker := StrategicMapDetailsScript.should_show_settlement_detail(_map_zoom, AppSession.live_world_mode)
	if AppSession.live_world_mode and _map_zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_CITY_DETAILS:
		detailed_marker = false
	if not detailed_marker:
		_draw_settlement_level_symbol(center, banner_color, city_level, is_capital)
		if flash_strength > 0.0:
			var pulse_color := Color(1.0, 0.86, 0.52, 0.55 * flash_strength)
			draw_arc(center, 16.0, 0.0, TAU, 28, pulse_color, 2.0, false)
		return

	var people_id := faction_people_id
	if people_id not in LIVE_WORLD_DETAIL_PEOPLE_IDS:
		people_id = LIVE_WORLD_DETAIL_PEOPLE_IDS[posmod(maxi(0, faction_index), LIVE_WORLD_DETAIL_PEOPLE_IDS.size())]

	var level_scale := 1.0 if city_level == 1 else (1.16 if city_level == 2 else 1.32)
	var marker_scale := _map_zoom * (1.0 if is_capital else 0.84) * level_scale
	var settlement_texture := _get_cached_faction_settlement_texture(people_id, is_capital)
	if not is_instance_valid(settlement_texture):
		settlement_texture = GameIconCatalogScript.medieval_prop_icon("castle_tower" if is_capital else "cottage")
	if not is_instance_valid(settlement_texture):
		return

	var source_size := Vector2(settlement_texture.get_width(), settlement_texture.get_height())
	var base_long_side := 70.0 if city_level == 1 else (84.0 if city_level == 2 else 98.0)
	var target_long_side := base_long_side * (1.12 if is_capital else 1.0)
	var pixel_scale := target_long_side / maxf(source_size.x, source_size.y)
	var sprite_size := source_size * pixel_scale * marker_scale
	var sprite_position := center - Vector2(sprite_size.x * 0.5, sprite_size.y * 0.76)
	var shadow_radius := maxf(12.0, sprite_size.x * 0.34)
	if city_level >= 2:
		_draw_settlement_level_walls(center, marker_scale, banner_color, city_level)
		var level_ring_color := Color("#d0b17a") if city_level == 2 else Color("#9fc9d3")
		draw_arc(center + Vector2(0.0, 7.0) * marker_scale, maxf(24.0, 47.0 * marker_scale), 0.0, TAU, 28, level_ring_color, maxf(1.0, 1.5 * marker_scale), false)
	if city_level >= 3:
		draw_arc(center + Vector2(0.0, 7.0) * marker_scale, maxf(29.0, 56.0 * marker_scale), 0.0, TAU, 28, Color("#d7e5df"), maxf(0.9, 1.1 * marker_scale), false)
	draw_circle(center + Vector2(0.0, 7.0) * marker_scale, shadow_radius, Palette.MAP_OBJECT_SHADOW)
	draw_texture_rect(settlement_texture, Rect2(sprite_position, sprite_size), false, Color.WHITE)
	_draw_settlement_level_buildings(center, marker_scale, banner_color, city_level)

	var faction_banner: Texture2D = (
		_get_cached_faction_standard_texture(people_id)
		if is_player_city
		else _get_cached_kingdom_standard_texture(maxi(0, faction_index - 2))
	)
	if is_instance_valid(faction_banner):
		var flag_scale := marker_scale * (1.0 if is_capital else 0.92)
		var flag_size := Vector2(16.0, 32.0) * flag_scale
		var flag_position := sprite_position + Vector2(sprite_size.x * 0.78, sprite_size.y * 0.10)
		var pole_x := flag_position.x - 1.2 * flag_scale
		var pole_top := flag_position.y - 3.0 * flag_scale
		var pole_bottom := flag_position.y + flag_size.y * 0.96
		draw_line(Vector2(pole_x, pole_bottom), Vector2(pole_x, pole_top), Palette.MAP_CITY_FLAG_POLE, maxf(1.0, 1.35 * flag_scale), false)
		draw_texture_rect(faction_banner, Rect2(flag_position, flag_size), false, Color.WHITE)
	else:
		var flag_pole := center + Vector2(22.0, -26.0) * marker_scale
		var flag_tip := flag_pole + Vector2(0.0, -19.0) * marker_scale
		draw_line(flag_pole, flag_tip, Palette.MAP_CITY_FLAG_POLE, maxf(1.0, 1.4 * marker_scale), false)
		draw_line(flag_tip, flag_tip + Vector2(12.0, 3.0) * marker_scale, banner_color, maxf(2.0, 5.0 * marker_scale), false)

	if is_capital:
		draw_rect(Rect2(center + Vector2(-2.0, 16.0) * marker_scale, Vector2(4.0, 4.0) * marker_scale), Palette.GOLD_LIGHT, true)
	if is_player_city:
		draw_line(
			center + Vector2(-13.0, 14.0) * marker_scale,
			center + Vector2(13.0, 14.0) * marker_scale,
			Palette.GOLD_LIGHT,
			maxf(0.8, 1.1 * marker_scale),
			false
		)
	if flash_strength > 0.0:
		var pulse_strength := clampf(flash_strength, 0.0, 1.0)
		draw_circle(center, maxf(22.0, 48.0 * marker_scale), Color(1.0, 0.80, 0.40, 0.14 * pulse_strength))
		draw_arc(center, maxf(28.0, 60.0 * marker_scale), 0.0, TAU, 28, Color(1.0, 0.88, 0.58, 0.75 * pulse_strength), maxf(1.4, 2.4 * marker_scale), false)


func _draw_settlement_level_symbol(center: Vector2, faction_color: Color, city_level: int, is_capital: bool) -> void:
	# Campaign keeps its existing map sizing; Live World details scale with world zoom.
	var unit := _map_zoom if AppSession.live_world_mode else 1.0
	draw_rect(Rect2(center + Vector2(-15.0, -12.0) * unit, Vector2(30.0, 25.0) * unit), Palette.MAP_OBJECT_SHADOW, true)
	if city_level == 1:
		draw_rect(Rect2(center + Vector2(-6.0, -3.0) * unit, Vector2(12.0, 9.0) * unit), Color("#d5c49e"), true)
		draw_line(center + Vector2(-8.0, -3.0) * unit, center + Vector2(0.0, -10.0) * unit, faction_color, 2.0, false)
		draw_line(center + Vector2(0.0, -10.0) * unit, center + Vector2(8.0, -3.0) * unit, faction_color, 2.0, false)
		draw_rect(Rect2(center + Vector2(-1.0, 1.0) * unit, Vector2(3.0, 5.0) * unit), Color("#594536"), true)
	elif city_level == 2:
		draw_rect(Rect2(center + Vector2(-9.0, -7.0) * unit, Vector2(18.0, 14.0) * unit), Color("#9a947e"), false, 1.5)
		draw_rect(Rect2(center + Vector2(-5.0, -5.0) * unit, Vector2(10.0, 11.0) * unit), Color("#d7c49c"), true)
		draw_rect(Rect2(center + Vector2(-10.0, -9.0) * unit, Vector2(5.0, 4.0) * unit), faction_color, true)
		draw_rect(Rect2(center + Vector2(5.0, -9.0) * unit, Vector2(5.0, 4.0) * unit), faction_color, true)
	else:
		draw_rect(Rect2(center + Vector2(-10.0, -7.0) * unit, Vector2(20.0, 14.0) * unit), Color("#9a947e"), false, 1.5)
		draw_rect(Rect2(center + Vector2(-8.0, -11.0) * unit, Vector2(5.0, 15.0) * unit), Color("#d7c49c"), true)
		draw_rect(Rect2(center + Vector2(-2.0, -15.0) * unit, Vector2(5.0, 19.0) * unit), Color("#e1d3b2"), true)
		draw_rect(Rect2(center + Vector2(4.0, -11.0) * unit, Vector2(5.0, 15.0) * unit), Color("#d7c49c"), true)
		draw_rect(Rect2(center + Vector2(-9.0, -13.0) * unit, Vector2(6.0, 3.0) * unit), faction_color, true)
		draw_rect(Rect2(center + Vector2(-1.0, -17.0) * unit, Vector2(7.0, 3.0) * unit), faction_color.lightened(0.20), true)
		draw_rect(Rect2(center + Vector2(5.0, -13.0) * unit, Vector2(6.0, 3.0) * unit), faction_color, true)
	if is_capital:
		draw_rect(Rect2(center + Vector2(-2.0, 8.0) * unit, Vector2(4.0, 3.0) * unit), Palette.GOLD_LIGHT, true)


func _draw_settlement_level_walls(center: Vector2, marker_scale: float, faction_color: Color, city_level: int) -> void:
	var draw_scale := maxf(0.70, marker_scale)
	var wall_rect := Rect2(center + Vector2(-43.0, -18.0) * draw_scale, Vector2(86.0, 45.0) * draw_scale)
	draw_rect(wall_rect, Color("#252b2b"), false, maxf(1.2, 2.4 * draw_scale))
	draw_rect(Rect2(wall_rect.position + Vector2(4.0, 4.0) * draw_scale, wall_rect.size - Vector2(8.0, 8.0) * draw_scale), Color("#8b8068"), false, maxf(0.8, 1.2 * draw_scale))
	draw_rect(Rect2(wall_rect.position + Vector2(8.0, -2.0) * draw_scale, Vector2(10.0, 5.0) * draw_scale), Color("#b4a584"), true)
	draw_rect(Rect2(wall_rect.position + Vector2(wall_rect.size.x - 18.0, -2.0) * draw_scale, Vector2(10.0, 5.0) * draw_scale), Color("#b4a584"), true)
	if city_level >= 3:
		draw_rect(Rect2(wall_rect.position + Vector2(-3.0, 13.0) * draw_scale, Vector2(10.0, 22.0) * draw_scale), Color("#c2b18c"), true)
		draw_rect(Rect2(wall_rect.position + Vector2(wall_rect.size.x - 7.0, 13.0) * draw_scale, Vector2(10.0, 22.0) * draw_scale), Color("#c2b18c"), true)
		draw_rect(Rect2(wall_rect.position + Vector2(-4.0, 10.0) * draw_scale, Vector2(12.0, 5.0) * draw_scale), faction_color, true)
		draw_rect(Rect2(wall_rect.position + Vector2(wall_rect.size.x - 8.0, 10.0) * draw_scale, Vector2(12.0, 5.0) * draw_scale), faction_color, true)


func _draw_settlement_level_buildings(center: Vector2, marker_scale: float, faction_color: Color, city_level: int) -> void:
	var draw_scale := maxf(0.70, marker_scale)
	if city_level == 1:
		_draw_pixel_settlement_building(center + Vector2(-32.0, 13.0) * draw_scale, draw_scale, 16.0, 12.0, faction_color)
		return
	_draw_pixel_settlement_building(center + Vector2(-34.0, 16.0) * draw_scale, draw_scale, 19.0, 14.0, faction_color)
	_draw_pixel_settlement_building(center + Vector2(33.0, 15.0) * draw_scale, draw_scale, 18.0, 13.0, faction_color.lightened(0.12))
	if city_level >= 3:
		_draw_pixel_settlement_building(center + Vector2(-5.0, 30.0) * draw_scale, draw_scale, 22.0, 15.0, faction_color.lightened(0.24))
		_draw_pixel_settlement_tower(center + Vector2(-44.0, -7.0) * draw_scale, draw_scale, faction_color)
		_draw_pixel_settlement_tower(center + Vector2(44.0, -7.0) * draw_scale, draw_scale, faction_color)


func _draw_pixel_settlement_building(center: Vector2, draw_scale: float, width: float, height: float, faction_color: Color) -> void:
	var half_width := width * 0.5 * draw_scale
	var half_height := height * 0.5 * draw_scale
	var body := Rect2(center + Vector2(-half_width, -half_height), Vector2(width * draw_scale, height * draw_scale))
	draw_rect(body, Color("#c9b991"), true)
	draw_rect(body, Color("#413a31"), false, maxf(0.8, draw_scale))
	draw_line(center + Vector2(-half_width - 1.0 * draw_scale, -half_height), center + Vector2(0.0, -half_height - 6.0 * draw_scale), faction_color.darkened(0.22), maxf(1.5, 2.0 * draw_scale), false)
	draw_line(center + Vector2(0.0, -half_height - 6.0 * draw_scale), center + Vector2(half_width + 1.0 * draw_scale, -half_height), faction_color.darkened(0.22), maxf(1.5, 2.0 * draw_scale), false)
	draw_rect(Rect2(center + Vector2(-1.6, 1.0) * draw_scale, Vector2(3.2, height * 0.42) * draw_scale), Color("#574333"), true)
	draw_rect(Rect2(center + Vector2(-half_width + 2.0 * draw_scale, -1.0 * draw_scale), Vector2(2.5, 2.5) * draw_scale), Color("#8fc5c6"), true)


func _draw_pixel_settlement_tower(center: Vector2, draw_scale: float, faction_color: Color) -> void:
	draw_rect(Rect2(center + Vector2(-5.0, -10.0) * draw_scale, Vector2(10.0, 20.0) * draw_scale), Color("#c7b58e"), true)
	draw_rect(Rect2(center + Vector2(-6.0, -12.0) * draw_scale, Vector2(12.0, 4.0) * draw_scale), Color("#49443a"), true)
	draw_rect(Rect2(center + Vector2(-3.0, -8.0) * draw_scale, Vector2(2.0, 3.0) * draw_scale), Color("#91c7c9"), true)
	draw_rect(Rect2(center + Vector2(1.0, -8.0) * draw_scale, Vector2(2.0, 3.0) * draw_scale), Color("#91c7c9"), true)
	draw_line(center + Vector2(0.0, -12.0) * draw_scale, center + Vector2(0.0, -22.0) * draw_scale, Color("#292620"), maxf(1.0, draw_scale), false)
	draw_rect(Rect2(center + Vector2(0.0, -22.0) * draw_scale, Vector2(8.0, 4.0) * draw_scale), faction_color, true)


func _draw_hex_grid() -> void:
	if _cells.is_empty() or _map_zoom < 1.15:
		return
	_hex_grid_segments_buffer.clear()
	for cell in _cells:
		_fill_hex_points(_hex_center(cell), _hex_grid_cell_points_buffer)
		# Draw three edges per cell; the opposite three belong to neighbors.
		for direction_index in range(3):
			var edge_index := posmod(-direction_index, 6)
			_hex_grid_segments_buffer.append(_hex_grid_cell_points_buffer[edge_index])
			_hex_grid_segments_buffer.append(_hex_grid_cell_points_buffer[(edge_index + 1) % 6])
	if not _hex_grid_segments_buffer.is_empty():
		draw_multiline(_hex_grid_segments_buffer, Palette.MAP_HEX_GRID, maxf(0.16, 0.16 * _map_zoom), true)


func _draw_coastlines() -> void:
	if _cells.is_empty() or _map_zoom < 0.28:
		return
	var shoreline := PackedVector2Array()
	for cell in _cells:
		if CampaignState.get_world_terrain(cell) != "water":
			continue
		var corners := _hex_points(_hex_center(cell))
		for direction_index in range(3):
			var neighbor := cell + NEIGHBOR_OFFSETS[direction_index]
			if not _is_map_cell_explored(neighbor) or CampaignState.get_world_terrain(neighbor) == "water":
				continue
			var edge_index := posmod(-direction_index, 6)
			shoreline.append(corners[edge_index])
			shoreline.append(corners[(edge_index + 1) % 6])
	if not shoreline.is_empty():
		draw_multiline(shoreline, Palette.MAP_COASTLINE, maxf(0.7, 1.1 * _map_zoom), true)


func _draw_roads() -> void:
	if _map_zoom < 0.28:
		return
	var road_segments := PackedVector2Array()
	road_segments = _append_city_road_segments(CampaignState.cities, -2, road_segments, true)
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		var cities: Array = kingdom.get("cities", [])
		road_segments = _append_city_road_segments(cities, kingdom_index, road_segments, false)
	if road_segments.is_empty():
		return
	draw_multiline(road_segments, Palette.MAP_ROAD_SHADOW, maxf(1.1, 4.2 * _map_zoom), true)
	draw_multiline(road_segments, Palette.MAP_ROAD_LIGHT, maxf(0.7, 1.8 * _map_zoom), true)
	_draw_trade_route_roads()


func _draw_trade_route_roads() -> void:
	for route in CampaignState.trade_routes:
		var route_cells_value: Variant = route.get("cells", [])
		if not route_cells_value is Array or route_cells_value.size() < 2:
			continue
		var road_segments := PackedVector2Array()
		for index in range(route_cells_value.size() - 1):
			var start_cell := WorldGeneratorScript.array_to_cell(route_cells_value[index], Vector2i(9999, 9999))
			var finish_cell := WorldGeneratorScript.array_to_cell(route_cells_value[index + 1], Vector2i(9999, 9999))
			if not _is_map_cell_explored(start_cell) or not _is_map_cell_explored(finish_cell):
				continue
			var start_point := _hex_center(start_cell)
			var finish_point := _hex_center(finish_cell)
			if not _point_is_visible((start_point + finish_point) * 0.5, 24.0 * _map_zoom):
				continue
			road_segments.append(start_point)
			road_segments.append(finish_point)
		if road_segments.is_empty():
			continue
		var route_open := CampaignState.is_trade_route_operational(route)
		var route_color := Color(0.91, 0.68, 0.29, 0.96) if route_open else Color(0.55, 0.44, 0.34, 0.82)
		draw_multiline(road_segments, Color(0.12, 0.10, 0.08, 0.88), maxf(2.2, 5.2 * _map_zoom), true)
		draw_multiline(road_segments, route_color, maxf(1.2, 2.6 * _map_zoom), true)


func _append_city_road_segments(
		cities: Array,
		owner_id: int,
		road_segments: PackedVector2Array,
		player_owned: bool = false
) -> PackedVector2Array:
	if cities.size() < 2:
		return road_segments
	var capital_cell := _get_city_capital_anchor_cell(cities, player_owned)
	if not WorldGeneratorScript.is_inside_world(capital_cell):
		return road_segments
	for city_index in range(cities.size()):
		var city_value: Variant = cities[city_index]
		if not city_value is Dictionary:
			continue
		var city_data: Dictionary = city_value
		var destination := WorldGeneratorScript.array_to_cell(city_data.get("cell", []), Vector2i(9999, 9999))
		if destination == capital_cell or not WorldGeneratorScript.is_inside_world(destination):
			continue
		var route: Array[Vector2i] = StrategicMapDetailsScript.axial_line(capital_cell, destination)
		for step in range(route.size() - 1):
			var start_cell := route[step]
			var finish_cell := route[step + 1]
			if not _is_map_cell_explored(start_cell) or not _is_map_cell_explored(finish_cell):
				continue
			if CampaignState.get_world_terrain(start_cell) == "water" or CampaignState.get_world_terrain(finish_cell) == "water":
				continue
			var start_owner := int(_owner_lookup.get(start_cell, -1))
			var finish_owner := int(_owner_lookup.get(finish_cell, -1))
			if (start_owner != -1 and start_owner != owner_id) or (finish_owner != -1 and finish_owner != owner_id):
				continue
			var start_point := _hex_center(start_cell)
			var finish_point := _hex_center(finish_cell)
			var direction := (finish_point - start_point).normalized()
			if step == 0:
				start_point += direction * 12.0 * _map_zoom
			if step == route.size() - 2:
				finish_point -= direction * 12.0 * _map_zoom
			if start_point.distance_to(finish_point) < 3.0:
				continue
			if not _point_is_visible((start_point + finish_point) * 0.5, 24.0 * _map_zoom):
				continue
			road_segments.append(start_point)
			road_segments.append(finish_point)
	return road_segments


func _draw_territory_borders() -> void:
	if _cells.is_empty():
		return
	var boundary_segments := PackedVector2Array()
	var disputed_segments := PackedVector2Array()
	for cell in _cells:
		var cell_owner := int(_owner_lookup.get(cell, -1))
		for direction_index in range(3):
			var neighbor := cell + NEIGHBOR_OFFSETS[direction_index]
			if not _is_map_cell_explored(neighbor):
				continue
			var neighbor_owner := int(_owner_lookup.get(neighbor, -1))
			if cell_owner == neighbor_owner or (cell_owner == -1 and neighbor_owner == -1):
				continue
			var corners := _hex_points(_hex_center(cell))
			var edge_index := posmod(-direction_index, 6)
			var edge_start := corners[edge_index]
			var edge_finish := corners[(edge_index + 1) % 6]
			if not _point_is_visible((edge_start + edge_finish) * 0.5, 12.0 * _map_zoom):
				continue
			if cell_owner == TerritoryCatalogScript.OWNER_DISPUTED or neighbor_owner == TerritoryCatalogScript.OWNER_DISPUTED:
				disputed_segments.append(edge_start)
				disputed_segments.append(edge_finish)
			else:
				boundary_segments.append(edge_start)
				boundary_segments.append(edge_finish)
	if not boundary_segments.is_empty():
		draw_multiline(boundary_segments, Palette.MAP_BORDER_SHADOW, maxf(0.55, 1.8 * _map_zoom), true)
		draw_multiline(boundary_segments, Palette.MAP_CLAIM_BORDER, maxf(0.4, 0.9 * _map_zoom), true)
	if not disputed_segments.is_empty():
		draw_multiline(disputed_segments, Palette.MAP_BORDER_SHADOW, maxf(0.6, 1.9 * _map_zoom), true)
		draw_multiline(disputed_segments, Color("#d4a34e"), maxf(0.5, 1.15 * _map_zoom), true)


func _draw_province_improvements() -> void:
	var drawn_markers := 0
	_province_improvement_line_points.clear()
	_province_improvement_line_colors.clear()

	if AppSession.live_world_mode:
		for record_index in _live_world_visible_improvement_indices:
			var record: Dictionary = _live_world_improvement_draw_records[record_index]
			var cached_cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
			if _draw_province_improvement_marker(
					cached_cell,
					record.get("color", Color("#d9b65d")),
					record.get("icon") as Texture2D,
					int(record.get("visual_stage", 1))
				):
				drawn_markers += 1
	else:
		for city_data in CampaignState.cities:
			var parent_level := CityDevelopmentCatalogScript.get_city_level(int(city_data.get("population", 1)))
			var improvements_value: Variant = city_data.get("province_improvements", [])
			if not improvements_value is Array:
				continue
			for improvement in improvements_value:
				if not improvement is Dictionary:
					continue
				var improvement_id := str(improvement.get("id", ""))
				var cell := WorldGeneratorScript.array_to_cell(improvement.get("cell", []))
				if _draw_province_improvement_marker(cell, _province_improvement_color(improvement_id), GameIconCatalogScript.province_improvement_icon(improvement_id), parent_level):
					drawn_markers += 1
		for kingdom in CampaignState.kingdoms:
			var kingdom_cities_value: Variant = kingdom.get("cities", [])
			if not kingdom_cities_value is Array:
				continue
			for city_data in kingdom_cities_value:
				if not city_data is Dictionary:
					continue
				var parent_level := CityDevelopmentCatalogScript.get_city_level(int(city_data.get("population", 1)))
				var improvements_value: Variant = city_data.get("province_improvements", [])
				if not improvements_value is Array:
					continue
				for improvement in improvements_value:
					if not improvement is Dictionary:
						continue
					var improvement_id := str(improvement.get("id", ""))
					var cell := WorldGeneratorScript.array_to_cell(improvement.get("cell", []))
					if _draw_province_improvement_marker(cell, _province_improvement_color(improvement_id), GameIconCatalogScript.province_improvement_icon(improvement_id), parent_level):
						drawn_markers += 1

	if not _province_improvement_line_points.is_empty():
		draw_multiline_colors(_province_improvement_line_points, _province_improvement_line_colors, maxf(1.0, 2.0 * _map_zoom), true)
	_live_world_last_province_improvement_count = drawn_markers


func _province_improvement_color(improvement_id: String) -> Color:
	match improvement_id:
		"farm_plot":
			return Color("#8fb66b")
		"trade_post":
			return Color("#e0c16c")
		"woodland_camp":
			return Color("#79a879")
		"stone_quarry":
			return Color("#a6aab0")
		"watchtower":
			return Color("#e5a14a")
		"arcane_conduit":
			return Color("#82d7e8")
	return Color("#d9b65d")


func _draw_province_improvement_marker(
		cell: Vector2i,
		small_color: Color,
		improvement_icon: Texture2D,
		development_stage: int = 1
) -> bool:
	if not _is_map_cell_explored(cell):
		return false
	var screen_point := _hex_center(cell)
	if not _point_is_visible(screen_point, 56.0 * _map_zoom):
		return false
	var stage := StrategicMapDetailsScript.get_improvement_visual_stage(development_stage)
	if _map_zoom < 0.34:
		_draw_improvement_level_symbol(screen_point, small_color, stage)
		return true
	if is_instance_valid(improvement_icon):
		var source_size := Vector2(improvement_icon.get_width(), improvement_icon.get_height())
		var stage_scale := 1.0 if stage == 1 else (1.16 if stage == 2 else 1.32)
		var target_long_side := maxf(14.0, 26.0 * _map_zoom * stage_scale)
		var icon_size := source_size * (target_long_side / maxf(source_size.x, source_size.y))
		draw_circle(screen_point + Vector2(0.0, 2.0 * _map_zoom), maxf(icon_size.x, icon_size.y) * 0.49, Palette.MAP_OBJECT_SHADOW)
		draw_texture_rect(improvement_icon, Rect2(screen_point - icon_size * 0.5, icon_size), false, Color.WHITE)
	else:
		draw_circle(screen_point, maxf(3.0, 4.0 * _map_zoom), Palette.MAP_OBJECT_SHADOW)
	_draw_improvement_stage_architecture(screen_point, small_color, stage)
	return true


func _draw_improvement_level_symbol(center: Vector2, accent: Color, stage: int) -> void:
	# Improvement centers are screen-space too; fixed pixel dimensions avoid
	# huge symbols at the world overview zoom.
	var unit := 1.0
	draw_rect(Rect2(center + Vector2(-9.0, -7.0) * unit, Vector2(18.0, 14.0) * unit), Color("#252b2a"), true)
	draw_rect(Rect2(center + Vector2(-7.0, -5.0) * unit, Vector2(14.0, 10.0) * unit), accent.darkened(0.12), true)
	draw_rect(Rect2(center + Vector2(-4.0, -3.0) * unit, Vector2(3.0, 5.0) * unit), Color("#ead9aa"), true)
	if stage >= 2:
		draw_rect(Rect2(center + Vector2(2.0, -7.0) * unit, Vector2(5.0, 10.0) * unit), Color("#b9aa89"), true)
		draw_rect(Rect2(center + Vector2(1.0, -8.0) * unit, Vector2(7.0, 2.0) * unit), accent, true)
	if stage >= 3:
		draw_rect(Rect2(center + Vector2(-1.0, -12.0) * unit, Vector2(4.0, 6.0) * unit), Color("#d9d4c6"), true)
		draw_rect(Rect2(center + Vector2(3.0, -12.0) * unit, Vector2(5.0, 2.0) * unit), accent.lightened(0.25), true)


func _draw_improvement_stage_architecture(center: Vector2, accent: Color, stage: int) -> void:
	var stage_scale := 1.0 if stage == 1 else (1.12 if stage == 2 else 1.24)
	var draw_scale := clampf(_map_zoom, 0.62, 1.35) * stage_scale
	draw_rect(Rect2(center + Vector2(-17.0, 10.0) * draw_scale, Vector2(34.0, 4.0) * draw_scale), Color("#302a25"), true)
	if stage >= 2:
		draw_rect(Rect2(center + Vector2(-17.0, -12.0) * draw_scale, Vector2(7.0, 12.0) * draw_scale), Color("#b7a681"), true)
		draw_rect(Rect2(center + Vector2(-18.0, -14.0) * draw_scale, Vector2(9.0, 3.0) * draw_scale), accent.darkened(0.08), true)
		draw_rect(Rect2(center + Vector2(10.0, -9.0) * draw_scale, Vector2(7.0, 9.0) * draw_scale), Color("#a99a78"), true)
	if stage >= 3:
		draw_rect(Rect2(center + Vector2(11.0, -22.0) * draw_scale, Vector2(5.0, 13.0) * draw_scale), Color("#d2c49f"), true)
		draw_rect(Rect2(center + Vector2(9.0, -24.0) * draw_scale, Vector2(9.0, 3.0) * draw_scale), accent.lightened(0.24), true)
		draw_line(center + Vector2(15.0, -21.0) * draw_scale, center + Vector2(15.0, -29.0) * draw_scale, Color("#272522"), maxf(1.0, draw_scale), false)
		draw_rect(Rect2(center + Vector2(15.0, -29.0) * draw_scale, Vector2(7.0, 4.0) * draw_scale), accent, true)


func _draw_neutral_locations() -> void:
	var drawn_markers := 0
	_neutral_location_line_points.clear()
	_neutral_location_line_colors.clear()

	if AppSession.live_world_mode:
		for record_index in _live_world_visible_neutral_indices:
			var record: Dictionary = _live_world_neutral_draw_records[record_index]
			var cached_cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
			if _draw_neutral_location_marker(
					cached_cell,
					str(record.get("type_id", "ancient_ruins")),
					record.get("color", Color("#d9b66c")),
					bool(record.get("cleared", false)),
					int(record.get("owner_id", -2)),
					bool(record.get("is_nexus", false)),
					record.get("poi_icon") as Texture2D,
					record.get("guard_icon") as Texture2D,
					str(record.get("marker", "?")),
					int(record.get("garrison_count", 0)),
					record.get("owner_color", Color("#8b8b8b"))
				):
				drawn_markers += 1
	else:
		for location in CampaignState.neutral_locations:
			if not location is Dictionary:
				continue
			var type_id := str(location.get("type", "ancient_ruins"))
			var is_cleared := bool(location.get("cleared", false))
			var owner_id := int(location.get("cleared_by", -2))
			var is_nexus := type_id == "leyline_nexus"
			var owner_color := PLAYER_TEAM_COLOR if owner_id == -1 else (_kingdom_color(owner_id) if owner_id >= 0 and owner_id < CampaignState.kingdoms.size() else Color("#8b8b8b"))
			var garrison_count := 0
			if is_cleared and is_nexus and _map_zoom >= 0.52:
				garrison_count = ConquestCatalogScript.normalize_leyline_garrison(location.get("garrison", [])).size()
			if _draw_neutral_location_marker(
					WorldGeneratorScript.array_to_cell(location.get("cell", [])),
					type_id,
					WorldLocationCatalogScript.get_color(type_id),
					is_cleared,
					owner_id,
					is_nexus,
					GameIconCatalogScript.world_location_icon(type_id),
					GameIconCatalogScript.neutral_guard_icon(type_id),
					WorldLocationCatalogScript.get_marker(type_id),
					garrison_count,
					owner_color
				):
				drawn_markers += 1

	if not _neutral_location_line_points.is_empty():
		draw_multiline_colors(_neutral_location_line_points, _neutral_location_line_colors, maxf(1.0, 2.0 * _map_zoom), true)
	_live_world_last_neutral_location_count = drawn_markers


@warning_ignore("unused_parameter")
func _draw_neutral_location_marker(
		cell: Vector2i,
		type_id: String,
		base_color: Color,
		is_cleared: bool,
		owner_id: int,
		is_nexus: bool,
		poi_icon: Texture2D,
		guard_icon: Texture2D,
		marker: String,
		garrison_count: int,
		owner_color: Color
) -> bool:
	if not _is_map_cell_explored(cell):
		return false
	var center := _hex_center(cell)
	if not _point_is_visible(center, 20.0 * _map_zoom):
		return false
	var marker_color := base_color
	var currently_visible := _is_map_cell_visible(cell)
	if is_cleared:
		marker_color = marker_color.darkened(0.58)
	elif not currently_visible:
		marker_color = marker_color.darkened(0.30)
	var radius := maxf(8.0, 16.0 * _map_zoom)
	if _map_zoom < 0.30:
		radius = maxf(2.3, 3.2 * _map_zoom)
		var previous := center + Vector2(radius, 0.0)
		for segment in range(1, 9):
			var angle := TAU * float(segment) / 8.0
			var next := center + Vector2(cos(angle), sin(angle)) * radius
			_neutral_location_line_points.append(previous)
			_neutral_location_line_points.append(next)
			# draw_multiline_colors expects one color for each point pair/segment.
			_neutral_location_line_colors.append(marker_color)
			previous = next
		return true

	_neutral_diamond_points.clear()
	_neutral_diamond_points.append(center + Vector2(0.0, -radius))
	_neutral_diamond_points.append(center + Vector2(radius * 0.82, 0.0))
	_neutral_diamond_points.append(center + Vector2(0.0, radius))
	_neutral_diamond_points.append(center + Vector2(-radius * 0.82, 0.0))
	draw_colored_polygon(_neutral_diamond_points, Color("#171b20"))
	draw_polyline(_closed_polygon(_neutral_diamond_points), marker_color, maxf(1.0, 1.4 * _map_zoom), true)
	if is_cleared and is_nexus:
		draw_arc(center, radius + maxf(3.0, 4.0 * _map_zoom), 0.0, TAU, 28, owner_color, maxf(1.4, 2.0 * _map_zoom), true)
		if _map_zoom >= 0.52:
			draw_string(ThemeDB.fallback_font, center + Vector2(radius * 0.70, radius * 1.18), "%d/%d" % [garrison_count, ConquestCatalogScript.LEYLINE_GARRISON_CAPACITY], HORIZONTAL_ALIGNMENT_LEFT, -1.0, maxi(8, roundi(9.0 * _map_zoom)), owner_color)
	if is_instance_valid(poi_icon):
		var source_size := Vector2(poi_icon.get_width(), poi_icon.get_height())
		var target_long_side := 32.0 * _map_zoom
		var icon_size := source_size * (target_long_side / maxf(source_size.x, source_size.y))
		var icon_tint := Color.WHITE if currently_visible and not is_cleared else Color(0.62, 0.62, 0.62, 0.92)
		draw_texture_rect(poi_icon, Rect2(center - icon_size * 0.5, icon_size), false, icon_tint)
	else:
		draw_circle(center, maxf(1.6, 2.2 * _map_zoom), marker_color)
		if _map_zoom >= 0.56:
			draw_string(ThemeDB.fallback_font, center + Vector2(-3.5, 4.0) * _map_zoom, marker, HORIZONTAL_ALIGNMENT_LEFT, -1.0, maxi(8, roundi(10.0 * _map_zoom)), Palette.UI_TEXT_PURE)
	if not is_cleared and _map_zoom >= 0.48 and is_instance_valid(guard_icon):
		var badge_size := Vector2.ONE * maxf(16.0, 21.0 * _map_zoom)
		var badge_center := center + Vector2(radius * 0.88, radius * 0.78)
		draw_circle(badge_center, badge_size.x * 0.62, Color("#1b1715"))
		draw_arc(badge_center, badge_size.x * 0.62, 0.0, TAU, 18, Color("#b84e40"), maxf(1.0, 1.25 * _map_zoom), true)
		draw_texture_rect(guard_icon, Rect2(badge_center - badge_size * 0.5, badge_size), false, Color.WHITE)
	return true


func _begin_live_world_detail_draw_cache_build() -> void:
	if not _live_world_detail_draw_cache_dirty:
		return
	if _live_world_detail_draw_cache_building and _live_world_detail_cache_active_generation == _live_world_detail_draw_cache_generation:
		return
	if not _live_world_settlement_level_snapshot_initialized:
		_track_live_world_settlement_level_changes()
	_live_world_detail_draw_cache_building = true
	_live_world_detail_cache_active_generation = _live_world_detail_draw_cache_generation
	_live_world_detail_cache_build_source_revision = _live_world_detail_sources_revision
	_live_world_detail_cache_last_started_msec = Time.get_ticks_msec()
	_live_world_detail_cache_phase = 0
	_live_world_detail_cache_player_city_index = 0
	_live_world_detail_cache_player_improvement_index = 0
	_live_world_detail_cache_player_outpost_index = 0
	_live_world_detail_cache_kingdom_index = 0
	_live_world_detail_cache_kingdom_city_index = 0
	_live_world_detail_cache_kingdom_improvement_index = 0
	_live_world_detail_cache_kingdom_outpost_index = 0
	_live_world_detail_cache_neutral_index = 0
	# These fields may point at authoritative CampaignState dictionaries/arrays.
	# Rebind the scratch references instead of clearing their backing containers.
	_live_world_detail_cache_current_city = {}
	_live_world_detail_cache_current_improvements = []
	_live_world_detail_cache_current_kingdom = {}
	_live_world_detail_cache_current_kingdom_cities = []
	_live_world_detail_cache_current_kingdom_outposts = []
	_live_world_detail_cache_next_improvements.clear()
	_live_world_detail_cache_next_neutral.clear()
	_live_world_detail_cache_next_cities.clear()
	_live_world_detail_cache_next_outposts.clear()
	_live_world_detail_cache_next_city_record_indices.clear()
	_live_world_detail_cache_player_people_id = _player_faction_people_id_cache


func _append_live_world_city_improvement_record(
		target_records: Array[Dictionary],
		improvement_value: Dictionary,
		development_level: int
) -> void:
	var improvement_id := str(improvement_value.get("id", ""))
	if improvement_id.is_empty():
		return
	var improvement_cell := WorldGeneratorScript.array_to_cell(improvement_value.get("cell", []), Vector2i(9999, 9999))
	if improvement_cell == Vector2i(9999, 9999):
		return
	target_records.append({
		"cell": improvement_cell,
		"color": _province_improvement_color(improvement_id),
		"icon": GameIconCatalogScript.province_improvement_icon(improvement_id),
		"visual_stage": StrategicMapDetailsScript.get_improvement_visual_stage(development_level),
	})


func _process_live_world_detail_draw_cache_slice(deadline_usec: int) -> void:
	if not _live_world_detail_draw_cache_dirty and not _live_world_detail_draw_cache_building:
		return
	_begin_live_world_detail_draw_cache_build()
	while _live_world_detail_draw_cache_building and Time.get_ticks_usec() < deadline_usec:
		if _live_world_detail_cache_active_generation != _live_world_detail_draw_cache_generation:
			_live_world_detail_draw_cache_building = false
			return
		match _live_world_detail_cache_phase:
			0: # Player cities.
				if _live_world_detail_cache_player_city_index >= CampaignState.cities.size():
					_live_world_detail_cache_phase = 2
					continue
				var city_value: Variant = CampaignState.cities[_live_world_detail_cache_player_city_index]
				if not city_value is Dictionary:
					_live_world_detail_cache_player_city_index += 1
					continue
				var city_data: Dictionary = city_value
				var player_event_badge := _get_live_world_city_event_badge(city_data.get("active_random_events", []))
				var cell := WorldGeneratorScript.array_to_cell(city_data.get("cell", []))
				var development_level := CityDevelopmentCatalogScript.get_city_level(int(city_data.get("population", 1)))
				var player_city_visual_key := _settlement_visual_key(-1, cell)
				var player_city_record := {
					"cell": cell,
					"name": str(city_data.get("name", "Поселение")),
					"city_index": _live_world_detail_cache_player_city_index,
					"visual_key": player_city_visual_key,
					"is_capital": LiveWorldMapVisualCatalogScript.is_capital_city(city_data, _live_world_detail_cache_player_city_index, true, CampaignState.player_capital_cell),
					"is_player": true,
					"faction_index": 1,
					"people_id": _live_world_detail_cache_player_people_id,
					"population": int(city_data.get("population", 1)),
					"development_level": development_level,
					"active_random_events": city_data.get("active_random_events", []),
					"event_badge_code": str(player_event_badge.get("code", "")),
					"event_badge_turns": int(player_event_badge.get("turns", 0)),
					"event_badge_color": player_event_badge.get("color", Color("#8d7770")),
					"wall_level": CitySiegeCatalogScript.get_wall_level(city_data),
					"siege_active": _has_live_world_siege(city_data),
					"siege_progress": _get_live_world_siege_progress(city_data),
					"color": PLAYER_TEAM_COLOR,
				}
				_live_world_detail_cache_next_cities.append(player_city_record)
				_live_world_detail_cache_next_city_record_indices[player_city_visual_key] = _live_world_detail_cache_next_cities.size() - 1
				_live_world_detail_cache_current_city = city_data
				var improvements_value: Variant = city_data.get("province_improvements", [])
				_live_world_detail_cache_current_improvements = improvements_value if improvements_value is Array else []
				_live_world_detail_cache_player_improvement_index = 0
				_live_world_detail_cache_phase = 1
			1: # Player city improvements, one record per work unit.
				if _live_world_detail_cache_player_improvement_index >= _live_world_detail_cache_current_improvements.size():
					_live_world_detail_cache_player_city_index += 1
					_live_world_detail_cache_phase = 0
					continue
				var improvement_value: Variant = _live_world_detail_cache_current_improvements[_live_world_detail_cache_player_improvement_index]
				if improvement_value is Dictionary:
					var development_level := CityDevelopmentCatalogScript.get_city_level(int(_live_world_detail_cache_current_city.get("population", 1)))
					_append_live_world_city_improvement_record(_live_world_detail_cache_next_improvements, improvement_value, development_level)
				_live_world_detail_cache_player_improvement_index += 1
			2: # Player outposts.
				if _live_world_detail_cache_player_outpost_index >= CampaignState.outposts.size():
					_live_world_detail_cache_phase = 3
					continue
				var outpost_value: Variant = CampaignState.outposts[_live_world_detail_cache_player_outpost_index]
				_live_world_detail_cache_player_outpost_index += 1
				if not outpost_value is Dictionary:
					continue
				var outpost_data: Dictionary = outpost_value
				_live_world_detail_cache_next_outposts.append({
					"cell": WorldGeneratorScript.array_to_cell(outpost_data.get("cell", []), Vector2i(9999, 9999)),
					"name": str(outpost_data.get("name", "Застава")),
					"is_player": true,
					"people_id": _live_world_detail_cache_player_people_id,
					"color": PLAYER_TEAM_COLOR,
					"standard": _get_cached_faction_standard_texture(_live_world_detail_cache_player_people_id),
				})
			3: # Select the next kingdom.
				if _live_world_detail_cache_kingdom_index >= CampaignState.kingdoms.size():
					_live_world_detail_cache_phase = 7
					continue
				var kingdom_value: Variant = CampaignState.kingdoms[_live_world_detail_cache_kingdom_index]
				_live_world_detail_cache_kingdom_index += 1
				if not kingdom_value is Dictionary:
					continue
				_live_world_detail_cache_current_kingdom = kingdom_value
				var faction_value: Variant = _live_world_detail_cache_current_kingdom.get("faction", {})
				var faction_record: Dictionary = faction_value if faction_value is Dictionary else {}
				_live_world_detail_cache_current_people_id = str(faction_record.get("people_id", "stoneborn"))
				var cities_value: Variant = _live_world_detail_cache_current_kingdom.get("cities", [])
				var outposts_value: Variant = _live_world_detail_cache_current_kingdom.get("outposts", [])
				_live_world_detail_cache_current_kingdom_cities = cities_value if cities_value is Array else []
				_live_world_detail_cache_current_kingdom_outposts = outposts_value if outposts_value is Array else []
				_live_world_detail_cache_kingdom_city_index = 0
				_live_world_detail_cache_kingdom_outpost_index = 0
				_live_world_detail_cache_phase = 4
			4: # Kingdom cities.
				if _live_world_detail_cache_kingdom_city_index >= _live_world_detail_cache_current_kingdom_cities.size():
					_live_world_detail_cache_phase = 6
					continue
				var city_value: Variant = _live_world_detail_cache_current_kingdom_cities[_live_world_detail_cache_kingdom_city_index]
				if not city_value is Dictionary:
					_live_world_detail_cache_kingdom_city_index += 1
					continue
				var city_data: Dictionary = city_value
				var kingdom_event_badge := _get_live_world_city_event_badge(city_data.get("active_random_events", []))
				var cell := WorldGeneratorScript.array_to_cell(city_data.get("cell", []))
				var development_level := CityDevelopmentCatalogScript.get_city_level(int(city_data.get("population", 1)))
				var kingdom_id := _live_world_detail_cache_kingdom_index - 1
				var kingdom_city_visual_key := _settlement_visual_key(kingdom_id, cell)
				var kingdom_city_record := {
					"cell": cell,
					"name": str(city_data.get("name", "Поселение")),
					"city_index": _live_world_detail_cache_kingdom_city_index,
					"visual_key": kingdom_city_visual_key,
					"is_capital": LiveWorldMapVisualCatalogScript.is_capital_city(city_data, _live_world_detail_cache_kingdom_city_index),
					"is_player": false,
					"faction_index": kingdom_id + 2,
					"people_id": _live_world_detail_cache_current_people_id,
					"population": int(city_data.get("population", 1)),
					"development_level": development_level,
					"active_random_events": city_data.get("active_random_events", []),
					"event_badge_code": str(kingdom_event_badge.get("code", "")),
					"event_badge_turns": int(kingdom_event_badge.get("turns", 0)),
					"event_badge_color": kingdom_event_badge.get("color", Color("#8d7770")),
					"wall_level": CitySiegeCatalogScript.get_wall_level(city_data),
					"siege_active": _has_live_world_siege(city_data),
					"siege_progress": _get_live_world_siege_progress(city_data),
					"color": _kingdom_color(kingdom_id),
				}
				_live_world_detail_cache_next_cities.append(kingdom_city_record)
				_live_world_detail_cache_next_city_record_indices[kingdom_city_visual_key] = _live_world_detail_cache_next_cities.size() - 1
				_live_world_detail_cache_current_city = city_data
				var improvements_value: Variant = city_data.get("province_improvements", [])
				_live_world_detail_cache_current_improvements = improvements_value if improvements_value is Array else []
				_live_world_detail_cache_kingdom_improvement_index = 0
				_live_world_detail_cache_phase = 5
			5: # Kingdom city improvements.
				if _live_world_detail_cache_kingdom_improvement_index >= _live_world_detail_cache_current_improvements.size():
					_live_world_detail_cache_kingdom_city_index += 1
					_live_world_detail_cache_phase = 4
					continue
				var improvement_value: Variant = _live_world_detail_cache_current_improvements[_live_world_detail_cache_kingdom_improvement_index]
				if improvement_value is Dictionary:
					var development_level := CityDevelopmentCatalogScript.get_city_level(int(_live_world_detail_cache_current_city.get("population", 1)))
					_append_live_world_city_improvement_record(_live_world_detail_cache_next_improvements, improvement_value, development_level)
				_live_world_detail_cache_kingdom_improvement_index += 1
			6: # Kingdom outposts.
				if _live_world_detail_cache_kingdom_outpost_index >= _live_world_detail_cache_current_kingdom_outposts.size():
					_live_world_detail_cache_phase = 3
					continue
				var outpost_value: Variant = _live_world_detail_cache_current_kingdom_outposts[_live_world_detail_cache_kingdom_outpost_index]
				_live_world_detail_cache_kingdom_outpost_index += 1
				if not outpost_value is Dictionary:
					continue
				var outpost_data: Dictionary = outpost_value
				var kingdom_id := _live_world_detail_cache_kingdom_index - 1
				_live_world_detail_cache_next_outposts.append({
					"cell": WorldGeneratorScript.array_to_cell(outpost_data.get("cell", []), Vector2i(9999, 9999)),
					"name": str(outpost_data.get("name", "Застава")),
					"is_player": false,
					"people_id": _live_world_detail_cache_current_people_id,
					"color": _kingdom_color(kingdom_id),
					"standard": _get_cached_kingdom_standard_texture(kingdom_id),
				})
			7: # Neutral locations.
				if _live_world_detail_cache_neutral_index >= CampaignState.neutral_locations.size():
					_live_world_detail_cache_phase = 8
					continue
				var location_value: Variant = CampaignState.neutral_locations[_live_world_detail_cache_neutral_index]
				_live_world_detail_cache_neutral_index += 1
				if not location_value is Dictionary:
					continue
				var location: Dictionary = location_value
				var type_id := str(location.get("type", "ancient_ruins"))
				var is_cleared := bool(location.get("cleared", false))
				var owner_id := int(location.get("cleared_by", -2))
				var is_nexus := type_id == "leyline_nexus"
				var owner_color := PLAYER_TEAM_COLOR if owner_id == -1 else (_kingdom_color(owner_id) if owner_id >= 0 and owner_id < CampaignState.kingdoms.size() else Color("#8b8b8b"))
				var garrison_count := 0
				if is_cleared and is_nexus:
					garrison_count = ConquestCatalogScript.normalize_leyline_garrison(location.get("garrison", [])).size()
				_live_world_detail_cache_next_neutral.append({
					"cell": WorldGeneratorScript.array_to_cell(location.get("cell", [])),
					"type_id": type_id,
					"color": WorldLocationCatalogScript.get_color(type_id),
					"cleared": is_cleared,
					"owner_id": owner_id,
					"is_nexus": is_nexus,
					"poi_icon": GameIconCatalogScript.world_location_icon(type_id),
					"guard_icon": GameIconCatalogScript.neutral_guard_icon(type_id),
					"marker": WorldLocationCatalogScript.get_marker(type_id),
					"garrison_count": garrison_count,
					"owner_color": owner_color,
				})
			8: # Commit atomically after all source records are prepared.
				if _live_world_detail_cache_active_generation != _live_world_detail_draw_cache_generation:
					_live_world_detail_draw_cache_building = false
					return
				var previous_improvements := _live_world_improvement_draw_records
				_live_world_improvement_draw_records = _live_world_detail_cache_next_improvements
				_live_world_detail_cache_next_improvements = previous_improvements
				_live_world_detail_cache_next_improvements.clear()
				var previous_neutral_records := _live_world_neutral_draw_records
				_live_world_neutral_draw_records = _live_world_detail_cache_next_neutral
				_live_world_detail_cache_next_neutral = previous_neutral_records
				_live_world_detail_cache_next_neutral.clear()
				var previous_city_records := _live_world_city_draw_records
				_live_world_city_draw_records = _live_world_detail_cache_next_cities
				_live_world_detail_cache_next_cities = previous_city_records
				_live_world_detail_cache_next_cities.clear()
				var previous_outpost_records := _live_world_outpost_draw_records
				_live_world_outpost_draw_records = _live_world_detail_cache_next_outposts
				_live_world_detail_cache_next_outposts = previous_outpost_records
				_live_world_detail_cache_next_outposts.clear()
				var previous_city_record_indices := _live_world_city_draw_record_indices
				_live_world_city_draw_record_indices = _live_world_detail_cache_next_city_record_indices
				_live_world_detail_cache_next_city_record_indices = previous_city_record_indices
				_live_world_detail_cache_next_city_record_indices.clear()
				_live_world_settlement_flash_draw_records_dirty = true
				_live_world_detail_draw_cache_dirty = _live_world_detail_cache_build_source_revision != _live_world_detail_sources_revision
				_live_world_detail_draw_cache_building = false
				_live_world_detail_cache_revision = _live_world_detail_cache_build_source_revision
				if _live_world_detail_draw_cache_dirty:
					var minimum_interval_msec := 1500 if _live_world_simulation_speed_multiplier >= 2.0 else 300
					_live_world_detail_cache_not_before_msec = maxi(
						Time.get_ticks_msec() + 250,
						_live_world_detail_cache_last_started_msec + minimum_interval_msec
					)
				if _live_world_detail_visibility_source_revision != CampaignState.live_world_revision_detail_geometry:
					_live_world_detail_visibility_dirty = true
					if _live_world_detail_visibility_building:
						_live_world_detail_visibility_pending_revision = true
					else:
						_live_world_detail_visibility_generation += 1
				queue_redraw()
				return
		if Time.get_ticks_usec() >= deadline_usec:
			break


func _begin_live_world_detail_visibility_cache_build() -> void:
	if not AppSession.live_world_mode or not _live_world_detail_visibility_dirty:
		return
	var viewport_size := get_viewport_rect().size
	var camera_bucket := Vector2i(
		floori(_camera_center_world.x / (HEX_SIZE * 4.0)),
		floori(_camera_center_world.y / (HEX_SIZE * 4.0))
	)
	var zoom_bucket := floori(log(maxf(_map_zoom, 0.001)) / log(2.0) * 4.0)
	_live_world_detail_visibility_signature_building = "%d:%d:%d:%d:%d:%d:%d:%d:%d" % [
		camera_bucket.x, camera_bucket.y, zoom_bucket,
		roundi(viewport_size.x), roundi(viewport_size.y),
		_live_world_city_draw_records.size(), _live_world_outpost_draw_records.size(),
		_live_world_improvement_draw_records.size() + _live_world_neutral_draw_records.size(),
		CampaignState.live_world_revision_detail_geometry,
	]
	if _live_world_detail_visibility_signature_building == _live_world_detail_visibility_signature:
		_live_world_detail_visibility_dirty = false
		return
	var conservative_zoom := pow(2.0, float(zoom_bucket) / 4.0)
	_live_world_detail_visibility_half_extent = viewport_size * 0.5 / maxf(0.001, conservative_zoom) + Vector2.ONE * (HEX_SIZE * 7.0)
	_live_world_detail_visibility_next_city_indices.clear()
	_live_world_detail_visibility_next_outpost_indices.clear()
	_live_world_detail_visibility_next_improvement_indices.clear()
	_live_world_detail_visibility_next_neutral_indices.clear()
	_live_world_detail_visibility_phase = 0
	_live_world_detail_visibility_index = 0
	_live_world_detail_visibility_active_generation = _live_world_detail_visibility_generation
	_live_world_detail_visibility_build_source_revision = CampaignState.live_world_revision_detail_geometry
	_live_world_detail_cache_last_started_msec = Time.get_ticks_msec()
	_live_world_detail_visibility_building = true


func _process_live_world_detail_visibility_cache_slice(deadline_usec: int) -> void:
	if _live_world_detail_visibility_building and _live_world_detail_visibility_active_generation != _live_world_detail_visibility_generation:
		_live_world_detail_visibility_building = false
	if not _live_world_detail_visibility_building:
		_begin_live_world_detail_visibility_cache_build()
	while _live_world_detail_visibility_building and Time.get_ticks_usec() < deadline_usec:
		if _live_world_detail_visibility_active_generation != _live_world_detail_visibility_generation:
			_live_world_detail_visibility_building = false
			return
		var source_records: Array = []
		match _live_world_detail_visibility_phase:
			0:
				source_records = _live_world_city_draw_records
			1:
				source_records = _live_world_outpost_draw_records
			2:
				source_records = _live_world_improvement_draw_records
			3:
				source_records = _live_world_neutral_draw_records
			_:
				var previous_visible_city_indices := _live_world_visible_city_indices
				_live_world_visible_city_indices = _live_world_detail_visibility_next_city_indices
				_live_world_detail_visibility_next_city_indices = previous_visible_city_indices
				_live_world_detail_visibility_next_city_indices.clear()
				var previous_visible_outpost_indices := _live_world_visible_outpost_indices
				_live_world_visible_outpost_indices = _live_world_detail_visibility_next_outpost_indices
				_live_world_detail_visibility_next_outpost_indices = previous_visible_outpost_indices
				_live_world_detail_visibility_next_outpost_indices.clear()
				var previous_visible_improvement_indices := _live_world_visible_improvement_indices
				_live_world_visible_improvement_indices = _live_world_detail_visibility_next_improvement_indices
				_live_world_detail_visibility_next_improvement_indices = previous_visible_improvement_indices
				_live_world_detail_visibility_next_improvement_indices.clear()
				var previous_visible_neutral_indices := _live_world_visible_neutral_indices
				_live_world_visible_neutral_indices = _live_world_detail_visibility_next_neutral_indices
				_live_world_detail_visibility_next_neutral_indices = previous_visible_neutral_indices
				_live_world_detail_visibility_next_neutral_indices.clear()
				_live_world_detail_visibility_signature = _live_world_detail_visibility_signature_building
				_live_world_detail_visibility_source_revision = _live_world_detail_visibility_build_source_revision
				_live_world_detail_visibility_dirty = _live_world_detail_visibility_pending_revision or _live_world_detail_visibility_build_source_revision != CampaignState.live_world_revision_detail_geometry
				_live_world_detail_visibility_pending_revision = false
				_live_world_detail_visibility_building = false
				if _live_world_detail_visibility_dirty:
					_live_world_detail_cache_not_before_msec = maxi(_live_world_detail_cache_not_before_msec, Time.get_ticks_msec() + 250)
				queue_redraw()
				return
		if _live_world_detail_visibility_index >= source_records.size():
			_live_world_detail_visibility_phase += 1
			_live_world_detail_visibility_index = 0
			continue
		var record: Dictionary = source_records[_live_world_detail_visibility_index]
		var cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
		var world_point := _hex_world_position(cell)
		if _is_map_cell_explored(cell) and absf(world_point.x - _camera_center_world.x) <= _live_world_detail_visibility_half_extent.x and absf(world_point.y - _camera_center_world.y) <= _live_world_detail_visibility_half_extent.y:
			match _live_world_detail_visibility_phase:
				0: _live_world_detail_visibility_next_city_indices.append(_live_world_detail_visibility_index)
				1: _live_world_detail_visibility_next_outpost_indices.append(_live_world_detail_visibility_index)
				2: _live_world_detail_visibility_next_improvement_indices.append(_live_world_detail_visibility_index)
				3: _live_world_detail_visibility_next_neutral_indices.append(_live_world_detail_visibility_index)
		_live_world_detail_visibility_index += 1


func _refresh_live_world_detail_visibility_cache(force: bool = false) -> void:
	if not AppSession.live_world_mode:
		return
	var viewport_size := get_viewport_rect().size
	var camera_bucket := Vector2i(
		floori(_camera_center_world.x / (HEX_SIZE * 4.0)),
		floori(_camera_center_world.y / (HEX_SIZE * 4.0))
	)
	var zoom_bucket := floori(log(maxf(_map_zoom, 0.001)) / log(2.0) * 4.0)
	var signature := "%d:%d:%d:%d:%d:%d:%d:%d:%d" % [
		camera_bucket.x, camera_bucket.y, zoom_bucket,
		roundi(viewport_size.x), roundi(viewport_size.y),
		_live_world_city_draw_records.size(), _live_world_outpost_draw_records.size(),
		_live_world_improvement_draw_records.size() + _live_world_neutral_draw_records.size(),
		CampaignState.live_world_revision_detail_geometry,
	]
	if force or signature != _live_world_detail_visibility_signature:
		_live_world_detail_visibility_signature_building = signature
		_live_world_detail_visibility_dirty = true
		if _live_world_detail_visibility_building:
			_live_world_detail_visibility_pending_revision = true
		else:
			_live_world_detail_visibility_generation += 1
		var now_msec := Time.get_ticks_msec()
		var minimum_interval_msec := 1500 if _live_world_simulation_speed_multiplier >= 2.0 else 300
		_live_world_detail_cache_not_before_msec = maxi(
			_live_world_detail_cache_not_before_msec,
			maxi(now_msec + 250, _live_world_detail_cache_last_started_msec + minimum_interval_msec)
		)
		_set_map_process_enabled(true)


func _has_live_world_siege(city_data: Dictionary) -> bool:
	var siege_value: Variant = city_data.get("siege_state", {})
	return siege_value is Dictionary and not siege_value.is_empty()


func _get_live_world_siege_progress(city_data: Dictionary) -> float:
	var siege_value: Variant = city_data.get("siege_state", {})
	if not siege_value is Dictionary or siege_value.is_empty():
		return 0.0
	return clampf(float(siege_value.get("progress", 0.0)), 0.0, 100.0)


func _get_live_world_city_event_badge(raw_events: Variant) -> Dictionary:
	if not raw_events is Array:
		return {}
	var selected_event: Dictionary = {}
	var selected_data: Dictionary = {}
	for active_event_value in raw_events:
		if not active_event_value is Dictionary:
			continue
		var active_event: Dictionary = active_event_value
		var event_data := RandomEventCatalogScript.get_event(str(active_event.get("event_id", "")))
		if event_data.is_empty():
			continue
		if selected_event.is_empty() or bool(event_data.get("negative", false)):
			selected_event = active_event
			selected_data = event_data
			if bool(event_data.get("negative", false)):
				break
	if selected_event.is_empty():
		return {}
	return {
		"code": str(selected_data.get("map_code", "СБ")),
		"turns": clampi(int(selected_event.get("remaining_turns", 0)), 0, RandomEventCatalogScript.MAX_EVENT_DURATION),
		"color": Color(str(selected_data.get("map_color", "#8d7770"))),
	}


func _draw_live_world_cached_city_outpost_markers() -> void:
	var event_badges_drawn := 0
	var siege_markers_drawn := 0
	var wall_markers_drawn := 0
	for record_index in _live_world_visible_city_indices:
		var record: Dictionary = _live_world_city_draw_records[record_index]
		var city_index := int(record.get("city_index", 0))
		var cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
		var center := _hex_center(cell)
		if not _is_map_cell_explored(cell) or not _point_is_visible(center, 156.0 * _map_zoom):
			continue
		_live_world_last_city_marker_count += 1
		var marker_color: Color = record.get("color", PLAYER_TEAM_COLOR)
		if not bool(record.get("is_player", false)) and not _is_map_cell_visible(cell):
			marker_color = marker_color.darkened(0.34)
		_draw_city_marker(
			center,
			marker_color,
			bool(record.get("is_capital", false)),
			bool(record.get("is_player", false)),
			int(record.get("faction_index", -1)),
			String(record.get("people_id", "stoneborn")),
			int(record.get("development_level", 1)),
			0.0
		)
		var wall_level := clampi(int(record.get("wall_level", 0)), 0, CitySiegeCatalogScript.MAX_WALL_LEVEL)
		if _map_zoom >= LiveWorldMapVisualCatalogScript.ZOOM_SHOW_CITY_DETAILS and wall_level > 0 and wall_markers_drawn < CitySiegeCatalogScript.MAX_VISIBLE_SIEGE_MARKERS and _map_zoom >= CitySiegeCatalogScript.SIEGE_MARKER_MIN_ZOOM:
			var wall_radius := maxf(CitySiegeCatalogScript.WALL_MARKER_MIN_RADIUS, CitySiegeCatalogScript.SIEGE_MARKER_RING_RADIUS * _map_zoom)
			var wall_color := Color("#c5aa78").lerp(Color("#e1d5b6"), float(wall_level - 1) / float(CitySiegeCatalogScript.MAX_WALL_LEVEL - 1))
			draw_arc(center, wall_radius, 0.0, TAU, CitySiegeCatalogScript.SIEGE_MARKER_ARC_SEGMENTS, wall_color, maxf(CitySiegeCatalogScript.WALL_MARKER_MIN_WIDTH, CitySiegeCatalogScript.SIEGE_MARKER_RING_WIDTH * _map_zoom), true)
			wall_markers_drawn += 1
		var siege_progress := clampf(float(record.get("siege_progress", 0.0)), 0.0, 100.0)
		if _map_zoom >= LiveWorldMapVisualCatalogScript.ZOOM_SHOW_CITY_DETAILS and bool(record.get("siege_active", false)) and siege_markers_drawn < CitySiegeCatalogScript.MAX_VISIBLE_SIEGE_MARKERS and _map_zoom >= CitySiegeCatalogScript.SIEGE_MARKER_MIN_ZOOM:
			var siege_radius := maxf(CitySiegeCatalogScript.SIEGE_MARKER_MIN_RADIUS, (CitySiegeCatalogScript.SIEGE_MARKER_RING_RADIUS + CitySiegeCatalogScript.SIEGE_MARKER_RADIUS_OFFSET) * _map_zoom)
			draw_arc(center, siege_radius, 0.0, TAU, CitySiegeCatalogScript.SIEGE_MARKER_ARC_SEGMENTS, Color("#311d1c", CitySiegeCatalogScript.SIEGE_MARKER_BACKGROUND_ALPHA), maxf(CitySiegeCatalogScript.SIEGE_MARKER_MIN_BACKGROUND_WIDTH, CitySiegeCatalogScript.SIEGE_MARKER_RING_WIDTH * _map_zoom), true)
			if siege_progress > 0.0:
				var progress_end := -PI * 0.5 + TAU * siege_progress / CitySiegeCatalogScript.SIEGE_PERCENT_SCALE
				draw_arc(center, siege_radius, -PI * 0.5, progress_end, CitySiegeCatalogScript.SIEGE_MARKER_ARC_SEGMENTS, Color("#e05a48"), maxf(CitySiegeCatalogScript.SIEGE_MARKER_MIN_PROGRESS_WIDTH, CitySiegeCatalogScript.SIEGE_MARKER_PROGRESS_WIDTH * _map_zoom), true)
			siege_markers_drawn += 1
		if event_badges_drawn < MAX_VISIBLE_EVENT_BADGES and _map_zoom >= LiveWorldMapVisualCatalogScript.ZOOM_SHOW_EVENT_BADGES:
			var badge_code := str(record.get("event_badge_code", ""))
			var badge_turns := int(record.get("event_badge_turns", 0))
			if not badge_code.is_empty() and badge_turns > 0:
				var badge_text := "%s%d" % [badge_code, clampi(badge_turns, 1, 10)]
				var badge_size := Vector2(maxf(16.0, 40.0 * _map_zoom), maxf(11.0, 22.0 * _map_zoom))
				var badge_origin := center + Vector2(18.0, -31.0) * _map_zoom
				var badge_rect := Rect2(badge_origin, badge_size)
				var badge_color: Color = record.get("event_badge_color", Color("#8d7770"))
				draw_rect(badge_rect, badge_color, true)
				draw_string(
					ThemeDB.fallback_font,
					badge_origin + Vector2(2.0, badge_size.y - 2.0),
					badge_text,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1.0,
					clampi(roundi(13.0 * _map_zoom), 8, 11),
					Color("#fff4e8")
				)
				event_badges_drawn += 1
	if not _map_motion_active:
		_draw_live_world_city_labels()

	if _map_zoom >= LiveWorldMapVisualCatalogScript.ZOOM_SHOW_OUTPOSTS:
		for record_index in _live_world_visible_outpost_indices:
			var record: Dictionary = _live_world_outpost_draw_records[record_index]
			var cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
			var center := _hex_center(cell)
			if not _is_map_cell_explored(cell) or not _point_is_visible(center, 30.0 * _map_zoom):
				continue
			_live_world_last_outpost_marker_count += 1
			var marker_color: Color = record.get("color", PLAYER_TEAM_COLOR)
			if not bool(record.get("is_player", false)) and not _is_map_cell_visible(cell):
				marker_color = marker_color.darkened(0.34)
			_draw_outpost_marker(center, marker_color, record.get("standard") as Texture2D)
			if _map_zoom >= 0.55:
				var label_color := Color(0.95, 0.78, 0.36) if bool(record.get("is_player", false)) else marker_color.lightened(0.25)
				_draw_city_label(center, String(record.get("name", "Застава")), label_color)


func _get_map_safe_viewport_rect() -> Rect2:
	if not is_instance_valid(_safe_area_container_cache):
		var safe_node := get_tree().get_first_node_in_group("ember_safe_area_container")
		if safe_node is Control:
			_safe_area_container_cache = safe_node as Control
	if is_instance_valid(_safe_area_container_cache) and _safe_area_container_cache.has_method("get_safe_viewport_rect"):
		var safe_rect: Rect2 = _safe_area_container_cache.call("get_safe_viewport_rect")
		if safe_rect.size.x > 0.0 and safe_rect.size.y > 0.0:
			return safe_rect
	return Rect2(Vector2.ZERO, get_viewport_rect().size)


func _get_city_label_screen_rect(center: Vector2, city_name: String) -> Rect2:
	var font := ThemeDB.fallback_font
	var font_size := clampi(roundi(16.5 * _map_zoom), 14, 18)
	var measured := font.get_string_size(city_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var label_size := Vector2(measured.x + 16.0, float(font_size + 11))
	return Rect2(center + Vector2(-label_size.x * 0.5, 55.0 * _map_zoom), label_size)


func _rebuild_live_world_city_label_visibility_cache() -> void:
	_live_world_city_label_visibility_cache.clear()
	_live_world_city_label_render_cache.clear()
	var safe_rect := _get_map_safe_viewport_rect()
	var candidates: Array[Dictionary] = []
	for record_index in _live_world_visible_city_indices:
		if record_index < 0 or record_index >= _live_world_city_draw_records.size():
			continue
		var record: Dictionary = _live_world_city_draw_records[record_index]
		var city_index := int(record.get("city_index", 0))
		if not _should_show_city_labels(city_index, bool(record.get("is_capital", false))):
			continue
		var cell: Vector2i = record.get("cell", Vector2i(9999, 9999))
		if not _is_map_cell_explored(cell):
			continue
		var city_name := String(record.get("name", "Поселение"))
		if city_name.is_empty():
			continue
		var center := _hex_center(cell)
		var label_rect := _get_city_label_screen_rect(center, city_name)
		if label_rect.position.x < safe_rect.position.x or label_rect.position.y < safe_rect.position.y or label_rect.end.x > safe_rect.end.x or label_rect.end.y > safe_rect.end.y:
			continue
		candidates.append({
			"key": str(record.get("visual_key", "")),
			"rect": label_rect,
			"cell": cell,
			"name": city_name,
			"color": record.get("color", PLAYER_TEAM_COLOR),
			"is_player": bool(record.get("is_player", false)),
			"is_capital": bool(record.get("is_capital", false)),
			"development_level": int(record.get("development_level", 1)),
			"source_order": record_index,
		})
	_live_world_city_label_visibility_cache = LiveWorldMapVisualCatalogScript.resolve_city_label_visibility(candidates)
	for candidate in candidates:
		var visual_key := str(candidate.get("key", ""))
		if not _live_world_city_label_visibility_cache.has(visual_key):
			continue
		var cell: Vector2i = candidate.get("cell", Vector2i(9999, 9999))
		var marker_color: Color = candidate.get("color", PLAYER_TEAM_COLOR)
		if not bool(candidate.get("is_player", false)) and not _is_map_cell_visible(cell):
			marker_color = marker_color.darkened(0.34)
		_live_world_city_label_render_cache.append({
			"rect": candidate.get("rect", Rect2()),
			"name": str(candidate.get("name", "Поселение")),
			"color": marker_color,
		})
	_live_world_city_label_last_zoom = _map_zoom
	_live_world_city_label_last_safe_rect = safe_rect
	_live_world_city_label_layout_dirty = false


func _draw_live_world_city_labels() -> void:
	if _map_motion_active:
		return
	var safe_rect := _get_map_safe_viewport_rect()
	var zoom_changed := _live_world_city_label_last_zoom < 0.0 or absf(_map_zoom - _live_world_city_label_last_zoom) >= LiveWorldMapVisualCatalogScript.CITY_LABEL_ZOOM_REBUILD_EPSILON
	var safe_changed := safe_rect.position.distance_to(_live_world_city_label_last_safe_rect.position) > 1.0 or safe_rect.size.distance_to(_live_world_city_label_last_safe_rect.size) > 1.0
	if zoom_changed or safe_changed:
		_live_world_city_label_layout_dirty = true
	if _live_world_city_label_layout_dirty:
		_rebuild_live_world_city_label_visibility_cache()
	var font := ThemeDB.fallback_font
	var font_size := clampi(roundi(16.5 * _map_zoom), 14, 18)
	for label_record in _live_world_city_label_render_cache:
		var label_rect: Rect2 = label_record.get("rect", Rect2())
		if label_rect.size.x <= 0.0 or label_rect.size.y <= 0.0:
			continue
		var city_name := str(label_record.get("name", ""))
		var marker_color: Color = label_record.get("color", PLAYER_TEAM_COLOR)
		draw_rect(label_rect, Palette.MAP_LABEL_BACKGROUND, true)
		draw_rect(label_rect, marker_color.darkened(0.20), false, maxf(0.65, 0.9 * _map_zoom))
		draw_string(font, label_rect.position + Vector2(8.0, float(font_size) + 2.0), city_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Palette.MAP_LABEL_TEXT)


func _should_show_city_labels(city_index: int, is_capital: bool = false) -> bool:
	if AppSession.live_world_mode:
		return _map_zoom >= LiveWorldMapVisualCatalogScript.ZOOM_SHOW_CITY_LABELS
	if CampaignState.live_world_observer_mode:
		# The original observer capital remains named at continent scale even after city arrays are reindexed.
		return is_capital and _map_zoom >= 0.18
	return StrategicMapDetailsScript.should_show_city_labels(_map_zoom)

func _draw_city_label(center: Vector2, city_name: String, faction_color: Color) -> void:
	if city_name.is_empty():
		return
	var font := ThemeDB.fallback_font
	var font_size := clampi(roundi(16.5 * _map_zoom), 14, 18)
	var label_rect := _get_city_label_screen_rect(center, city_name)
	var safe_rect := _get_map_safe_viewport_rect()
	if label_rect.position.x < safe_rect.position.x or label_rect.position.y < safe_rect.position.y or label_rect.end.x > safe_rect.end.x or label_rect.end.y > safe_rect.end.y:
		return
	var label_origin := label_rect.position
	var label_size := label_rect.size
	draw_rect(label_rect, Palette.MAP_LABEL_BACKGROUND, true)
	draw_rect(label_rect, faction_color.darkened(0.20), false, maxf(0.65, 0.9 * _map_zoom))
	draw_string(
		font,
		label_origin + Vector2(8.0, float(font_size) + 2.0),
		city_name,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		Palette.MAP_LABEL_TEXT
	)

func _draw_army_marker(cell: Vector2i, marker_color: Color, letter: String, standard: Texture2D = null) -> void:
	_draw_army_marker_at(_hex_center(cell), marker_color, letter, standard)


func _draw_army_marker_at(center: Vector2, marker_color: Color, letter: String, standard: Texture2D = null) -> void:
	if AppSession.live_world_mode and _map_zoom < LiveWorldMapVisualCatalogScript.ZOOM_SHOW_ARMY_DETAILS:
		draw_circle(center, maxf(0.8, 8.0 * _map_zoom), marker_color)
		return
	if not AppSession.live_world_mode and _map_zoom < 0.22:
		draw_circle(center, maxf(3.0, 10.0 * _map_zoom), marker_color)
		draw_string(ThemeDB.fallback_font, center + Vector2(-3.0, 3.0) * _map_zoom, letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Palette.MAP_ARMY_TEXT)
		return
	draw_circle(center + Vector2(0.0, 4.0 * _map_zoom), 19.0 * _map_zoom, Palette.MAP_ARMY_SHADOW)
	draw_circle(center, 16.0 * _map_zoom, marker_color.darkened(0.28))
	var army_icon := _get_cached_army_marker_icon()
	if army_icon != null:
		var icon_size := Vector2.ONE * 30.0 * _map_zoom
		draw_texture_rect(army_icon, Rect2(center - icon_size * 0.5, icon_size), false, Color.WHITE)
	# Keep the owner banner visible on moving armies as well as settlements.
	if is_instance_valid(standard):
		var flag_size := Vector2(12.0, 24.0) * _map_zoom
		var flag_position := center + Vector2(13.0, -22.0) * _map_zoom
		var pole_x := flag_position.x - 0.9 * _map_zoom
		draw_line(Vector2(pole_x, flag_position.y + flag_size.y), Vector2(pole_x, flag_position.y - 2.0 * _map_zoom), Palette.MAP_CITY_FLAG_POLE, maxf(0.8, _map_zoom))
		draw_texture_rect(standard, Rect2(flag_position, flag_size), false, Color.WHITE)
	draw_string(
		ThemeDB.fallback_font,
		center + Vector2(-4.0, 23.0) * _map_zoom,
		letter,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		maxi(8, roundi(10.0 * _map_zoom)),
		Palette.MAP_ARMY_TEXT
	)

func _draw_settler_marker(center: Vector2) -> void:
	draw_circle(center + Vector2(0.0, 4.0 * _map_zoom), 14.0 * _map_zoom, Palette.MAP_SETTLER_SHADOW)
	draw_circle(center, 11.0 * _map_zoom, Palette.MAP_SETTLER_BODY)
	var worker_icon := GameIconCatalogScript.unit_icon("worker")
	if worker_icon != null:
		var icon_size := Vector2.ONE * 34.0 * _map_zoom
		draw_texture_rect(worker_icon, Rect2(center - icon_size * 0.5, icon_size), false, Color.WHITE)
	draw_circle(center + Vector2(10.0, -10.0) * _map_zoom, 3.0 * _map_zoom, Palette.MAP_SETTLER_ACCENT)

func _build_map() -> void:
	_cells.clear()
	_camera_center_world = _hex_world_position(CampaignState.player_cell)
	_map_zoom = 1.08

func _terrain_color(kind: String) -> Color:
	match kind:
		"forest":
			return Palette.MAP_TERRAIN_FOREST
		"hills":
			return Palette.MAP_TERRAIN_HILLS
		"water":
			return Palette.MAP_TERRAIN_WATER
		"farmland":
			return Palette.MAP_TERRAIN_FARMLAND
		"marsh":
			return Palette.MAP_TERRAIN_MARSH
		_:
			return Palette.MAP_TERRAIN_GRASS

func _terrain_symbol(kind: String) -> String:
	match kind:
		"forest":
			return "F"
		"hills":
			return "H"
		"water":
			return "~"
		"farmland":
			return "▧"
		"marsh":
			return "≈"
		_:
			return ""

func _hex_center(cell: Vector2i) -> Vector2:
	var viewport_center := get_viewport_rect().size * 0.5
	return viewport_center + (_hex_world_position(cell) - _camera_center_world) * _map_zoom

func _hex_world_position(cell: Vector2i) -> Vector2:
	var x := sqrt(3.0) * HEX_SIZE * (float(cell.x) + float(cell.y) * 0.5)
	var y := 1.5 * HEX_SIZE * float(cell.y)
	return Vector2(x, y)

func _screen_to_world(screen_position: Vector2) -> Vector2:
	return _camera_center_world + (screen_position - get_viewport_rect().size * 0.5) / _map_zoom

func _center_map_on_cell(cell: Vector2i) -> void:
	_live_world_camera_flight_active = false
	_camera_center_world = _hex_world_position(cell)
	_clamp_live_world_camera()
	if AppSession.live_world_mode:
		_live_world_force_camera_apply = true
		_mark_map_motion()
		return
	queue_redraw()

func _pan_map(delta_screen: Vector2) -> void:
	if CampaignState.is_campaign_finished():
		return
	_live_world_camera_flight_active = false
	# Gesture callbacks only accumulate input. Camera state and retained layer
	# transforms are applied once from _process, at most once per rendered frame.
	_live_world_pending_pan += delta_screen
	_mark_map_motion()

func _zoom_map(factor: float, screen_anchor: Vector2) -> void:
	if CampaignState.is_campaign_finished():
		return
	_live_world_camera_flight_active = false
	_live_world_pending_zoom_factor *= maxf(0.01, factor)
	_live_world_pending_zoom_anchor = screen_anchor
	_live_world_has_pending_zoom = true
	_mark_map_motion()

func _mark_map_motion() -> void:
	var was_moving := _map_motion_active
	_map_motion_active = true
	_live_world_city_label_layout_dirty = true
	_live_world_realm_label_layout_dirty = true
	_map_motion_last_input_msec = Time.get_ticks_msec()
	_set_map_process_enabled(true)
	if not was_moving and is_instance_valid(_live_world_army_motion_layer):
		_live_world_army_motion_layer.call("refresh_motion")

func _apply_pending_live_world_camera_input() -> bool:
	var changed := false
	if _live_world_pending_pan.length_squared() > 0.0001:
		_camera_center_world -= _live_world_pending_pan / _map_zoom
		_live_world_pending_pan = Vector2.ZERO
		changed = true
	if _live_world_has_pending_zoom:
		var anchor := _live_world_pending_zoom_anchor
		var before := _screen_to_world(anchor)
		var minimum_zoom := LIVE_WORLD_ZOOM_MIN if AppSession.live_world_mode else MAP_ZOOM_MIN
		var maximum_zoom := LIVE_WORLD_ZOOM_MAX if AppSession.live_world_mode else MAP_ZOOM_MAX
		_map_zoom = clampf(_map_zoom * _live_world_pending_zoom_factor, minimum_zoom, maximum_zoom)
		var after := _screen_to_world(anchor)
		_camera_center_world += before - after
		_live_world_pending_zoom_factor = 1.0
		_live_world_has_pending_zoom = false
		changed = true
	if _live_world_pending_double_tap:
		if AppSession.live_world_mode:
			_camera_center_world = _screen_to_world(_live_world_pending_double_tap_position)
			_map_zoom = clampf(_map_zoom * 1.22, LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
		else:
			_live_world_pending_zoom_factor *= 1.2
			_live_world_has_pending_zoom = true
		_live_world_pending_double_tap = false
		changed = true
	_clamp_live_world_camera()
	return changed


func _process(_delta: float) -> void:
	var process_started_usec: int = Time.get_ticks_usec()
	var frame_deadline_usec: int = process_started_usec + 4000
	var army_motion_active: bool = _update_live_world_army_motion()
	var settlement_flash_active: bool = _update_live_world_settlement_flashes()
	var camera_flight_changed: bool = _process_live_world_camera_flight(_delta)
	if camera_flight_changed:
		_live_world_motion_frame_apply_count += 1
	var camera_changed: bool = false
	if not _live_world_camera_flight_active:
		camera_changed = _apply_pending_live_world_camera_input()
	if _live_world_force_camera_apply:
		camera_changed = true
		_live_world_force_camera_apply = false
	if camera_changed:
		_live_world_motion_frame_apply_count += 1
		# While the gesture is active, only move/scale retained layers. TileMap LOD,
		# cache-window checks and detail visibility scans are coalesced until settle.
		_update_live_world_camera_layers_internal(not _map_motion_active)
		if _map_motion_active:
			# Do not restart the visible-detail scan on every pan frame. Invalidate
			# an in-flight scan once and rebuild after the camera settles.
			if _live_world_detail_visibility_building:
				_live_world_detail_visibility_generation += 1
				_live_world_detail_visibility_building = false
			_live_world_detail_visibility_dirty = true
		queue_redraw()
	if (army_motion_active or settlement_flash_active) and is_instance_valid(_live_world_army_motion_layer):
		_live_world_army_motion_layer.call("refresh_motion")
	if _map_motion_active and Time.get_ticks_msec() - _map_motion_last_input_msec < MAP_MOTION_DETAIL_COOLDOWN_MS:
		_record_performance_sample("Карта · _process", process_started_usec)
		return
	if _map_motion_active:
		_map_motion_active = false
		_live_world_city_label_layout_dirty = true
		_live_world_realm_label_layout_dirty = true
		if is_instance_valid(_live_world_army_motion_layer):
			_live_world_army_motion_layer.call("refresh_motion")
		# One complete cache/detail refresh after the camera has been quiet for
		# the 250 ms motion cooldown. It coalesces every pan/zoom step.
		_update_live_world_camera_layers()
		queue_redraw()
	if not _map_motion_active and not _live_world_turn_commit_active:
		var now_msec := Time.get_ticks_msec()
		if _live_world_static_cache_request_pending and now_msec >= _live_world_static_cache_not_before_msec:
			_refresh_live_world_static_layers_if_needed()
	if _live_world_war_front_cache_dirty:
		_refresh_live_world_war_front_edges()
		if is_instance_valid(_live_world_army_motion_layer):
			_live_world_army_motion_layer.call("refresh_motion")
	if not _map_motion_active and not _live_world_turn_commit_active:
		var now_msec := Time.get_ticks_msec()
		var minimum_detail_interval_msec := 1500 if _live_world_simulation_speed_multiplier >= 2.0 else 300
		var detail_start_ready := (
			_live_world_detail_draw_cache_dirty
			and not _live_world_detail_draw_cache_building
			and not _live_world_cache_build_running
			and not _live_world_detail_visibility_building
			and now_msec >= _live_world_detail_cache_not_before_msec
			and now_msec - _live_world_heavy_cache_last_started_msec >= minimum_detail_interval_msec
		)
		if _live_world_detail_draw_cache_building or detail_start_ready:
			if not _live_world_detail_draw_cache_building:
				_live_world_heavy_cache_last_started_msec = now_msec
			var detail_started_usec := Time.get_ticks_usec()
			_process_live_world_detail_draw_cache_slice(frame_deadline_usec)
			_record_performance_sample("Карта · кэш деталей, фрагмент", detail_started_usec)
		var visibility_start_ready := (
			_live_world_detail_visibility_dirty
			and not _live_world_detail_visibility_building
			and not _live_world_detail_draw_cache_building
			and not _live_world_cache_build_running
			and now_msec >= _live_world_detail_cache_not_before_msec
			and now_msec - _live_world_heavy_cache_last_started_msec >= minimum_detail_interval_msec
		)
		if Time.get_ticks_usec() < frame_deadline_usec and (_live_world_detail_visibility_building or visibility_start_ready):
			if not _live_world_detail_visibility_building:
				_live_world_heavy_cache_last_started_msec = now_msec
			var visibility_started_usec := Time.get_ticks_usec()
			_process_live_world_detail_visibility_cache_slice(frame_deadline_usec)
			_record_performance_sample("Карта · кэш видимости, фрагмент", visibility_started_usec)
	var needs_process: bool = (
		army_motion_active
		or settlement_flash_active
		or _live_world_pending_pan.length_squared() > 0.0001
		or _live_world_has_pending_zoom
		or _live_world_pending_double_tap
		or _live_world_camera_flight_active
		or _live_world_detail_draw_cache_dirty
		or _live_world_detail_draw_cache_building
		or _live_world_static_cache_request_pending
		or _live_world_war_front_cache_dirty
		or _live_world_detail_visibility_dirty
		or _live_world_detail_visibility_building
	)
	_set_map_process_enabled(needs_process)
	_record_performance_sample("Карта · _process", process_started_usec)


func set_live_world_zoom(value: float) -> void:
	if not AppSession.live_world_mode:
		return
	var target_zoom := clampf(value, LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
	_live_world_pending_zoom_factor = target_zoom / maxf(_map_zoom, 0.001)
	_live_world_pending_zoom_anchor = get_viewport_rect().size * 0.5
	_live_world_has_pending_zoom = true
	_mark_map_motion()


func get_live_world_zoom() -> float:
	return _map_zoom


func get_performance_benchmark_camera_state() -> Dictionary:
	if not AppSession.live_world_mode:
		return {}
	return {
		"center": _camera_center_world,
		"zoom": _map_zoom,
	}


func prepare_performance_benchmark_camera() -> bool:
	if not AppSession.live_world_mode:
		return false
	_live_world_camera_flight_active = false
	_live_world_pending_pan = Vector2.ZERO
	_live_world_has_pending_zoom = false
	_live_world_pending_zoom_factor = 1.0
	_live_world_pending_double_tap = false
	_camera_center_world = Vector2.ZERO
	_map_zoom = clampf(0.30, LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
	_clamp_live_world_camera()
	_map_motion_active = true
	_map_motion_last_input_msec = Time.get_ticks_msec()
	set_process(true)
	_update_live_world_camera_layers_for_flight()
	queue_redraw()
	return true


func apply_performance_benchmark_camera(stage_id: String, progress: float) -> void:
	if not AppSession.live_world_mode:
		return
	var normalized_progress := clampf(progress, 0.0, 1.0)
	var midpoint_zoom := clampf(0.30, LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
	var world_radius := float(WorldGeneratorScript.get_active_world_radius())
	var world_half_size := Vector2(
		sqrt(3.0) * HEX_SIZE * world_radius + HEX_SIZE,
		1.5 * HEX_SIZE * world_radius + HEX_SIZE
	)
	var viewport_half_size := get_viewport_rect().size * 0.5 / midpoint_zoom
	var available_center := Vector2(
		maxf(0.0, world_half_size.x - viewport_half_size.x),
		maxf(0.0, world_half_size.y - viewport_half_size.y)
	)
	var previous_center := _camera_center_world
	var previous_zoom := _map_zoom
	var next_center := Vector2.ZERO
	var next_zoom := midpoint_zoom
	if stage_id == "pan_slow" or stage_id == "pan_fast":
		var cycles := 0.5 if stage_id == "pan_slow" else 3.0
		var phase := normalized_progress * TAU * cycles
		next_center = Vector2(
			cos(phase) * available_center.x * 0.68,
			sin(phase * 0.75) * available_center.y * 0.58
		)
	elif stage_id == "zoom_sweep":
		var zoom_progress := 0.5 - 0.5 * cos(normalized_progress * TAU)
		next_zoom = lerpf(LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX, zoom_progress)
	elif stage_id == "real_game":
		# 4.7 s of slow camera travel followed by a 1.3 s quiet window. The
		# quiet window lets cache work start after the 250 ms camera cooldown.
		var elapsed_sec := normalized_progress * 60.0
		var cycle_sec := fmod(elapsed_sec, 6.0)
		var travel_progress := clampf(cycle_sec / 4.7, 0.0, 1.0)
		var cycle_index := floori(elapsed_sec / 6.0)
		var phase := float(cycle_index) * 0.72 + travel_progress * 0.72
		var target_center := Vector2(
			cos(phase) * available_center.x * 0.46,
			sin(phase * 0.83) * available_center.y * 0.38
		)
		var start_phase := float(cycle_index) * 0.72
		var start_center := Vector2(
			cos(start_phase) * available_center.x * 0.46,
			sin(start_phase * 0.83) * available_center.y * 0.38
		)
		next_center = start_center.lerp(target_center, travel_progress)
		var zoom_start := clampf(0.29 + 0.025 * sin(start_phase), LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
		var zoom_target := clampf(0.29 + 0.025 * sin(start_phase + 0.72), LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
		next_zoom = lerpf(zoom_start, zoom_target, travel_progress)
	_camera_center_world = next_center
	_map_zoom = next_zoom
	_clamp_live_world_camera()
	_live_world_camera_flight_active = false
	_live_world_pending_pan = Vector2.ZERO
	_live_world_has_pending_zoom = false
	var camera_changed := previous_center.distance_squared_to(_camera_center_world) > 0.01 or absf(previous_zoom - _map_zoom) > 0.0001
	if camera_changed:
		_map_motion_active = true
		_map_motion_last_input_msec = Time.get_ticks_msec()
		set_process(true)
		_update_live_world_camera_layers_for_flight()
		queue_redraw()


func restore_performance_benchmark_camera(state: Dictionary) -> void:
	if not AppSession.live_world_mode or state.is_empty():
		return
	var center_value: Variant = state.get("center", Vector2.ZERO)
	_camera_center_world = center_value if center_value is Vector2 else Vector2.ZERO
	_map_zoom = clampf(float(state.get("zoom", 0.30)), LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
	_live_world_camera_flight_active = false
	_live_world_pending_pan = Vector2.ZERO
	_live_world_has_pending_zoom = false
	_live_world_pending_zoom_factor = 1.0
	_live_world_pending_double_tap = false
	_clamp_live_world_camera()
	_map_motion_active = false
	_update_live_world_camera_layers()
	_refresh_live_world_detail_visibility_cache(true)
	set_process(true)
	queue_redraw()


func set_touch_ui_root(control: Control) -> void:
	if is_instance_valid(_gesture_router):
		_gesture_router.add_ui_root(control)


func _get_city_capital_anchor_cell(cities: Array, player_owned: bool = false) -> Vector2i:
	for city_index in range(cities.size()):
		var city_value: Variant = cities[city_index]
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		if not LiveWorldMapVisualCatalogScript.is_capital_city(city, city_index, player_owned, CampaignState.player_capital_cell):
			continue
		var capital_cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.is_inside_world(capital_cell):
			return capital_cell
	for city_value in cities:
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		var fallback_cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.is_inside_world(fallback_cell):
			return fallback_cell
	return Vector2i(9999, 9999)


func _clamp_live_world_camera() -> void:
	if not AppSession.live_world_mode:
		return
	var radius := float(WorldGeneratorScript.get_active_world_radius())
	var world_half_size := Vector2(
		sqrt(3.0) * HEX_SIZE * radius + HEX_SIZE,
		1.5 * HEX_SIZE * radius + HEX_SIZE
	)
	var viewport_half_size := get_viewport_rect().size * 0.5 / maxf(0.001, _map_zoom)
	var max_center := world_half_size - viewport_half_size
	_camera_center_world.x = 0.0 if max_center.x <= 0.0 else clampf(_camera_center_world.x, -max_center.x, max_center.x)
	_camera_center_world.y = 0.0 if max_center.y <= 0.0 else clampf(_camera_center_world.y, -max_center.y, max_center.y)


func set_live_world_overview() -> void:
	if not AppSession.live_world_mode:
		return
	_live_world_camera_flight_active = false
	_camera_center_world = Vector2.ZERO
	var viewport_size := get_viewport_rect().size
	var active_radius := WorldGeneratorScript.get_active_world_radius()
	var world_span_x := 2.0 * sqrt(3.0) * HEX_SIZE * float(active_radius) + HEX_SIZE * 2.0
	var world_span_y := 3.0 * HEX_SIZE * float(active_radius) + HEX_SIZE * 2.0
	var fit_x := viewport_size.x * 0.94 / maxf(1.0, world_span_x)
	var fit_y := viewport_size.y * 0.94 / maxf(1.0, world_span_y)
	_map_zoom = clampf(minf(fit_x, fit_y), LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
	_clamp_live_world_camera()
	_live_world_force_camera_apply = true
	_mark_map_motion()


func _on_mobile_map_drag(_position: Vector2, delta: Vector2) -> void:
	if CampaignState.is_campaign_finished():
		return
	_pan_map(delta)


func _on_mobile_map_pinch(factor: float, center: Vector2) -> void:
	if CampaignState.is_campaign_finished():
		return
	_zoom_map(factor, center)


func _on_mobile_map_two_finger_pan(delta: Vector2) -> void:
	if CampaignState.is_campaign_finished():
		return
	_pan_map(delta)


func _on_mobile_map_double_tap(tap_position: Vector2) -> void:
	if CampaignState.is_campaign_finished():
		return
	_live_world_camera_flight_active = false
	if not AppSession.live_world_mode:
		_zoom_map(1.2, tap_position)
		return
	_live_world_pending_double_tap = true
	_live_world_pending_double_tap_position = tap_position
	_mark_map_motion()




func _fill_hex_points(center: Vector2, points: PackedVector2Array) -> void:
	points.clear()
	for index in range(6):
		var angle := deg_to_rad(-30.0 + 60.0 * float(index))
		points.append(center + Vector2(cos(angle), sin(angle)) * HEX_SIZE * _map_zoom)


func _hex_points(center: Vector2) -> PackedVector2Array:
	return _hex_points_scaled(center, 1)


func _hex_points_scaled(center: Vector2, cell_step: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var radius_scale := float(maxi(1, cell_step))
	for index in range(6):
		var angle := deg_to_rad(-30.0 + 60.0 * float(index))
		points.append(center + Vector2(cos(angle), sin(angle)) * HEX_SIZE * _map_zoom * radius_scale)
	return points




func _closed_polygon(points: PackedVector2Array) -> PackedVector2Array:
	_closed_polygon_buffer.clear()
	if not points.is_empty():
		_closed_polygon_buffer.append_array(points)
		_closed_polygon_buffer.append(points[0])
	return _closed_polygon_buffer


func _create_touch_gesture_router(parent: Node, control_root: Control) -> void:
	if is_instance_valid(_gesture_router):
		return
	_gesture_router = TouchGestureRouterScript.new()
	_gesture_router.name = "TouchGestureRouter"
	if _performance_tracker != null:
		_gesture_router.call("set_performance_tracker", _performance_tracker)
	if is_instance_valid(control_root):
		_gesture_router.set_ui_root(control_root)
	if OS.has_feature("mobile") or AppSession.live_world_mode:
		_gesture_router.consume_mouse_events = OS.has_feature("mobile")
		# Live World is read-only: taps must not trigger ordinary campaign orders.
		if not AppSession.live_world_mode:
			var tap_callback := Callable(self, "_handle_map_tap")
			if not _gesture_router.tap.is_connected(tap_callback):
				_gesture_router.tap.connect(tap_callback)
		var double_tap_callback := Callable(self, "_on_mobile_map_double_tap")
		if not _gesture_router.double_tap.is_connected(double_tap_callback):
			_gesture_router.double_tap.connect(double_tap_callback)
		var drag_callback := Callable(self, "_on_mobile_map_drag")
		if not _gesture_router.drag.is_connected(drag_callback):
			_gesture_router.drag.connect(drag_callback)
		var pinch_callback := Callable(self, "_on_mobile_map_pinch")
		if not _gesture_router.pinch.is_connected(pinch_callback):
			_gesture_router.pinch.connect(pinch_callback)
		var pan_callback := Callable(self, "_on_mobile_map_two_finger_pan")
		if not _gesture_router.two_finger_pan.is_connected(pan_callback):
			_gesture_router.two_finger_pan.connect(pan_callback)
	parent.add_child(_gesture_router)


func _create_ui() -> void:
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	_safe_area = SafeAreaContainerScript.new()
	layer.add_child(_safe_area)
	var root := _safe_area.get_content_root()
	root.theme = UiThemeScript.create_theme(GameSettings.ui_scale)
	_create_touch_gesture_router(root, root)
	_toast_manager = ToastManagerScript.new()
	_toast_manager.name = "ToastManager"
	root.add_child(_toast_manager)

	var top_panel := PanelContainer.new()
	top_panel.name = "MobileHudTop"
	top_panel.anchor_left = 0.0
	top_panel.anchor_top = 0.0
	top_panel.anchor_right = 1.0
	top_panel.anchor_bottom = 0.0
	top_panel.offset_left = UiMetrics.dp(10.0)
	top_panel.offset_top = UiMetrics.dp(8.0)
	top_panel.offset_right = -UiMetrics.dp(10.0)
	top_panel.offset_bottom = UiMetrics.dp(78.0)
	root.add_child(top_panel)

	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", int(UiMetrics.dp(1.0)))
	top_panel.add_child(top_box)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_status_label.add_theme_color_override("font_color", Palette.UI_TEXT_PURE)
	_status_label.clip_text = true
	_status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_box.add_child(_status_label)

	var hud_resources := HBoxContainer.new()
	hud_resources.add_theme_constant_override("separation", int(UiMetrics.dp(10.0)))
	top_box.add_child(hud_resources)
	_hud_resource_labels["gold"] = _add_icon_value(hud_resources, GameIconCatalogScript.resource_icon("gold"), 12)
	_hud_resource_labels["food"] = _add_icon_value(hud_resources, GameIconCatalogScript.resource_icon("food"), 12)
	_hud_resource_labels["production"] = _add_icon_value(hud_resources, GameIconCatalogScript.resource_icon("production"), 12)

	_message_label = Label.new()
	_message_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_message_label.clip_text = true
	_message_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_message_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(10))
	_message_label.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	top_box.add_child(_message_label)

	_map_more_panel = PanelContainer.new()
	_map_more_panel.name = "MobileHudMoreCommands"
	_map_more_panel.anchor_left = 0.0
	_map_more_panel.anchor_top = 1.0
	_map_more_panel.anchor_right = 1.0
	_map_more_panel.anchor_bottom = 1.0
	_map_more_panel.offset_left = UiMetrics.dp(10.0)
	_map_more_panel.offset_top = -UiMetrics.dp(276.0)
	_map_more_panel.offset_right = -UiMetrics.dp(10.0)
	_map_more_panel.offset_bottom = -UiMetrics.dp(74.0)
	_map_more_panel.visible = false
	root.add_child(_map_more_panel)

	var more_margin := MarginContainer.new()
	more_margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(5.0)))
	more_margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(4.0)))
	more_margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(5.0)))
	more_margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(4.0)))
	_map_more_panel.add_child(more_margin)

	var more_grid := GridContainer.new()
	more_grid.columns = 2
	more_grid.add_theme_constant_override("h_separation", int(UiMetrics.dp(6.0)))
	more_grid.add_theme_constant_override("v_separation", int(UiMetrics.dp(4.0)))
	more_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	more_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	more_margin.add_child(more_grid)

	_attack_button = _add_button(more_grid, "ОЦЕНИТЬ БОЙ", _attack_enemy)
	_set_button_icon(_attack_button, GameIconCatalogScript.command_icon("attack"))
	_split_army_button = _add_button(more_grid, "РАЗДЕЛИТЬ АРМИЮ", _create_player_army)
	_set_button_icon(_split_army_button, GameIconCatalogScript.unit_icon("melee"))
	_add_button(more_grid, "НОВАЯ КАМПАНИЯ", _restart_campaign)
	_found_city_button = _add_button(more_grid, "ОСНОВАТЬ ПОСЕЛЕНИЕ", _found_city)
	_set_button_icon(_found_city_button, GameIconCatalogScript.unit_icon("worker"))
	_add_button(more_grid, "НАСТРОЙКИ", _open_settings)
	_kingdoms_button = _add_button(more_grid, "КОРОЛЕВСТВА", _open_kingdoms_panel)

	_bottom_panel = PanelContainer.new()
	_bottom_panel.name = "MobileHudQuickDock"
	_bottom_panel.anchor_left = 0.0
	_bottom_panel.anchor_top = 1.0
	_bottom_panel.anchor_right = 1.0
	_bottom_panel.anchor_bottom = 1.0
	_bottom_panel.offset_left = UiMetrics.dp(10.0)
	_bottom_panel.offset_top = -UiMetrics.dp(66.0)
	_bottom_panel.offset_right = -UiMetrics.dp(10.0)
	_bottom_panel.offset_bottom = -UiMetrics.dp(8.0)
	root.add_child(_bottom_panel)

	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", int(UiMetrics.dp(5.0)))
	_bottom_panel.add_child(quick_row)
	_selection_button = _add_button(quick_row, "АРМИЯ", _select_player_army)
	_set_button_icon(_selection_button, GameIconCatalogScript.unit_icon("melee"))
	_city_button = _add_button(quick_row, "ГОРОД", _open_city)
	_set_button_icon(_city_button, GameIconCatalogScript.medieval_prop_icon("castle_tower"))
	_turn_button = _add_button(quick_row, "ХОД", _advance_turn)
	_map_more_button = _add_button(quick_row, "ЕЩЁ", _toggle_map_commands)
	_create_city_panel(root)
	_create_leyline_garrison_panel(root)
	_create_outpost_panel(root)
	_create_kingdoms_panel(root)
	_create_battle_estimate_panel(root)
	_create_world_event_panel(root)
	_create_defeat_panel(root)
	_create_campaign_menu_panel(root)
	_create_faction_setup_panel(root)
	_create_tutorial_panel(root)
	_create_start_menu_panel(root)
	_settings_panel = SettingsPanelScript.new()
	_settings_panel.pause_game_on_open = false
	root.add_child(_settings_panel)
	_restart_confirm_dialog = ConfirmDialogScript.new()
	_restart_confirm_dialog.configure("Новая кампания", "Текущий прогресс будет стёрт. Удерживай красную кнопку одну секунду, чтобы начать заново.", "СТЕРЕТЬ ПРОГРЕСС", "ОТМЕНА", true)
	_restart_confirm_dialog.confirmed.connect(_perform_restart_campaign)
	_restart_confirm_dialog.z_index = 80
	root.add_child(_restart_confirm_dialog)
	_exit_confirm_dialog = ConfirmDialogScript.new()
	_exit_confirm_dialog.configure("Закрыть игру?", "Кампания сохранена. Закрыть Project Ember?", "ВЫЙТИ", "ОСТАТЬСЯ", false)
	_exit_confirm_dialog.confirmed.connect(func() -> void: get_tree().quit())
	root.add_child(_exit_confirm_dialog)
	_refresh_ui()
	if AppSession.consume_initial_start_menu():
		_show_start_menu()
	else:
		_restore_selection_after_scene_return()




func _create_battle_estimate_panel(root: Control) -> void:
	_battle_estimate_panel = PanelContainer.new()
	_battle_estimate_panel.name = "BattleEstimatePanel"
	_battle_estimate_panel.anchor_left = 0.10
	_battle_estimate_panel.anchor_top = 0.17
	_battle_estimate_panel.anchor_right = 0.90
	_battle_estimate_panel.anchor_bottom = 0.83
	_battle_estimate_panel.visible = false
	_battle_estimate_panel.z_index = 24
	root.add_child(_battle_estimate_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(10.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(10.0)))
	_battle_estimate_panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	margin.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	_battle_estimate_title_label = Label.new()
	_battle_estimate_title_label.text = "ПРОГНОЗ СРАЖЕНИЯ"
	_battle_estimate_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_battle_estimate_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(18))
	header.add_child(_battle_estimate_title_label)
	var close_button := _add_button(header, "ЗАКРЫТЬ", _close_battle_estimate)
	close_button.custom_minimum_size = Vector2(UiMetrics.dp(100.0), UiThemeScript.touch_target(48.0))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	_battle_estimate_body_label = Label.new()
	_battle_estimate_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_battle_estimate_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_battle_estimate_body_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	_battle_estimate_body_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	scroll.add_child(_battle_estimate_body_label)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	content.add_child(actions)
	_battle_estimate_start_button = _add_button(actions, "НАЧАТЬ ТАКТИЧЕСКИЙ БОЙ", _start_battle_from_estimate)
	_battle_estimate_start_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(54.0))
	_battle_estimate_auto_button = _add_button(actions, "АВТОРАЗРЕШИТЬ БОЙ", _resolve_battle_automatically)
	_battle_estimate_auto_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(54.0))


func _open_battle_estimate(kingdom_id: int) -> void:
	if not is_instance_valid(_battle_estimate_panel):
		return
	_pending_battle_kingdom_id = kingdom_id
	var estimate := CampaignState.get_battle_estimate(kingdom_id)
	if not bool(estimate.get("available", false)):
		_battle_estimate_title_label.text = "СРАЖЕНИЕ НЕДОСТУПНО"
		_battle_estimate_body_label.text = str(estimate.get("message", "Не удалось оценить сражение."))
		_battle_estimate_start_button.disabled = true
		_battle_estimate_auto_button.disabled = true
		_battle_estimate_panel.visible = true
		return
	var chance := int(estimate.get("player_win_chance", 50))
	var player_units := int(estimate.get("player_units", 0))
	var enemy_units := int(estimate.get("enemy_units", 0))
	var player_losses := int(estimate.get("player_losses", 0))
	var enemy_losses := int(estimate.get("enemy_losses", 0))
	var player_survivors := int(estimate.get("player_survivors", 0))
	var enemy_survivors := int(estimate.get("enemy_survivors", 0))
	var war_warning := "\nАтака нарушит мир и начнёт войну." if bool(estimate.get("will_start_war", false)) else ""
	var commander_note := "Оба командира учтены." if bool(estimate.get("player_hero_included", false)) and bool(estimate.get("enemy_hero_included", false)) else "Не все командиры участвуют в прогнозе."
	_battle_estimate_title_label.text = "ПРОГНОЗ: " + str(estimate.get("kingdom_name", "Вражеская держава"))
	_battle_estimate_body_label.text = "%s\nВероятность победы: %d%% (ориентир %d–%d%%)\n%s\n\nТвои силы: %d бойцов · сохранится около %d · потери около %d\nПротивник: %d бойцов · сохранится около %d · потери около %d\nМестность: %s%s\n\n%s" % [
		str(estimate.get("outcome_label", "Силы примерно равны")),
		chance,
		int(estimate.get("confidence_low", maxi(3, chance - 12))),
		int(estimate.get("confidence_high", mini(97, chance + 12))),
		commander_note,
		player_units,
		player_survivors,
		player_losses,
		enemy_units,
		enemy_survivors,
		enemy_losses,
		str(estimate.get("biome_name", "Равнина")),
		war_warning,
		str(estimate.get("estimate_note", "Прогноз приблизительный.")) + "\n\nАвтобой использует стратегическую модель: ручные приказы, расстановка и фланги не учитываются.",
	]
	_battle_estimate_start_button.disabled = false
	_battle_estimate_auto_button.disabled = false
	_battle_estimate_panel.visible = true


func _close_battle_estimate() -> void:
	if is_instance_valid(_battle_estimate_panel):
		_battle_estimate_panel.visible = false
	_pending_battle_kingdom_id = -1


func _start_battle_from_estimate() -> void:
	var kingdom_id := _pending_battle_kingdom_id
	if kingdom_id < 0:
		_close_battle_estimate()
		return
	var estimate := CampaignState.get_battle_estimate(kingdom_id)
	if not bool(estimate.get("available", false)):
		_battle_estimate_body_label.text = str(estimate.get("message", "Условия боя изменились."))
		_battle_estimate_start_button.disabled = true
		return
	var biome_id := str(estimate.get("biome_id", BattlefieldBiomesScript.GRASSLAND))
	if CampaignState.begin_battle(biome_id, kingdom_id):
		_close_battle_estimate()
		get_tree().change_scene_to_file("res://scenes/combat_test.tscn")
		return
	_battle_estimate_body_label.text = "Условия изменились. Сражение не было запущено."
	_battle_estimate_start_button.disabled = true
	_message_text = "Условия сражения изменились. Проверь статус армии и договор."
	_refresh_ui()

func _resolve_battle_automatically() -> void:
	var kingdom_id := _pending_battle_kingdom_id
	if kingdom_id < 0 or CampaignState.is_campaign_finished():
		_close_battle_estimate()
		return
	var resolution := CampaignState.resolve_battle_automatically(kingdom_id)
	if not bool(resolution.get("success", false)):
		_battle_estimate_body_label.text = str(resolution.get("message", "Не удалось разрешить сражение автоматически."))
		_battle_estimate_auto_button.disabled = true
		_battle_estimate_start_button.disabled = true
		return
	_close_battle_estimate()
	_show_last_battle_report()
	_refresh_ui()
	_refresh_world_event_panel()
	queue_redraw()
	if CampaignState.is_campaign_finished():
		call_deferred("_show_campaign_end_screen")


func _create_world_event_panel(root: Control) -> void:
	_world_event_panel = PanelContainer.new()
	_world_event_panel.name = "WorldEventChoicePanel"
	_world_event_panel.anchor_left = 0.39
	_world_event_panel.anchor_top = 0.12
	_world_event_panel.anchor_right = 0.97
	_world_event_panel.anchor_bottom = 0.58
	_world_event_panel.visible = false
	root.add_child(_world_event_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(10.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(10.0)))
	_world_event_panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	margin.add_child(content)
	_world_event_title_label = Label.new()
	_world_event_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(21))
	_world_event_title_label.add_theme_color_override("font_color", Palette.UI_TEXT_CITY_TITLE)
	content.add_child(_world_event_title_label)
	_world_event_body_label = Label.new()
	_world_event_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_world_event_body_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	_world_event_body_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	content.add_child(_world_event_body_label)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	choices.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	content.add_child(choices)
	for index in range(2):
		var button := Button.new()
		button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(52.0))
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
		button.pressed.connect(_resolve_world_event_choice.bind(index))
		choices.add_child(button)
		_world_event_choice_buttons.append(button)


func _refresh_world_event_panel() -> void:
	if not is_instance_valid(_world_event_panel):
		return
	var event_data: Dictionary = CampaignState.pending_world_event
	_world_event_panel.visible = not CampaignState.is_campaign_finished() and not event_data.is_empty()
	if event_data.is_empty():
		return
	_world_event_title_label.text = str(event_data.get("title", "Событие мира"))
	_world_event_body_label.text = str(event_data.get("body", "Путешественцы принесли новости."))
	var choices: Array = event_data.get("choices", [])
	for index in range(_world_event_choice_buttons.size()):
		var button: Button = _world_event_choice_buttons[index]
		if index >= choices.size() or not choices[index] is Dictionary:
			button.visible = false
			continue
		var choice: Dictionary = choices[index]
		var choice_id := str(choice.get("id", ""))
		button.visible = true
		button.text = str(choice.get("label", "Выбрать"))
		button.disabled = not CampaignState.can_resolve_world_event(choice_id)


func _resolve_world_event_choice(choice_index: int) -> void:
	if CampaignState.is_campaign_finished():
		return
	var choices: Array = CampaignState.pending_world_event.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size() or not choices[choice_index] is Dictionary:
		return
	var choice: Dictionary = choices[choice_index]
	var choice_id := str(choice.get("id", ""))
	if not CampaignState.resolve_world_event(choice_id):
		if is_instance_valid(_toast_manager):
			var choice_effect: Dictionary = choices[choice_index].get("effect", {})
			var reason := "Не хватает золота или еды"
			if int(choice_effect.get("population_gain", 0)) > 0 and CampaignState.city_population >= 20:
				reason = "Город достиг предела населения"
			_toast_manager.show_toast(reason, 2.0, "!")
		return
	_message_text = CampaignState.last_world_event_text
	_refresh_world_event_panel()
	_refresh_ui()
	queue_redraw()
	Haptics.confirm(15)


func _create_faction_setup_panel(root: Control) -> void:
	_faction_setup_panel = PanelContainer.new()
	_faction_setup_panel.name = "FactionFoundingPanel"
	_faction_setup_panel.anchor_left = 0.035
	_faction_setup_panel.anchor_top = 0.035
	_faction_setup_panel.anchor_right = 0.965
	_faction_setup_panel.anchor_bottom = 0.965
	_faction_setup_panel.visible = false
	_faction_setup_panel.z_index = 30
	root.add_child(_faction_setup_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(16.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(16.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(12.0)))
	_faction_setup_panel.add_child(margin)

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(7.0)))
	margin.add_child(layout)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	layout.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
	scroll.add_child(content)

	var title := Label.new()
	title.text = "ОСНОВАНИЕ КОРОЛЕВСТВА"
	title.add_theme_font_size_override("font_size", UiThemeScript.font_size(24))
	title.add_theme_color_override("font_color", Palette.UI_TEXT_CITY_TITLE)
	content.add_child(title)
	var intro := Label.new()
	intro.text = "Народ, культура и две черты определяют стиль кампании."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	intro.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	content.add_child(intro)

	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", int(UiMetrics.dp(12.0)))
	choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(choices)

	var people_column := VBoxContainer.new()
	people_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	people_column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	people_column.add_theme_constant_override("separation", int(UiMetrics.dp(5.0)))
	choices.add_child(people_column)
	var people_title := Label.new()
	people_title.text = "1. НАРОД"
	people_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	people_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	people_column.add_child(people_title)
	_faction_people_option = OptionButton.new()
	_faction_people_option.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(50.0))
	_faction_people_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faction_people_option.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	_populate_faction_option(_faction_people_option, FactionCatalogScript.people_ids(), "people")
	_faction_people_option.item_selected.connect(_on_faction_option_changed)
	people_column.add_child(_faction_people_option)
	_faction_people_description = _make_faction_description_label(people_column)

	var culture_column := VBoxContainer.new()
	culture_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	culture_column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	culture_column.add_theme_constant_override("separation", int(UiMetrics.dp(5.0)))
	choices.add_child(culture_column)
	var culture_title := Label.new()
	culture_title.text = "2. КУЛЬТУРА"
	culture_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	culture_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	culture_column.add_child(culture_title)
	_faction_culture_option = OptionButton.new()
	_faction_culture_option.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(50.0))
	_faction_culture_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faction_culture_option.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	_populate_faction_option(_faction_culture_option, FactionCatalogScript.culture_ids(), "culture")
	_faction_culture_option.item_selected.connect(_on_faction_option_changed)
	culture_column.add_child(_faction_culture_option)
	_faction_culture_description = _make_faction_description_label(culture_column)

	var traits_column := VBoxContainer.new()
	traits_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	traits_column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	traits_column.add_theme_constant_override("separation", int(UiMetrics.dp(5.0)))
	choices.add_child(traits_column)
	var traits_title := Label.new()
	traits_title.text = "3. ДВЕ ЧЕРТЫ"
	traits_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	traits_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	traits_column.add_child(traits_title)
	_faction_trait_a_option = OptionButton.new()
	_faction_trait_a_option.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(50.0))
	_faction_trait_a_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faction_trait_a_option.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_populate_faction_option(_faction_trait_a_option, FactionCatalogScript.trait_ids(), "trait")
	_faction_trait_a_option.item_selected.connect(_on_faction_option_changed)
	traits_column.add_child(_faction_trait_a_option)
	_faction_trait_b_option = OptionButton.new()
	_faction_trait_b_option.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(50.0))
	_faction_trait_b_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faction_trait_b_option.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_populate_faction_option(_faction_trait_b_option, FactionCatalogScript.trait_ids(), "trait")
	_faction_trait_b_option.item_selected.connect(_on_faction_option_changed)
	_faction_trait_b_option.select(1)
	traits_column.add_child(_faction_trait_b_option)
	_faction_traits_description = _make_faction_description_label(traits_column)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	content.add_child(name_row)
	var name_label := Label.new()
	name_label.text = "ИМЯ КОРОЛЕВСТВА"
	name_label.custom_minimum_size = Vector2(UiMetrics.dp(180.0), UiMetrics.dp(48.0))
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	name_row.add_child(name_label)
	_faction_name_edit = LineEdit.new()
	_faction_name_edit.text = "Речная держава"
	_faction_auto_name = "Речная держава"
	_faction_name_edit.placeholder_text = "Название королевства"
	_faction_name_edit.max_length = 28
	_faction_name_edit.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(50.0))
	_faction_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faction_name_edit.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	_faction_name_edit.text_changed.connect(_on_faction_name_changed)
	name_row.add_child(_faction_name_edit)

	_faction_summary_label = Label.new()
	_faction_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_faction_summary_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_faction_summary_label.add_theme_color_override("font_color", Palette.UI_TEXT_INCOME)
	content.add_child(_faction_summary_label)
	var footer := HBoxContainer.new()
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(footer)
	_faction_confirm_button = _add_button(footer, "ОСНОВАТЬ КОРОЛЕВСТВО", _confirm_faction_setup)
	_faction_confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faction_confirm_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(56.0))
	_faction_confirm_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	_on_faction_option_changed()


func _make_faction_description_label(parent: Container) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	parent.add_child(label)
	return label


func _populate_faction_option(option: OptionButton, ids: Array[String], group_id: String) -> void:
	for item_id in ids:
		var definition: Dictionary = FactionCatalogScript.get_people(item_id) if group_id == "people" else FactionCatalogScript.get_culture(item_id) if group_id == "culture" else FactionCatalogScript.get_trait(item_id)
		var item_index := option.item_count
		option.add_item(str(definition.get("name", item_id)))
		option.set_item_metadata(item_index, item_id)
	if option.item_count > 0:
		option.select(0)


func _get_faction_option_id(option: OptionButton) -> String:
	if not is_instance_valid(option) or option.item_count <= 0 or option.selected < 0:
		return ""
	return str(option.get_item_metadata(option.selected))


func _on_faction_option_changed(_index: int = -1) -> void:
	if CampaignState.is_campaign_finished():
		return
	if not is_instance_valid(_faction_people_option):
		return
	if is_instance_valid(_faction_trait_a_option) and is_instance_valid(_faction_trait_b_option):
		if _faction_trait_a_option.selected == _faction_trait_b_option.selected:
			_faction_trait_b_option.select(posmod(_faction_trait_b_option.selected + 1, _faction_trait_b_option.item_count))
	_refresh_faction_setup_default_name()
	var people_id := _get_faction_option_id(_faction_people_option)
	var culture_id := _get_faction_option_id(_faction_culture_option)
	var trait_a_id := _get_faction_option_id(_faction_trait_a_option)
	var trait_b_id := _get_faction_option_id(_faction_trait_b_option)
	var people_data := FactionCatalogScript.get_people(people_id)
	var culture_data := FactionCatalogScript.get_culture(culture_id)
	var trait_a_data := FactionCatalogScript.get_trait(trait_a_id)
	var trait_b_data := FactionCatalogScript.get_trait(trait_b_id)
	_faction_people_description.text = str(people_data.get("description", ""))
	_faction_culture_description.text = str(culture_data.get("description", ""))
	_faction_traits_description.text = "%s\n\n%s" % [str(trait_a_data.get("description", "")), str(trait_b_data.get("description", ""))]
	var selection := {"people_id": people_id, "culture_id": culture_id, "trait_ids": [trait_a_id, trait_b_id]}
	var effects := FactionCatalogScript.get_effects(selection)
	var bonus_lines: Array[String] = []
	if int(effects.get("farm_food_bonus", 0)) > 0:
		bonus_lines.append("Фермы: +%d еды/ход" % int(effects.get("farm_food_bonus", 0)))
	if int(effects.get("market_gold_bonus", 0)) > 0:
		bonus_lines.append("Рынки: +%d золота/ход" % int(effects.get("market_gold_bonus", 0)))
	if int(effects.get("workshop_production_bonus", 0)) > 0:
		bonus_lines.append("Мастерские: +%d производства/ход" % int(effects.get("workshop_production_bonus", 0)))
	if float(effects.get("recruit_multiplier", 1.0)) < 1.0:
		bonus_lines.append("Общий найм: −%d%% золота" % roundi((1.0 - float(effects.get("recruit_multiplier", 1.0))) * 100.0))
	if float(effects.get("ranged_recruit_multiplier", 1.0)) < 1.0:
		bonus_lines.append("Найм лучников: дополнительно −%d%%" % roundi((1.0 - float(effects.get("ranged_recruit_multiplier", 1.0))) * 100.0))
	if float(effects.get("cavalry_recruit_multiplier", 1.0)) < 1.0:
		bonus_lines.append("Найм кавалерии: дополнительно −%d%%" % roundi((1.0 - float(effects.get("cavalry_recruit_multiplier", 1.0))) * 100.0))
	if float(effects.get("cavalry_upkeep_multiplier", 1.0)) < 1.0:
		bonus_lines.append("Содержание кавалерии: дополнительно −%d%%" % roundi((1.0 - float(effects.get("cavalry_upkeep_multiplier", 1.0))) * 100.0))
	if float(effects.get("army_upkeep_multiplier", 1.0)) < 1.0:
		bonus_lines.append("Содержание армии: −%d%%" % roundi((1.0 - float(effects.get("army_upkeep_multiplier", 1.0))) * 100.0))
	if int(effects.get("army_vision_bonus", 0)) > 0:
		bonus_lines.append("Обзор армии: +%d гекс." % int(effects.get("army_vision_bonus", 0)))
	if int(effects.get("province_slot_bonus", 0)) > 0:
		bonus_lines.append("Провинции: +%d участок/город" % int(effects.get("province_slot_bonus", 0)))
	if int(effects.get("city_food_income_bonus", 0)) > 0:
		bonus_lines.append("Каждый город: +%d еды/ход" % int(effects.get("city_food_income_bonus", 0)))
	if int(effects.get("starting_food_bonus", 0)) > 0:
		bonus_lines.append("Запас еды: +%d" % int(effects.get("starting_food_bonus", 0)))
	if int(effects.get("starting_production_bonus", 0)) > 0:
		bonus_lines.append("Запас производства: +%d" % int(effects.get("starting_production_bonus", 0)))
	if int(effects.get("starting_unit_experience", 0)) > 0:
		bonus_lines.append("Опыт стартовых бойцов: +%d" % int(effects.get("starting_unit_experience", 0)))
	_faction_summary_label.text = "ЭФФЕКТЫ: " + (" · ".join(bonus_lines) if not bonus_lines.is_empty() else "без дополнительных бонусов")
	if is_instance_valid(_faction_confirm_button):
		_faction_confirm_button.disabled = not FactionCatalogScript.is_valid_selection(selection) or _faction_name_edit.text.strip_edges().length() < 2


func _on_faction_name_changed(_value: String) -> void:
	if is_instance_valid(_faction_confirm_button):
		_faction_confirm_button.disabled = _faction_name_edit.text.strip_edges().length() < 2


func _open_faction_setup_panel() -> void:
	if not CampaignState.faction_setup_pending or not is_instance_valid(_faction_setup_panel):
		return
	_faction_setup_panel.visible = true
	if is_instance_valid(_city_panel):
		_city_panel.visible = false
	if is_instance_valid(_kingdoms_panel):
		_kingdoms_panel.visible = false
	if is_instance_valid(_map_more_panel):
		_map_more_panel.visible = false
	if is_instance_valid(_bottom_panel):
		_bottom_panel.visible = false
	_refresh_faction_setup_default_name()
	_on_faction_option_changed()


func _refresh_faction_setup_default_name() -> void:
	if not is_instance_valid(_faction_name_edit) or not is_instance_valid(_faction_people_option):
		return
	var people_id := _get_faction_option_id(_faction_people_option)
	var people_data := FactionCatalogScript.get_people(people_id)
	var next_default := str(people_data.get("kingdom_name", "Новое королевство"))
	if _faction_name_edit.text.strip_edges().is_empty() or _faction_name_edit.text == _faction_auto_name:
		_faction_name_edit.text = next_default
	_faction_auto_name = next_default


func _confirm_faction_setup() -> void:
	var selection := {
		"people_id": _get_faction_option_id(_faction_people_option),
		"culture_id": _get_faction_option_id(_faction_culture_option),
		"trait_ids": [_get_faction_option_id(_faction_trait_a_option), _get_faction_option_id(_faction_trait_b_option)],
		"kingdom_name": _faction_name_edit.text.strip_edges(),
	}
	if not CampaignState.apply_player_faction(selection):
		if is_instance_valid(_toast_manager):
			_toast_manager.show_toast("Проверь народ, культуру и две разные черты.", 2.8, "!")
		return
	_refresh_player_faction_draw_cache()
	_faction_setup_panel.visible = false
	if is_instance_valid(_bottom_panel):
		_bottom_panel.visible = true
	var people_data := FactionCatalogScript.get_people(str(selection.get("people_id", "")))
	var culture_data := FactionCatalogScript.get_culture(str(selection.get("culture_id", "")))
	_message_text = "%s основано: %s · %s. Выбери синюю армию и начни исследование." % [str(selection.get("kingdom_name", "Королевство")), str(people_data.get("name", "Народ")), str(culture_data.get("name", "Культура"))]
	_refresh_ui()
	queue_redraw()
	if is_instance_valid(_toast_manager):
		_toast_manager.show_toast("Королевство основано", 2.2, "✓")
	Haptics.confirm()
	if not CampaignState.tutorial_completed:
		_open_first_campaign_tutorial()


func _create_kingdoms_panel(root: Control) -> void:
	_kingdoms_panel = PanelContainer.new()
	_kingdoms_panel.name = "KingdomsOverviewPanel"
	_kingdoms_panel.anchor_left = 0.06
	_kingdoms_panel.anchor_top = 0.10
	_kingdoms_panel.anchor_right = 0.94
	_kingdoms_panel.anchor_bottom = 0.90
	_kingdoms_panel.visible = false
	root.add_child(_kingdoms_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(10.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(8.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(10.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(8.0)))
	_kingdoms_panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
	margin.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	var title := Label.new()
	title.text = "ДЕРЖАВЫ МИРА"
	title.add_theme_font_size_override("font_size", UiThemeScript.font_size(19))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := _add_button(header, "ЗАКРЫТЬ", _close_kingdoms_panel)
	close_button.custom_minimum_size = Vector2(UiMetrics.dp(108.0), UiThemeScript.touch_target(48.0))

	var arcane_card := PanelContainer.new()
	arcane_card.name = "ArcaneVictoryRaceCard"
	content.add_child(arcane_card)
	var arcane_box := VBoxContainer.new()
	arcane_box.add_theme_constant_override("separation", int(UiMetrics.dp(3.0)))
	arcane_card.add_child(arcane_box)

	var arcane_title := Label.new()
	arcane_title.text = "МАГИЧЕСКАЯ ГОНКА"
	arcane_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	arcane_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	arcane_box.add_child(arcane_title)

	_arcane_race_leader_label = Label.new()
	_arcane_race_leader_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arcane_race_leader_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_arcane_race_leader_label.add_theme_color_override("font_color", Palette.UI_TEXT_PURE)
	arcane_box.add_child(_arcane_race_leader_label)

	_arcane_race_progress_bar = ProgressBar.new()
	_arcane_race_progress_bar.name = "ArcaneRaceLeaderProgress"
	_arcane_race_progress_bar.min_value = 0.0
	_arcane_race_progress_bar.max_value = 120.0
	_arcane_race_progress_bar.show_percentage = false
	_arcane_race_progress_bar.custom_minimum_size = Vector2(0.0, UiMetrics.dp(10.0))
	arcane_box.add_child(_arcane_race_progress_bar)

	_arcane_race_player_label = Label.new()
	_arcane_race_player_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(11))
	_arcane_race_player_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	arcane_box.add_child(_arcane_race_player_label)

	_arcane_race_hint_label = Label.new()
	_arcane_race_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arcane_race_hint_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(11))
	_arcane_race_hint_label.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	arcane_box.add_child(_arcane_race_hint_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	_kingdoms_list = VBoxContainer.new()
	_kingdoms_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kingdoms_list.add_theme_constant_override("separation", int(UiMetrics.dp(5.0)))
	scroll.add_child(_kingdoms_list)

	_diplomacy_panel = PanelContainer.new()
	_diplomacy_panel.name = "DiplomacyDetailPanel"
	_diplomacy_panel.anchor_left = 0.06
	_diplomacy_panel.anchor_top = 0.10
	_diplomacy_panel.anchor_right = 0.94
	_diplomacy_panel.anchor_bottom = 0.90
	_diplomacy_panel.visible = false
	_diplomacy_panel.z_index = 12
	root.add_child(_diplomacy_panel)
	var diplomacy_margin := MarginContainer.new()
	diplomacy_margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(10.0)))
	diplomacy_margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(8.0)))
	diplomacy_margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(10.0)))
	diplomacy_margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(8.0)))
	_diplomacy_panel.add_child(diplomacy_margin)
	var diplomacy_content := VBoxContainer.new()
	diplomacy_content.add_theme_constant_override("separation", int(UiMetrics.dp(7.0)))
	diplomacy_margin.add_child(diplomacy_content)
	var diplomacy_header := HBoxContainer.new()
	diplomacy_content.add_child(diplomacy_header)
	var diplomacy_title := Label.new()
	diplomacy_title.text = "ДИПЛОМАТИЯ"
	diplomacy_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(19))
	diplomacy_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diplomacy_header.add_child(diplomacy_title)
	var diplomacy_back := _add_button(diplomacy_header, "НАЗАД", _close_diplomacy_panel)
	diplomacy_back.custom_minimum_size = Vector2(UiMetrics.dp(104.0), UiThemeScript.touch_target(48.0))
	_diplomacy_summary_label = Label.new()
	_diplomacy_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_diplomacy_summary_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	diplomacy_content.add_child(_diplomacy_summary_label)
	var diplomacy_scroll := ScrollContainer.new()
	diplomacy_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diplomacy_content.add_child(diplomacy_scroll)
	_diplomacy_actions_list = VBoxContainer.new()
	_diplomacy_actions_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_diplomacy_actions_list.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
	diplomacy_scroll.add_child(_diplomacy_actions_list)


func _refresh_arcane_victory_race_card() -> void:
	if not is_instance_valid(_arcane_race_leader_label) 		or not is_instance_valid(_arcane_race_progress_bar) 		or not is_instance_valid(_arcane_race_player_label) 		or not is_instance_valid(_arcane_race_hint_label):
		return
	var race_status: Dictionary = CampaignState.get_arcane_victory_race_status()
	var leader_name := str(race_status.get("leader_name", "Твоя держава"))
	var leader_progress := int(race_status.get("leader_progress", 0))
	var player_progress := int(race_status.get("player_progress", 0))
	var victory_threshold := maxi(1, int(race_status.get("victory_threshold", 120)))
	_arcane_race_leader_label.text = "Лидер: %s · %d/%d" % [
		leader_name,
		leader_progress,
		victory_threshold,
	]
	_arcane_race_progress_bar.max_value = float(victory_threshold)
	_arcane_race_progress_bar.value = clampf(float(leader_progress), 0.0, float(victory_threshold))
	_arcane_race_player_label.text = "Твоя держава: %d/%d" % [player_progress, victory_threshold]
	_arcane_race_hint_label.text = str(race_status.get("containment_hint", ""))


func _refresh_kingdoms_panel() -> void:
	if not is_instance_valid(_kingdoms_list):
		return
	_refresh_arcane_victory_race_card()
	for child in _kingdoms_list.get_children():
		child.queue_free()
	if not CampaignState.pending_diplomacy_offers.is_empty():
		var offers_title := Label.new()
		offers_title.text = "ДИПЛОМАТИЧЕСКИЕ ПОСЛАНИЯ"
		offers_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
		_kingdoms_list.add_child(offers_title)
		for offer_value in CampaignState.pending_diplomacy_offers:
			var offer: Dictionary = offer_value
			var offer_id := str(offer.get("offer_id", ""))
			var offer_kingdom_id := int(offer.get("kingdom_id", -1))
			if offer_kingdom_id < 0 or offer_kingdom_id >= CampaignState.kingdoms.size():
				continue
			var offer_name := str(CampaignState.kingdoms[offer_kingdom_id].get("name", "Держава"))
			var offer_action := str(offer.get("action", ""))
			var offer_text := "торговый договор" if offer_action == "offer_trade" else "союз" if offer_action == "offer_alliance" else "мир"
			var offer_label := Label.new()
			offer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if offer_action == "call_to_war":
				var enemy_id := int(offer.get("enemy_kingdom_id", -1))
				var enemy_name := str(CampaignState.kingdoms[enemy_id].get("name", "Держава")) if enemy_id >= 0 and enemy_id < CampaignState.kingdoms.size() else "неизвестного врага"
				var cause_labels := {
					"border_encroachment": "пограничное расширение",
					"outpost_encroachment": "спор из-за аванпоста",
					"ally_attacked": "нападение на союзника",
					"treaty_breach": "нарушение договора",
					"victory_race": "гонка за магической победой",
				}
				var cause_text := str(cause_labels.get(str(offer.get("war_cause", "ally_attacked")), "политический конфликт"))
				offer_label.text = "%s призывает вступить в войну против «%s». Повод: %s. Ответ нужен за 3 хода. Осталось: %d." % [offer_name, enemy_name, cause_text, maxi(0, int(offer.get("expires_turn", 0)) - CampaignState.turn_number)]
			else:
				offer_label.text = "%s предлагает: %s · истекает через %d хода(ов)." % [offer_name, offer_text, maxi(0, int(offer.get("expires_turn", 0)) - CampaignState.turn_number)]
			_kingdoms_list.add_child(offer_label)
			var offer_actions := HBoxContainer.new()
			offer_actions.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
			_kingdoms_list.add_child(offer_actions)
			_add_button(offer_actions, "ПРИНЯТЬ", Callable(self, "_respond_to_diplomacy_offer").bind(offer_id, true))
			_add_button(offer_actions, "ОТКЛОНИТЬ", Callable(self, "_respond_to_diplomacy_offer").bind(offer_id, false))
		_kingdoms_list.add_child(HSeparator.new())
	var player_identity := Label.new()
	player_identity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player_identity.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	player_identity.add_theme_color_override("font_color", PLAYER_TEAM_COLOR)
	player_identity.text = "ТВОЁ КОРОЛЕВСТВО: %s\n%s" % [str(CampaignState.player_faction.get("kingdom_name", "Наследная держава")), CampaignState.get_player_faction_summary()]
	_kingdoms_list.add_child(player_identity)
	_kingdoms_list.add_child(HSeparator.new())
	for index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[index]
		var cities: Array = kingdom.get("cities", [])
		var army: Array = kingdom.get("army", [])
		var known_city_count := 0
		for city_data in cities:
			var city_cell := WorldGeneratorScript.array_to_cell(city_data.get("cell", []))
			if _is_map_cell_explored(city_cell):
				known_city_count += 1
		var capital_cell := WorldGeneratorScript.array_to_cell(kingdom.get("capital_cell", []))
		var capital_known := _is_map_cell_explored(capital_cell)
		var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []))
		var army_visible := not army.is_empty() and _is_map_cell_visible(army_cell)
		var has_intel := capital_known or known_city_count > 0 or army_visible
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
		label.add_theme_color_override("font_color", _kingdom_color(index))
		if not bool(kingdom.get("alive", true)):
			label.text = "%d. %s\nКоролевство уничтожено · Территории перешли победителям" % [
				index + 1,
				str(kingdom.get("name", "Неизвестная держава")),
			]
		elif not has_intel:
			label.text = "%d. %s\nТерритория не разведана · Нет данных" % [
				index + 1,
				str(kingdom.get("name", "Неизвестная держава")),
			]
		else:
			var army_status := str(army.size()) if army_visible else "Не наблюдается"
			var latest_intel := str(kingdom.get("last_action", "Развивается")) if capital_known and _is_map_cell_visible(capital_cell) else "Последние сведения устарели"
			var faction_line := "Народ и культура неизвестны"
			if capital_known:
				var faction_data: Dictionary = kingdom.get("faction", {})
				var people_data := FactionCatalogScript.get_people(str(faction_data.get("people_id", "")))
				var culture_data := FactionCatalogScript.get_culture(str(faction_data.get("culture_id", "")))
				faction_line = "%s · %s" % [str(people_data.get("name", "Народ")), str(culture_data.get("name", "Культура"))]
			label.text = "%d. %s — %s\n%s\nИзвестных городов: %d · Войск видно: %s\n%s" % [
				index + 1,
				str(kingdom.get("name", "Королевство")),
				str(kingdom.get("ruler", "Правитель")) if capital_known else "Правитель неизвестен",
				faction_line,
				known_city_count,
				army_status,
				latest_intel,
			]
		_kingdoms_list.add_child(label)
		var diplomacy_record := CampaignState.get_diplomacy_record(index)
		if capital_known:
			var relation_value := int(diplomacy_record.get("relation", 0))
			var treaty_value := str(diplomacy_record.get("treaty", "peace"))
			var relationship_label := Label.new()
			relationship_label.text = "%s · отношение %d (%s)" % [DiplomacyCatalogScript.treaty_label(treaty_value), relation_value, DiplomacyCatalogScript.relation_label(relation_value)]
			relationship_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
			_kingdoms_list.add_child(relationship_label)
		var diplomacy_button := _add_button(_kingdoms_list, "ДИПЛОМАТИЯ", Callable(self, "_open_diplomacy_panel").bind(index))
		diplomacy_button.disabled = not capital_known or not bool(kingdom.get("alive", true))
		_kingdoms_list.add_child(HSeparator.new())


func _open_diplomacy_panel(kingdom_id: int) -> void:
	if kingdom_id < 0 or kingdom_id >= CampaignState.kingdoms.size() or not is_instance_valid(_diplomacy_panel):
		return
	_diplomacy_selected_kingdom_id = kingdom_id
	if is_instance_valid(_kingdoms_panel):
		_kingdoms_panel.visible = false
	_refresh_diplomacy_panel()
	_diplomacy_panel.visible = true


func _close_diplomacy_panel() -> void:
	if is_instance_valid(_diplomacy_panel):
		_diplomacy_panel.visible = false
	if is_instance_valid(_kingdoms_panel):
		_refresh_kingdoms_panel()
		_kingdoms_panel.visible = true


func _refresh_diplomacy_panel() -> void:
	if not is_instance_valid(_diplomacy_panel) or not is_instance_valid(_diplomacy_summary_label) or not is_instance_valid(_diplomacy_actions_list):
		return
	var kingdom_id := _diplomacy_selected_kingdom_id
	if kingdom_id < 0 or kingdom_id >= CampaignState.kingdoms.size():
		return
	var kingdom: Dictionary = CampaignState.kingdoms[kingdom_id]
	var record := CampaignState.get_diplomacy_record(kingdom_id)
	var relation_value := int(record.get("relation", 0))
	var treaty_value := str(record.get("treaty", "peace"))
	var profile_value: Variant = kingdom.get("diplomacy_profile", {})
	var profile: Dictionary = profile_value if profile_value is Dictionary else {}
	var personality := DiplomacyCatalogScript.get_personality_for_profile(profile)
	if personality.is_empty():
		personality = DiplomacyCatalogScript.get_personality(kingdom_id)
	var alignment_names := {"good": "Добро", "neutral": "Нейтралитет", "evil": "Зло"}
	var affinity_names := {
		"order": "Порядок", "chaos": "Хаос", "nature": "Природа",
		"astral": "Астрал", "shadow": "Тень", "materium": "Материя",
	}
	var affinities_value: Variant = profile.get("affinities", {})
	var affinities: Dictionary = affinities_value if affinities_value is Dictionary else {}
	var affinity_parts: Array[String] = []
	for affinity_id in DiplomacyCatalogScript.AFFINITY_IDS:
		affinity_parts.append("%s %d" % [str(affinity_names.get(affinity_id, affinity_id)), int(affinities.get(affinity_id, 0))])
	var likes_text := _format_diplomacy_profile_tags(profile.get("likes", []))
	var dislikes_text := _format_diplomacy_profile_tags(profile.get("dislikes", []))
	var modifiers_value: Variant = record.get("opinion_modifiers", {})
	var modifiers: Dictionary = modifiers_value if modifiers_value is Dictionary else {}
	var compatibility_text := "Совместимость: взгляды %+d · аффинити %+d · характер %+d · симпатии %+d · союзники %+d · общие враги %+d" % [
		int(modifiers.get("alignment", 0)),
		int(modifiers.get("affinity", 0)),
		int(modifiers.get("personality", 0)),
		int(modifiers.get("preferences", 0)),
		int(modifiers.get("shared_allies", 0)),
		int(modifiers.get("shared_enemies", 0)),
	]
	var alignment_text := str(alignment_names.get(str(profile.get("alignment", "neutral")), "Нейтральность"))
	var army_count := int(kingdom.get("army", []).size())
	var until_turn := int(record.get("treaty_until", 0))
	var duration_text := ""
	if until_turn > 0:
		duration_text = "\nДо окончания договора: %d ход(а/ов)." % maxi(0, until_turn - CampaignState.turn_number)
	var war_text := "\nУсталость от войны: %d/100." % int(record.get("war_exhaustion", 0)) if treaty_value == "war" else ""
	var war_reason := str(record.get("war_reason", "none"))
	var war_reason_text := ""
	if treaty_value == "war":
		match war_reason:
			"player_declaration": war_reason_text = "\nПовод: объявление войны игроком без претензии."
			"battle_provocation": war_reason_text = "\nПовод: нападение на армию в мирное время."
			"border_tension": war_reason_text = "\nПовод: пограничная напряжённость."
			"border_encroachment": war_reason_text = "\nПовод: пограничное расширение."
			"outpost_encroachment": war_reason_text = "\nПовод: спор из-за аванпоста."
			"ally_attacked": war_reason_text = "\nПовод: защита союзника."
			"treaty_breach": war_reason_text = "\nПовод: нарушение договора."
			"victory_race": war_reason_text = "\nПовод: борьба с лидером магической гонки."
			"ally_call": war_reason_text = "\nПовод: выполнение союзного призыва."
	if str(record.get("war_join_reason", "none")) == "ally_call":
		war_reason_text += "\nТы вступил в конфликт по призыву союзника."
	elif str(record.get("war_join_reason", "none")) == "containment_coalition":
		war_reason_text += "\nДержава вступила в войну в рамках коалиции сдерживания магического лидера."
	var claims_text := _format_casus_belli_claims(record.get("casus_belli", []), CampaignState.turn_number)
	var statement_value: Variant = record.get("public_statement", {})
	var statement: Dictionary = statement_value if statement_value is Dictionary else {}
	var statement_text := str(statement.get("text", "")) if str(statement.get("type", "none")) != "none" else "Публичного заявления пока нет."
	var history_value: Variant = record.get("relationship_history", [])
	var history: Array = history_value if history_value is Array else []
	var history_lines: Array[String] = []
	var history_start := maxi(0, history.size() - 4)
	for history_index in range(history_start, history.size()):
		var history_event_value: Variant = history[history_index]
		if history_event_value is Dictionary:
			var history_event: Dictionary = history_event_value
			history_lines.append("Ход %d · %s (%+d)" % [int(history_event.get("turn", 0)), str(history_event.get("message", "Событие")), int(history_event.get("relation_delta", 0))])
	var history_text := "\nИстория отношений:\n" + "\n".join(history_lines) if not history_lines.is_empty() else "\nИстория отношений пока пуста."
	var overlord_text := ""
	if treaty_value == "tribute" or treaty_value == "vassal":
		overlord_text = "\nПолучатель выплат: %s." % ("твоё королевство" if int(record.get("overlord_id", -99)) == -1 else "другая держава")
	_diplomacy_summary_label.text = "%s · %s\nХарактер: %s\n%s\nМировоззрение: %s\nАффинити: %s\nПредпочитает: %s\nНе любит: %s\n%s\nОтношение: %d — %s\nДоговор: %s%s%s%s%s%s\nАрмия по последним сведениям: %d бойцов" % [
		str(kingdom.get("name", "Королевство")),
		str(kingdom.get("ruler", "Правитель")),
		str(personality.get("name", "Неизвестен")),
		str(personality.get("description", "")),
		alignment_text,
		" · ".join(affinity_parts),
		likes_text,
		dislikes_text,
		compatibility_text,
		relation_value,
		DiplomacyCatalogScript.relation_label(relation_value),
		DiplomacyCatalogScript.treaty_label(treaty_value),
		duration_text,
		war_text,
		war_reason_text,
		claims_text,
		overlord_text,
		army_count,
	]
	var coalition_names := CampaignState.get_containment_coalition_member_names(kingdom_id)
	var coalition_text := "\nКоалиция сдерживания: " + ", ".join(coalition_names) if not coalition_names.is_empty() else ""
	_diplomacy_summary_label.text += "\nПубличная позиция: %s%s%s" % [statement_text, history_text, coalition_text]
	for child in _diplomacy_actions_list.get_children():
		child.queue_free()
	var action_options := [
		{"id": "offer_trade", "label": "ПРЕДЛОЖИТЬ ТОРГОВЛЮ"},
		{"id": "offer_alliance", "label": "ПРЕДЛОЖИТЬ СОЮЗ"},
		{"id": "offer_peace", "label": "ПРЕДЛОЖИТЬ МИР"},
		{"id": "demand_tribute", "label": "ПОТРЕБОВАТЬ ДАНЬ"},
		{"id": "demand_vassalage", "label": "ПОТРЕБОВАТЬ ВАССАЛИТЕТ"},
		{"id": "declare_war", "label": "ОБЪЯВИТЬ ВОЙНУ"},
		{"id": "send_gift_small", "label": "ОТПРАВИТЬ НЕБОЛЬШОЙ ПОДАРОК"},
		{"id": "send_gift_medium", "label": "ОТПРАВИТЬ ЩЕДРЫЙ ПОДАРОК"},
		{"id": "send_gift_large", "label": "ОТПРАВИТЬ КОРОЛЕВСКИЙ ДАР"},
	]
	for action_value in action_options:
		var action_id := str(action_value.get("id", ""))
		var preview := CampaignState.get_diplomacy_action_preview(kingdom_id, action_id)
		var chance_text := "" if action_id == "declare_war" or action_id.begins_with("send_gift_") else " · шанс %d%%" % int(preview.get("chance", 0))
		var action_button := _add_button(
			_diplomacy_actions_list,
			str(action_value.get("label", "ДЕЙСТВИЕ")) + chance_text,
			Callable(self, "_perform_diplomacy_action").bind(action_id, kingdom_id)
		)
		action_button.disabled = not bool(preview.get("available", false)) or CampaignState.is_campaign_finished()
		var reason_label := Label.new()
		reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(11))
		reason_label.text = str(preview.get("reason", ""))
		_diplomacy_actions_list.add_child(action_button)
		_diplomacy_actions_list.add_child(reason_label)




func _format_casus_belli_claims(raw_value: Variant, turn_number: int) -> String:
	var claims_value: Array = raw_value if raw_value is Array else []
	var cause_labels := {
		"border_encroachment": "пограничное расширение",
		"outpost_encroachment": "спор из-за аванпоста",
		"ally_attacked": "нападение на союзника",
		"treaty_breach": "нарушение договора",
		"victory_race": "гонка за магической победой",
		"affinity_improvement": "спор из-за аффинного улучшения провинции",
	}
	var lines: Array[String] = []
	for value in claims_value:
		if not value is Dictionary:
			continue
		var claim: Dictionary = value
		if not bool(claim.get("permanent", false)) and int(claim.get("expires_turn", 0)) < turn_number:
			continue
		var claimant_id := int(claim.get("claimant_id", -99))
		var source_text := "Твоё основание" if claimant_id == DiplomacyCatalogScript.PLAYER_ID else "Претензия соперника"
		var cause_text := str(cause_labels.get(str(claim.get("cause", "")), "политическое разногласие"))
		var permanent_text := " · постоянно" if bool(claim.get("permanent", false)) else " · ещё %d ход(а/ов)" % maxi(0, int(claim.get("expires_turn", turn_number)) - turn_number)
		var source_affinity := str(claim.get("source_affinity_id", ""))
		var source_cell_value: Variant = claim.get("source_cell", [])
		if str(claim.get("cause", "")) == "affinity_improvement":
			var cell_text := ""
			if source_cell_value is Array and source_cell_value.size() >= 2:
				cell_text = " · гекс %d:%d" % [int(source_cell_value[0]), int(source_cell_value[1])]
			permanent_text += " · %s%s" % [source_affinity, cell_text]
		lines.append("%s: %s%s" % [source_text, cause_text, permanent_text])
	if lines.is_empty():
		return ""
	return "\nДействующие поводы для войны:\n" + "\n".join(lines)


func _format_diplomacy_profile_tags(value: Variant) -> String:
	var labels := {
		"good": "добрых", "neutral": "нейтральных", "evil": "злых",
		"order": "порядок", "chaos": "хаос", "nature": "природу",
		"astral": "астрал", "shadow": "тень", "materium": "материю",
		"aggressor": "завоевателей", "merchant": "торговцев",
		"isolationist": "изолированных", "honorable": "хранителей клятв",
		"expansionist": "экспансионистов", "strong": "силу",
		"war_focused": "воинственность", "trade_focused": "торговлю",
		"expansion_focused": "расширение", "keeps_treaties": "верность договорам",
		"breaks_treaties": "нарушение договоров", "blocks_expansion": "сдерживание экспансии",
	}
	var source: Array = value if value is Array else []
	var result: Array[String] = []
	for tag_value in source:
		var tag := str(tag_value)
		var label := str(labels.get(tag, tag))
		if not result.has(label):
			result.append(label)
	return ", ".join(result) if not result.is_empty() else "—"


func _perform_diplomacy_action(action_id: String, kingdom_id: int) -> void:
	var result := CampaignState.perform_diplomacy_action(action_id, kingdom_id)
	_message_text = str(result.get("message", "Дипломатическое действие не удалось."))
	_refresh_diplomacy_panel()
	_refresh_kingdoms_panel()
	_refresh_ui()
	queue_redraw()
	if bool(result.get("ok", false)):
		Haptics.confirm(12)
		var audio_manager := get_node_or_null("/root/AudioManager")
		if is_instance_valid(audio_manager):
			if action_id == "declare_war":
				audio_manager.call("play", "war_horn", 0.85)
				audio_manager.call("play", "war_unsheathe", 0.75)
				audio_manager.call("notify_music_battle_event", false, true, true)
			elif action_id == "offer_peace" and bool(result.get("accepted", false)):
				audio_manager.call("play", "peace")
		if is_instance_valid(_toast_manager):
			_toast_manager.show_toast(_message_text, 3.0, "⚖")
	else:
		Haptics.warn()


func _respond_to_diplomacy_offer(offer_id: String, accept: bool) -> void:
	var result := CampaignState.respond_to_diplomacy_offer(offer_id, accept)
	_message_text = str(result.get("message", "Предложение не обработано."))
	_refresh_kingdoms_panel()
	_refresh_diplomacy_panel()
	_refresh_ui()
	if bool(result.get("ok", false)):
		Haptics.confirm(12)


func _open_kingdoms_panel() -> void:
	if is_instance_valid(_battle_estimate_panel):
		_battle_estimate_panel.visible = false
		_pending_battle_kingdom_id = -1
	if is_instance_valid(_diplomacy_panel):
		_diplomacy_panel.visible = false
	if is_instance_valid(_map_more_panel):
		_map_more_panel.visible = false
	if is_instance_valid(_map_more_button):
		_map_more_button.text = "ЕЩЁ"
	if is_instance_valid(_city_panel):
		_city_panel.visible = false
	_refresh_kingdoms_panel()
	_kingdoms_panel.visible = true


func _close_kingdoms_panel() -> void:
	if is_instance_valid(_battle_estimate_panel):
		_battle_estimate_panel.visible = false
		_pending_battle_kingdom_id = -1
	if is_instance_valid(_kingdoms_panel):
		_kingdoms_panel.visible = false
	if is_instance_valid(_diplomacy_panel):
		_diplomacy_panel.visible = false


func _create_city_panel(root: Control) -> void:
	_city_panel = PanelContainer.new()
	_city_panel.anchor_left = 0.07
	_city_panel.anchor_top = 0.11
	_city_panel.anchor_right = 0.93
	_city_panel.anchor_bottom = 0.88
	_city_panel.visible = false
	root.add_child(_city_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	_city_panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", int(UiMetrics.dp(8)))
	margin.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	_city_title_label = Label.new()
	_city_title_label.text = "ГОРОД — " + CampaignState.city_name
	_city_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(23))
	_city_title_label.add_theme_color_override("font_color", Palette.UI_TEXT_CITY_TITLE)
	_city_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_city_title_label)
	var close_button := _add_button(header, "ЗАКРЫТЬ", _close_city)
	close_button.custom_minimum_size = Vector2(120.0, UiThemeScript.touch_target(48.0))

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", int(UiMetrics.dp(8)))
	scroll.add_child(details)

	_city_list_title_label = Label.new()
	_city_list_title_label.text = "ОСНОВАННЫЕ ГОРОДА"
	_city_list_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	_city_list_title_label.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	details.add_child(_city_list_title_label)

	_city_list_container = GridContainer.new()
	_city_list_container.columns = 2
	_city_list_container.add_theme_constant_override("h_separation", 7)
	_city_list_container.add_theme_constant_override("v_separation", 6)
	_city_list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(_city_list_container)

	var trade_title := Label.new()
	trade_title.text = "ДОРОГИ И ТОРГОВЫЕ МАРШРУТЫ"
	trade_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	trade_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	details.add_child(trade_title)

	_trade_routes_label = Label.new()
	_trade_routes_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trade_routes_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_trade_routes_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	details.add_child(_trade_routes_label)

	_trade_route_target_selector = OptionButton.new()
	_trade_route_target_selector.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(48.0))
	_trade_route_target_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_route_target_selector.item_selected.connect(_on_trade_route_target_changed)
	details.add_child(_trade_route_target_selector)

	_trade_route_build_button = _add_button(details, "ПОСТРОИТЬ ДОРОГУ", _build_trade_route)
	_trade_route_build_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(54.0))
	_trade_route_build_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))

	_trade_route_hint_label = Label.new()
	_trade_route_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trade_route_hint_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	_trade_route_hint_label.add_theme_color_override("font_color", Palette.UI_TEXT_HINT)
	details.add_child(_trade_route_hint_label)

	_city_overview_label = Label.new()
	_city_overview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_city_overview_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	_city_overview_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	details.add_child(_city_overview_label)

	var garrison_title := Label.new()
	garrison_title.text = "ГАРНИЗОН ГОРОДА"
	garrison_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	garrison_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	details.add_child(garrison_title)
	_city_garrison_summary_label = Label.new()
	_city_garrison_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_city_garrison_summary_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	_city_garrison_summary_label.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	details.add_child(_city_garrison_summary_label)
	_city_garrison_container = VBoxContainer.new()
	_city_garrison_container.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
	details.add_child(_city_garrison_container)

	var city_resources := HBoxContainer.new()
	city_resources.add_theme_constant_override("separation", int(UiMetrics.dp(12.0)))
	details.add_child(city_resources)
	_city_resource_labels["gold"] = _add_icon_value(city_resources, GameIconCatalogScript.resource_icon("gold"), 14)
	_city_resource_labels["food"] = _add_icon_value(city_resources, GameIconCatalogScript.resource_icon("food"), 14)
	_city_resource_labels["production"] = _add_icon_value(city_resources, GameIconCatalogScript.resource_icon("production"), 14)

	_city_income_label = Label.new()
	_city_income_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_city_income_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	_city_income_label.add_theme_color_override("font_color", Palette.UI_TEXT_INCOME)
	details.add_child(_city_income_label)

	_city_food_hint_label = Label.new()
	_city_food_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_city_food_hint_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	_city_food_hint_label.add_theme_color_override("font_color", Palette.UI_TEXT_HINT)
	_city_food_hint_label.visible = false
	details.add_child(_city_food_hint_label)

	_city_queue_label = Label.new()
	_city_queue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_city_queue_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	_city_queue_label.add_theme_color_override("font_color", Palette.UI_TEXT_QUEUE)
	details.add_child(_city_queue_label)

	var hero_title := Label.new()
	hero_title.text = "КОМАНДИР ВЫБРАННОЙ АРМИИ"
	hero_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(17))
	hero_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	details.add_child(hero_title)

	_hero_overview_label = Label.new()
	_hero_overview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_overview_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	_hero_overview_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	details.add_child(_hero_overview_label)

	_hero_ability_summary_container = VBoxContainer.new()
	_hero_ability_summary_container.name = "HeroAbilityOverview"
	_hero_ability_summary_container.visible = HeroAbilityCatalogScript.is_feature_enabled()
	_hero_ability_summary_container.add_theme_constant_override("separation", int(UiMetrics.dp(3.0)))
	details.add_child(_hero_ability_summary_container)
	var ability_title := Label.new()
	ability_title.text = "СПОСОБНОСТИ КОМАНДИРА"
	ability_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	ability_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	_hero_ability_summary_container.add_child(ability_title)
	_hero_ability_summary_label = Label.new()
	_hero_ability_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_ability_summary_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	_hero_ability_summary_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	_hero_ability_summary_container.add_child(_hero_ability_summary_label)

	var hero_skill_grid := GridContainer.new()
	hero_skill_grid.columns = 3
	hero_skill_grid.add_theme_constant_override("h_separation", 7)
	hero_skill_grid.add_theme_constant_override("v_separation", 5)
	details.add_child(hero_skill_grid)
	for skill_id in ["leadership", "tactics", "might"]:
		var skill_button := _add_button(hero_skill_grid, "НАВЫК", _upgrade_hero_skill.bind(skill_id))
		skill_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(64.0))
		skill_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		_hero_skill_buttons[skill_id] = skill_button

	var roster_title := Label.new()
	roster_title.text = "РОСТЕР КОМАНДИРОВ"
	roster_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	roster_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	details.add_child(roster_title)
	_hero_roster_label = Label.new()
	_hero_roster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_roster_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_hero_roster_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	details.add_child(_hero_roster_label)
	_hero_selector = OptionButton.new()
	_hero_selector.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(48.0))
	_hero_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(_hero_selector)
	_hero_switch_button = _add_button(details, "НАЗНАЧИТЬ КОМАНДИРОМ АРМИИ", _activate_selected_hero)
	_hero_switch_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(52.0))

	var equipment_title := Label.new()
	equipment_title.text = "ЭКИПИРОВКА И ИНВЕНТАРЬ"
	equipment_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	equipment_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	details.add_child(equipment_title)
	_equipment_summary_label = Label.new()
	_equipment_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equipment_summary_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_equipment_summary_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	details.add_child(_equipment_summary_label)
	_equipment_slot_selector = OptionButton.new()
	_equipment_slot_selector.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(48.0))
	_equipment_slot_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for slot_id in ItemCatalogScript.SLOT_IDS:
		var slot_index := _equipment_slot_selector.item_count
		_equipment_slot_selector.add_item(ItemCatalogScript.get_slot_name(slot_id))
		_equipment_slot_selector.set_item_metadata(slot_index, slot_id)
	_equipment_slot_selector.item_selected.connect(_on_equipment_slot_selected)
	details.add_child(_equipment_slot_selector)
	_equipment_inventory_selector = OptionButton.new()
	_equipment_inventory_selector.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(48.0))
	_equipment_inventory_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equipment_inventory_selector.item_selected.connect(_on_equipment_inventory_selected)
	details.add_child(_equipment_inventory_selector)
	_equipment_comparison_label = Label.new()
	_equipment_comparison_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equipment_comparison_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	_equipment_comparison_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	details.add_child(_equipment_comparison_label)
	var equipment_actions := HBoxContainer.new()
	equipment_actions.add_theme_constant_override("separation", int(UiMetrics.dp(8)))
	details.add_child(equipment_actions)
	_equipment_equip_button = _add_button(equipment_actions, "НАДЕТЬ", _equip_selected_item)
	_equipment_equip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equipment_equip_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(48.0))
	_equipment_unequip_button = _add_button(equipment_actions, "СНЯТЬ", _unequip_selected_slot)
	_equipment_unequip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equipment_unequip_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(48.0))

	var lord_title := Label.new()
	lord_title.text = "НАЙМ ЛОРДОВ · 100 ЗОЛОТА"
	lord_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	lord_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	details.add_child(lord_title)
	var lord_grid := GridContainer.new()
	lord_grid.columns = 2
	lord_grid.add_theme_constant_override("h_separation", 8)
	lord_grid.add_theme_constant_override("v_separation", 6)
	details.add_child(lord_grid)
	for candidate in LordCatalogScript.get_candidates():
		var candidate_id := str(candidate.get("id", ""))
		var candidate_text := "%s\n%s\n%d зол.\n%s" % [
			str(candidate.get("name", "Лорд")),
			str(candidate.get("title", "Командир")),
			int(candidate.get("cost", 0)),
			str(candidate.get("description", "")),
		]
		var recruit_lord_button := _add_button(lord_grid, candidate_text, _recruit_lord.bind(candidate_id))
		recruit_lord_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(82.0))
		recruit_lord_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(11))
		_lord_recruit_buttons[candidate_id] = recruit_lord_button

	var building_title := Label.new()
	building_title.text = "СТРОИТЕЛЬСТВО"
	building_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	building_title.add_theme_color_override("font_color", Palette.UI_TEXT_BUILDING)
	details.add_child(building_title)

	var building_grid := GridContainer.new()
	building_grid.columns = 2
	building_grid.add_theme_constant_override("h_separation", 8)
	building_grid.add_theme_constant_override("v_separation", 6)
	details.add_child(building_grid)
	for building_id in ["farm", "market", "workshop", "barracks", "archery_range", "stable", "walls"]:
		var data: Dictionary = CampaignState.get_city_building_data(building_id)
		var button_text := "%s\n%d зол. · %d пр.\n%s" % [str(data.get("name", "Здание")), int(data.get("gold_cost", 0)), int(data.get("production_cost", 0)), str(data.get("description", ""))]
		var building_button := _add_button(building_grid, button_text, _queue_building.bind(building_id))
		_set_button_icon(building_button, GameIconCatalogScript.building_icon(building_id))
		building_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(76.0))
		building_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
		_city_building_buttons[building_id] = building_button

	var development_title := Label.new()
	development_title.text = "РАЗВИТИЕ ГОРОДА И СПЕЦИАЛИЗАЦИЯ"
	development_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	development_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	details.add_child(development_title)
	_city_development_label = Label.new()
	_city_development_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_city_development_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_city_development_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	details.add_child(_city_development_label)
	var specialization_grid := GridContainer.new()
	specialization_grid.columns = 2
	specialization_grid.add_theme_constant_override("h_separation", 8)
	specialization_grid.add_theme_constant_override("v_separation", 6)
	details.add_child(specialization_grid)
	for specialization_id in ["agriculture", "commerce", "industry", "military"]:
		var spec_data: Dictionary = CityDevelopmentCatalogScript.SPECIALIZATIONS[specialization_id]
		var spec_button := _add_button(specialization_grid, "%s\n%s" % [str(spec_data.get("name", "Специализация")), str(spec_data.get("description", ""))], _choose_city_specialization.bind(specialization_id))
		spec_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(64.0))
		spec_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		_city_specialization_buttons[specialization_id] = spec_button
	var province_title := Label.new()
	province_title.text = "ПРОВИНЦИЯ"
	province_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	province_title.add_theme_color_override("font_color", Palette.UI_TEXT_BUILDING)
	details.add_child(province_title)
	var province_grid := GridContainer.new()
	province_grid.columns = 2
	province_grid.add_theme_constant_override("h_separation", 8)
	province_grid.add_theme_constant_override("v_separation", 6)
	details.add_child(province_grid)
	for improvement_id in CityDevelopmentCatalogScript.IMPROVEMENT_ORDER:
		var improvement_data: Dictionary = CityDevelopmentCatalogScript.get_improvement_data(improvement_id)
		var province_button := _add_button(province_grid, "%s\n%d зол. · %d пр.\n%s" % [str(improvement_data.get("name", "Улучшение")), int(improvement_data.get("gold_cost", 0)), int(improvement_data.get("production_cost", 0)), str(improvement_data.get("description", ""))], _build_province_improvement.bind(improvement_id))
		province_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(68.0))
		province_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		_city_province_buttons[improvement_id] = province_button
	var building_upgrade_title := Label.new()
	building_upgrade_title.text = "УЛУЧШЕНИЕ ЗДАНИЙ"
	building_upgrade_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	building_upgrade_title.add_theme_color_override("font_color", Palette.UI_TEXT_BUILDING)
	details.add_child(building_upgrade_title)
	var building_upgrade_grid := GridContainer.new()
	building_upgrade_grid.columns = 2
	building_upgrade_grid.add_theme_constant_override("h_separation", 8)
	building_upgrade_grid.add_theme_constant_override("v_separation", 6)
	details.add_child(building_upgrade_grid)
	for building_id in ["farm", "market", "workshop", "barracks", "archery_range", "stable", "walls"]:
		var building_data: Dictionary = CampaignState.get_city_building_data(building_id)
		var building_upgrade_button := _add_button(building_upgrade_grid, str(building_data.get("name", "Здание")) + "\nУЛУЧШИТЬ", _upgrade_city_building.bind(building_id))
		building_upgrade_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(64.0))
		building_upgrade_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		_city_building_upgrade_buttons[building_id] = building_upgrade_button
	_city_upkeep_label = Label.new()
	_city_upkeep_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_city_upkeep_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_city_upkeep_label.add_theme_color_override("font_color", Palette.UI_TEXT_INCOME)
	details.add_child(_city_upkeep_label)

	var recruit_title := Label.new()
	recruit_title.text = "НАЙМ ВОЙСК"
	recruit_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	recruit_title.add_theme_color_override("font_color", Palette.UI_TEXT_BUILDING)
	details.add_child(recruit_title)

	var recruit_grid := GridContainer.new()
	recruit_grid.columns = 2
	recruit_grid.add_theme_constant_override("h_separation", 8)
	recruit_grid.add_theme_constant_override("v_separation", 6)
	details.add_child(recruit_grid)
	for role_id in [CampaignState.ROLE_MELEE, CampaignState.ROLE_RANGED, CampaignState.ROLE_SPEAR, CampaignState.ROLE_CAVALRY]:
		var recruit_data: Dictionary = CampaignState.get_recruit_data(role_id)
		var button_text := "%s\n%d зол. · %d пр." % [str(recruit_data.get("name", "Отряд")), int(recruit_data.get("gold_cost", 0)), int(recruit_data.get("production_cost", 0))]
		var recruit_button := _add_button(recruit_grid, button_text, _queue_recruit.bind(role_id))
		_set_button_icon(recruit_button, GameIconCatalogScript.unit_icon(str(role_id)))
		recruit_button.custom_minimum_size = Vector2(UiMetrics.dp(0.0), UiMetrics.dp(58.0))
		recruit_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
		_city_recruit_buttons[role_id] = recruit_button

	var training_title := Label.new()
	training_title.text = "ВОЕННАЯ ПОДГОТОВКА"
	training_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(16))
	training_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	details.add_child(training_title)
	var training_grid := GridContainer.new()
	training_grid.columns = 2
	training_grid.add_theme_constant_override("h_separation", 8)
	training_grid.add_theme_constant_override("v_separation", 6)
	details.add_child(training_grid)
	for role_id in [CampaignState.ROLE_MELEE, CampaignState.ROLE_RANGED, CampaignState.ROLE_SPEAR, CampaignState.ROLE_CAVALRY]:
		var recruit_data: Dictionary = CampaignState.get_recruit_data(role_id)
		var upgrade_button := _add_button(
			training_grid,
			str(recruit_data.get("name", "Отряд")) + "\nУЛУЧШЕНИЕ",
			_purchase_army_upgrade.bind(role_id)
		)
		_set_button_icon(upgrade_button, GameIconCatalogScript.unit_icon(str(role_id)))
		upgrade_button.custom_minimum_size = Vector2(UiMetrics.dp(0.0), UiMetrics.dp(72.0))
		upgrade_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		_city_upgrade_buttons[role_id] = upgrade_button
	var training_hint := Label.new()
	training_hint.text = "Покупка оплачивается золотом один раз и усиливает все войска выбранной роли — нынешние и будущие. Новый ранг применяется со следующего боя."
	training_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	training_hint.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	training_hint.add_theme_color_override("font_color", Palette.UI_TEXT_HINT)
	details.add_child(training_hint)

	_settler_button = _add_button(details, "ПОСТРОИТЬ ПОСЕЛЕНЦА", _queue_settler)
	_set_button_icon(_settler_button, GameIconCatalogScript.unit_icon("settler"))
	_settler_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(56.0))
	_settler_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))

	var hint := Label.new()
	hint.text = "Золото оплачивает заказы сразу, производство — по завершении. Уровень города растёт при населении 8 и 14; специализация открывается на уровне 2. Провинции улучшаются на подходящих соседних гексах. Содержание армии и поселений оплачивается из казны городов и запасов застав."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	hint.add_theme_color_override("font_color", Palette.UI_TEXT_HINT)
	details.add_child(hint)
	_refresh_city_panel()


func _choose_city_specialization(specialization_id: String) -> void:
	if CampaignState.choose_city_specialization(specialization_id):
		var data: Dictionary = CityDevelopmentCatalogScript.SPECIALIZATIONS.get(specialization_id, {})
		_message_text = "Город выбрал специализацию: %s." % str(data.get("name", specialization_id))
	else:
		_message_text = "Специализация открывается на 2-м уровне города и выбирается один раз."
	_refresh_city_panel()
	_refresh_ui()


func _build_province_improvement(improvement_id: String) -> void:
	if CampaignState.queue_province_improvement(improvement_id):
		var data: Dictionary = CityDevelopmentCatalogScript.get_improvement_data(improvement_id)
		_message_text = "%s добавлено в очередь провинции." % str(data.get("name", "Улучшение"))
	else:
		_message_text = "Нет подходящей свободной клетки, места в провинции или золота."
	_refresh_city_panel()
	_refresh_ui()


func _upgrade_city_building(building_id: String) -> void:
	if CampaignState.queue_city_building_upgrade(building_id):
		_message_text = "Улучшение здания добавлено в очередь."
	else:
		_message_text = "Для улучшения нужен уровень города и свободная очередь."
	_refresh_city_panel()
	_refresh_ui()


func _create_leyline_garrison_panel(root: Control) -> void:
	_leyline_garrison_panel = PanelContainer.new()
	_leyline_garrison_panel.name = "LeylineGarrisonPanel"
	_leyline_garrison_panel.anchor_left = 0.08
	_leyline_garrison_panel.anchor_top = 0.20
	_leyline_garrison_panel.anchor_right = 0.92
	_leyline_garrison_panel.anchor_bottom = 0.82
	_leyline_garrison_panel.visible = false
	root.add_child(_leyline_garrison_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(10.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(10.0)))
	_leyline_garrison_panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", int(UiMetrics.dp(7.0)))
	margin.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	_leyline_garrison_title_label = Label.new()
	_leyline_garrison_title_label.text = "ЛЕЙЛАЙН-УЗЕЛ"
	_leyline_garrison_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(19))
	_leyline_garrison_title_label.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	_leyline_garrison_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_leyline_garrison_title_label)
	var close_button := _add_button(header, "ЗАКРЫТЬ", _close_leyline_garrison)
	close_button.custom_minimum_size = Vector2(120.0, UiThemeScript.touch_target(48.0))
	_leyline_garrison_summary_label = Label.new()
	_leyline_garrison_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_leyline_garrison_summary_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_leyline_garrison_summary_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	content.add_child(_leyline_garrison_summary_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	_leyline_garrison_container = VBoxContainer.new()
	_leyline_garrison_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_leyline_garrison_container.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
	scroll.add_child(_leyline_garrison_container)


func _open_leyline_garrison(location_id: String) -> void:
	if not is_instance_valid(_leyline_garrison_panel):
		return
	_selected_leyline_garrison_id = location_id
	if is_instance_valid(_city_panel):
		_city_panel.visible = false
	if is_instance_valid(_outpost_panel):
		_outpost_panel.visible = false
	if is_instance_valid(_kingdoms_panel):
		_kingdoms_panel.visible = false
	if is_instance_valid(_diplomacy_panel):
		_diplomacy_panel.visible = false
	_leyline_garrison_panel.visible = true
	_refresh_leyline_garrison_panel()


func _close_leyline_garrison() -> void:
	if is_instance_valid(_leyline_garrison_panel):
		_leyline_garrison_panel.visible = false
	_selected_leyline_garrison_id = ""


func _refresh_leyline_garrison_panel() -> void:
	if not is_instance_valid(_leyline_garrison_panel) or _selected_leyline_garrison_id.is_empty():
		return
	var location_index := -1
	for index in range(CampaignState.neutral_locations.size()):
		if str(CampaignState.neutral_locations[index].get("id", "")) == _selected_leyline_garrison_id:
			location_index = index
			break
	if location_index < 0:
		_close_leyline_garrison()
		return
	var location: Dictionary = CampaignState.neutral_locations[location_index]
	if str(location.get("type", "")) != "leyline_nexus" or int(location.get("cleared_by", -2)) != -1 or not bool(location.get("cleared", false)):
		_close_leyline_garrison()
		return
	var garrison := ConquestCatalogScript.normalize_leyline_garrison(location.get("garrison", []))
	var defense_strength := ConquestCatalogScript.get_leyline_garrison_defense_strength(garrison)
	var upkeep := CampaignState.get_leyline_garrison_upkeep_for_location(location)
	var node_cell := WorldGeneratorScript.array_to_cell(location.get("cell", []))
	var can_manage := CampaignState.can_manage_leyline_garrison(_selected_leyline_garrison_id)
	_leyline_garrison_title_label.text = "ЛЕЙЛАЙН-УЗЕЛ · %d, %d" % [node_cell.x, node_cell.y]
	_leyline_garrison_summary_label.text = "Владелец: твоя держава\nГарнизон: %d/%d · оборона: %.1f\nСодержание: %.1f зол./ход\n%s" % [
		garrison.size(), ConquestCatalogScript.LEYLINE_GARRISON_CAPACITY, defense_strength, upkeep,
		"Перевод доступен: полевая армия находится рядом." if can_manage else "Подведи выбранную армию на соседний гекс, чтобы менять состав."
	]
	for child in _leyline_garrison_container.get_children():
		child.queue_free()
	var army_title := Label.new()
	army_title.text = "ПОЛЕВАЯ АРМИЯ"
	army_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	army_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	_leyline_garrison_container.add_child(army_title)
	for unit_index in range(CampaignState.player_units.size()):
		var unit: Dictionary = CampaignState.player_units[unit_index]
		var role_id := str(unit.get("role", UnitCatalogScript.ROLE_MELEE))
		var unit_data := UnitCatalogScript.get_data(role_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
		_leyline_garrison_container.add_child(row)
		var label := Label.new()
		label.text = "%s · %.0f HP" % [str(unit_data.get("name", role_id)), float(unit.get("health", 0.0))]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		row.add_child(label)
		var move_button := _add_button(row, "В УЗЕЛ", Callable(self, "_transfer_to_leyline_garrison").bind(unit_index))
		move_button.custom_minimum_size = Vector2(UiMetrics.dp(112.0), UiThemeScript.touch_target(48.0))
		move_button.disabled = not can_manage or CampaignState.player_units.size() <= 1 or garrison.size() >= ConquestCatalogScript.LEYLINE_GARRISON_CAPACITY
	var garrison_title := Label.new()
	garrison_title.text = "ГАРНИЗОН УЗЛА"
	garrison_title.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	garrison_title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	_leyline_garrison_container.add_child(garrison_title)
	for unit_index in range(garrison.size()):
		var unit: Dictionary = garrison[unit_index]
		var role_id := str(unit.get("role", UnitCatalogScript.ROLE_MELEE))
		var unit_data := UnitCatalogScript.get_data(role_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
		_leyline_garrison_container.add_child(row)
		var label := Label.new()
		label.text = "%s · %.0f HP · XP %d" % [str(unit_data.get("name", role_id)), float(unit.get("health", 0.0)), int(unit.get("experience", 0))]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		row.add_child(label)
		var move_button := _add_button(row, "В АРМИЮ", Callable(self, "_transfer_from_leyline_garrison").bind(unit_index))
		move_button.custom_minimum_size = Vector2(UiMetrics.dp(112.0), UiThemeScript.touch_target(48.0))
		move_button.disabled = not can_manage or CampaignState.player_units.size() >= CampaignState.ARMY_CAPACITY
	if not can_manage:
		var hint := Label.new()
		hint.text = "Отряды нельзя перемещать, пока армия не рядом с узлом."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		_leyline_garrison_container.add_child(hint)


func _transfer_to_leyline_garrison(unit_index: int) -> void:
	if CampaignState.transfer_unit_to_leyline_garrison(_selected_leyline_garrison_id, unit_index):
		_message_text = "Отряд переведён в гарнизон лейлайн-узла."
		Haptics.confirm(12)
	else:
		_message_text = "Перевод невозможен: проверь расстояние, вместимость и состав армии."
	_refresh_leyline_garrison_panel()
	_refresh_ui()
	queue_redraw()


func _transfer_from_leyline_garrison(unit_index: int) -> void:
	if CampaignState.transfer_unit_from_leyline_garrison(_selected_leyline_garrison_id, unit_index):
		_message_text = "Отряд возвращён в полевую армию."
		Haptics.confirm(12)
	else:
		_message_text = "Перевод невозможен: проверь расстояние и свободное место в армии."
	_refresh_leyline_garrison_panel()
	_refresh_ui()
	queue_redraw()


func _create_outpost_panel(root: Control) -> void:
	_outpost_panel = PanelContainer.new()
	_outpost_panel.name = "OutpostDetailsPanel"
	_outpost_panel.anchor_left = 0.16
	_outpost_panel.anchor_top = 0.24
	_outpost_panel.anchor_right = 0.84
	_outpost_panel.anchor_bottom = 0.78
	_outpost_panel.visible = false
	root.add_child(_outpost_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(14.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(14.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(12.0)))
	_outpost_panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	margin.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	_outpost_title_label = Label.new()
	_outpost_title_label.text = "ЗАСТАВА"
	_outpost_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(20))
	_outpost_title_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.36))
	_outpost_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_outpost_title_label)
	var close_button := _add_button(header, "ЗАКРЫТЬ", _close_outpost)
	close_button.custom_minimum_size = Vector2(120.0, UiThemeScript.touch_target(48.0))
	_outpost_overview_label = Label.new()
	_outpost_overview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outpost_overview_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	_outpost_overview_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	content.add_child(_outpost_overview_label)
	_outpost_collect_button = _add_button(content, "СОБРАТЬ ЗАПАСЫ", _collect_outpost_income)
	_outpost_collect_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(54.0))
	_outpost_merge_button = _add_button(content, "ПРИСОЕДИНИТЬ К ГОРОДУ", _annex_outpost_merge)
	_outpost_merge_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(54.0))
	_outpost_upgrade_button = _add_button(content, "ПРЕОБРАЗОВАТЬ В ГОРОД", _annex_outpost_upgrade)
	_outpost_upgrade_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(54.0))


func _open_outpost(outpost_index: int) -> void:
	if outpost_index < 0 or outpost_index >= CampaignState.outposts.size() or not is_instance_valid(_outpost_panel):
		return
	_selected_outpost_id = outpost_index
	if is_instance_valid(_city_panel):
		_city_panel.visible = false
	if is_instance_valid(_kingdoms_panel):
		_kingdoms_panel.visible = false
	_outpost_panel.visible = true
	_refresh_outpost_panel()


func _close_outpost() -> void:
	if is_instance_valid(_outpost_panel):
		_outpost_panel.visible = false
	_selected_outpost_id = -1


func _refresh_outpost_panel() -> void:
	if not is_instance_valid(_outpost_panel) or _selected_outpost_id < 0 or _selected_outpost_id >= CampaignState.outposts.size():
		if is_instance_valid(_outpost_panel):
			_outpost_panel.visible = false
		return
	var outpost: Dictionary = CampaignState.outposts[_selected_outpost_id]
	var outpost_cell := WorldGeneratorScript.array_to_cell(outpost.get("cell", []))
	var income := CampaignState.get_outpost_income(_selected_outpost_id)
	var nearest_city := CampaignState.get_nearest_player_city_index(outpost_cell)
	var nearest_name := str(CampaignState.cities[nearest_city].get("name", "Город")) if nearest_city >= 0 else "нет города"
	var can_merge := CampaignState.can_annex_outpost(_selected_outpost_id, "merge")
	var can_upgrade := CampaignState.can_annex_outpost(_selected_outpost_id, "upgrade")
	_outpost_title_label.text = "ЗАСТАВА — %s" % str(outpost.get("name", "Пограничный пост"))
	_outpost_overview_label.text = "Координаты: %d, %d · влияние: радиус %d гексов\nКазна: %d золота · %d еды · %d производства\nДоход за ход: +%d золота · +%d еды · +%d производства\nБлижайший город: %s\nСодержание: %d зол./ход\nЗаставы не растут и не строят здания. Их запасы можно собрать или передать при аннексии." % [
		outpost_cell.x, outpost_cell.y, SettlementCatalogScript.OUTPOST_INFLUENCE_RADIUS,
		int(outpost.get("gold", 0)), int(outpost.get("food", 0)), int(outpost.get("production_bank", 0)),
		int(income.get("gold", 0)), int(income.get("food", 0)), int(income.get("production", 0)),
		nearest_name, SettlementCatalogScript.OUTPOST_UPKEEP_PER_TURN,
	]
	_outpost_collect_button.disabled = not CampaignState.can_collect_outpost_income(_selected_outpost_id)
	_outpost_merge_button.disabled = not can_merge
	_outpost_upgrade_button.disabled = not can_upgrade
	_outpost_merge_button.text = "ПРИСОЕДИНИТЬ · %d зол. · %d пр." % [SettlementCatalogScript.ANNEX_MERGE_GOLD_COST, SettlementCatalogScript.ANNEX_MERGE_PRODUCTION_COST]
	_outpost_upgrade_button.text = "СДЕЛАТЬ ГОРОДОМ · %d зол. · %d пр." % [SettlementCatalogScript.ANNEX_UPGRADE_GOLD_COST, SettlementCatalogScript.ANNEX_UPGRADE_PRODUCTION_COST]


func _collect_outpost_income() -> void:
	if CampaignState.collect_outpost_income(_selected_outpost_id):
		_message_text = "Запасы заставы переданы ближайшему городу."
		Haptics.confirm(14)
	else:
		_message_text = "Нет запасов для сбора или отсутствует город-получатель."
	_refresh_outpost_panel()
	_refresh_ui()


func _annex_outpost_merge() -> void:
	if CampaignState.annex_outpost(_selected_outpost_id, "merge"):
		_message_text = "Застава присоединена к ближайшему городу. Запасы и улучшения переданы."
		_close_outpost()
		Haptics.confirm(18)
	else:
		_message_text = "Для присоединения нужны город в радиусе двух гексов и доступные ресурсы."
	_refresh_outpost_panel()
	_refresh_ui()
	queue_redraw()


func _annex_outpost_upgrade() -> void:
	if CampaignState.annex_outpost(_selected_outpost_id, "upgrade"):
		_message_text = "Застава преобразована в полноценный город."
		_close_outpost()
		Haptics.confirm(18)
	else:
		_message_text = "Преобразование пока недоступно: проверь казну, лимит и расстояние."
	_refresh_outpost_panel()
	_refresh_ui()
	queue_redraw()


func _open_city() -> void:
	if CampaignState.cities.is_empty() or not is_instance_valid(_city_panel):
		return
	if is_instance_valid(_outpost_panel):
		_outpost_panel.visible = false
	_city_panel.visible = true
	_refresh_city_panel()


func _close_city() -> void:
	if is_instance_valid(_city_panel):
		_city_panel.visible = false


func _queue_building(building_id: String) -> void:
	if CampaignState.queue_building(building_id):
		var building_data: Dictionary = CampaignState.get_city_building_data(building_id)
		_message_text = "%s добавлена в очередь. Производство завершится за несколько ходов." % str(building_data.get("name", "Постройка"))
	else:
		_message_text = "Не хватает золота или это здание уже построено/заказано."
	_refresh_city_panel()
	_refresh_ui()
	queue_redraw()


func _queue_recruit(role_name: String) -> void:
	if CampaignState.queue_recruit(role_name):
		_message_text = "Отряд добавлен в очередь найма."
	else:
		_message_text = "Для найма нужны готовые казармы, золото и свободное место в армии."
	_refresh_city_panel()
	_refresh_ui()


func _purchase_army_upgrade(role_id: String) -> void:
	if CampaignState.purchase_army_upgrade(role_id):
		_message_text = "Вооружение армии улучшено. Новый ранг действует на всех бойцов этой роли."
		Haptics.confirm(35)
	else:
		_message_text = "Улучшение недоступно: проверь здание, золото и максимальный ранг."
	_refresh_city_panel()
	_refresh_ui()


func _upgrade_hero_skill(skill_id: String) -> void:
	if CampaignState.upgrade_hero_skill(skill_id):
		var skill_names := {"leadership": "Лидерство", "tactics": "Тактика", "might": "Сила"}
		_message_text = "Навык героя улучшен: %s. Изменения действуют со следующего сражения." % str(skill_names.get(skill_id, skill_id))
	else:
		_message_text = "Нет очков навыков или этот навык уже достиг максимального ранга."
	_refresh_city_panel()
	_refresh_ui()


func _recruit_lord(candidate_id: String) -> void:
	var candidate := LordCatalogScript.get_candidate(candidate_id)
	if CampaignState.recruit_lord(candidate_id):
		_message_text = "Лорд %s принят на службу. Назначить его командиром можно в ростере." % str(candidate.get("name", ""))
		Haptics.confirm(35)
	else:
		_message_text = "Найм недоступен: проверь золото, свободное место в ростере и список уже нанятых лордов."
	_refresh_city_panel()
	_refresh_ui()




func _on_equipment_slot_selected(index: int) -> void:
	if CampaignState.is_campaign_finished() or not is_instance_valid(_equipment_slot_selector) or index < 0 or index >= _equipment_slot_selector.item_count:
		return
	_equipment_selected_slot = str(_equipment_slot_selector.get_item_metadata(index))
	_refresh_equipment_panel()


func _on_equipment_inventory_selected(_index: int) -> void:
	if CampaignState.is_campaign_finished():
		return
	_refresh_equipment_comparison()


func _refresh_equipment_panel() -> void:
	if not is_instance_valid(_equipment_slot_selector) or not is_instance_valid(_equipment_inventory_selector):
		return
	if CampaignState.player_hero.is_empty() or _equipment_slot_selector.item_count <= 0:
		return
	var slot_index := maxi(0, _equipment_slot_selector.selected)
	_equipment_selected_slot = str(_equipment_slot_selector.get_item_metadata(slot_index))
	var equipment_value: Variant = CampaignState.player_hero.get("equipment", {})
	var equipment: Dictionary = equipment_value if equipment_value is Dictionary else {}
	var equipped_item_id := str(equipment.get(_equipment_selected_slot, ""))
	var inventory := CampaignState.get_hero_inventory_item_ids(CampaignState.active_hero_id)
	_equipment_summary_label.text = "Командир: %s\nОружие: %s\nБроня: %s\nРеликвия: %s\nПредметов в запасе: %d/%d" % [
		str(CampaignState.player_hero.get("name", "Командир")),
		str(ItemCatalogScript.get_item(str(equipment.get("weapon", ""))).get("name", "—")),
		str(ItemCatalogScript.get_item(str(equipment.get("armor", ""))).get("name", "—")),
		str(ItemCatalogScript.get_item(str(equipment.get("relic", ""))).get("name", "—")),
		inventory.size(),
		ItemCatalogScript.MAX_HERO_INVENTORY,
	]
	_equipment_inventory_selector.clear()
	for item_id in inventory:
		var item := ItemCatalogScript.get_item(item_id)
		if str(item.get("slot", "")) != _equipment_selected_slot:
			continue
		var item_index := _equipment_inventory_selector.item_count
		_equipment_inventory_selector.add_item("%s · %s" % [str(item.get("name", item_id)), str(item.get("rarity", "Обычный"))])
		_equipment_inventory_selector.set_item_metadata(item_index, item_id)
	if _equipment_inventory_selector.item_count == 0:
		_equipment_inventory_selector.add_item("Нет предметов для этого слота")
		_equipment_inventory_selector.set_item_metadata(0, "")
	_equipment_inventory_selector.select(0)
	_equipment_equip_button.disabled = _equipment_inventory_selector.item_count <= 0 or str(_equipment_inventory_selector.get_item_metadata(0)).is_empty()
	_equipment_unequip_button.disabled = equipped_item_id.is_empty() or inventory.size() >= ItemCatalogScript.MAX_HERO_INVENTORY
	_refresh_equipment_comparison()


func _refresh_equipment_comparison() -> void:
	if not is_instance_valid(_equipment_inventory_selector) or not is_instance_valid(_equipment_comparison_label):
		return
	if CampaignState.player_hero.is_empty() or _equipment_inventory_selector.item_count <= 0:
		_equipment_comparison_label.text = "Предметы пока не найдены."
		return
	var selected_index := _equipment_inventory_selector.selected
	var item_id := str(_equipment_inventory_selector.get_item_metadata(selected_index)) if selected_index >= 0 else ""
	if item_id.is_empty():
		_equipment_comparison_label.text = "Для выбранного слота предметов нет."
		_equipment_equip_button.disabled = true
		return
	var item := ItemCatalogScript.get_item(item_id)
	var current_stats := CampaignState.get_hero_combat_stats(CampaignState.player_hero)
	var next_stats := CampaignState.get_hero_stats_with_item(CampaignState.player_hero, _equipment_selected_slot, item_id)
	if next_stats.is_empty():
		_equipment_comparison_label.text = str(item.get("description", ""))
		return
	var damage_delta := float(next_stats.get("attack_damage", 0.0)) - float(current_stats.get("attack_damage", 0.0))
	var armor_delta := float(next_stats.get("armor", 0.0)) - float(current_stats.get("armor", 0.0))
	var health_delta := float(next_stats.get("max_health", 0.0)) - float(current_stats.get("max_health", 0.0))
	var speed_delta := float(next_stats.get("move_speed", 0.0)) - float(current_stats.get("move_speed", 0.0))
	_equipment_comparison_label.text = "%s\nУрон: %+.1f · Броня: %+.1f\nМакс. здоровье: %+.0f · Скорость: %+.2f\nТекущий слот: %s" % [
		str(item.get("description", "")),
		damage_delta,
		armor_delta,
		health_delta,
		speed_delta,
		"Занят" if not str(CampaignState.player_hero.get("equipment", {}).get(_equipment_selected_slot, "")).is_empty() else "Свободен",
	]
	_equipment_equip_button.disabled = CampaignState.battle_in_progress


func _equip_selected_item() -> void:
	if not is_instance_valid(_equipment_inventory_selector) or _equipment_inventory_selector.selected < 0:
		return
	var item_id := str(_equipment_inventory_selector.get_item_metadata(_equipment_inventory_selector.selected))
	if item_id.is_empty():
		return
	if CampaignState.equip_item_to_hero(CampaignState.active_hero_id, item_id):
		var item := ItemCatalogScript.get_item(item_id)
		_message_text = "%s экипирован." % str(item.get("name", item_id))
		Haptics.confirm(18)
	else:
		_message_text = "Не удалось экипировать предмет."
		Haptics.warn()
	_refresh_city_panel()
	_refresh_ui()


func _unequip_selected_slot() -> void:
	if CampaignState.unequip_hero_slot(CampaignState.active_hero_id, _equipment_selected_slot):
		_message_text = "%s снято в инвентарь." % ItemCatalogScript.get_slot_name(_equipment_selected_slot)
		Haptics.confirm(18)
	else:
		_message_text = "Слот пуст или в инвентаре нет места."
		Haptics.warn()
	_refresh_city_panel()
	_refresh_ui()

func _activate_selected_hero() -> void:
	if not is_instance_valid(_hero_selector) or _hero_selector.item_count <= 0 or _hero_selector.selected < 0:
		return
	var selected_id := str(_hero_selector.get_item_metadata(_hero_selector.selected))
	if CampaignState.activate_hero(selected_id):
		_message_text = "Командир армии изменён. Новый командир вступит в бой при следующем сражении."
		Haptics.confirm(25)
	else:
		_message_text = "Не удалось назначить выбранного героя командиром."
	_refresh_city_panel()
	_refresh_ui()


func _queue_settler() -> void:
	if CampaignState.queue_settler():
		_message_text = "Поселенец добавлен в очередь города."
	else:
		var settler_cost: Dictionary = CampaignState.get_settler_cost_preview()
		_message_text = "Нужны %d золота, %d производства, %d жителей и отсутствие другого поселенца." % [int(settler_cost.get("gold", 0)), int(settler_cost.get("production", 0)), SettlementCatalogScript.SETTLER_MIN_POPULATION]
	_refresh_city_panel()
	_refresh_ui()

func _found_city() -> void:
	if not CampaignState.settler_active:
		_message_text = "Сначала подготовь поселенца в городе."
		_refresh_ui()
		return
	var menu := PopupMenu.new()
	menu.name = "SettlementFoundationMenu"
	var city_cost: Dictionary = SettlementCatalogScript.get_foundation_cost(SettlementCatalogScript.TYPE_CITY)
	var outpost_cost: Dictionary = SettlementCatalogScript.get_foundation_cost(SettlementCatalogScript.TYPE_OUTPOST)
	menu.add_item("ГОРОД · %d зол. · %d пр." % [int(city_cost.get("gold", 0)), int(city_cost.get("production", 0))], 0)
	menu.add_item("ЗАСТАВА · %d зол. · %d пр." % [int(outpost_cost.get("gold", 0)), int(outpost_cost.get("production", 0))], 1)
	menu.id_pressed.connect(_on_foundation_choice)
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup_centered(Vector2i(440, 150))


func _on_foundation_choice(choice_id: int) -> void:
	if CampaignState.is_campaign_finished():
		return
	var founded := false
	if choice_id == 0:
		founded = CampaignState.found_city(CampaignState.settler_cell)
		if founded:
			_message_text = "Основан новый город: " + CampaignState.city_name
	else:
		founded = CampaignState.found_outpost(CampaignState.settler_cell)
		if founded:
			_message_text = "Основана новая застава. Она расширяет границы и приносит золото."
	if founded:
		_settler_selected = false
		Haptics.confirm(30)
		_close_city()
	else:
		_message_text = "Здесь нельзя основать выбранное поселение или не хватает ресурсов."
	_refresh_city_panel()
	_refresh_ui()
	queue_redraw()


func _refresh_city_selector() -> void:
	if not is_instance_valid(_city_list_container):
		return
	for child in _city_list_container.get_children():
		_city_list_container.remove_child(child)
		child.queue_free()
	if is_instance_valid(_city_list_title_label):
		_city_list_title_label.text = "ОСНОВАННЫЕ ГОРОДА · %d" % CampaignState.cities.size()
	for city_index in range(CampaignState.cities.size()):
		var city_record: Dictionary = CampaignState.cities[city_index]
		var city_name := str(city_record.get("name", "Поселение"))
		var population := int(city_record.get("population", 2))
		var gold := int(city_record.get("gold", 0))
		if city_index == CampaignState.active_city_id:
			population = CampaignState.city_population
			gold = CampaignState.city_gold
		var city_cell := WorldGeneratorScript.array_to_cell(city_record.get("cell", []))
		var city_button := Button.new()
		city_button.toggle_mode = true
		city_button.button_pressed = city_index == CampaignState.active_city_id
		city_button.disabled = city_index == CampaignState.active_city_id
		city_button.text = "%s%s\nНаселение: %d · %d зол." % ["✓ " if city_index == CampaignState.active_city_id else "", city_name, population, gold]
		city_button.tooltip_text = "Активный город" if city_index == CampaignState.active_city_id else "Переключиться · гекс %d:%d" % [city_cell.x, city_cell.y]
		city_button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(58.0))
		city_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		city_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		city_button.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
		city_button.pressed.connect(_select_city_from_list.bind(city_index))
		_city_list_container.add_child(city_button)


func _select_city_from_list(city_index: int) -> void:
	if CampaignState.is_campaign_finished():
		return
	if not CampaignState.select_city_by_id(city_index):
		return
	_message_text = "Активный город: %s." % CampaignState.city_name
	_refresh_city_panel()
	_refresh_ui()
	queue_redraw()


func _refresh_trade_route_controls() -> void:
	if not is_instance_valid(_trade_route_target_selector):
		return
	_trade_route_target_selector.clear()
	var first_available_item := -1
	for city_index in range(CampaignState.cities.size()):
		if city_index == CampaignState.active_city_id:
			continue
		var city_record: Dictionary = CampaignState.cities[city_index]
		var quote := CampaignState.get_trade_route_quote(CampaignState.active_city_id, city_index)
		var option_text := str(city_record.get("name", "Город"))
		if bool(quote.get("valid", false)):
			option_text += " · %d гексов · %d зол. · %d пр." % [int(quote.get("distance", 0)), int(quote.get("gold_cost", 0)), int(quote.get("production_cost", 0))]
		else:
			option_text += " · " + str(quote.get("reason", "Недоступно"))
		_trade_route_target_selector.add_item(option_text, city_index)
		_trade_route_target_selector.set_item_disabled(_trade_route_target_selector.item_count - 1, not bool(quote.get("valid", false)))
		if first_available_item < 0 and bool(quote.get("valid", false)):
			first_available_item = _trade_route_target_selector.item_count - 1
	if CampaignState.cities.size() <= 1:
		_trade_route_target_selector.add_item("Нужно основать второй город", -1)
		_trade_route_target_selector.set_item_disabled(0, true)
		_trade_route_target_selector.select(0)
		_trade_route_build_button.disabled = true
		_trade_route_build_button.text = "НЕТ ГОРОДА ДЛЯ СВЯЗИ"
		_trade_route_hint_label.text = "Построй поселение, исследуй путь и соедини города дорогой."
		return
	if first_available_item >= 0:
		_trade_route_target_selector.select(first_available_item)
		_on_trade_route_target_changed(first_available_item)
	else:
		_trade_route_target_selector.select(0)
		_trade_route_build_button.disabled = true
		_trade_route_build_button.text = "НЕТ ДОСТУПНОГО МАРШРУТА"
		_trade_route_hint_label.text = "Маршрут недоступен: проверь расстояние, территорию, разведку и казну."


func _on_trade_route_target_changed(_index: int) -> void:
	if CampaignState.is_campaign_finished() or not is_instance_valid(_trade_route_target_selector):
		return
	var target_city_id := _trade_route_target_selector.get_selected_id()
	var quote := CampaignState.get_trade_route_quote(CampaignState.active_city_id, target_city_id)
	_trade_route_build_button.disabled = not bool(quote.get("valid", false))
	if bool(quote.get("valid", false)):
		_trade_route_build_button.text = "ПОСТРОИТЬ ДОРОГУ · %d зол. · %d пр." % [int(quote.get("gold_cost", 0)), int(quote.get("production_cost", 0))]
		_trade_route_hint_label.text = "%d гексов. После завершения оба города получают +%d золота за ход. Чужая или спорная территория и вода блокируют прокладку." % [int(quote.get("distance", 0)), CampaignState.TRADE_ROUTE_GOLD_PER_CITY]
	else:
		_trade_route_build_button.text = "ПОСТРОИТЬ ДОРОГУ"
		_trade_route_hint_label.text = str(quote.get("reason", "Маршрут недоступен."))


func _build_trade_route() -> void:
	if CampaignState.is_campaign_finished():
		return
	if not is_instance_valid(_trade_route_target_selector):
		return
	var target_city_id := _trade_route_target_selector.get_selected_id()
	if CampaignState.create_trade_route(target_city_id):
		_message_text = "Дорога построена. Торговый маршрут приносит обоим городам +%d золота за ход." % CampaignState.TRADE_ROUTE_GOLD_PER_CITY
		notify_live_world_state_changed()
		Haptics.confirm(35)
		var audio_manager := get_node_or_null("/root/AudioManager")
		if is_instance_valid(audio_manager):
			audio_manager.call("play", "economy_coin")
			audio_manager.call("play", "trade_coins", 0.75)
	else:
		var quote := CampaignState.get_trade_route_quote(CampaignState.active_city_id, target_city_id)
		_message_text = str(quote.get("reason", "Не удалось построить дорогу."))
	_refresh_city_panel()
	_refresh_ui()
	queue_redraw()


func _refresh_city_garrison_controls() -> void:
	if not is_instance_valid(_city_garrison_container) or not is_instance_valid(_city_garrison_summary_label):
		return
	for child in _city_garrison_container.get_children():
		child.queue_free()
	var garrison := CampaignState.city_garrison
	var garrison_upkeep := 0.0
	for garrison_unit in garrison:
		var garrison_role := str(garrison_unit.get("role", UnitCatalogScript.ROLE_MELEE))
		var garrison_data := UnitCatalogScript.get_data(garrison_role)
		garrison_upkeep += float(garrison_data.get("upkeep", 0.0)) * FactionCatalogScript.get_upkeep_multiplier(garrison_role, CampaignState.player_faction)
	var can_manage := CampaignState.can_manage_active_city_garrison()
	var near_text := "Армия рядом: можно переводить отряды." if can_manage else "Подведи выбранную армию к городу (на соседний гекс), чтобы менять гарнизон."
	_city_garrison_summary_label.text = "Гарнизон: %d/%d · содержание: %d зол./ход\nПолевая армия: %d/%d\n%s" % [
		garrison.size(), ConquestCatalogScript.GARRISON_CAPACITY,
		ceili(garrison_upkeep),
		CampaignState.player_units.size(), CampaignState.ARMY_CAPACITY,
		near_text,
	]
	for unit_index in range(CampaignState.player_units.size()):
		var unit: Dictionary = CampaignState.player_units[unit_index]
		var role_id := str(unit.get("role", UnitCatalogScript.ROLE_MELEE))
		var unit_data := UnitCatalogScript.get_data(role_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
		_city_garrison_container.add_child(row)
		var label := Label.new()
		label.text = "%s · %.0f HP" % [str(unit_data.get("name", role_id)), float(unit.get("health", 0.0))]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		row.add_child(label)
		var move_button := _add_button(row, "В ГАРНИЗОН", Callable(self, "_transfer_to_garrison").bind(unit_index))
		move_button.custom_minimum_size = Vector2(UiMetrics.dp(124.0), UiThemeScript.touch_target(48.0))
		move_button.disabled = not can_manage or CampaignState.player_units.size() <= 1 or garrison.size() >= ConquestCatalogScript.GARRISON_CAPACITY
	for unit_index in range(garrison.size()):
		var unit: Dictionary = garrison[unit_index]
		var role_id := str(unit.get("role", UnitCatalogScript.ROLE_MELEE))
		var unit_data := UnitCatalogScript.get_data(role_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(UiMetrics.dp(6.0)))
		_city_garrison_container.add_child(row)
		var label := Label.new()
		label.text = "Гарнизон · %s · %.0f HP" % [str(unit_data.get("name", role_id)), float(unit.get("health", 0.0))]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		row.add_child(label)
		var move_button := _add_button(row, "В АРМИЮ", Callable(self, "_transfer_from_garrison").bind(unit_index))
		move_button.custom_minimum_size = Vector2(UiMetrics.dp(124.0), UiThemeScript.touch_target(48.0))
		move_button.disabled = not can_manage or CampaignState.player_units.size() >= CampaignState.ARMY_CAPACITY
	if CampaignState.player_units.is_empty() and garrison.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Оба состава пусты."
		empty_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
		_city_garrison_container.add_child(empty_label)


func _transfer_to_garrison(unit_index: int) -> void:
	if CampaignState.transfer_unit_to_active_city_garrison(unit_index):
		_message_text = "Отряд переведён в гарнизон города."
		Haptics.confirm(12)
	else:
		_message_text = "Перевод невозможен: проверь расстояние, вместимость и состав армии."
	_refresh_city_panel()
	_refresh_ui()


func _transfer_from_garrison(unit_index: int) -> void:
	if CampaignState.transfer_unit_from_active_city_garrison(unit_index):
		_message_text = "Отряд вернулся в полевую армию."
		Haptics.confirm(12)
	else:
		_message_text = "Перевод невозможен: проверь расстояние и свободное место в армии."
	_refresh_city_panel()
	_refresh_ui()


func _get_city_food_growth_hint(food: int, population: int, food_income: int) -> String:
	if population >= 20 or food >= 12:
		return ""
	if food_income > 0:
		return "Еды недостаточно для роста населения: %d/12. Прирост: +%d/ход." % [food, food_income]
	return "Еды недостаточно для роста населения: %d/12. Прироста еды сейчас нет." % food


func _refresh_city_panel() -> void:
	if not is_instance_valid(_city_overview_label):
		return
	_refresh_city_selector()
	_refresh_trade_route_controls()
	_refresh_city_garrison_controls()
	var income: Dictionary = CampaignState.get_city_income()
	if is_instance_valid(_trade_routes_label):
		_trade_routes_label.text = CampaignState.get_city_trade_route_summary(CampaignState.active_city_id)
	var tower_count := TerritoryCatalogScript.get_watchtower_count(CampaignState.city_province_improvements)
	var influence_radius := TerritoryCatalogScript.get_city_influence_radius(CampaignState.city_population, CampaignState.active_city_id, CampaignState.city_specialization)
	if is_instance_valid(_city_title_label):
		_city_title_label.text = "ГОРОД — " + CampaignState.city_name
	_city_overview_label.text = "%s · %s\nКоролевство: %s · %s\nУровень %d · население: %d · армия: %d/%d\nВлияние: радиус %d гексов · башен: %d\nСостав: %s\nОпыт: %s" % [
		CampaignState.city_name,
		CampaignState.get_city_level_name(),
		str(CampaignState.player_faction.get("kingdom_name", "Наследная держава")),
		CampaignState.get_player_faction_summary(),
		CampaignState.get_city_level(),
		CampaignState.city_population,
		CampaignState.player_units.size(),
		CampaignState.ARMY_CAPACITY,
		influence_radius,
		tower_count,
		_get_army_composition_text(),
		CampaignState.get_army_veterancy_summary(),
	]
	if _city_resource_labels.has("gold"):
		_city_resource_labels["gold"].text = str(CampaignState.city_gold)
		_city_resource_labels["food"].text = str(CampaignState.city_food)
		_city_resource_labels["production"].text = str(CampaignState.city_production_bank)
	var economy := CampaignState.get_economy_snapshot()
	var net_gold := int(economy.get("net_gold_per_turn", 0))
	var net_text := "+%d" % net_gold if net_gold >= 0 else "−%d" % absi(net_gold)
	var food_income := int(income.get("food", 0))
	_city_income_label.text = "Доход города за ход: +%d еды · +%d золота · +%d производства\nДержава: баланс %s зол./ход · армия −%d · поселения −%d · всего %d" % [
		food_income, int(income["gold"]), int(income["production"]), net_text,
		int(economy.get("army_upkeep", 0)), int(economy.get("settlement_upkeep", 0)),
		int(economy.get("settlement_count", 0)),
	]
	_city_food_hint_label.text = _get_city_food_growth_hint(CampaignState.city_food, CampaignState.city_population, food_income)
	_city_food_hint_label.visible = not _city_food_hint_label.text.is_empty()
	if is_instance_valid(_city_development_label):
		var spec_name := "Не выбрана"
		if CityDevelopmentCatalogScript.SPECIALIZATIONS.has(CampaignState.city_specialization):
			spec_name = str(CityDevelopmentCatalogScript.SPECIALIZATIONS[CampaignState.city_specialization].get("name", "Не выбрана"))
		var active_city_record: Dictionary = CampaignState.cities[CampaignState.active_city_id] if CampaignState.active_city_id >= 0 and CampaignState.active_city_id < CampaignState.cities.size() and CampaignState.cities[CampaignState.active_city_id] is Dictionary else {}
		var wall_level := CitySiegeCatalogScript.get_wall_level(active_city_record)
		var siege_value: Variant = active_city_record.get("siege_state", {})
		var siege_summary := "Город не осаждён."
		if siege_value is Dictionary and not siege_value.is_empty():
			siege_summary = "ОСАДА: %d%% · ходов: %d. Доход и рост снижены." % [roundi(float(siege_value.get("progress", 0.0))), int(siege_value.get("ticks", 0))]
		_city_development_label.text = "Специализация: %s\nСтены: %d/3 · %s\n%s\nПровинциальных участков: %d/%d · улучшения зданий доступны с уровня города 2/3." % [spec_name, wall_level, CitySiegeCatalogScript.get_wall_description(wall_level), siege_summary, CampaignState.city_province_improvements.size(), CampaignState.get_city_province_slots()]
	for specialization_id in _city_specialization_buttons:
		var button: Button = _city_specialization_buttons[specialization_id]
		var spec_data: Dictionary = CityDevelopmentCatalogScript.SPECIALIZATIONS[specialization_id]
		if CampaignState.city_specialization == specialization_id:
			button.text = "%s\nВЫБРАНО" % str(spec_data.get("name", specialization_id))
			button.disabled = true
		else:
			button.text = "%s\n%s" % [str(spec_data.get("name", specialization_id)), str(spec_data.get("description", ""))]
			button.disabled = not CampaignState.can_choose_city_specialization(specialization_id)
	for improvement_id in _city_province_buttons:
		var button: Button = _city_province_buttons[improvement_id]
		var data: Dictionary = CityDevelopmentCatalogScript.get_improvement_data(str(improvement_id))
		var cell := CampaignState.get_next_province_cell(str(improvement_id))
		button.text = "%s\n%d зол. · %d пр.\n%s" % [str(data.get("name", "Улучшение")), int(data.get("gold_cost", 0)), int(data.get("production_cost", 0)), str(data.get("description", ""))]
		button.disabled = not CampaignState.can_queue_province_improvement(str(improvement_id))
		if cell != Vector2i(9999, 9999):
			button.tooltip_text = "Будет построено на гексе %d:%d" % [cell.x, cell.y]
		else:
			button.tooltip_text = "Нет подходящего свободного гекса"
	for building_id in _city_building_upgrade_buttons:
		var button: Button = _city_building_upgrade_buttons[building_id]
		var building_data: Dictionary = CampaignState.get_city_building_data(str(building_id))
		var current_level := CampaignState.get_city_building_level(str(building_id))
		var upgrade_data := CampaignState.get_next_city_building_upgrade_data(str(building_id))
		if current_level <= 0:
			button.text = "%s\nНЕ ПОСТРОЕНО" % str(building_data.get("name", building_id)).to_upper()
			button.disabled = true
		elif upgrade_data.is_empty():
			button.text = "%s\nМАКС. УРОВЕНЬ %d" % [str(building_data.get("name", building_id)).to_upper(), current_level]
			button.disabled = true
		else:
			var target_level := current_level + 1
			button.text = "%s · %d→%d\n%d зол. · %d пр.\n%s" % [str(building_data.get("name", building_id)).to_upper(), current_level, target_level, int(upgrade_data.get("gold_cost", 0)), int(upgrade_data.get("production_cost", 0)), str(upgrade_data.get("description", ""))]
			button.disabled = not CampaignState.can_queue_city_building_upgrade(str(building_id))
	if is_instance_valid(_city_upkeep_label):
		_city_upkeep_label.text = CampaignState.get_army_upkeep_summary()
	_city_queue_label.text = CampaignState.get_city_queue_summary()
	var hero: Dictionary = CampaignState.player_hero
	var hero_skills_value: Variant = hero.get("skills", {})
	var hero_skills: Dictionary = hero_skills_value if hero_skills_value is Dictionary else {}
	var hero_health := float(hero.get("health", CampaignState.get_hero_max_health(hero)))
	var hero_max_health := CampaignState.get_hero_max_health(hero)
	var selected_army_record := CampaignState.get_player_army_at(CampaignState.player_cell)
	var selected_army_name := str(selected_army_record.get("name", "Выбранная армия"))
	_hero_overview_label.text = "Армия: %s\n%s · Командир\nУровень %d · Опыт %d/%d · Очки навыков: %d\nЗдоровье: %.0f/%.0f · Раны: %d" % [
		selected_army_name,
		str(hero.get("name", "Правитель")),
		int(hero.get("level", 1)),
		int(hero.get("experience", 0)),
		CampaignState.get_hero_xp_to_next_level(),
		int(hero.get("skill_points", 0)),
		hero_health,
		hero_max_health,
		int(hero.get("wounded_turns", 0)),
	]
	var skill_names := {"leadership": "ЛИДЕРСТВО", "tactics": "ТАКТИКА", "might": "СИЛА"}
	for skill_id in _hero_skill_buttons:
		var skill_rank := clampi(int(hero_skills.get(skill_id, 0)), 0, 5)
		var skill_button: Button = _hero_skill_buttons[skill_id]
		skill_button.text = "%s\nРАНГ %d/5" % [str(skill_names.get(skill_id, skill_id)).to_upper(), skill_rank]
		skill_button.disabled = int(hero.get("skill_points", 0)) <= 0 or skill_rank >= 5

	if is_instance_valid(_hero_ability_summary_container) and is_instance_valid(_hero_ability_summary_label):
		_hero_ability_summary_container.visible = HeroAbilityCatalogScript.is_feature_enabled()
		if _hero_ability_summary_container.visible:
			var current_hero: Dictionary = CampaignState.player_hero if CampaignState.player_hero is Dictionary else {}
			if current_hero.is_empty():
				_hero_ability_summary_label.text = "У этой армии нет назначенного героя. Способности недоступны."
			else:
				var ability_lines: Array[String] = []
				for ability_id in HeroAbilityCatalogScript.get_ability_ids():
					var ability_data := HeroAbilityCatalogScript.get_data(ability_id)
					var is_unlocked := HeroAbilityCatalogScript.is_unlocked(hero_skills, ability_id)
					var ability_state := "ОТКРЫТА" if is_unlocked else "ЗАКРЫТА · нужно %s" % HeroAbilityCatalogScript.get_requirement_text(ability_id)
					ability_lines.append("%s %s — %s · %d ресурса · откат %d с\n%s" % [str(ability_data.get("icon", "•")), str(ability_data.get("name", "Способность")), ability_state, int(ability_data.get("cost", 0)), int(ability_data.get("cooldown", 0)), str(ability_data.get("description", ""))])
				_hero_ability_summary_label.text = "\n".join(ability_lines)

	if is_instance_valid(_hero_roster_label):
		var roster_lines: Array[String] = []
		for roster_hero in CampaignState.hero_roster:
			var roster_id := str(roster_hero.get("id", ""))
			var assigned_mark := "▶ " if roster_id == CampaignState.active_hero_id else "• "
			roster_lines.append("%s%s · ур. %d" % [assigned_mark, str(roster_hero.get("name", "Командир")), int(roster_hero.get("level", 1))])
		_hero_roster_label.text = "Героев: %d/%d\n%s\nСейчас командует: %s" % [
			CampaignState.hero_roster.size(),
			LordCatalogScript.MAX_HERO_ROSTER_SIZE,
			"\n".join(roster_lines),
			str(hero.get("name", "Правитель")),
		]
	if is_instance_valid(_hero_selector):
		_hero_selector.clear()
		var active_hero_index := -1
		for roster_index in range(CampaignState.hero_roster.size()):
			var selection_hero: Dictionary = CampaignState.hero_roster[roster_index]
			var selection_hero_id := str(selection_hero.get("id", ""))
			_hero_selector.add_item("%s · ур. %d" % [str(selection_hero.get("name", "Командир")), int(selection_hero.get("level", 1))])
			_hero_selector.set_item_metadata(roster_index, selection_hero_id)
			var assigned_army_id := CampaignState.get_hero_assigned_army_id(selection_hero_id)
			if not assigned_army_id.is_empty() and assigned_army_id != CampaignState.selected_player_army_id:
				_hero_selector.set_item_disabled(roster_index, true)
			if selection_hero_id == CampaignState.active_hero_id:
				active_hero_index = roster_index
		if _hero_selector.item_count > 0:
			_hero_selector.select(maxi(0, active_hero_index))
		if is_instance_valid(_hero_switch_button):
			_hero_switch_button.disabled = _hero_selector.item_count <= 1 or active_hero_index < 0
	if is_instance_valid(_equipment_slot_selector):
		_refresh_equipment_panel()
	for candidate in LordCatalogScript.get_candidates():
		var candidate_id := str(candidate.get("id", ""))
		if not _lord_recruit_buttons.has(candidate_id):
			continue
		var lord_button: Button = _lord_recruit_buttons[candidate_id]
		var already_recruited := CampaignState.is_lord_recruited(candidate_id)
		if already_recruited:
			lord_button.text = "%s\nНАНЯТ" % str(candidate.get("name", "Лорд"))
			lord_button.disabled = true
		else:
			lord_button.text = "%s\n%s\n%d зол.\n%s" % [
				str(candidate.get("name", "Лорд")),
				str(candidate.get("title", "Командир")),
				int(candidate.get("cost", 0)),
				str(candidate.get("description", "")),
			]
			lord_button.disabled = not CampaignState.can_recruit_lord(candidate_id)

	if is_instance_valid(_settler_button):
		var settler_cost: Dictionary = CampaignState.get_settler_cost_preview()
		_settler_button.text = "ПОСТРОИТЬ ПОСЕЛЕНЦА · %d зол. · %d пр." % [int(settler_cost.get("gold", 0)), int(settler_cost.get("production", 0))]
		_settler_button.disabled = not CampaignState.can_queue_settler()
	for building_id in _city_building_buttons:
		var button: Button = _city_building_buttons[building_id]
		var data: Dictionary = CampaignState.get_city_building_data(str(building_id))
		if CampaignState.city_has_building(str(building_id)):
			button.text = "%s\nПОСТРОЕНО" % str(data.get("name", "Здание"))
			button.disabled = true
		elif CampaignState.city_is_building_queued(str(building_id)):
			button.text = "%s\nВ ОЧЕРЕДИ" % str(data.get("name", "Здание"))
			button.disabled = true
		else:
			button.text = "%s\n%d зол. · %d пр.\n%s" % [str(data.get("name", "Здание")), int(data.get("gold_cost", 0)), int(data.get("production_cost", 0)), str(data.get("description", ""))]
			button.disabled = not CampaignState.can_queue_building(str(building_id))

	for role_id in _city_recruit_buttons:
		var role_name := str(role_id)
		var recruit_button: Button = _city_recruit_buttons[role_name]
		var recruit_data: Dictionary = CampaignState.get_recruit_data(role_name)
		var unlock_building := str(recruit_data.get("unlock_building", "barracks"))
		var building_data: Dictionary = CampaignState.get_city_building_data(unlock_building)
		var unlocked := CampaignState.city_has_building(unlock_building)
		recruit_button.disabled = not CampaignState.can_queue_recruit(role_name)
		if not unlocked:
			recruit_button.text = "%s\nНУЖНО: %s" % [str(recruit_data.get("name", "Отряд")).to_upper(), str(building_data.get("name", "Здание")).to_upper()]
		else:
			recruit_button.text = "%s\n%d зол. · %d пр." % [str(recruit_data.get("name", "Отряд")).to_upper(), int(recruit_data.get("gold_cost", 0)), int(recruit_data.get("production_cost", 0))]

	for role_id in _city_upgrade_buttons:
		var role_name := str(role_id)
		var upgrade_button: Button = _city_upgrade_buttons[role_name]
		var role_data: Dictionary = CampaignState.get_recruit_data(role_name)
		var upgrade_data: Dictionary = CampaignState.get_next_army_upgrade_data(role_name)
		var current_rank := CampaignState.get_army_upgrade_rank(role_name)
		if upgrade_data.is_empty():
			upgrade_button.text = "%s\nУЛУЧШЕНИЕ 2/2\nМАКСИМУМ" % str(role_data.get("name", role_name)).to_upper()
			upgrade_button.disabled = true
			continue
		var building_id := str(upgrade_data.get("building_id", "barracks"))
		if not CampaignState.city_has_building(building_id):
			upgrade_button.text = "%s\nРАНГ %d/2\nНУЖНО: %s" % [
				str(role_data.get("name", role_name)).to_upper(),
				current_rank,
				str(upgrade_data.get("building_name", "Казармы")).to_upper(),
			]
		else:
			upgrade_button.text = "%s · %d→%d\n%d ЗОЛ.\n%s" % [
				str(role_data.get("name", role_name)).to_upper(),
				current_rank,
				current_rank + 1,
				int(upgrade_data.get("gold_cost", 0)),
				str(upgrade_data.get("description", "")),
			]
		upgrade_button.disabled = not CampaignState.can_purchase_army_upgrade(role_name)


func _get_army_composition_text() -> String:
	var counts := {"melee": 0, "ranged": 0, "spear": 0, "cavalry": 0}
	for record in CampaignState.player_units:
		var role_id := str(record.get("role", "melee"))
		if counts.has(role_id):
			counts[role_id] = int(counts[role_id]) + 1
	return "мечники %d · лучники %d · копейщики %d · кавалерия %d" % [
		counts["melee"], counts["ranged"], counts["spear"], counts["cavalry"],
	]



func _add_icon_value(parent: Container, icon_texture: Texture2D, font_size: int = 12) -> Label:
	var stat := HBoxContainer.new()
	stat.add_theme_constant_override("separation", int(UiMetrics.dp(4.0)))
	stat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_rect := TextureRect.new()
	icon_rect.texture = icon_texture
	icon_rect.custom_minimum_size = Vector2(UiMetrics.dp(24.0), UiMetrics.dp(24.0))
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat.add_child(icon_rect)
	var value_label := Label.new()
	value_label.text = "0"
	value_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(font_size))
	value_label.add_theme_color_override("font_color", Palette.UI_TEXT_PURE)
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat.add_child(value_label)
	parent.add_child(stat)
	return value_label


func _set_button_icon(button: Button, icon_texture: Texture2D) -> void:
	if not is_instance_valid(button) or icon_texture == null:
		return
	button.icon = icon_texture
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("icon_max_width", int(UiMetrics.dp(28.0)))
	button.expand_icon = false
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _add_button(parent: Container, text_value: String, callback: Callable, allow_after_campaign_end: bool = false) -> Button:
	var button := Button.new()
	button.text = text_value
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.custom_minimum_size = Vector2(0.0, UiThemeScript.touch_target(48.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	button.pressed.connect(func() -> void:
		if CampaignState.is_campaign_finished() and not allow_after_campaign_end:
			return
		callback.call()
	)
	parent.add_child(button)
	return button


func _toggle_map_commands() -> void:
	if not is_instance_valid(_map_more_panel) or not is_instance_valid(_map_more_button):
		return
	_map_more_panel.visible = not _map_more_panel.visible
	_map_more_button.text = "ЗАКРЫТЬ" if _map_more_panel.visible else "ЕЩЁ"


func _open_settings() -> void:
	if CampaignState.is_campaign_finished():
		return
	if is_instance_valid(_map_more_panel) and _map_more_panel.visible:
		_toggle_map_commands()
	if is_instance_valid(_settings_panel):
		_settings_panel.open_panel()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_map_mouse_pan = false
		if is_instance_valid(_gesture_router):
			_gesture_router.reset_gesture_state()
		if not _application_backgrounded:
			_application_backgrounded = true
			if not AppSession.live_world_mode and not CampaignState.battle_in_progress:
				var saved_on_background := CampaignState.save_campaign()
				if saved_on_background:
					EmberDiagnostics.record_info("Приложение свернуто. Кампания сохранена.", "StrategyMap.lifecycle")
				else:
					EmberDiagnostics.record_error_once("campaign-background-save", "Не удалось завершить сохранение кампании при сворачивании. Последняя исправная копия сохранения защищена.", "StrategyMap.lifecycle", true)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_application_backgrounded = false
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not AppSession.live_world_mode:
			_handle_system_back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not AppSession.live_world_mode and not CampaignState.battle_in_progress:
			CampaignState.save_campaign()


func _handle_system_back() -> void:
	if is_instance_valid(_tutorial_overlay) and _tutorial_overlay.visible:
		return
	if is_instance_valid(_start_menu_overlay) and _start_menu_overlay.visible:
		if is_instance_valid(_exit_confirm_dialog) and _exit_confirm_dialog.visible:
			_exit_confirm_dialog.cancel()
		else:
			_open_exit_confirmation()
		return
	if CampaignState.is_campaign_finished():
		if is_instance_valid(_restart_confirm_dialog) and _restart_confirm_dialog.visible:
			_restart_confirm_dialog.cancel()
			return
		if is_instance_valid(_exit_confirm_dialog) and _exit_confirm_dialog.visible:
			_exit_confirm_dialog.cancel()
			return
		if is_instance_valid(_main_menu_overlay) and _main_menu_overlay.visible:
			_return_to_campaign_results()
		return
	if is_instance_valid(_battle_estimate_panel) and _battle_estimate_panel.visible:
		_close_battle_estimate()
		return
	if is_instance_valid(_faction_setup_panel) and _faction_setup_panel.visible:
		return
	if is_instance_valid(_restart_confirm_dialog) and _restart_confirm_dialog.visible:
		_restart_confirm_dialog.cancel()
		return
	if is_instance_valid(_exit_confirm_dialog) and _exit_confirm_dialog.visible:
		_exit_confirm_dialog.cancel()
		return
	if is_instance_valid(_settings_panel) and _settings_panel.visible:
		_settings_panel.close_panel()
		return
	if is_instance_valid(_diplomacy_panel) and _diplomacy_panel.visible:
		_close_diplomacy_panel()
		return
	if is_instance_valid(_leyline_garrison_panel) and _leyline_garrison_panel.visible:
		_close_leyline_garrison()
		return
	if is_instance_valid(_outpost_panel) and _outpost_panel.visible:
		_close_outpost()
		return
	if is_instance_valid(_city_panel) and _city_panel.visible:
		_close_city()
		return
	if is_instance_valid(_kingdoms_panel) and _kingdoms_panel.visible:
		_close_kingdoms_panel()
		return
	if is_instance_valid(_map_more_panel) and _map_more_panel.visible:
		_toggle_map_commands()
		return
	# Until the dedicated map menu arrives in UI-3, Back opens the existing
	# settings sheet rather than exiting the game or discarding campaign state.
	_open_settings()

func _unhandled_input(event: InputEvent) -> void:
	var input_started_usec := Time.get_ticks_usec()
	if AppSession.live_world_mode:
		if CampaignState.is_campaign_finished() or CampaignState.battle_in_progress or OS.has_feature("mobile"):
			_record_performance_sample("Ввод · карта _unhandled_input", input_started_usec)
			return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom_map(1.12, event.position)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_map(0.89, event.position)
		_record_performance_sample("Ввод · карта _unhandled_input", input_started_usec)
		return
	if CampaignState.is_campaign_finished() or CampaignState.battle_in_progress or OS.has_feature("mobile"):
		_record_performance_sample("Ввод · карта _unhandled_input", input_started_usec)
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_map_tap(event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_map(1.12, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_map(0.89, event.position)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_map_mouse_pan = event.pressed
	elif event is InputEventMouseMotion and _map_mouse_pan:
		_pan_map(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT:
				_pan_map(Vector2(48.0, 0.0))
			KEY_RIGHT:
				_pan_map(Vector2(-48.0, 0.0))
			KEY_UP:
				_pan_map(Vector2(0.0, 48.0))
			KEY_DOWN:
				_pan_map(Vector2(0.0, -48.0))
			KEY_PLUS, KEY_KP_ADD:
				_zoom_map(1.12, get_viewport_rect().size * 0.5)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoom_map(0.89, get_viewport_rect().size * 0.5)
	_record_performance_sample("Ввод · карта _unhandled_input", input_started_usec)


func _handle_map_tap(screen_position: Vector2) -> void:
	if CampaignState.is_campaign_finished() or CampaignState.faction_setup_pending or CampaignState.battle_in_progress:
		return
	var cell := _screen_to_cell(screen_position)
	if cell == Vector2i(9999, 9999):
		return
	if not _is_map_cell_explored(cell):
		_message_text = "Эта область скрыта туманом войны. Сначала подведи туда армию или поселенца."
		_refresh_ui()
		return

	var clicked_player_army := CampaignState.get_player_army_at(cell)
	if not clicked_player_army.is_empty():
		var clicked_army_id := str(clicked_player_army.get("id", ""))
		if CampaignState.select_player_army(clicked_army_id):
			_settler_selected = false
			_selected_kingdom_id = -1
			_army_selected = true
			_message_text = "%s выбрана. Коснись соседнего гекса для перемещения." % str(clicked_player_army.get("name", "Армия"))
			Haptics.tap(10)
			_refresh_ui()
			queue_redraw()
			return

	var location_index := CampaignState.get_neutral_location_index_at(cell, true)
	if location_index >= 0:
		var location: Dictionary = CampaignState.neutral_locations[location_index]
		var location_id := str(location.get("id", ""))
		var location_name := WorldLocationCatalogScript.get_display_name(str(location.get("type", "ancient_ruins")))
		if bool(location.get("cleared", false)):
			var owner_id := int(location.get("cleared_by", -1))
			if owner_id >= 0 and owner_id < CampaignState.kingdoms.size():
				_message_text = "%s принадлежит королевству «%s»." % [location_name, str(CampaignState.kingdoms[owner_id].get("name", "Королевство"))]
			elif owner_id == -1:
				_message_text = "%s находится под контролем твоей державы." % location_name
			else:
				_message_text = "%s освобождён от охраны, владелец не установлен." % location_name
			if str(location.get("type", "")) == "leyline_nexus":
				var node_garrison := ConquestCatalogScript.normalize_leyline_garrison(location.get("garrison", []))
				var node_defense := ConquestCatalogScript.get_leyline_garrison_defense_strength(node_garrison)
				_message_text += " Гарнизон %d/%d · оборона %.1f." % [node_garrison.size(), ConquestCatalogScript.LEYLINE_GARRISON_CAPACITY, node_defense]
				if owner_id == -1:
					var node_distance := _hex_distance(CampaignState.player_cell, cell)
					if node_distance <= 1:
						_open_leyline_garrison(location_id)
					else:
						_message_text += " Подойди на соседний гекс, чтобы управлять гарнизоном."
				elif owner_id >= 0 and owner_id < CampaignState.kingdoms.size():
					var assault_block_reason := CampaignState.get_leyline_nexus_assault_block_reason(location_id)
					if assault_block_reason.is_empty():
						if CampaignState.begin_leyline_nexus_battle(location_id):
							get_tree().change_scene_to_file("res://scenes/combat_test.tscn")
							return
						_message_text += " Не удалось начать бой за узел. Проверь состояние армии и дипломатии."
					else:
						_message_text += " " + assault_block_reason
		else:
			var distance := _hex_distance(CampaignState.player_cell, cell)
			if distance <= 1:
				if CampaignState.begin_location_battle(location_id):
					get_tree().change_scene_to_file("res://scenes/combat_test.tscn")
					return
				_message_text = "%s: охрана не может быть атакована сейчас." % location_name
			else:
				_message_text = "%s: локация в %d гексах. Подойди ближе, чтобы атаковать охрану." % [location_name, distance]
		if str(location.get("type", "")) == "leyline_nexus":
			_message_text += " Узел приносит владельцу +4 арканной силы каждый ход. Контролируй его, чтобы приблизить магическое восхождение."
		_refresh_ui()
		return

	if CampaignState.settler_active and cell == CampaignState.settler_cell:
		_settler_selected = true
		_army_selected = false
		Haptics.tap(10)
		_message_text = "Поселенец выбран. Перемести его на свободный гекс и выбери: город или застава."
		_refresh_ui()
		queue_redraw()
		return

	if _settler_selected and CampaignState.settler_active:
		if _hex_distance(CampaignState.settler_cell, cell) == 1 and _is_traversable(cell) and CampaignState.get_city_index_at(cell) < 0 and CampaignState.get_outpost_index_at(cell) < 0 and cell != CampaignState.player_cell and (not CampaignState.enemy_present or cell != CampaignState.enemy_cell) and CampaignState.settler_moves_left > 0:
			CampaignState.settler_cell = cell
			CampaignState.settler_moves_left -= 1
			CampaignState.save_campaign()
			Haptics.confirm(15)
			_message_text = "Поселенец перемещён. Нажми ОСНОВАТЬ ПОСЕЛЕНИЕ."
			_refresh_ui()
			queue_redraw()
			return

	var clicked_outpost_index := CampaignState.get_outpost_index_at(cell)
	if clicked_outpost_index >= 0:
		_settler_selected = false
		_army_selected = false
		_selected_kingdom_id = -1
		_open_outpost(clicked_outpost_index)
		return

	if CampaignState.get_city_index_at(cell) >= 0:
		CampaignState.select_city_at(cell)
		_open_city()
		_refresh_city_panel()
		return

	var enemy_city := CampaignState.get_kingdom_city_at(cell)
	if not enemy_city.is_empty():
		var enemy_kingdom_id := int(enemy_city.get("kingdom_id", -1))
		var enemy_city_index := int(enemy_city.get("city_index", -1))
		var enemy_kingdom: Dictionary = CampaignState.kingdoms[enemy_kingdom_id] if enemy_kingdom_id >= 0 and enemy_kingdom_id < CampaignState.kingdoms.size() else {}
		var enemy_city_name := str(enemy_city.get("city", {}).get("name", "Вражеский город"))
		var enemy_distance := _hex_distance(CampaignState.player_cell, cell)
		if enemy_distance > 1:
			_message_text = "%s: город в %d гексах. Подойди ближе, чтобы начать штурм." % [enemy_city_name, enemy_distance]
		elif not CampaignState.get_kingdom_field_army_units(enemy_kingdom_id).is_empty():
			_message_text = "Сначала разбей полевую армию державы «%s». Только после этого можно штурмовать её города." % str(enemy_kingdom.get("name", "Королевство"))
		elif CampaignState.begin_city_battle(enemy_kingdom_id, enemy_city_index):
			if CampaignState.battle_in_progress:
				get_tree().change_scene_to_file("res://scenes/combat_test.tscn")
				return
			var siege_message := "Город «%s» захвачен. Теперь он принадлежит твоей державе." % enemy_city_name
			if enemy_kingdom_id < CampaignState.kingdoms.size():
				var refreshed_kingdom: Dictionary = CampaignState.kingdoms[enemy_kingdom_id]
				var refreshed_cities: Variant = refreshed_kingdom.get("cities", [])
				if refreshed_cities is Array and enemy_city_index >= 0 and enemy_city_index < refreshed_cities.size():
					var siege_value: Variant = refreshed_cities[enemy_city_index].get("siege_state", {})
					if siege_value is Dictionary and not siege_value.is_empty():
						var siege_progress := roundi(float(siege_value.get("progress", 0.0)))
						var siege_ticks := int(siege_value.get("ticks", 0))
						siege_message = "Осада города «%s» началась. Прогресс: %d%% · ходов осады: %d. Продолжай удерживать подступы и завершай ход." % [enemy_city_name, siege_progress, siege_ticks]
			_message_text = siege_message
			_refresh_ui()
			if CampaignState.is_campaign_finished():
				_show_campaign_end_screen()
			queue_redraw()
		else:
			_message_text = "Штурм недоступен: проверь перемирие, договор вассалитета и лимит поселений."
		_refresh_ui()
		return

	if cell == CampaignState.player_cell:
		_settler_selected = false
		_selected_kingdom_id = -1
		_army_selected = true
		Haptics.tap(10)
		_message_text = "Армия выбрана. Коснись соседнего гекса для перемещения."
		_refresh_ui()
		queue_redraw()
		return

	var target_kingdom_id := CampaignState.get_kingdom_index_at_army(cell) if _is_map_cell_visible(cell) else -1
	if target_kingdom_id >= 0:
		_selected_kingdom_id = target_kingdom_id
		var target_kingdom: Dictionary = CampaignState.kingdoms[target_kingdom_id]
		if _hex_distance(CampaignState.player_cell, cell) <= 1:
			_attack_kingdom(target_kingdom_id)
		else:
			_message_text = "%s: армия в %d гексах. Подойди ближе, чтобы атаковать." % [
				str(target_kingdom.get("name", "Враг")),
				_hex_distance(CampaignState.player_cell, cell),
			]
		_refresh_ui()
		return

	if not _army_selected:
		_message_text = "Сначала выбери синюю армию или нажми ВЫБРАТЬ АРМИЮ."
		_refresh_ui()
		return

	if not _is_traversable(cell):
		_message_text = "Вода непроходима. Выбери другой гекс."
		_refresh_ui()
		return

	if _hex_distance(CampaignState.player_cell, cell) != 1:
		_message_text = "За один ход армия перемещается на соседний гекс."
		_refresh_ui()
		return

	if CampaignState.player_moves_left <= 0:
		_message_text = "Движение на этот ход закончено. Нажми СЛЕДУЮЩИЙ ХОД."
		_refresh_ui()
		return

	if not CampaignState.move_selected_player_army(cell):
		_message_text = "Этот гекс занят или недоступен для выбранной армии."
		_refresh_ui()
		return
	_message_text = "Армия переместилась. Теперь можно завершить ход или атаковать врага, если он рядом."
	_refresh_ui()
	queue_redraw()


func _screen_to_cell(screen_position: Vector2) -> Vector2i:
	var axial := _world_to_axial(_screen_to_world(screen_position))
	var cube_x := axial.x
	var cube_z := axial.y
	var cube_y := -cube_x - cube_z
	var rounded_x := roundf(cube_x)
	var rounded_y := roundf(cube_y)
	var rounded_z := roundf(cube_z)
	var x_diff := absf(rounded_x - cube_x)
	var y_diff := absf(rounded_y - cube_y)
	var z_diff := absf(rounded_z - cube_z)
	if x_diff > y_diff and x_diff > z_diff:
		rounded_x = -rounded_y - rounded_z
	elif y_diff > z_diff:
		rounded_y = -rounded_x - rounded_z
	else:
		rounded_z = -rounded_x - rounded_y
	var cell := Vector2i(roundi(rounded_x), roundi(rounded_z))
	if not WorldGeneratorScript.is_inside_world(cell):
		return Vector2i(9999, 9999)
	if screen_position.distance_to(_hex_center(cell)) > HEX_SIZE * _map_zoom:
		return Vector2i(9999, 9999)
	return cell




func _select_player_army() -> void:
	_settler_selected = false
	_selected_kingdom_id = -1
	_army_selected = true
	_message_text = "Выбрана %s. Коснись соседнего гекса для перемещения." % str(CampaignState.player_armies[0].get("name", "армия")) if not CampaignState.player_armies.is_empty() else "У тебя пока нет полевой армии."
	_center_map_on_cell(CampaignState.player_cell)
	_refresh_ui()
	queue_redraw()


func _create_player_army() -> void:
	if CampaignState.create_player_army():
		_settler_selected = false
		_selected_kingdom_id = -1
		_army_selected = true
		_center_map_on_cell(CampaignState.player_cell)
		_message_text = "%s сформирована. Новый командир назначен автоматически." % str(CampaignState.player_armies.back().get("name", "Новая армия"))
		Haptics.confirm(30)
	else:
		_message_text = "Нельзя разделить армию: нужны минимум два отряда, свободный герой и свободный соседний гекс."
	_refresh_ui()
	queue_redraw()


func _attack_enemy() -> void:
	var target_id := _selected_kingdom_id
	if target_id < 0:
		target_id = CampaignState.get_kingdom_index_at_army(CampaignState.enemy_cell)
	if target_id < 0:
		_message_text = "Выбери вражескую армию на карте."
		_refresh_ui()
		return
	_attack_kingdom(target_id)


func _attack_kingdom(kingdom_id: int) -> void:
	if kingdom_id < 0 or kingdom_id >= CampaignState.kingdoms.size():
		return
	var kingdom: Dictionary = CampaignState.kingdoms[kingdom_id]
	var target_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []))
	if _hex_distance(CampaignState.player_cell, target_cell) > 1:
		_message_text = "Чтобы начать бой с %s, подойди к армии вплотную." % str(kingdom.get("name", "королевства"))
		_refresh_ui()
		return
	_open_battle_estimate(kingdom_id)


func _advance_turn() -> void:
	if CampaignState.is_campaign_finished() or CampaignState.battle_in_progress:
		return
	# Audio observes the finished turn only; it does not participate in simulation.
	var audio_snapshot := _capture_campaign_audio_snapshot()
	# A turn can be ended early; any unused movement point is simply forfeited.
	CampaignState.advance_campaign_turn()
	_play_campaign_turn_audio_changes(audio_snapshot)
	CampaignState.save_campaign()
	Haptics.confirm(15)
	if CampaignState.battle_in_progress:
		get_tree().change_scene_to_file("res://scenes/combat_test.tscn")
		return
	if CampaignState.is_campaign_finished():
		_refresh_world_event_panel()
		_refresh_ui()
		_show_campaign_end_screen()
		queue_redraw()
		return
	var nearest_kingdom := -1
	var nearest_distance := 9999
	for index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[index]
		if kingdom.get("army", []).is_empty():
			continue
		var relation_record := CampaignState.get_diplomacy_record(index)
		if str(relation_record.get("treaty", "peace")) != "war":
			continue
		var distance := _hex_distance(CampaignState.player_cell, WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", [])))
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_kingdom = index
	if nearest_kingdom >= 0 and nearest_distance <= 2:
		var nearest: Dictionary = CampaignState.kingdoms[nearest_kingdom]
		_message_text = "%s приблизило армию. Она в %d гексах от тебя." % [str(nearest.get("name", "Вражеское королевство")), nearest_distance]
	else:
		_message_text = "Ход %d. Держав осталось: %d." % [CampaignState.turn_number, _get_alive_kingdom_count()]
	if not CampaignState.last_diplomacy_events.is_empty():
		_message_text += " " + CampaignState.last_diplomacy_events[0]
	if not CampaignState.pending_diplomacy_offers.is_empty():
		_message_text += " Новое дипломатическое послание — открой «Королевства»."
	if not CampaignState.last_kingdom_events.is_empty():
		_message_text += " " + CampaignState.last_kingdom_events[0]
		for kingdom_event in CampaignState.last_kingdom_events:
			var kingdom_event_text := str(kingdom_event).to_lower()
			if kingdom_event_text.contains("захватил город игрока") or kingdom_event_text.contains("захватил незащищённый город") or kingdom_event_text.contains("захватил незащищенный город") or str(kingdom_event).contains("Королевство уничтожено"):
				if not _message_text.contains(str(kingdom_event)):
					_message_text += " " + str(kingdom_event)
		if CampaignState.is_campaign_finished():
			_message_text += " Кампания завершена."
	if not CampaignState.city_last_event.is_empty():
		_message_text += " Город: " + CampaignState.city_last_event
	_refresh_city_panel()
	if is_instance_valid(_outpost_panel) and _outpost_panel.visible:
		_refresh_outpost_panel()
	if is_instance_valid(_kingdoms_panel) and _kingdoms_panel.visible:
		_refresh_kingdoms_panel()
	if is_instance_valid(_diplomacy_panel) and _diplomacy_panel.visible:
		_refresh_diplomacy_panel()
	_refresh_world_event_panel()
	if not CampaignState.pending_world_event.is_empty():
		_message_text = "Событие мира: " + str(CampaignState.pending_world_event.get("title", "Новые вести"))
	_refresh_ui()
	queue_redraw()


func _capture_campaign_audio_snapshot() -> Dictionary:
	var city_levels: Dictionary = {}
	var city_buildings: Dictionary = {}
	for index in range(CampaignState.cities.size()):
		var city_value: Variant = CampaignState.cities[index]
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		var city_id := str(city.get("id", index))
		var population := clampi(int(city.get("population", 1)), 1, 20)
		city_levels[city_id] = CityDevelopmentCatalogScript.get_city_level(population)
		var building_ids: Array[String] = []
		var buildings_value: Variant = city.get("buildings", [])
		if buildings_value is Array:
			for building_value in buildings_value:
				var building_id := str(building_value)
				if not building_id.is_empty() and not building_ids.has(building_id):
					building_ids.append(building_id)
		city_buildings[city_id] = building_ids
	return {
		"city_levels": city_levels,
		"city_buildings": city_buildings,
		"hero_level": int(CampaignState.player_hero.get("level", 1)),
	}


func _play_campaign_turn_audio_changes(previous: Dictionary) -> void:
	var audio_manager := get_node_or_null("/root/AudioManager")
	if not is_instance_valid(audio_manager):
		return
	var old_levels: Dictionary = previous.get("city_levels", {})
	var old_buildings: Dictionary = previous.get("city_buildings", {})
	var city_grew := false
	var building_completed := false
	for index in range(CampaignState.cities.size()):
		var city_value: Variant = CampaignState.cities[index]
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		var city_id := str(city.get("id", index))
		if old_levels.has(city_id):
			var current_level := CityDevelopmentCatalogScript.get_city_level(clampi(int(city.get("population", 1)), 1, 20))
			if current_level > int(old_levels.get(city_id, current_level)):
				city_grew = true
		if old_buildings.has(city_id):
			var old_list_value: Variant = old_buildings.get(city_id, [])
			var old_list: Array = old_list_value if old_list_value is Array else []
			var current_list_value: Variant = city.get("buildings", [])
			if current_list_value is Array:
				for building_value in current_list_value:
					if not old_list.has(building_value):
						building_completed = true
						break
		if city_grew and building_completed:
			break
	if city_grew:
		audio_manager.call("play", "city_growth")
		audio_manager.call("play", "book_flip")
	if building_completed:
		audio_manager.call("play", "new_building", 0.55)
	var old_hero_level := int(previous.get("hero_level", 1))
	var current_hero_level := int(CampaignState.player_hero.get("level", 1))
	if current_hero_level > old_hero_level:
		audio_manager.call("play", "hero_level")
		audio_manager.call("play", "ui_pluck", 0.8)


func _restart_campaign() -> void:
	if is_instance_valid(_restart_confirm_dialog):
		_restart_confirm_dialog.open()
		Haptics.warn()


func _perform_restart_campaign() -> void:
	# Keep the old campaign intact until the player confirms the new setup.
	_close_city()
	_show_start_menu(true)
	Haptics.confirm()


func _show_last_battle_report() -> void:
	var result: Dictionary = CampaignState.last_battle_result
	var victory := bool(result.get("victory", false))
	var losses := int(result.get("player_losses", 0))
	var survivors := int(result.get("player_survivors", CampaignState.player_units.size()))
	var hero_xp_gained := int(result.get("hero_xp_gained", 0))
	var hero_level := int(result.get("hero_level", CampaignState.player_hero.get("level", 1)))
	var target_type := str(result.get("target_type", "kingdom"))
	var audio_manager := get_node_or_null("/root/AudioManager")
	if bool(result.get("city_captured", false)) and is_instance_valid(audio_manager):
		audio_manager.call("play", "city_capture_door", 0.95)
		audio_manager.call("play", "city_capture_impact", 1.0)
		audio_manager.call("play", "weapon_clang", 0.9)
		audio_manager.call("play_city_capture_crowd", 1.0)
		if bool(result.get("captured_city_is_important", false)):
			audio_manager.call("play_music_jingle", "victory_theme")
	if _last_known_player_hero_level < 0:
		_last_known_player_hero_level = hero_level
	elif hero_level > _last_known_player_hero_level and is_instance_valid(audio_manager):
		audio_manager.call("play", "hero_level")
		audio_manager.call("play", "ui_pluck", 0.8)
	_last_known_player_hero_level = hero_level
	if target_type == "player_city_defense":
		if bool(result.get("city_defended", false)):
			_message_text = "Осада отбита. Город удержан. Выживших защитников: %d. Полевая армия не затронута." % survivors
		else:
			_message_text = "Город захвачен вражеской державой. Выживших в гарнизоне: %d. Столица потеряна. Кампания завершена." % survivors
	elif target_type == "city":
		if bool(result.get("city_captured", false)):
			_message_text = "Город захвачен! Теперь он входит в состав твоей державы. Выживших: %d. Потери: %d." % [survivors, losses]
		elif victory:
			_message_text = "Гарнизон города разгромлен. Выживших: %d. Потери: %d." % [survivors, losses]
		else:
			_message_text = "Город удержал оборону. Выживших: %d. Потери: %d." % [survivors, losses]
	elif target_type == "leyline_nexus":
		if victory:
			_message_text = "Лейлайн-узел захвачен! %s теперь под контролем твоей державы. Он приносит +4 арканной силы за ход. Повторная награда за узел не выдаётся. Выживших: %d. Потери: %d." % [str(result.get("kingdom_name", "Узел")), survivors, losses]
		else:
			_message_text = "Лейлайн-узел удержан державой-владельцем. Выжившие защитники сохранены в гарнизоне. Выживших в твоей армии: %d. Потери: %d." % [survivors, losses]
	elif victory:
		if target_type == "location":
			_message_text = "%s очищено! Выживших: %d. Потери: %d. %s" % [str(result.get("kingdom_name", "Место")), survivors, losses, str(result.get("location_reward", "Награда получена."))]
		else:
			_message_text = "Победа! Выживших: %d. Потери: %d. Командир получил %d опыта (ур. %d). Вражеский лагерь захвачен." % [survivors, losses, hero_xp_gained, hero_level]
	else:
		if target_type == "location":
			_message_text = "Охрана удержала %s. Выживших: %d. Потери: %d. Можно перегруппироваться и вернуться." % [str(result.get("kingdom_name", "локацию")), survivors, losses]
		else:
			_message_text = "Поражение. Выживших: %d. Потери: %d. Армия отступила к исходной позиции." % [survivors, losses]
	var equipment_reward_name := str(result.get("equipment_reward_name", ""))
	if not equipment_reward_name.is_empty():
		_message_text += " Добыча: %s. Экипировку можно изменить в панели города." % equipment_reward_name
	if float(result.get("territory_armor_bonus", 0.0)) > 0.0:
		_message_text += " Сторожевая башня дала отрядам +1 брони."
	if bool(result.get("auto_resolved", false)):
		if bool(result.get("mutual_destruction", false)):
			_message_text = "Обе армии уничтожены. Сражение завершилось взаимным уничтожением."
		_message_text += "\nАвтобой рассчитан по стратегической модели; ручная тактика и фланговые манёвры не учитывались."
	CampaignState.last_battle_report_pending = false
	CampaignState.save_campaign()


func _get_alive_kingdom_count() -> int:
	var count := 0
	for kingdom in CampaignState.kingdoms:
		if bool(kingdom.get("alive", true)):
			count += 1
	return count


func _refresh_ui() -> void:
	if not is_instance_valid(_status_label):
		return
	if CampaignState.campaign_lost or (CampaignState.campaign_winner_id != -2 and CampaignState.campaign_winner_id != DiplomacyCatalogScript.PLAYER_ID):
		_status_label.text = "ПОРАЖЕНИЕ · КАМПАНИЯ ЗАВЕРШЕНА"
		_status_label.add_theme_color_override("font_color", Palette.UI_TEXT_PURE)
	elif CampaignState.campaign_winner_id == DiplomacyCatalogScript.PLAYER_ID:
		_status_label.text = "ПОБЕДА: ЗАВОЕВАНИЕ" if CampaignState.campaign_end_reason == "conquest" else "МАГИЧЕСКАЯ ПОБЕДА"
		_status_label.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	else:
		_status_label.add_theme_color_override("font_color", Palette.UI_TEXT_PURE)
		_status_label.text = "ХОД %d · ДЕРЖАВ: %d · %s" % [
			CampaignState.turn_number,
			_get_alive_kingdom_count(),
			CampaignState.get_arcane_victory_summary(),
		]
	if _hud_resource_labels.has("gold"):
		_hud_resource_labels["gold"].text = str(CampaignState.city_gold)
		_hud_resource_labels["food"].text = str(CampaignState.city_food)
		_hud_resource_labels["production"].text = str(CampaignState.city_production_bank)
	_message_label.text = _message_text
	var campaign_locked := CampaignState.is_campaign_finished()
	if is_instance_valid(_attack_button):
		var selected_kingdom_valid := _selected_kingdom_id >= 0 and _selected_kingdom_id < CampaignState.kingdoms.size()
		var selected_army_cell := WorldGeneratorScript.array_to_cell(CampaignState.kingdoms[_selected_kingdom_id].get("army_cell", [])) if selected_kingdom_valid else CampaignState.enemy_cell
		_attack_button.disabled = campaign_locked or not selected_kingdom_valid or _hex_distance(CampaignState.player_cell, selected_army_cell) > 1 or CampaignState.player_units.is_empty()
	if is_instance_valid(_turn_button):
		_turn_button.disabled = campaign_locked
	if is_instance_valid(_map_more_button):
		_map_more_button.disabled = campaign_locked
	if is_instance_valid(_selection_button):
		_selection_button.disabled = campaign_locked or CampaignState.player_armies.is_empty()
	if is_instance_valid(_split_army_button):
		_split_army_button.disabled = campaign_locked or not CampaignState.can_create_player_army()
	if is_instance_valid(_city_button):
		_city_button.disabled = CampaignState.cities.is_empty() or campaign_locked
	if is_instance_valid(_found_city_button):
		var can_found_any_settlement := CampaignState.settler_active and (CampaignState.can_found_city(CampaignState.settler_cell) or CampaignState.can_found_outpost(CampaignState.settler_cell))
		_found_city_button.disabled = campaign_locked or not can_found_any_settlement or not _is_traversable(CampaignState.settler_cell)
	if is_instance_valid(_city_panel) and _city_panel.visible:
		_refresh_city_panel()
	if is_instance_valid(_kingdoms_panel) and _kingdoms_panel.visible:
		_refresh_kingdoms_panel()
	_refresh_world_event_panel()


func _get_visible_enemy_unit_count() -> int:
	var total := 0
	for kingdom in CampaignState.kingdoms:
		var army: Array = kingdom.get("army", [])
		var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []))
		if not army.is_empty() and _is_map_cell_visible(army_cell):
			total += army.size()
	return total


func _is_traversable(cell: Vector2i) -> bool:
	return WorldGeneratorScript.is_inside_world(cell) and CampaignState.get_world_terrain(cell) != "water"


func _hex_distance(a: Vector2i, b: Vector2i) -> int:
	var axial_distance_sum := (
		absi(a.x - b.x)
		+ absi(a.y - b.y)
		+ absi((a.x + a.y) - (b.x + b.y))
	)
	# The axial hex-distance sum is always even, so shifting right by one
	# performs exact integer halving without a division warning.
	return axial_distance_sum >> 1


func _create_defeat_panel(root: Control) -> void:
	_defeat_overlay = ColorRect.new()
	_defeat_overlay.name = "CampaignEndOverlay"
	_defeat_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_defeat_overlay.color = Color(0.012, 0.016, 0.023, 0.92)
	_defeat_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_defeat_overlay.visible = false
	_defeat_overlay.z_index = 60
	root.add_child(_defeat_overlay)

	var panel := PanelContainer.new()
	panel.name = "CampaignEndPanel"
	panel.anchor_left = 0.06
	panel.anchor_top = 0.14
	panel.anchor_right = 0.94
	panel.anchor_bottom = 0.86
	panel.custom_minimum_size = Vector2(UiMetrics.dp(300.0), UiMetrics.dp(360.0))
	_defeat_overlay.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(16.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(14.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(16.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(14.0)))
	panel.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(10.0)))
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(layout)

	_defeat_title_label = Label.new()
	_defeat_title_label.name = "CampaignEndTitle"
	_defeat_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defeat_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(25))
	_defeat_title_label.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	layout.add_child(_defeat_title_label)

	_defeat_body_label = Label.new()
	_defeat_body_label.name = "CampaignEndDescription"
	_defeat_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defeat_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_defeat_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_defeat_body_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	layout.add_child(_defeat_body_label)

	_defeat_stats_label = Label.new()
	_defeat_stats_label.name = "CampaignEndStatistics"
	_defeat_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_defeat_stats_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(13))
	_defeat_stats_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	layout.add_child(_defeat_stats_label)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", int(UiMetrics.dp(8.0)))
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(actions)

	var restart_button := _add_button(actions, "НОВАЯ КАМПАНИЯ", _restart_campaign, true)
	restart_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_button.custom_minimum_size.y = UiMetrics.dp(50.0)
	var menu_button := _add_button(actions, "В МЕНЮ", _show_campaign_menu, true)
	menu_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_button.custom_minimum_size.y = UiMetrics.dp(50.0)


func _create_campaign_menu_panel(root: Control) -> void:
	_main_menu_overlay = ColorRect.new()
	_main_menu_overlay.name = "CampaignReturnMenuOverlay"
	_main_menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_menu_overlay.color = Color(0.012, 0.016, 0.023, 0.96)
	_main_menu_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_main_menu_overlay.visible = false
	_main_menu_overlay.z_index = 70
	root.add_child(_main_menu_overlay)

	var panel := PanelContainer.new()
	panel.name = "CampaignReturnMenuPanel"
	panel.anchor_left = 0.12
	panel.anchor_top = 0.25
	panel.anchor_right = 0.88
	panel.anchor_bottom = 0.75
	panel.custom_minimum_size = Vector2(UiMetrics.dp(280.0), UiMetrics.dp(240.0))
	_main_menu_overlay.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(16.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(16.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(16.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(16.0)))
	panel.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(10.0)))
	margin.add_child(layout)
	var title := Label.new()
	title.text = "PROJECT EMBER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeScript.font_size(24))
	title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	layout.add_child(title)
	var note := Label.new()
	note.text = "Кампания завершена. Можно начать новую игру или закрыть проект."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(note)
	var restart_button := _add_button(layout, "НОВАЯ КАМПАНИЯ", _restart_campaign, true)
	restart_button.custom_minimum_size.y = UiMetrics.dp(50.0)
	var results_button := _add_button(layout, "РЕЗУЛЬТАТЫ КАМПАНИИ", _return_to_campaign_results, true)
	results_button.custom_minimum_size.y = UiMetrics.dp(50.0)
	var exit_button := _add_button(layout, "ВЫЙТИ", _open_exit_confirmation, true)
	exit_button.custom_minimum_size.y = UiMetrics.dp(50.0)



func _create_start_menu_panel(root: Control) -> void:
	_start_menu_overlay = ColorRect.new()
	_start_menu_overlay.name = "NewCampaignStartMenuOverlay"
	_start_menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_menu_overlay.color = Color(0.012, 0.016, 0.023, 0.97)
	_start_menu_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_start_menu_overlay.visible = false
	_start_menu_overlay.z_index = 75
	root.add_child(_start_menu_overlay)

	var panel := PanelContainer.new()
	panel.name = "NewCampaignStartMenuPanel"
	panel.anchor_left = 0.055
	panel.anchor_top = 0.055
	panel.anchor_right = 0.945
	panel.anchor_bottom = 0.945
	_start_menu_overlay.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(14.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(10.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(14.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(10.0)))
	panel.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(7.0)))
	margin.add_child(layout)

	var title := Label.new()
	title.text = "PROJECT EMBER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeScript.font_size(25))
	title.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	layout.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Стратегия. Дипломатия. Завоевание."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	subtitle.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	layout.add_child(subtitle)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var options := VBoxContainer.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_theme_constant_override("separation", int(UiMetrics.dp(5.0)))
	scroll.add_child(options)

	var world_label := Label.new()
	world_label.text = "РАЗМЕР МИРА"
	world_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	world_label.add_theme_color_override("font_color", Palette.UI_TEXT_CITY_TITLE)
	options.add_child(world_label)

	_start_world_size_option = OptionButton.new()
	_start_world_size_option.custom_minimum_size.y = UiThemeScript.touch_target(50.0)
	_start_world_size_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_world_size_option.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	for world_id in CampaignSetupCatalogScript.world_size_ids():
		var world_data := CampaignSetupCatalogScript.get_world_size(world_id)
		var item_index := _start_world_size_option.item_count
		_start_world_size_option.add_item("%s · %s гексов" % [
			str(world_data.get("name", world_id)),
			str(int(world_data.get("hex_count", 0))),
		])
		_start_world_size_option.set_item_metadata(item_index, world_id)
	_start_world_size_option.item_selected.connect(_on_start_world_size_changed)
	options.add_child(_start_world_size_option)

	_start_world_size_description = Label.new()
	_start_world_size_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_start_world_size_description.add_theme_font_size_override("font_size", UiThemeScript.font_size(11))
	_start_world_size_description.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	options.add_child(_start_world_size_description)

	var difficulty_label := Label.new()
	difficulty_label.text = "СЛОЖНОСТЬ"
	difficulty_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	difficulty_label.add_theme_color_override("font_color", Palette.UI_TEXT_CITY_TITLE)
	options.add_child(difficulty_label)

	_start_difficulty_option = OptionButton.new()
	_start_difficulty_option.custom_minimum_size.y = UiThemeScript.touch_target(50.0)
	_start_difficulty_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_difficulty_option.add_theme_font_size_override("font_size", UiThemeScript.font_size(14))
	for difficulty_value in CampaignSetupCatalogScript.difficulty_ids():
		var difficulty_data := CampaignSetupCatalogScript.get_difficulty(difficulty_value)
		var item_index := _start_difficulty_option.item_count
		_start_difficulty_option.add_item(str(difficulty_data.get("name", difficulty_value)))
		_start_difficulty_option.set_item_metadata(item_index, difficulty_value)
	_start_difficulty_option.item_selected.connect(_on_start_difficulty_changed)
	options.add_child(_start_difficulty_option)

	_start_difficulty_description = Label.new()
	_start_difficulty_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_start_difficulty_description.add_theme_font_size_override("font_size", UiThemeScript.font_size(11))
	_start_difficulty_description.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	options.add_child(_start_difficulty_description)

	var new_button := _add_button(layout, "НОВАЯ КАМПАНИЯ", _start_menu_new_campaign, true)
	new_button.custom_minimum_size.y = UiThemeScript.touch_target(54.0)
	_start_continue_button = _add_button(layout, "ПРОДОЛЖИТЬ", _continue_campaign_from_menu, true)
	_start_continue_button.custom_minimum_size.y = UiThemeScript.touch_target(50.0)
	var live_world_button := _add_button(layout, "ЖИВОЙ МИР", _start_live_world, true)
	live_world_button.custom_minimum_size.y = UiThemeScript.touch_target(50.0)
	if FileAccess.file_exists("user://live_world_save.json"):
		var resume_live_button := _add_button(layout, "ПРОДОЛЖИТЬ СИМУЛЯЦИЮ", _resume_live_world, true)
		resume_live_button.custom_minimum_size.y = UiThemeScript.touch_target(48.0)
	var exit_button := _add_button(layout, "ВЫЙТИ", _open_exit_confirmation, true)
	exit_button.custom_minimum_size.y = UiThemeScript.touch_target(46.0)

	_select_option_metadata(_start_world_size_option, CampaignState.world_size_id)
	_select_option_metadata(_start_difficulty_option, CampaignState.difficulty_id)
	_on_start_world_size_changed(_start_world_size_option.selected)
	_on_start_difficulty_changed(_start_difficulty_option.selected)


func _create_tutorial_panel(root: Control) -> void:
	_tutorial_overlay = ColorRect.new()
	_tutorial_overlay.name = "FirstCampaignTutorialOverlay"
	_tutorial_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tutorial_overlay.color = Color(0.012, 0.016, 0.023, 0.84)
	_tutorial_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_tutorial_overlay.visible = false
	_tutorial_overlay.z_index = 65
	root.add_child(_tutorial_overlay)

	var panel := PanelContainer.new()
	panel.name = "FirstCampaignTutorialPanel"
	panel.anchor_left = 0.06
	panel.anchor_top = 0.20
	panel.anchor_right = 0.94
	panel.anchor_bottom = 0.80
	_tutorial_overlay.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UiMetrics.dp(15.0)))
	margin.add_theme_constant_override("margin_top", int(UiMetrics.dp(12.0)))
	margin.add_theme_constant_override("margin_right", int(UiMetrics.dp(15.0)))
	margin.add_theme_constant_override("margin_bottom", int(UiMetrics.dp(12.0)))
	panel.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(UiMetrics.dp(10.0)))
	margin.add_child(layout)

	_tutorial_step_label = Label.new()
	_tutorial_step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_step_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(12))
	_tutorial_step_label.add_theme_color_override("font_color", Palette.UI_TEXT_HELP)
	layout.add_child(_tutorial_step_label)

	_tutorial_title_label = Label.new()
	_tutorial_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_title_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(22))
	_tutorial_title_label.add_theme_color_override("font_color", Palette.UI_TEXT_HERO)
	layout.add_child(_tutorial_title_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)

	_tutorial_body_label = Label.new()
	_tutorial_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tutorial_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_body_label.add_theme_font_size_override("font_size", UiThemeScript.font_size(15))
	_tutorial_body_label.add_theme_color_override("font_color", Palette.UI_TEXT_BODY)
	scroll.add_child(_tutorial_body_label)

	_tutorial_next_button = _add_button(layout, "ДАЛЕЕ", _advance_tutorial, true)
	_tutorial_next_button.custom_minimum_size.y = UiThemeScript.touch_target(52.0)
	var skip_button := _add_button(layout, "ПРОПУСТИТЬ ОБУЧЕНИЕ", _finish_tutorial, true)
	skip_button.custom_minimum_size.y = UiThemeScript.touch_target(44.0)


func _select_option_metadata(option: OptionButton, value: String) -> void:
	for index in range(option.item_count):
		if str(option.get_item_metadata(index)) == value:
			option.select(index)
			return


func _selected_option_metadata(option: OptionButton, fallback: String) -> String:
	if option.selected < 0 or option.selected >= option.item_count:
		return fallback
	return str(option.get_item_metadata(option.selected))


func _on_start_world_size_changed(index: int) -> void:
	if not is_instance_valid(_start_world_size_option) or index < 0 or index >= _start_world_size_option.item_count:
		return
	var world_id := str(_start_world_size_option.get_item_metadata(index))
	var data := CampaignSetupCatalogScript.get_world_size(world_id)
	_start_world_size_description.text = "Радиус: %d гексов. %s" % [
		int(data.get("radius", 89)),
		str(data.get("description", "")),
	]


func _on_start_difficulty_changed(index: int) -> void:
	if not is_instance_valid(_start_difficulty_option) or index < 0 or index >= _start_difficulty_option.item_count:
		return
	var difficulty_id := str(_start_difficulty_option.get_item_metadata(index))
	var data := CampaignSetupCatalogScript.get_difficulty(difficulty_id)
	_start_difficulty_description.text = str(data.get("description", ""))


func _show_start_menu(force_new_campaign: bool = false) -> void:
	var audio_manager := get_node_or_null("/root/AudioManager")
	if not is_instance_valid(_start_menu_overlay):
		return
	_start_menu_force_new = force_new_campaign
	_select_option_metadata(_start_world_size_option, CampaignState.world_size_id)
	_select_option_metadata(_start_difficulty_option, CampaignState.difficulty_id)
	_on_start_world_size_changed(_start_world_size_option.selected)
	_on_start_difficulty_changed(_start_difficulty_option.selected)
	var can_continue := (
		not force_new_campaign
		and CampaignState.campaign_started
		and not CampaignState.faction_setup_pending
		and not CampaignState.is_campaign_finished()
	)
	_start_continue_button.disabled = not can_continue
	_start_continue_button.visible = can_continue
	_start_menu_overlay.visible = true
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_state", "menu")
	if is_instance_valid(_main_menu_overlay):
		_main_menu_overlay.visible = false
	if is_instance_valid(_defeat_overlay):
		_defeat_overlay.visible = false
	if is_instance_valid(_tutorial_overlay):
		_tutorial_overlay.visible = false
	if is_instance_valid(_faction_setup_panel):
		_faction_setup_panel.visible = false
	if is_instance_valid(_bottom_panel):
		_bottom_panel.visible = false
	if is_instance_valid(_map_more_panel):
		_map_more_panel.visible = false
	if is_instance_valid(_city_panel):
		_city_panel.visible = false
	if is_instance_valid(_outpost_panel):
		_outpost_panel.visible = false
	if is_instance_valid(_kingdoms_panel):
		_kingdoms_panel.visible = false
	if is_instance_valid(_settings_panel):
		_settings_panel.close_panel()


func _start_menu_new_campaign() -> void:
	if (
		not _start_menu_force_new
		and is_instance_valid(_start_continue_button)
		and not _start_continue_button.disabled
	):
		_restart_campaign()
		return
	_begin_new_campaign_from_menu()


func _begin_new_campaign_from_menu() -> void:
	var selected_world_size := _selected_option_metadata(
		_start_world_size_option,
		CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID
	)
	var selected_difficulty := _selected_option_metadata(
		_start_difficulty_option,
		CampaignSetupCatalogScript.DEFAULT_DIFFICULTY_ID
	)
	CampaignState.prepare_new_campaign(false, selected_world_size, selected_difficulty)
	_campaign_end_audio_played = false
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_state", "map_world")
	_start_menu_overlay.visible = false
	_start_menu_force_new = false
	if is_instance_valid(_main_menu_overlay):
		_main_menu_overlay.visible = false
	if is_instance_valid(_defeat_overlay):
		_defeat_overlay.visible = false
	if is_instance_valid(_hex_tileset_renderer):
		_hex_tileset_renderer.invalidate_world()
	_army_selected = false
	_settler_selected = false
	_build_map()
	_message_text = "Выбери народ, культуру и две черты нового королевства."
	_refresh_ui()
	_open_faction_setup_panel()
	queue_redraw()
	if is_instance_valid(_toast_manager):
		_toast_manager.show_toast("Настройки кампании применены", 2.2, "✓")


func _continue_campaign_from_menu() -> void:
	if CampaignState.faction_setup_pending or CampaignState.is_campaign_finished():
		return
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_state", "map_world")
	_start_menu_overlay.visible = false
	_start_menu_force_new = false
	if not CampaignState.tutorial_completed:
		_open_first_campaign_tutorial()
		return
	if is_instance_valid(_bottom_panel):
		_bottom_panel.visible = true
	_refresh_ui()
	queue_redraw()
	call_deferred("_resume_pending_city_defense_if_needed")


func _start_live_world() -> void:
	AppSession.live_world_resume_requested = false
	get_tree().change_scene_to_file("res://scenes/live_world.tscn")


func _resume_live_world() -> void:
	AppSession.live_world_resume_requested = true
	get_tree().change_scene_to_file("res://scenes/live_world.tscn")


func _open_first_campaign_tutorial() -> void:
	if CampaignState.tutorial_completed or not is_instance_valid(_tutorial_overlay):
		return
	_tutorial_step_index = 0
	_update_tutorial_panel()
	if is_instance_valid(_faction_setup_panel):
		_faction_setup_panel.visible = false
	_tutorial_overlay.visible = true


func _update_tutorial_panel() -> void:
	if _tutorial_step_index < 0 or _tutorial_step_index >= TUTORIAL_STEPS.size():
		return
	var step: Dictionary = TUTORIAL_STEPS[_tutorial_step_index]
	_tutorial_step_label.text = "ОБУЧЕНИЕ · %d ИЗ %d" % [_tutorial_step_index + 1, TUTORIAL_STEPS.size()]
	_tutorial_title_label.text = str(step.get("title", "Project Ember"))
	_tutorial_body_label.text = str(step.get("body", ""))
	_tutorial_next_button.text = "ЗАВЕРШИТЬ" if _tutorial_step_index >= TUTORIAL_STEPS.size() - 1 else "ДАЛЕЕ"


func _advance_tutorial() -> void:
	if _tutorial_step_index >= TUTORIAL_STEPS.size() - 1:
		_finish_tutorial()
		return
	_tutorial_step_index += 1
	_update_tutorial_panel()
	Haptics.confirm()


func _finish_tutorial() -> void:
	if is_instance_valid(_tutorial_overlay):
		_tutorial_overlay.visible = false
	if is_instance_valid(_bottom_panel):
		_bottom_panel.visible = true
	CampaignState.tutorial_completed = true
	CampaignState.save_campaign()
	_message_text = "Обучение завершено. Начинай расширять свою державу."
	_refresh_ui()
	if is_instance_valid(_toast_manager):
		_toast_manager.show_toast("Основы кампании пройдены", 2.2, "✓")
	Haptics.confirm()

func _is_player_campaign_victory() -> bool:
	return CampaignState.campaign_winner_id == DiplomacyCatalogScript.PLAYER_ID and not CampaignState.campaign_lost


func _show_campaign_end_screen() -> void:
	if not CampaignState.is_campaign_finished() or not is_instance_valid(_defeat_overlay):
		return
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_state", "menu")
		if not _campaign_end_audio_played and CampaignState.player_capital_lost and not _is_player_campaign_victory():
			audio_manager.call("play_music_jingle", "defeat_theme")
			_campaign_end_audio_played = true
	if is_instance_valid(_city_panel):
		_city_panel.visible = false
	if is_instance_valid(_outpost_panel):
		_outpost_panel.visible = false
	if is_instance_valid(_kingdoms_panel):
		_kingdoms_panel.visible = false
	if is_instance_valid(_diplomacy_panel):
		_diplomacy_panel.visible = false
	if is_instance_valid(_world_event_panel):
		_world_event_panel.visible = false
	if is_instance_valid(_map_more_panel):
		_map_more_panel.visible = false
	if is_instance_valid(_battle_estimate_panel):
		_battle_estimate_panel.visible = false
	if is_instance_valid(_settings_panel):
		_settings_panel.close_panel()
	if is_instance_valid(_main_menu_overlay):
		_main_menu_overlay.visible = false
	if is_instance_valid(_start_menu_overlay):
		_start_menu_overlay.visible = false
	if is_instance_valid(_tutorial_overlay):
		_tutorial_overlay.visible = false
	if _is_player_campaign_victory():
		_defeat_title_label.text = "ПОБЕДА"
		if CampaignState.campaign_end_reason == "conquest":
			_defeat_body_label.text = "Твоя держава выполнила условия завоевания и стала владыкой мира."
		else:
			_defeat_body_label.text = "Твоя держава завершила магическое восхождение и победила в кампании."
	else:
		_defeat_title_label.text = "ПОРАЖЕНИЕ"
		if CampaignState.player_capital_lost:
			_defeat_body_label.text = "Столица захвачена вражеской державой. Твоя кампания завершена."
		elif CampaignState.campaign_lost:
			_defeat_body_label.text = "Держава потеряла все города и полевые армии. Продолжать кампанию больше некому."
		else:
			_defeat_body_label.text = "Держава «%s» завершила магическое восхождение раньше тебя." % CampaignState.get_campaign_winner_name()
	_defeat_stats_label.text = CampaignState.get_campaign_statistics_summary()
	_defeat_overlay.visible = true
	_refresh_ui()


func _show_campaign_menu() -> void:
	if not CampaignState.is_campaign_finished() or not is_instance_valid(_main_menu_overlay):
		return
	if is_instance_valid(_start_menu_overlay):
		_start_menu_overlay.visible = false
	if is_instance_valid(_tutorial_overlay):
		_tutorial_overlay.visible = false
	if is_instance_valid(_defeat_overlay):
		_defeat_overlay.visible = false
	_main_menu_overlay.visible = true
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_state", "menu")


func _return_to_campaign_results() -> void:
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("set_music_state", "map_world")
	if is_instance_valid(_main_menu_overlay):
		_main_menu_overlay.visible = false
	_show_campaign_end_screen()


func _open_exit_confirmation() -> void:
	if is_instance_valid(_exit_confirm_dialog):
		_exit_confirm_dialog.open()


func _dismiss_defeat_screen() -> void:
	_show_campaign_menu()
