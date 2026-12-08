extends Node

const LiveWorldScene = preload("res://scenes/live_world.tscn")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _wait_for_campaign_startup(max_frames: int = 1800) -> bool:
	var campaign := get_node_or_null("/root/CampaignState")
	if not is_instance_valid(campaign):
		return false
	for _frame in range(max_frames):
		var read_task_id := int(campaign.get("_startup_campaign_read_task_id"))
		var prewarm_task_id := int(campaign.get("_startup_world_prewarm_task_id"))
		var loading_canvas: Variant = campaign.get("_startup_loading_canvas")
		if read_task_id < 0 and prewarm_task_id < 0 and not is_instance_valid(loading_canvas):
			return true
		await get_tree().process_frame
	return false


func _wait_for_live_world_map(live_world: Node, max_frames: int = 1800) -> Node:
	for _frame in range(max_frames):
		var map := live_world.get_node_or_null("StrategyMap")
		if is_instance_valid(map) and bool(live_world.get("_live_world_initialized")):
			return map
		await get_tree().process_frame
	return null


func _contains_text(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.contains(needle):
		return true
	if node is Button and (node as Button).text.contains(needle):
		return true
	for child in node.get_children():
		if _contains_text(child, needle):
			return true
	return false


func _run() -> void:
	var campaign_ready := await _wait_for_campaign_startup()
	_check(campaign_ready, "CampaignState startup workers finish before the information-panel fixture")
	if not campaign_ready:
		get_tree().quit(1)
		return
	AppSession.live_world_resume_requested = false
	var live_world := LiveWorldScene.instantiate()
	get_tree().root.add_child(live_world)
	var map := await _wait_for_live_world_map(live_world)
	live_world.set("_simulation_running", false)

	var kingdoms_button := live_world.find_child("LiveWorldKingdomsButton", true, false) as Button
	var layers_button := live_world.find_child("LiveWorldLayersButton", true, false) as Button
	var info_overlay := live_world.find_child("LiveWorldInfoOverlay", true, false) as Control
	var info_content := live_world.get("_info_content") as VBoxContainer
	_check(is_instance_valid(map), "Live World information UI is attached to the real strategic map")
	_check(is_instance_valid(kingdoms_button) and is_instance_valid(layers_button), "top HUD exposes Kingdoms and Map Layers controls")
	_check(is_instance_valid(info_overlay) and not info_overlay.visible, "information overlay exists and starts closed")
	_check(is_instance_valid(info_content), "information panel owns a scrollable dynamic content container")
	if not is_instance_valid(map) or not is_instance_valid(info_overlay) or not is_instance_valid(info_content):
		live_world.queue_free()
		await get_tree().process_frame
		get_tree().quit(1)
		return

	# Kingdom overview: ten realms (nine AI + observer), alive/dead status and current war count.
	live_world.call("_open_kingdoms_overview")
	await get_tree().process_frame
	_check(info_overlay.visible, "Kingdoms control opens the information panel")
	_check(str(live_world.get("_info_view")) == "kingdom_list", "Kingdoms overview enters the kingdom-list view")
	var kingdoms: Array = live_world.call("_get_live_world_kingdoms")
	_check(kingdoms.size() == 10, "kingdom directory contains nine AI realms and the observer realm")
	var kingdom_row_count := 0
	for kingdom_id in range(10):
		if is_instance_valid(live_world.find_child("LiveWorldKingdomRow_%d" % kingdom_id, true, false)):
			kingdom_row_count += 1
	_check(kingdom_row_count == 10, "overview creates a selectable row for every realm")
	_check(str(live_world.get("_info_summary_label").text).contains("Активных войн"), "overview summarizes the current turn, alive realms and active wars")
	var lost_capital_kingdom: Dictionary = kingdoms[0].duplicate(true)
	var lost_capital_cell := WorldGeneratorScript.array_to_cell(lost_capital_kingdom.get("capital_cell", []), Vector2i(9999, 9999))
	var surviving_cell := lost_capital_cell + Vector2i(1, 0)
	if not WorldGeneratorScript.is_inside_world(surviving_cell):
		surviving_cell = lost_capital_cell + Vector2i(-1, 0)
	lost_capital_kingdom["cities"] = [{"id": 0, "cell": WorldGeneratorScript.cell_to_array(surviving_cell), "is_capital": false}]
	var no_owned_capital: Vector2i = live_world.call("_get_live_world_kingdom_owned_capital_cell", 0, lost_capital_kingdom)
	var lost_capital_anchor: Vector2i = live_world.call("_get_live_world_kingdom_map_anchor_cell", 0, lost_capital_kingdom)
	_check(no_owned_capital == Vector2i(9999, 9999), "a historical capital coordinate is not reported as owned after its city is captured")
	_check(lost_capital_anchor == surviving_cell, "kingdom overview centers on a surviving owned settlement after capital loss")
	
	# Realm detail: economy, army, settlements and diplomacy are derived from runtime data.
	live_world.call("_show_kingdom_detail", 0)
	await get_tree().process_frame
	_check(str(live_world.get("_info_view")) == "kingdom_detail", "selecting a realm opens its detailed card")
	_check(str(live_world.get("_info_title_label").text) == str(kingdoms[0].get("name", "")), "realm detail uses the actual generated kingdom name")
	_check(_contains_text(info_content, "МОЩЬ ДЕРЖАВЫ"), "realm detail displays realm power and economy")
	_check(_contains_text(info_content, "ПОЛЕВАЯ АРМИЯ"), "realm detail displays field army composition")
	_check(_contains_text(info_content, "ПОСЕЛЕНИЯ"), "realm detail displays its settlements")
	_check(_contains_text(info_content, "ДИПЛОМАТИЧЕСКИЕ ОТНОШЕНИЯ"), "realm detail displays diplomatic relations")
	_check(_contains_text(info_content, DiplomacyCatalogScript.treaty_label("peace")), "diplomacy entries use the treaty catalog labels")

	# City hit-testing and details use the same live map data that is rendered.
	var observer_cities: Array = CampaignState.cities
	_check(not observer_cities.is_empty(), "observer realm has at least one starting settlement")
	if not observer_cities.is_empty():
		var observer_city: Dictionary = observer_cities[0]
		var observer_cell := WorldGeneratorScript.array_to_cell(observer_city.get("cell", []), Vector2i(9999, 9999))
		var observer_entity: Dictionary = map.call("get_live_world_entity_at_cell", observer_cell)
		_check(str(observer_entity.get("kind", "")) == "settlement" and int(observer_entity.get("owner_id", -1)) == 9, "map identifies observer settlements at their exact hex")
		live_world.call("_close_info_panel")
		var observer_city_screen_position: Vector2 = map.call("_hex_center", observer_cell)
		live_world.call("_on_live_world_map_tap", observer_city_screen_position)
		_check(str(live_world.get("_info_title_label").text) == str(observer_city.get("name", "")), "map tap opens the selected city's data card")
		_check(str(live_world.get("_info_summary_label").text).contains("Столица"), "first settlement in a realm is correctly identified as its capital")
		_check(_contains_text(info_content, "ЭКОНОМИКА"), "settlement card displays economic resources")
		_check(_contains_text(info_content, "РАЗВИТИЕ"), "settlement card displays building and province development data")
		_check(_contains_text(info_content, "Специализация:"), "settlement card displays its city specialization")
		map.call("set_live_world_selected_cell", observer_cell)
		_check(map.get("_live_world_selected_cell") == observer_cell, "selected settlement hex is highlighted on the map")

	# AI settlement hit-testing is independent of the observer's own city list.
	var ai_city_found := false
	for kingdom_id in range(9):
		var ai_cities: Array = kingdoms[kingdom_id].get("cities", [])
		if ai_cities.is_empty():
			continue
		var ai_city: Dictionary = ai_cities[0]
		var ai_cell := WorldGeneratorScript.array_to_cell(ai_city.get("cell", []), Vector2i(9999, 9999))
		var ai_entity: Dictionary = map.call("get_live_world_entity_at_cell", ai_cell)
		if str(ai_entity.get("kind", "")) == "settlement" and int(ai_entity.get("owner_id", -1)) == kingdom_id:
			ai_city_found = true
			break
	_check(ai_city_found, "map hit-testing resolves AI-owned settlements to their actual realm")

	# Field-army hit-testing is based on the live army cell and unit roster.
	var army_found := false
	for kingdom_id in range(9):
		var kingdom: Dictionary = kingdoms[kingdom_id]
		var units: Array = kingdom.get("army", [])
		var army_cell := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999))
		if not units.is_empty() and WorldGeneratorScript.is_inside_world(army_cell):
			var army_entity: Dictionary = map.call("get_live_world_entity_at_cell", army_cell)
			if str(army_entity.get("kind", "")) == "army" and int(army_entity.get("owner_id", -1)) == kingdom_id:
				army_found = true
				live_world.call("_show_army_detail", units, kingdom_id, army_cell)
				_check(str(live_world.get("_info_title_label").text) == "ПОЛЕВАЯ АРМИЯ", "army detail opens for a selected live army")
				_check(_contains_text(info_content, "СОСТАВ"), "army detail displays unit role composition")
				break
	_check(army_found, "map hit-testing resolves a live AI field army")

	# Map layers are switchable and keep the observer map in Live World mode.
	live_world.call("_open_layers_panel")
	_check(info_overlay.visible and str(live_world.get("_info_view")) == "layers", "Map Layers control opens the layer selector")
	for layer_id in ["political", "military", "diplomatic", "economic"]:
		var layer_button := live_world.find_child("LiveWorldLayer_%s" % layer_id, true, false) as Button
		_check(is_instance_valid(layer_button), "layer selector includes %s mode" % layer_id)
		live_world.call("_set_live_world_layer", layer_id)
		_check(str(map.call("get_live_world_map_layer")) == layer_id, "%s map layer activates" % layer_id)
		var overlay_color: Color = map.call("_get_owner_overlay_color", 0)
		_check(overlay_color.a >= 0.0 and overlay_color.a <= 1.0, "%s map layer returns a valid overlay color" % layer_id)
	_check(str(map.call("get_live_world_map_layer")) == "economic", "economic layer remains active after the layer menu refresh")

	# Overlay consumes touches so its controls cannot accidentally pan the underlying map.
	var router := map.get("_gesture_router") as Node
	_check(is_instance_valid(router), "touch gesture router remains active with the information system")
	if is_instance_valid(router):
		var overlay_center: Vector2 = info_overlay.get_global_rect().get_center()
		_check(router.call("is_pointer_over_ui", overlay_center), "information modal is registered as a touch-gesture exclusion")
	live_world.call("_close_info_panel")
	_check(not info_overlay.visible, "Close action dismisses the information panel")
	_check(not WorldGeneratorScript.is_inside_world(map.get("_live_world_selected_cell")), "closing entity detail clears the map selection highlight")

	# Button and modal layout must remain inside both landscape and portrait viewports.
	await get_tree().process_frame
	var top_panel := live_world.find_child("LiveWorldStatusPanel", true, false) as Control
	_check(top_panel.get_global_rect().position.x >= -1.0 and top_panel.get_global_rect().end.x <= get_viewport().get_visible_rect().size.x + 1.0, "top HUD remains inside the viewport after adding information controls")
	var kingdom_button_rect: Rect2 = kingdoms_button.get_global_rect()
	var layers_button_rect: Rect2 = layers_button.get_global_rect()
	_check(kingdom_button_rect.end.x <= layers_button_rect.position.x + 1.0 or kingdom_button_rect.position.y > layers_button_rect.position.y, "Kingdoms and Layers controls do not overlap in the responsive top HUD")
	live_world.call("_open_layers_panel")
	await get_tree().process_frame
	var panel_rect: Rect2 = live_world.get("_info_panel").get_global_rect()
	var viewport_rect := get_viewport().get_visible_rect()
	_check(panel_rect.position.x >= 0.0 and panel_rect.position.y >= 0.0 and panel_rect.end.x <= viewport_rect.size.x + 1.0 and panel_rect.end.y <= viewport_rect.size.y + 1.0, "information panel remains inside the viewport")

	live_world.queue_free()
	await get_tree().process_frame
	if _failures > 0:
		printerr("Live World information panel tests failed: %d / %d" % [_failures, _checks])
		get_tree().quit(1)
	else:
		print("All Live World information panel checks passed. (%d assertions)" % _checks)
		get_tree().quit(0)
