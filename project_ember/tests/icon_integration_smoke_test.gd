extends SceneTree

const IconCatalogScript = preload("res://scripts/game_icon_catalog.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _is_valid_texture(texture: Texture2D) -> bool:
	return texture != null and texture.get_width() > 0 and texture.get_height() > 0


func _run() -> void:
	_check(_is_valid_texture(IconCatalogScript.resource_icon("gold")), "Gridwright gold icon resolves")
	_check(_is_valid_texture(IconCatalogScript.resource_icon("food")), "Gridwright food icon resolves")
	_check(_is_valid_texture(IconCatalogScript.resource_icon("production")), "production uses the supplied build icon")
	_check(_is_valid_texture(IconCatalogScript.command_icon("attack")), "Gridwright attack command icon resolves")

	for role_id in ["melee", "ranged", "spear", "cavalry", "worker", "settler"]:
		_check(_is_valid_texture(IconCatalogScript.unit_icon(role_id)), "unit icon resolves for %s" % role_id)

	for building_id in ["farm", "market", "workshop", "barracks", "archery_range", "stable"]:
		_check(_is_valid_texture(IconCatalogScript.building_icon(building_id)), "building icon resolves for %s" % building_id)

	for settlement_id in ["castle_blue", "castle_red", "town", "village"]:
		_check(_is_valid_texture(IconCatalogScript.settlement_icon(settlement_id)), "compact map icon resolves for %s" % settlement_id)
		_check(_is_valid_texture(IconCatalogScript.settlement_icon(settlement_id, true)), "high-resolution map icon resolves for %s" % settlement_id)

	_check(_is_valid_texture(IconCatalogScript.map_marker_icon("crossed_swords")), "Pixel Fantasy army marker icon resolves")

	var faction_people := ["riverfolk", "stoneborn", "steppe_clans", "woodland_kin"]
	var player_standard_ids: Dictionary = {}
	var capital_sprite_ids: Dictionary = {}
	var town_sprite_ids: Dictionary = {}
	for people_id in faction_people:
		var capital_icon := IconCatalogScript.faction_settlement_icon(people_id, true)
		var town_icon := IconCatalogScript.faction_settlement_icon(people_id, false)
		var standard_icon := IconCatalogScript.faction_standard_icon(people_id)
		_check(_is_valid_texture(capital_icon), "faction capital building resolves for %s" % people_id)
		_check(_is_valid_texture(town_icon), "faction town building resolves for %s" % people_id)
		if _is_valid_texture(capital_icon):
			_check(not capital_sprite_ids.has(capital_icon.get_instance_id()), "capital building silhouette is unique for %s" % people_id)
			capital_sprite_ids[capital_icon.get_instance_id()] = true
		if _is_valid_texture(town_icon):
			_check(not town_sprite_ids.has(town_icon.get_instance_id()), "town building silhouette is unique for %s" % people_id)
			town_sprite_ids[town_icon.get_instance_id()] = true
		_check(_is_valid_texture(standard_icon), "distinct 16x32 player heraldic standard resolves for %s" % people_id)
		if _is_valid_texture(standard_icon):
			_check(standard_icon.get_width() == 16 and standard_icon.get_height() == 32, "player standard preserves its 16x32 pixel ratio for %s" % people_id)
			player_standard_ids[standard_icon.get_instance_id()] = true

	var ai_standard_ids: Dictionary = {}
	for kingdom_index in range(9):
		var ai_standard := IconCatalogScript.kingdom_standard_icon(kingdom_index)
		_check(_is_valid_texture(ai_standard), "AI kingdom %d heraldic standard resolves" % kingdom_index)
		if _is_valid_texture(ai_standard):
			_check(ai_standard.get_width() == 16 and ai_standard.get_height() == 32, "AI kingdom %d standard preserves native ratio" % kingdom_index)
			_check(not ai_standard_ids.has(ai_standard.get_instance_id()), "AI kingdom %d has a unique standard" % kingdom_index)
			_check(not player_standard_ids.has(ai_standard.get_instance_id()), "AI kingdom %d standard differs from player-culture standards" % kingdom_index)
			ai_standard_ids[ai_standard.get_instance_id()] = true

	var expected_location_sizes := {
		"ancient_ruins": Vector2i(32, 32), "monster_lair": Vector2i(32, 32),
		"abandoned_mine": Vector2i(32, 32), "forgotten_shrine": Vector2i(32, 32),
		"mercenary_camp": Vector2i(32, 32), "leyline_nexus": Vector2i(32, 32),
	}
	for location_id in expected_location_sizes:
		var location_icon := IconCatalogScript.world_location_icon(location_id)
		_check(_is_valid_texture(location_icon), "neutral location icon resolves for %s" % location_id)
		if _is_valid_texture(location_icon):
			var location_size := Vector2i(location_icon.get_width(), location_icon.get_height())
			_check(location_size == expected_location_sizes[location_id], "neutral location icon keeps its native atlas dimensions: %s" % location_id)
		_check(_is_valid_texture(IconCatalogScript.neutral_guard_icon(location_id)), "neutral guardian portrait resolves for %s" % location_id)

	var expected_improvement_sizes := {
		"farm_plot": Vector2i(32, 32), "trade_post": Vector2i(32, 32),
		"woodland_camp": Vector2i(40, 40), "stone_quarry": Vector2i(24, 20),
		"watchtower": Vector2i(32, 64), "arcane_conduit": Vector2i(32, 32),
	}
	for improvement_id in expected_improvement_sizes:
		var improvement_icon := IconCatalogScript.province_improvement_icon(improvement_id)
		_check(_is_valid_texture(improvement_icon), "province improvement map icon resolves for %s" % improvement_id)
		if _is_valid_texture(improvement_icon):
			var improvement_size := Vector2i(improvement_icon.get_width(), improvement_icon.get_height())
			_check(improvement_size == expected_improvement_sizes[improvement_id], "province icon keeps its native atlas dimensions: %s" % improvement_id)

	_check(IconCatalogScript.resource_icon("wood") == null, "unimplemented resources are not shown as real campaign stocks")
	_check(IconCatalogScript.unit_icon("unknown") == null, "unknown unit roles safely return no icon")

	if _failures > 0:
		printerr("Icon integration tests failed: %d" % _failures)
		quit(1)
	else:
		print("All icon integration smoke tests passed.")
		quit(0)
