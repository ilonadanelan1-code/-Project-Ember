extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const FactionCatalog = preload("res://scripts/faction_catalog.gd")
const WorldGenerator = preload("res://scripts/world_generator.gd")

var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)

func _roles(garrison: Array) -> String:
	var role_names: Array[String] = []
	for unit in garrison:
		role_names.append(str(unit.get("role", "")))
	return ",".join(role_names)

func _log_garrison(state: Node, stage: String, kingdom_id: int, city_name: String, garrison: Array) -> void:
	print("CAPITAL_GARRISON_TRACE|stage=%s|seed=%d|difficulty=%s|kingdom_id=%d|city=%s|count=%d|roles=%s" % [
		stage, int(state.get("world_seed")), str(state.get("difficulty_id")), kingdom_id,
		city_name, garrison.size(), _roles(garrison),
	])

func _run() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	var seed_value := 842173
	state.prepare_new_campaign(false, "large", "veteran", seed_value)
	var faction_applied: bool = state.apply_player_faction(FactionCatalog.get_default_selection())
	state.set("_prevent_save_overwrite", true)
	_check(faction_applied, "Veteran diagnostic campaign initializes")
	var capital_kingdom: Dictionary = state.kingdoms[0]
	var capital_cities: Array = capital_kingdom.get("cities", [])
	var capital: Dictionary = capital_cities[0]
	capital_kingdom["army_cell"] = WorldGenerator.cell_to_array(state.player_cell + Vector2i(1, 0))
	state.kingdoms[0] = capital_kingdom
	var initial_garrison: Array = capital.get("garrison", [])
	_log_garrison(state, "new_campaign", 0, str(capital.get("name", "Capital")), initial_garrison)
	_check(initial_garrison.size() == 3, "new campaign diagnostic sees the Veteran three-unit garrison")
	_log_garrison(state, "before_field_battle", 0, str(capital.get("name", "Capital")), initial_garrison)
	_check(state.begin_battle("", 0), "field battle can be started for the diagnostic")
	var no_enemy_survivors: Array[Dictionary] = []
	var player_survivors: Array[Dictionary] = state.player_units.duplicate(true)
	var initial_enemy_count := state.enemy_units.size()
	state.complete_battle(player_survivors, no_enemy_survivors, true, {
		"player_losses": 0, "enemy_losses": initial_enemy_count,
		"player_kills": initial_enemy_count, "player_damage": 400.0,
	})
	capital_kingdom = state.kingdoms[0]
	capital_cities = capital_kingdom.get("cities", [])
	capital = capital_cities[0]
	var after_field_garrison: Array = capital.get("garrison", [])
	_check(after_field_garrison.size() == 3, "defeating the field army leaves the city garrison intact")
	var capital_cell := WorldGenerator.array_to_cell(capital.get("cell", []))
	state.player_cell = capital_cell + Vector2i(-1, 0)
	state.call("_sync_selected_player_army_from_legacy")
	_log_garrison(state, "before_siege", 0, str(capital.get("name", "Capital")), after_field_garrison)
	_check(state.begin_city_battle(0, 0), "city siege starts only after the field army is gone and the player is adjacent")
	player_survivors = state.player_units.duplicate(true)
	state.complete_battle(player_survivors, no_enemy_survivors, true, {
		"player_losses": 0, "enemy_losses": 3, "player_kills": 3, "player_damage": 420.0,
	})
	_check(not state.cities.is_empty(), "successful siege transfers the capital to the player")
	var captured_city: Dictionary = state.cities.back()
	var captured_garrison: Array = captured_city.get("garrison", [])
	_log_garrison(state, "after_capture", 0, str(captured_city.get("name", "Captured city")), captured_garrison)
	_check(captured_garrison.is_empty(), "defeated city garrison is not transferred as surviving defenders")
	_check(not bool(state.battle_in_progress), "diagnostic battle sequence returns to campaign state")
	state.free()
	var audio := root.get_node_or_null("AudioManager")
	if audio != null and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures == 0:
		print("All four capital garrison diagnostic stages passed.")
	else:
		push_error("Capital garrison trace failed: %d checks." % _failures)
	quit(0 if _failures == 0 else 1)
