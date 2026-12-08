extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _force(count: int) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	for _index in range(count):
		units.append({"role": "melee", "health": 100.0, "experience": 0})
	return units


func _make_state(test_seed: int) -> Variant:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false, test_seed)
	return state


func _configure_target(state: Variant, target_cell: Vector2i, alive: bool = true) -> void:
	var target: Dictionary = state.kingdoms[0]
	target["alive"] = alive
	target["army"] = _force(3)
	target["army_cell"] = WorldGeneratorScript.cell_to_array(target_cell)
	state.kingdoms[0] = target


func _get_treaty(state: Variant) -> String:
	var record: Dictionary = DiplomacyCatalogScript.get_record(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0)
	return str(record.get("treaty", "peace"))


func _shutdown_audio() -> void:
	var audio := root.get_node_or_null("AudioManager")
	if audio != null and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout


func _run() -> void:
	_test_dead_target_rejected_before_war()
	_test_vassal_and_truce_guards_are_preserved()
	_test_distant_target_rejected_without_war()
	_test_invalid_target_position_rejected()
	_test_adjacent_peace_target_can_start_war()
	_test_manual_city_defense_rejects_invalid_coordinates()
	_test_manual_city_defense_requires_active_war()
	await _shutdown_audio()
	print("CAMPAIGN_BATTLE_ENTRY_GUARDS checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_dead_target_rejected_before_war() -> void:
	var state: Variant = _make_state(420042)
	_configure_target(state, state.player_cell + Vector2i(1, 0), false)
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "peace", state.turn_number)
	_check(not bool(state.get_battle_estimate(0).get("available", false)), "battle estimator rejects an eliminated kingdom with stale army data")
	_check(not state.begin_battle("", 0), "direct tactical entry rejects an eliminated kingdom")
	_check(not bool(state.resolve_battle_automatically(0).get("success", false)), "automatic battle rejects an eliminated kingdom")
	_check(not state.battle_in_progress, "rejected eliminated target never enters battle state")
	_check(_get_treaty(state) == "peace", "rejected eliminated target does not declare war")
	state.free()


func _test_vassal_and_truce_guards_are_preserved() -> void:
	var vassal_state: Variant = _make_state(420043)
	_configure_target(vassal_state, vassal_state.player_cell + Vector2i(1, 0))
	DiplomacyCatalogScript.set_treaty(vassal_state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "vassal", vassal_state.turn_number, 5)
	_check(not vassal_state.begin_battle("", 0), "direct tactical entry rejects an active vassal treaty")
	_check(_get_treaty(vassal_state) == "vassal", "rejected vassal attack preserves the vassal treaty")
	vassal_state.free()

	var truce_state: Variant = _make_state(420044)
	_configure_target(truce_state, truce_state.player_cell + Vector2i(1, 0))
	DiplomacyCatalogScript.set_treaty(truce_state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "peace", truce_state.turn_number)
	var record: Dictionary = DiplomacyCatalogScript.get_record(truce_state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0)
	record["truce_until"] = truce_state.turn_number + 3
	DiplomacyCatalogScript.set_record(truce_state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, record)
	_check(not truce_state.begin_battle("", 0), "direct tactical entry rejects an active truce")
	_check(_get_treaty(truce_state) == "peace", "rejected attack during truce does not declare war")
	truce_state.free()


func _test_distant_target_rejected_without_war() -> void:
	var state: Variant = _make_state(420045)
	var distant_cell: Vector2i = state.player_cell + Vector2i(5, 0)
	_configure_target(state, distant_cell)
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "peace", state.turn_number)
	_check(WorldGeneratorScript.hex_distance(state.player_cell, distant_cell) > 1, "distance fixture places the enemy beyond field-battle range")
	_check(not bool(state.get_battle_estimate(0).get("available", false)), "battle estimator rejects a distant field army")
	_check(not state.begin_battle("", 0), "direct tactical entry rejects a non-adjacent field army")
	_check(not bool(state.resolve_battle_automatically(0).get("success", false)), "automatic battle rejects a non-adjacent field army")
	_check(not state.battle_in_progress, "rejected distant target never enters battle state")
	_check(_get_treaty(state) == "peace", "rejected distant attack does not declare war")
	state.free()


func _test_invalid_target_position_rejected() -> void:
	var state: Variant = _make_state(420048)
	_configure_target(state, Vector2i(9999, 9999))
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "peace", state.turn_number)
	_check(not bool(state.get_battle_estimate(0).get("available", false)), "battle estimator rejects an enemy army with invalid saved coordinates")
	_check(not state.begin_battle("", 0), "direct tactical entry rejects an enemy army outside the world")
	_check(not bool(state.resolve_battle_automatically(0).get("success", false)), "automatic battle rejects an enemy army outside the world")
	_check(not state.battle_in_progress, "invalid enemy position never enters battle state")
	_check(_get_treaty(state) == "peace", "invalid enemy position does not declare war")
	state.free()


func _test_adjacent_peace_target_can_start_war() -> void:
	var state: Variant = _make_state(420046)
	_configure_target(state, state.player_cell + Vector2i(1, 0))
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "peace", state.turn_number)
	_check(bool(state.get_battle_estimate(0).get("available", false)), "adjacent field battle remains available after peace")
	_check(state.begin_battle("", 0), "valid adjacent attack can still start a tactical battle")
	_check(state.battle_in_progress, "valid attack enters tactical battle state")
	_check(_get_treaty(state) == "war", "valid field attack declares war exactly when battle begins")
	state.free()


func _test_manual_city_defense_rejects_invalid_coordinates() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(true, 420049)
	state.city_defense_mode = "manual"
	var invalid_cell := Vector2i(9999, 9999)
	var city: Dictionary = state.cities[0]
	city["cell"] = WorldGeneratorScript.cell_to_array(invalid_cell)
	city["garrison"] = _force(3)
	state.cities[0] = city
	var attacker: Dictionary = state.kingdoms[0]
	attacker["army"] = _force(4)
	attacker["army_cell"] = WorldGeneratorScript.cell_to_array(invalid_cell)
	state.kingdoms[0] = attacker
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "war", state.turn_number)
	_check(not state.begin_player_city_defense_battle(0, 0), "manual city defense rejects matching but out-of-world city and attacker coordinates")
	_check(not state.battle_in_progress, "invalid city-defense coordinates never enter tactical battle state")
	state.free()


func _test_manual_city_defense_requires_active_war() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(true, 420047)
	state.city_defense_mode = "manual"
	state.city_garrison = _force(3)
	state._save_active_city()
	var attacker: Dictionary = state.kingdoms[0]
	attacker["army"] = _force(4)
	attacker["army_cell"] = WorldGeneratorScript.cell_to_array(state.city_cell + Vector2i(1, 0))
	attacker["pending_player_siege"] = {"city_index": 0, "turn": state.turn_number, "cell": WorldGeneratorScript.cell_to_array(state.city_cell)}
	state.kingdoms[0] = attacker
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "peace", state.turn_number)
	state._clear_player_ai_peace_siege_state(0)
	_check(not state.kingdoms[0].has("pending_player_siege"), "peace cleanup removes a stale manual-defense handoff even without a detailed war order")
	attacker = state.kingdoms[0]
	attacker["pending_player_siege"] = {"city_index": 0, "turn": state.turn_number, "cell": WorldGeneratorScript.cell_to_array(state.city_cell)}
	state.kingdoms[0] = attacker
	_check(not state.resume_pending_player_city_defense_battle(), "manual defense cannot resume from a stale pending siege during peace")
	_check(not state.kingdoms[0].has("pending_player_siege"), "stale pending siege is discarded when peace is detected")
	_check(not state.begin_player_city_defense_battle(0, 0), "direct manual-defense entry rejects an attacker during peace")
	_check(not state.battle_in_progress, "rejected peacetime siege does not enter battle state")
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, 0, "war", state.turn_number)
	attacker = state.kingdoms[0]
	attacker["pending_player_siege"] = {"city_index": 0, "turn": state.turn_number, "cell": WorldGeneratorScript.cell_to_array(state.city_cell)}
	state.kingdoms[0] = attacker
	_check(state.resume_pending_player_city_defense_battle(), "a pending manual defense still opens during an active war")
	_check(state.battle_in_progress, "valid wartime manual defense enters tactical battle state")
	state.free()
