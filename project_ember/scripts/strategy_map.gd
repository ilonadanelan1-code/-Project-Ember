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
const CityDevelopmentCatalogScript = preload("res://scripts/city_development_catalog.gd")
const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")
const HeroAbilityCatalogScript = preload("res://scripts/hero_ability_catalog.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const CampaignSetupCatalogScript = preload("res://scripts/campaign_setup_catalog.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const TerritoryCatalogScript = preload("res://scripts/territory_catalog.gd")
const HexTerrainTileMapRendererScript = preload("res://scripts/hex_terrain_tilemap_renderer.gd")
const StrategicMapDetailsScript = preload("res://scripts/strategic_map_details.gd")
const GameIconCatalogScript = preload("res://scripts/game_icon_catalog.gd")
const LordCatalogScript = preload("res://scripts/lord_catalog.gd")
const ItemCatalogScript = preload("res://scripts/item_catalog.gd")
const SettlementCatalogScript = preload("res://scripts/settlement_catalog.gd")
const UnitCatalogScript = preload("res://scripts/unit_catalog.gd")
const ConquestCatalogScript = preload("res://scripts/conquest_catalog.gd")
const CITY_MARKER_ATLAS: Texture2D = preload("res://assets/map/city_marker_atlas.png")

## Explored-world strategic map: fog of war, viewport streaming and AI kingdom markers.

const MAP_RADIUS := WorldGeneratorScript.WORLD_RADIUS
const HEX_SIZE := 30.0
const MAP_ZOOM_MIN := 0.075
const MAP_ZOOM_MAX := 1.25
const LIVE_WORLD_ZOOM_MIN := 0.035
const LIVE_WORLD_ZOOM_MAX := 0.24
const LIVE_WORLD_DETAIL_ZOOM := 0.18
# While the camera is moving, keep the map legible but defer expensive cartographic overlays.
const MAP_MOTION_DETAIL_COOLDOWN_MS := 160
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

const NEIGHBOR_OFFSETS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

var _cells: Array[Vector2i] = []
var _live_world_cells: Array[Vector2i] = []
var _live_world_cells_radius: int = -1
var _owner_lookup_last_turn: int = -1
var _owner_lookup_last_zoom: float = -1.0
var _owner_lookup_last_center: Vector2 = Vector2(999999.0, 999999.0)
var _owner_lookup_last_cell_count: int = -1
var _map_motion_active: bool = false
var _map_motion_last_input_msec: int = 0
var _hex_tileset_renderer: HexTerrainTileMapRenderer
var _owner_lookup: Dictionary = {}
var _camera_center_world: Vector2 = Vector2.ZERO
var _map_zoom: float = 1.08
var _map_mouse_pan: bool = false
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


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)
	get_tree().set_auto_accept_quit(false)
	if not CampaignState.campaign_started:
		CampaignState.prepare_new_campaign(false)
	_build_map()
	_camera_center_world = _hex_world_position(CampaignState.player_cell)
	_hex_tileset_renderer = HexTerrainTileMapRendererScript.new()
	_hex_tileset_renderer.name = "HexTerrainTileMapRenderer"
	add_child(_hex_tileset_renderer)
	if AppSession.live_world_mode:
		# Fit the complete world into the device viewport instead of reusing
		# the campaign minimum zoom (which is too large on portrait phones).
		_camera_center_world = Vector2.ZERO
		var viewport_size := get_viewport_rect().size
		var active_radius := WorldGeneratorScript.get_active_world_radius()
		var world_span_x := 2.0 * sqrt(3.0) * HEX_SIZE * float(active_radius) + HEX_SIZE * 2.0
		var world_span_y := 3.0 * HEX_SIZE * float(active_radius) + HEX_SIZE * 2.0
		var fit_x := viewport_size.x * 0.94 / maxf(1.0, world_span_x)
		var fit_y := viewport_size.y * 0.94 / maxf(1.0, world_span_y)
		# A square world fitted into a wide landscape viewport would occupy
		# too little of the screen. Start closer in; ОБЗОР always returns to full fit.
		var overview_factor := 1.72 if viewport_size.x > viewport_size.y else 1.38
		_map_zoom = clampf(minf(fit_x, fit_y) * overview_factor, LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
		queue_redraw()
		return
	_create_ui()
	add_child(PerfOverlayScript.new())
	if CampaignState.last_battle_report_pending:
		_show_last_battle_report()
	_refresh_ui()
	_refresh_world_event_panel()
	queue_redraw()
	if CampaignState.is_campaign_finished():
		call_deferred("_show_campaign_end_screen")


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
	_cells = _get_visible_map_cells()
	if not _map_motion_active:
		_refresh_owner_lookup()
	for index in range(_cells.size()):
		# At full-world scale the TileMap already conveys the whole geography.
		# Avoid drawing a second polygon for every hex until the user zooms in.
		if AppSession.live_world_mode and _map_zoom < LIVE_WORLD_DETAIL_ZOOM:
			continue
		var cell: Vector2i = _cells[index]
		var center := _hex_center(cell)
		if _map_motion_active:
			# Fog remains accurate during the drag; ownership tint is restored on the settled frame.
			if not CampaignState.is_cell_visible(cell):
				draw_colored_polygon(_hex_points(center), Color(0.012, 0.020, 0.025, 0.28))
			continue
		var overlay := Color(0.0, 0.0, 0.0, 0.0)
		var owner_id := int(_owner_lookup.get(cell, -1))
		if owner_id == -2:
			overlay = Color(PLAYER_TEAM_COLOR.r, PLAYER_TEAM_COLOR.g, PLAYER_TEAM_COLOR.b, 0.075)
		elif owner_id >= 0:
			var faction_color := _kingdom_color(owner_id)
			overlay = Color(faction_color.r, faction_color.g, faction_color.b, 0.065)
		elif owner_id == TerritoryCatalogScript.OWNER_DISPUTED:
			overlay = Color(0.78, 0.52, 0.18, 0.085)
		if not CampaignState.is_cell_visible(cell):
			overlay = Color(0.012, 0.020, 0.025, 0.28)
		if overlay.a > 0.0:
			draw_colored_polygon(_hex_points(center), overlay)

	if is_instance_valid(_hex_tileset_renderer):
		_hex_tileset_renderer.set_map_tiles(
			_cells,
			_map_zoom,
			_camera_center_world,
			get_viewport_rect().size
		)

	if not _map_motion_active:
		_draw_hex_grid()
		_draw_coastlines()
		_draw_roads()
		_draw_province_improvements()
		_draw_neutral_locations()
		_draw_territory_borders()

	# Explored cities remain on the map as remembered locations. Enemy armies,
	# unlike cities, are shown only while currently inside the player's sight.
	for city_index in range(CampaignState.cities.size()):
		var city_data: Dictionary = CampaignState.cities[city_index]
		var cell := WorldGeneratorScript.array_to_cell(city_data.get("cell", []))
		var center := _hex_center(cell)
		if CampaignState.is_cell_explored(cell) and _point_is_visible(center, 36.0 * _map_zoom):
			var player_people_id := str(CampaignState.player_faction.get("people_id", "stoneborn"))
			_draw_city_marker(center, PLAYER_TEAM_COLOR, city_index == 0, true, 1, player_people_id)
			if not _map_motion_active and StrategicMapDetailsScript.should_show_city_labels(_map_zoom):
				_draw_city_label(center, str(city_data.get("name", "Поселение")), PLAYER_TEAM_COLOR)

	for outpost_data in CampaignState.outposts:
		var outpost_cell := WorldGeneratorScript.array_to_cell(outpost_data.get("cell", []), Vector2i(9999, 9999))
		var outpost_center := _hex_center(outpost_cell)
		if CampaignState.is_cell_explored(outpost_cell) and _point_is_visible(outpost_center, 30.0 * _map_zoom):
			var player_outpost_people_id := str(CampaignState.player_faction.get("people_id", "stoneborn"))
			_draw_outpost_marker(
				outpost_center,
				PLAYER_TEAM_COLOR,
				GameIconCatalogScript.faction_standard_icon(player_outpost_people_id)
			)
			if not _map_motion_active and _map_zoom >= 0.55:
				_draw_city_label(outpost_center, str(outpost_data.get("name", "Застава")), Color(0.95, 0.78, 0.36))

	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		var faction_color := _kingdom_color(kingdom_index)
		var kingdom_cities: Array = kingdom.get("cities", [])
		for city_index in range(kingdom_cities.size()):
			var city_data: Dictionary = kingdom_cities[city_index]
			var cell := WorldGeneratorScript.array_to_cell(city_data.get("cell", []))
			var center := _hex_center(cell)
			if CampaignState.is_cell_explored(cell) and _point_is_visible(center, 36.0 * _map_zoom):
				var remembered_color := faction_color if CampaignState.is_cell_visible(cell) else faction_color.darkened(0.34)
				var map_faction_value: Variant = kingdom.get("faction", {})
				var map_faction_record: Dictionary = map_faction_value if map_faction_value is Dictionary else {}
				var map_people_id := str(map_faction_record.get("people_id", "stoneborn"))
				_draw_city_marker(center, remembered_color, city_index == 0, false, kingdom_index + 2, map_people_id)
				if not _map_motion_active and StrategicMapDetailsScript.should_show_city_labels(_map_zoom):
					_draw_city_label(center, str(city_data.get("name", "Поселение")), remembered_color)
		var ai_outposts: Array = kingdom.get("outposts", [])
		for outpost_data in ai_outposts:
			if not outpost_data is Dictionary:
				continue
			var outpost_cell := WorldGeneratorScript.array_to_cell(outpost_data.get("cell", []), Vector2i(9999, 9999))
			var outpost_center := _hex_center(outpost_cell)
			if CampaignState.is_cell_explored(outpost_cell) and _point_is_visible(outpost_center, 30.0 * _map_zoom):
				var marker_color := faction_color if CampaignState.is_cell_visible(outpost_cell) else faction_color.darkened(0.34)
				_draw_outpost_marker(
					outpost_center,
					marker_color,
					GameIconCatalogScript.kingdom_standard_icon(kingdom_index)
				)
				if not _map_motion_active and _map_zoom >= 0.55:
					_draw_city_label(outpost_center, str(outpost_data.get("name", "Застава")), marker_color.lightened(0.25))
		var army: Array = kingdom.get("army", [])
		if not army.is_empty():
			var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []))
			var army_center := _hex_center(army_cell)
			if CampaignState.is_cell_visible(army_cell) and _point_is_visible(army_center, 30.0 * _map_zoom):
				_draw_army_marker(army_cell, faction_color, str(kingdom_index + 1), GameIconCatalogScript.kingdom_standard_icon(kingdom_index))

	if CampaignState.settler_active:
		var settler_center := _hex_center(CampaignState.settler_cell)
		if CampaignState.is_cell_visible(CampaignState.settler_cell) and _point_is_visible(settler_center, 24.0 * _map_zoom):
			_draw_settler_marker(settler_center)
	for army_index in range(CampaignState.player_armies.size()):
		var army_record: Dictionary = CampaignState.player_armies[army_index]
		var army_units: Variant = army_record.get("units", [])
		if not army_units is Array or army_units.is_empty():
			continue
		var army_cell := WorldGeneratorScript.array_to_cell(army_record.get("cell", []), Vector2i(9999, 9999))
		var army_center := _hex_center(army_cell)
		if _point_is_visible(army_center, 30.0 * _map_zoom):
			var is_selected := str(army_record.get("id", "")) == CampaignState.selected_player_army_id
			var marker := "P" if is_selected else str(army_index + 1)
			_draw_army_marker(
				army_cell,
				PLAYER_TEAM_COLOR if is_selected else PLAYER_TEAM_COLOR.darkened(0.20),
				marker,
				GameIconCatalogScript.faction_standard_icon(str(CampaignState.player_faction.get("people_id", "stoneborn")))
			)

	if _army_selected:
		for offset in NEIGHBOR_OFFSETS:
			var neighbor: Vector2i = CampaignState.player_cell + offset
			if _is_traversable(neighbor) and CampaignState.get_kingdom_index_at_army(neighbor) < 0:
				draw_colored_polygon(_hex_points(_hex_center(neighbor)), Palette.MAP_MOVE_FILL)
				draw_polyline(_closed_polygon(_hex_points(_hex_center(neighbor))), Palette.MAP_MOVE_BORDER, maxf(1.0, 2.3 * _map_zoom), true)


func _refresh_owner_lookup() -> void:
	if AppSession.live_world_mode and _map_zoom < LIVE_WORLD_DETAIL_ZOOM:
		_owner_lookup.clear()
		_owner_lookup_last_turn = CampaignState.turn_number
		_owner_lookup_last_zoom = _map_zoom
		_owner_lookup_last_center = _camera_center_world
		_owner_lookup_last_cell_count = _cells.size()
		return
	if AppSession.live_world_mode:
		var same_view := (
			_owner_lookup_last_turn == CampaignState.turn_number
			and is_equal_approx(_owner_lookup_last_zoom, _map_zoom)
			and _owner_lookup_last_center.distance_squared_to(_camera_center_world) < 0.01
			and _owner_lookup_last_cell_count == _cells.size()
		)
		if same_view:
			return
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
	if AppSession.live_world_mode:
		_owner_lookup_last_turn = CampaignState.turn_number
		_owner_lookup_last_zoom = _map_zoom
		_owner_lookup_last_center = _camera_center_world
		_owner_lookup_last_cell_count = _cells.size()


func _ensure_live_world_cells() -> void:
	var radius := WorldGeneratorScript.get_active_world_radius()
	if _live_world_cells_radius == radius and not _live_world_cells.is_empty():
		return
	_live_world_cells.clear()
	for q in range(-radius, radius + 1):
		var r_start := maxi(-radius, -q - radius)
		var r_end := mini(radius, -q + radius)
		for r in range(r_start, r_end + 1):
			_live_world_cells.append(Vector2i(q, r))
	_live_world_cells_radius = radius


func _get_visible_map_cells() -> Array[Vector2i]:
	# Observer mode reuses a prebuilt axial cell list. Zooming filters that list
	# instead of rescanning a large rectangular grid on every redraw.
	var result: Array[Vector2i] = []
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return result
	var half_world := viewport_size * (0.5 / _map_zoom) + Vector2(HEX_SIZE * 2.5, HEX_SIZE * 2.5)
	var corners := [
		_camera_center_world + Vector2(-half_world.x, -half_world.y),
		_camera_center_world + Vector2(half_world.x, -half_world.y),
		_camera_center_world + Vector2(half_world.x, half_world.y),
		_camera_center_world + Vector2(-half_world.x, half_world.y),
	]
	var min_q := 9999.0
	var max_q := -9999.0
	var min_r := 9999.0
	var max_r := -9999.0
	for corner in corners:
		var axial := _world_to_axial(corner)
		min_q = minf(min_q, axial.x)
		max_q = maxf(max_q, axial.x)
		min_r = minf(min_r, axial.y)
		max_r = maxf(max_r, axial.y)
	var q_start := maxi(-MAP_RADIUS, floori(min_q) - 2)
	var q_end := mini(MAP_RADIUS, ceili(max_q) + 2)
	var r_start := maxi(-MAP_RADIUS, floori(min_r) - 2)
	var r_end := mini(MAP_RADIUS, ceili(max_r) + 2)
	if AppSession.live_world_mode:
		_ensure_live_world_cells()
		for cell in _live_world_cells:
			var world_center := _hex_world_position(cell)
			if absf(world_center.x - _camera_center_world.x) <= half_world.x and absf(world_center.y - _camera_center_world.y) <= half_world.y:
				result.append(cell)
		return result

	var rectangle_candidates := maxi(0, q_end - q_start + 1) * maxi(0, r_end - r_start + 1)

	if rectangle_candidates <= CampaignState.explored_cells.size():
		for q in range(q_start, q_end + 1):
			for r in range(r_start, r_end + 1):
				var cell := Vector2i(q, r)
				if not WorldGeneratorScript.is_inside_world(cell) or (not CampaignState.live_world_observer_mode and not CampaignState.is_cell_explored(cell)):
					continue
				var world_center := _hex_world_position(cell)
				if absf(world_center.x - _camera_center_world.x) <= half_world.x and absf(world_center.y - _camera_center_world.y) <= half_world.y:
					result.append(cell)
	else:
		for encoded_value in CampaignState.explored_cells.keys():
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
	return Color.from_hsv(float(posmod(index, WorldGeneratorScript.KINGDOM_COUNT)) / float(WorldGeneratorScript.KINGDOM_COUNT), 0.68, 0.92, 1.0)


func _draw_outpost_marker(center: Vector2, marker_color: Color, standard: Texture2D = null) -> void:
	var marker_size := maxf(3.0, 8.0 * _map_zoom)
	var points := PackedVector2Array([
		center + Vector2(0.0, -marker_size),
		center + Vector2(marker_size, 0.0),
		center + Vector2(0.0, marker_size),
		center + Vector2(-marker_size, 0.0),
	])
	draw_colored_polygon(points, Palette.MAP_OBJECT_SHADOW)
	var inner_size := marker_size * 0.72
	var inner := PackedVector2Array([
		center + Vector2(0.0, -inner_size),
		center + Vector2(inner_size, 0.0),
		center + Vector2(0.0, inner_size),
		center + Vector2(-inner_size, 0.0),
	])
	draw_colored_polygon(inner, marker_color)
	draw_line(center + Vector2(-inner_size * 0.55, 0.0), center + Vector2(inner_size * 0.55, 0.0), Color(0.12, 0.10, 0.08), maxf(1.0, 1.3 * _map_zoom), true)
	draw_line(center + Vector2(0.0, -inner_size * 0.55), center + Vector2(0.0, inner_size * 0.55), Color(0.12, 0.10, 0.08), maxf(1.0, 1.3 * _map_zoom), true)
	if _map_zoom >= 0.42 and is_instance_valid(standard):
		var flag_scale := clampf(_map_zoom * 0.52, 0.28, 0.64)
		var flag_size := Vector2(16.0, 32.0) * flag_scale
		var flag_position := center + Vector2(5.5, -17.0) * _map_zoom
		var pole_x := flag_position.x - 0.8 * flag_scale
		draw_line(Vector2(pole_x, flag_position.y + flag_size.y), Vector2(pole_x, flag_position.y - 1.5 * flag_scale), Palette.MAP_CITY_FLAG_POLE, maxf(0.8, 1.0 * flag_scale))
		draw_texture_rect(standard, Rect2(flag_position, flag_size), false, Color.WHITE)


func _draw_city_marker(
		center: Vector2,
		banner_color: Color = Palette.MAP_CITY_FLAG,
		is_capital: bool = false,
		is_player_city: bool = false,
		faction_index: int = -1,
		faction_people_id: String = "stoneborn"
) -> void:
	if _map_zoom < 0.28:
		# Keep settlements legible on the strategic overview instead of reducing
		# every city to a one-pixel point at full-world scale.
		var dot_radius := maxf(4.2, (12.0 if is_capital else 9.0) * _map_zoom)
		draw_circle(center, dot_radius + 1.7, Palette.MAP_OBJECT_SHADOW)
		draw_circle(center, dot_radius, banner_color)
		if is_capital:
			draw_arc(center, dot_radius + 1.0, 0.0, TAU, 20, Palette.GOLD_LIGHT, 1.35, true)
			draw_circle(center, maxf(1.8, dot_radius * 0.34), Palette.GOLD_LIGHT)
		return

	var people_id := faction_people_id
	if people_id not in ["riverfolk", "stoneborn", "steppe_clans", "woodland_kin"]:
		var legacy_people: Array[String] = ["riverfolk", "stoneborn", "steppe_clans", "woodland_kin"]
		people_id = legacy_people[posmod(maxi(0, faction_index), legacy_people.size())]

	var marker_scale := _map_zoom * (1.0 if is_capital else 0.84)
	var settlement_texture := GameIconCatalogScript.faction_settlement_icon(people_id, is_capital)
	if not is_instance_valid(settlement_texture):
		settlement_texture = GameIconCatalogScript.medieval_prop_icon("castle_tower" if is_capital else "cottage")
	if not is_instance_valid(settlement_texture):
		return

	# Fit every faction building by its longest side; never stretch different
	# building silhouettes into identical squares.
	var source_size := Vector2(settlement_texture.get_width(), settlement_texture.get_height())
	var target_long_side := 90.0 if is_capital else 76.0
	var pixel_scale := target_long_side / maxf(source_size.x, source_size.y)
	var sprite_size := source_size * pixel_scale * marker_scale
	var sprite_position := center - Vector2(sprite_size.x * 0.5, sprite_size.y * 0.76)
	var shadow_radius := maxf(12.0, sprite_size.x * 0.34)
	draw_circle(center + Vector2(0.0, 7.0) * marker_scale, shadow_radius, Palette.MAP_OBJECT_SHADOW)
	draw_texture_rect(settlement_texture, Rect2(sprite_position, sprite_size), false, Color.WHITE)

	# Player houses use their people's crest; every AI kingdom owns a unique standard.
	var faction_banner: Texture2D = (
		GameIconCatalogScript.faction_standard_icon(people_id)
		if is_player_city
		else GameIconCatalogScript.kingdom_standard_icon(maxi(0, faction_index - 2))
	)
	if is_instance_valid(faction_banner):
		var flag_scale := marker_scale * (1.0 if is_capital else 0.92)
		var flag_size := Vector2(16.0, 32.0) * flag_scale
		var flag_position := sprite_position + Vector2(sprite_size.x * 0.78, sprite_size.y * 0.10)
		var pole_x := flag_position.x - 1.2 * flag_scale
		var pole_top := flag_position.y - 3.0 * flag_scale
		var pole_bottom := flag_position.y + flag_size.y * 0.96
		draw_line(Vector2(pole_x, pole_bottom), Vector2(pole_x, pole_top), Palette.MAP_CITY_FLAG_POLE, maxf(1.0, 1.35 * flag_scale))
		draw_texture_rect(faction_banner, Rect2(flag_position, flag_size), false, Color.WHITE)
	else:
		var flag_pole := center + Vector2(22.0, -26.0) * marker_scale
		var flag_tip := flag_pole + Vector2(0.0, -19.0) * marker_scale
		draw_line(flag_pole, flag_tip, Palette.MAP_CITY_FLAG_POLE, maxf(1.0, 1.4 * marker_scale))
		draw_colored_polygon(PackedVector2Array([
			flag_tip,
			flag_tip + Vector2(12.0, 3.0) * marker_scale,
			flag_tip + Vector2(0.0, 7.0) * marker_scale,
		]), banner_color)

	if is_capital:
		draw_circle(center + Vector2(0.0, 17.0) * marker_scale, maxf(1.0, 2.0 * marker_scale), Palette.GOLD_LIGHT)
	if is_player_city:
		draw_line(
			center + Vector2(-13.0, 14.0) * marker_scale,
			center + Vector2(13.0, 14.0) * marker_scale,
			Palette.GOLD_LIGHT,
			maxf(0.8, 1.1 * marker_scale)
		)


func _draw_hex_grid() -> void:
	if _cells.is_empty() or _map_zoom < 1.15:
		return
	var grid_segments := PackedVector2Array()
	for cell in _cells:
		var corners := _hex_points(_hex_center(cell))
		# Draw three edges per cell; the opposite three belong to neighbors.
		for direction_index in range(3):
			var edge_index := posmod(-direction_index, 6)
			grid_segments.append(corners[edge_index])
			grid_segments.append(corners[(edge_index + 1) % 6])
	if not grid_segments.is_empty():
		draw_multiline(grid_segments, Palette.MAP_HEX_GRID, maxf(0.16, 0.16 * _map_zoom), true)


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
			if not CampaignState.is_cell_explored(neighbor) or CampaignState.get_world_terrain(neighbor) == "water":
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
	road_segments = _append_city_road_segments(CampaignState.cities, -2, road_segments)
	for kingdom_index in range(CampaignState.kingdoms.size()):
		var kingdom: Dictionary = CampaignState.kingdoms[kingdom_index]
		var cities: Array = kingdom.get("cities", [])
		road_segments = _append_city_road_segments(cities, kingdom_index, road_segments)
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
			if not CampaignState.is_cell_explored(start_cell) or not CampaignState.is_cell_explored(finish_cell):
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
		road_segments: PackedVector2Array
) -> PackedVector2Array:
	if cities.size() < 2:
		return road_segments
	var capital_data: Dictionary = cities[0]
	var capital_cell := WorldGeneratorScript.array_to_cell(capital_data.get("cell", []))
	for city_index in range(1, cities.size()):
		var city_data: Dictionary = cities[city_index]
		var destination := WorldGeneratorScript.array_to_cell(city_data.get("cell", []))
		var route: Array[Vector2i] = StrategicMapDetailsScript.axial_line(capital_cell, destination)
		for step in range(route.size() - 1):
			var start_cell := route[step]
			var finish_cell := route[step + 1]
			if not CampaignState.is_cell_explored(start_cell) or not CampaignState.is_cell_explored(finish_cell):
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
	if AppSession.live_world_mode and _map_zoom < LIVE_WORLD_DETAIL_ZOOM:
		return
	var boundary_segments := PackedVector2Array()
	var disputed_segments := PackedVector2Array()
	for cell in _cells:
		var cell_owner := int(_owner_lookup.get(cell, -1))
		for direction_index in range(3):
			var neighbor := cell + NEIGHBOR_OFFSETS[direction_index]
			if not CampaignState.is_cell_explored(neighbor):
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
	var cities_to_draw: Array[Dictionary] = CampaignState.cities.duplicate()
	for kingdom in CampaignState.kingdoms:
		var kingdom_cities_value: Variant = kingdom.get("cities", [])
		if kingdom_cities_value is Array:
			for city_value in kingdom_cities_value:
				if city_value is Dictionary:
					cities_to_draw.append(city_value)
	for city_data in cities_to_draw:
		for improvement in city_data.get("province_improvements", []):
			var cell := WorldGeneratorScript.array_to_cell(improvement.get("cell", []))
			if not CampaignState.is_cell_explored(cell):
				continue
			var screen_point := _hex_center(cell)
			if not _point_is_visible(screen_point, 16.0 * _map_zoom):
				continue
			var improvement_id := str(improvement.get("id", ""))
			var improvement_icon := GameIconCatalogScript.province_improvement_icon(improvement_id)
			if _map_zoom < 0.30:
				var small_color := Color("#d9b65d")
				if improvement_id == "farm_plot":
					small_color = Color("#8fb66b")
				elif improvement_id == "trade_post":
					small_color = Color("#e0c16c")
				elif improvement_id == "woodland_camp":
					small_color = Color("#79a879")
				elif improvement_id == "stone_quarry":
					small_color = Color("#a6aab0")
				elif improvement_id == "watchtower":
					small_color = Color("#e5a14a")
				elif improvement_id == "arcane_conduit":
					small_color = Color("#82d7e8")
				draw_circle(screen_point, maxf(2.2, 3.0 * _map_zoom), small_color)
				continue
			if is_instance_valid(improvement_icon):
				var source_size := Vector2(improvement_icon.get_width(), improvement_icon.get_height())
				var target_long_side := maxf(14.0, 26.0 * _map_zoom)
				var icon_size := source_size * (target_long_side / maxf(source_size.x, source_size.y))
				draw_circle(screen_point + Vector2(0.0, 2.0 * _map_zoom), maxf(icon_size.x, icon_size.y) * 0.49, Palette.MAP_OBJECT_SHADOW)
				draw_texture_rect(improvement_icon, Rect2(screen_point - icon_size * 0.5, icon_size), false, Color.WHITE)
			else:
				draw_circle(screen_point, maxf(3.0, 4.0 * _map_zoom), Palette.MAP_OBJECT_SHADOW)


func _draw_neutral_locations() -> void:
	for location in CampaignState.neutral_locations:
		var cell := WorldGeneratorScript.array_to_cell(location.get("cell", []))
		if not CampaignState.is_cell_explored(cell):
			continue
		var center := _hex_center(cell)
		if not _point_is_visible(center, 20.0 * _map_zoom):
			continue
		var type_id := str(location.get("type", "ancient_ruins"))
		var marker_color := WorldLocationCatalogScript.get_color(type_id)
		var is_cleared := bool(location.get("cleared", false))
		var currently_visible := CampaignState.is_cell_visible(cell)
		var owner_id := int(location.get("cleared_by", -2))
		var is_nexus := type_id == "leyline_nexus"
		if is_cleared:
			marker_color = marker_color.darkened(0.58)
		elif not currently_visible:
			marker_color = marker_color.darkened(0.30)
		var radius := maxf(8.0, 16.0 * _map_zoom)
		if _map_zoom < 0.30:
			radius = maxf(2.3, 3.2 * _map_zoom)
			draw_circle(center, radius, marker_color)
			continue

		var diamond := PackedVector2Array([
			center + Vector2(0.0, -radius),
			center + Vector2(radius * 0.82, 0.0),
			center + Vector2(0.0, radius),
			center + Vector2(-radius * 0.82, 0.0),
		])
		draw_colored_polygon(diamond, Color("#171b20"))
		draw_polyline(_closed_polygon(diamond), marker_color, maxf(1.0, 1.4 * _map_zoom), true)
		if is_cleared and is_nexus:
			var owner_color := PLAYER_TEAM_COLOR if owner_id == -1 else (_kingdom_color(owner_id) if owner_id >= 0 and owner_id < CampaignState.kingdoms.size() else Color("#8b8b8b"))
			draw_arc(center, radius + maxf(3.0, 4.0 * _map_zoom), 0.0, TAU, 28, owner_color, maxf(1.4, 2.0 * _map_zoom), true)
			if _map_zoom >= 0.52:
				var stored_units := ConquestCatalogScript.normalize_leyline_garrison(location.get("garrison", []))
				draw_string(ThemeDB.fallback_font, center + Vector2(radius * 0.70, radius * 1.18), "%d/%d" % [stored_units.size(), ConquestCatalogScript.LEYLINE_GARRISON_CAPACITY], HORIZONTAL_ALIGNMENT_LEFT, -1.0, maxi(8, roundi(9.0 * _map_zoom)), owner_color)
		var poi_icon := GameIconCatalogScript.world_location_icon(type_id)
		if is_instance_valid(poi_icon):
			var source_size := Vector2(poi_icon.get_width(), poi_icon.get_height())
			var target_long_side := 32.0 * _map_zoom
			var icon_size := source_size * (target_long_side / maxf(source_size.x, source_size.y))
			var icon_tint := Color.WHITE if currently_visible and not is_cleared else Color(0.62, 0.62, 0.62, 0.92)
			draw_texture_rect(poi_icon, Rect2(center - icon_size * 0.5, icon_size), false, icon_tint)
		else:
			draw_circle(center, maxf(1.6, 2.2 * _map_zoom), marker_color)
			if _map_zoom >= 0.56:
				var marker := WorldLocationCatalogScript.get_marker(type_id)
				draw_string(ThemeDB.fallback_font, center + Vector2(-3.5, 4.0) * _map_zoom, marker, HORIZONTAL_ALIGNMENT_LEFT, -1.0, maxi(8, roundi(10.0 * _map_zoom)), Palette.UI_TEXT_PURE)

		# An uncleared neutral site displays its guardian silhouette, not only a
		# generic dot. The badge remains separate from the POI icon.
		if not is_cleared and _map_zoom >= 0.48:
			var guard_icon := GameIconCatalogScript.neutral_guard_icon(type_id)
			if is_instance_valid(guard_icon):
				var badge_size := Vector2.ONE * maxf(16.0, 21.0 * _map_zoom)
				var badge_center := center + Vector2(radius * 0.88, radius * 0.78)
				draw_circle(badge_center, badge_size.x * 0.62, Color("#1b1715"))
				draw_arc(badge_center, badge_size.x * 0.62, 0.0, TAU, 18, Color("#b84e40"), maxf(1.0, 1.25 * _map_zoom), true)
				draw_texture_rect(guard_icon, Rect2(badge_center - badge_size * 0.5, badge_size), false, Color.WHITE)


func _draw_city_label(center: Vector2, city_name: String, faction_color: Color) -> void:
	if city_name.is_empty():
		return
	var font := ThemeDB.fallback_font
	var font_size := clampi(roundi(16.5 * _map_zoom), 14, 18)
	var measured := font.get_string_size(city_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var label_size := Vector2(measured.x + 16.0, float(font_size + 11))
	var label_origin := center + Vector2(-label_size.x * 0.5, 55.0 * _map_zoom)
	var label_rect := Rect2(label_origin, label_size)
	if not _point_is_visible(label_rect.position + label_rect.size * 0.5, label_size.x * 0.5):
		return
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
	var center := _hex_center(cell)
	if _map_zoom < 0.22:
		# Army markers must remain distinct from terrain speckles when the full
		# world is visible. The dark rim and bright core survive small zoom levels.
		var overview_radius := maxf(5.2, 13.0 * _map_zoom)
		draw_circle(center, overview_radius + 1.8, Palette.MAP_ARMY_SHADOW)
		draw_circle(center, overview_radius, marker_color)
		draw_circle(center, maxf(1.8, overview_radius * 0.30), Palette.GOLD_LIGHT)
		draw_string(ThemeDB.fallback_font, center + Vector2(-3.0, 3.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Palette.MAP_ARMY_TEXT)
		return
	draw_circle(center + Vector2(0.0, 4.0 * _map_zoom), 19.0 * _map_zoom, Palette.MAP_ARMY_SHADOW)
	draw_circle(center, 16.0 * _map_zoom, marker_color.darkened(0.28))
	var army_icon := GameIconCatalogScript.map_marker_icon("crossed_swords")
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
	_camera_center_world = _hex_world_position(cell)
	queue_redraw()


func _pan_map(delta_screen: Vector2) -> void:
	if CampaignState.is_campaign_finished():
		return
	_camera_center_world -= delta_screen / _map_zoom
	_mark_map_motion()
	queue_redraw()


func _zoom_map(factor: float, screen_anchor: Vector2) -> void:
	if CampaignState.is_campaign_finished():
		return
	var before := _screen_to_world(screen_anchor)
	_map_zoom = clampf(_map_zoom * factor, MAP_ZOOM_MIN, MAP_ZOOM_MAX)
	var after := _screen_to_world(screen_anchor)
	_camera_center_world += before - after
	_mark_map_motion()
	queue_redraw()


func _mark_map_motion() -> void:
	_map_motion_active = true
	_map_motion_last_input_msec = Time.get_ticks_msec()
	if not is_processing():
		set_process(true)


func _process(_delta: float) -> void:
	if not _map_motion_active:
		set_process(false)
		return
	if Time.get_ticks_msec() - _map_motion_last_input_msec < MAP_MOTION_DETAIL_COOLDOWN_MS:
		return
	_map_motion_active = false
	set_process(false)
	# One full-quality redraw restores ownership, roads, borders and small details.
	queue_redraw()


func set_live_world_zoom(value: float) -> void:
	if not AppSession.live_world_mode:
		return
	_map_zoom = clampf(value, LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
	_mark_map_motion()
	queue_redraw()


func fit_live_world_map() -> void:
	if not AppSession.live_world_mode:
		return
	_camera_center_world = Vector2.ZERO
	var viewport_size := get_viewport_rect().size
	var active_radius := WorldGeneratorScript.get_active_world_radius()
	var world_span_x := 2.0 * sqrt(3.0) * HEX_SIZE * float(active_radius) + HEX_SIZE * 2.0
	var world_span_y := 3.0 * HEX_SIZE * float(active_radius) + HEX_SIZE * 2.0
	var fit_x := viewport_size.x * 0.94 / maxf(1.0, world_span_x)
	var fit_y := viewport_size.y * 0.94 / maxf(1.0, world_span_y)
	_map_zoom = clampf(minf(fit_x, fit_y), LIVE_WORLD_ZOOM_MIN, LIVE_WORLD_ZOOM_MAX)
	_mark_map_motion()
	queue_redraw()


func get_live_world_zoom() -> float:
	return _map_zoom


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
	_zoom_map(1.2, tap_position)




func _hex_points(center: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(6):
		var angle := deg_to_rad(-30.0 + 60.0 * float(index))
		points.append(center + Vector2(cos(angle), sin(angle)) * HEX_SIZE * 1.0 * _map_zoom)
	return points




func _closed_polygon(points: PackedVector2Array) -> PackedVector2Array:
	var closed := points.duplicate()
	if not closed.is_empty():
		closed.append(closed[0])
	return closed


func _create_ui() -> void:
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	_safe_area = SafeAreaContainerScript.new()
	layer.add_child(_safe_area)
	var root := _safe_area.get_content_root()
	root.theme = UiThemeScript.create_theme(GameSettings.ui_scale)
	_gesture_router = TouchGestureRouterScript.new()
	_gesture_router.name = "TouchGestureRouter"
	_gesture_router.set_ui_root(root)
	if OS.has_feature("mobile"):
		_gesture_router.consume_mouse_events = true
		_gesture_router.tap.connect(_handle_map_tap)
		_gesture_router.double_tap.connect(_on_mobile_map_double_tap)
		_gesture_router.drag.connect(_on_mobile_map_drag)
		_gesture_router.pinch.connect(_on_mobile_map_pinch)
		_gesture_router.two_finger_pan.connect(_on_mobile_map_two_finger_pan)
	root.add_child(_gesture_router)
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
			if CampaignState.is_cell_explored(city_cell):
				known_city_count += 1
		var capital_cell := WorldGeneratorScript.array_to_cell(kingdom.get("capital_cell", []))
		var capital_known := CampaignState.is_cell_explored(capital_cell)
		var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []))
		var army_visible := not army.is_empty() and CampaignState.is_cell_visible(army_cell)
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
			var latest_intel := str(kingdom.get("last_action", "Развивается")) if capital_known and CampaignState.is_cell_visible(capital_cell) else "Последние сведения устарели"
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
	for building_id in ["farm", "market", "workshop", "barracks", "archery_range", "stable"]:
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
	for building_id in ["farm", "market", "workshop", "barracks", "archery_range", "stable"]:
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
	var equipped_item := ItemCatalogScript.get_item(equipped_item_id)
	var equipped_name := str(equipped_item.get("name", "Пусто")) if not equipped_item.is_empty() else "Пусто"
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
		Haptics.confirm(35)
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
		_city_development_label.text = "Специализация: %s\nПровинциальных участков: %d/%d · улучшения зданий доступны с уровня города 2/3." % [spec_name, CampaignState.city_province_improvements.size(), CampaignState.get_city_province_slots()]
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
	icon_rect.custom_minimum_size = Vector2(UiMetrics.dp(20.0), UiMetrics.dp(20.0))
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
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_system_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not CampaignState.battle_in_progress:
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
	if AppSession.live_world_mode:
		return
	if CampaignState.is_campaign_finished() or CampaignState.battle_in_progress or OS.has_feature("mobile"):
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


func _handle_map_tap(screen_position: Vector2) -> void:
	if CampaignState.is_campaign_finished() or CampaignState.faction_setup_pending or CampaignState.battle_in_progress:
		return
	var cell := _screen_to_cell(screen_position)
	if cell == Vector2i(9999, 9999):
		return
	if not CampaignState.is_cell_explored(cell):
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
			_message_text = "Город «%s» захвачен. Теперь он принадлежит твоей державе." % enemy_city_name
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

	var target_kingdom_id := CampaignState.get_kingdom_index_at_army(cell) if CampaignState.is_cell_visible(cell) else -1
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
	# A turn can be ended early; any unused movement point is simply forfeited.
	CampaignState.advance_campaign_turn()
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
			if str(kingdom_event).contains("захватил город игрока") or str(kingdom_event).contains("Королевство уничтожено"):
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
		if not army.is_empty() and CampaignState.is_cell_visible(army_cell):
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


func _return_to_campaign_results() -> void:
	if is_instance_valid(_main_menu_overlay):
		_main_menu_overlay.visible = false
	_show_campaign_end_screen()


func _open_exit_confirmation() -> void:
	if is_instance_valid(_exit_confirm_dialog):
		_exit_confirm_dialog.open()


func _dismiss_defeat_screen() -> void:
	_show_campaign_menu()
