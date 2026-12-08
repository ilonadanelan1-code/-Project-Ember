extends SceneTree

const SiegeCatalog = preload("res://scripts/city_siege_catalog.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")

var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_wall_levels_and_legacy_defaults()
	_test_siege_progress_is_deterministic()
	_test_contested_siege_preserves_owner_and_progress()
	_test_walls_slow_siege()
	_test_relief_and_tribute()
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager) and audio_manager.has_method("_shutdown_audio"):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures.is_empty():
		print("CITY SIEGE SMOKE TEST: %d checks passed" % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("CITY SIEGE SMOKE TEST: %d checks, %d failures" % [_checks, _failures.size()])
		quit(1)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(label)


func _test_wall_levels_and_legacy_defaults() -> void:
	_expect(SiegeCatalog.get_wall_level({"population": 5, "buildings": []}) == 0, "Legacy city has no walls by default")
	_expect(SiegeCatalog.get_wall_level({"population": 7, "buildings": ["walls"]}) == 0, "Walls remain inactive below city level 2")
	_expect(SiegeCatalog.get_wall_level({"population": 8, "buildings": ["walls"]}) == 1, "First wall level is enabled at city level 2")
	_expect(SiegeCatalog.get_wall_level({"population": 14, "buildings": ["walls"], "building_levels": {"walls": 2}}) == 2, "Second wall level follows city level 3 availability")
	_expect(SiegeCatalog.get_wall_level({"population": 14, "buildings": ["walls"], "building_levels": {"walls": 3}}) == 3, "Third wall level is read from the building upgrade")
	_expect(SiegeCatalog.normalize_siege_state({}).is_empty(), "Old save without siege state loads as no siege")
	_expect(SiegeCatalog.normalize_siege_state({"attacker_id": -1, "progress": 50.0}).is_empty(), "Malformed siege state defaults safely")
	_expect(not SiegeCatalog.normalize_siege_state({"attacker_id": SiegeCatalog.PLAYER_ATTACKER_ID, "started_turn": 2, "progress": 0.0, "ticks": 0}).is_empty(), "Player-led siege uses a supported stable attacker ID")
	var player_siege := SiegeCatalog.normalize_siege_state({"attacker_id": SiegeCatalog.PLAYER_ATTACKER_ID, "attacker_army_id": "army_02", "started_turn": 2, "progress": 0.0, "ticks": 0})
	_expect(str(player_siege.get("attacker_army_id", "")) == "army_02", "Player-led siege preserves the owning player army ID")


func _test_siege_progress_is_deterministic() -> void:
	var unit := {"role": UnitCatalog.ROLE_MELEE, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE), "experience": 0}
	var force: Array = [unit.duplicate(true), unit.duplicate(true), unit.duplicate(true)]
	var city_a := {"population": 8, "food": 20, "gold": 10, "buildings": [], "garrison": [unit.duplicate(true)], "siege_state": {}}
	var city_b: Dictionary = city_a.duplicate(true)
	var result_a := SiegeCatalog.advance_siege(city_a, 1, 4, SiegeCatalog.get_force_strength(force), SiegeCatalog.get_force_strength(city_a["garrison"]), 0, 0.0)
	var result_b := SiegeCatalog.advance_siege(city_b, 1, 4, SiegeCatalog.get_force_strength(force), SiegeCatalog.get_force_strength(city_b["garrison"]), 0, 0.0)
	_expect(is_equal_approx(float(result_a.get("progress", -1.0)), float(result_b.get("progress", -2.0))), "Same seed-state inputs produce the same siege progress")
	_expect(int(result_a.get("ticks", 0)) == 1, "First siege tick is counted")
	var duplicate_turn := SiegeCatalog.advance_siege(city_a, 1, 4, SiegeCatalog.get_force_strength(force), SiegeCatalog.get_force_strength(city_a["garrison"]), 0, 0.0)
	_expect(int(duplicate_turn.get("ticks", 0)) == 1, "Repeated processing in the same turn does not double-advance")


func _test_contested_siege_preserves_owner_and_progress() -> void:
	var city := {
		"food": 20,
		"gold": 0,
		"siege_state": {
			"attacker_id": 1,
			"started_turn": 2,
			"last_progress_turn": 3,
			"progress": 46.0,
			"ticks": 2,
			"wall_level": 0,
		},
	}
	var contested := SiegeCatalog.advance_siege(city, 2, 4, 3.0, 1.0, 0, 0.0)
	_expect(str(contested.get("outcome", "")) == "contested", "A second attacking faction cannot take over an active siege")
	_expect(int(contested.get("attacker_id", -99)) == 1, "Contested siege reports the original owner")
	var preserved: Dictionary = city.get("siege_state", {})
	_expect(int(preserved.get("attacker_id", -99)) == 1, "Contested attempt does not replace the owning faction")
	_expect(is_equal_approx(float(preserved.get("progress", -1.0)), 46.0), "Contested attempt does not reset siege progress")
	_expect(int(preserved.get("ticks", -1)) == 2 and int(preserved.get("last_progress_turn", -1)) == 3, "Contested attempt does not advance or rewrite siege timing")
	var owner_result := SiegeCatalog.advance_siege(city, 1, 4, 3.0, 1.0, 0, 0.0)
	_expect(str(owner_result.get("outcome", "")) == "active", "Original siege owner can continue the siege")
	_expect(int(owner_result.get("ticks", 0)) == 3 and float(owner_result.get("progress", 0.0)) > 46.0, "Original siege owner continues existing progress instead of restarting")
	var player_city := {"food": 20, "gold": 0, "siege_state": {"attacker_id": SiegeCatalog.PLAYER_ATTACKER_ID, "attacker_army_id": "army_primary", "started_turn": 2, "last_progress_turn": 3, "progress": 31.0, "ticks": 2, "wall_level": 0}}
	var ai_contest := SiegeCatalog.advance_siege(player_city, 0, 4, 3.0, 1.0, 0, 0.0)
	var player_state: Dictionary = player_city.get("siege_state", {})
	_expect(str(ai_contest.get("outcome", "")) == "contested" and int(player_state.get("attacker_id", -99)) == SiegeCatalog.PLAYER_ATTACKER_ID, "AI cannot take over a player-led siege")
	_expect(str(player_state.get("attacker_army_id", "")) == "army_primary" and is_equal_approx(float(player_state.get("progress", 0.0)), 31.0), "AI contest preserves the owning player army and its progress")


func _test_walls_slow_siege() -> void:
	var unit := {"role": UnitCatalog.ROLE_MELEE, "health": UnitCatalog.get_max_health(UnitCatalog.ROLE_MELEE), "experience": 0}
	var force: Array = [unit.duplicate(true), unit.duplicate(true), unit.duplicate(true)]
	var open_city := {"population": 14, "food": 20, "buildings": [], "garrison": [unit.duplicate(true)], "siege_state": {}}
	var walled_city := {"population": 14, "food": 20, "buildings": ["walls"], "building_levels": {"walls": 3}, "garrison": [unit.duplicate(true)], "siege_state": {}}
	var strength := SiegeCatalog.get_force_strength(force)
	var open_result := SiegeCatalog.advance_siege(open_city, 1, 2, strength, SiegeCatalog.get_force_strength(open_city["garrison"]), 0, 0.0)
	var wall_level := SiegeCatalog.get_wall_level(walled_city)
	var wall_result := SiegeCatalog.advance_siege(walled_city, 1, 2, strength, SiegeCatalog.get_force_strength(walled_city["garrison"]) * (1.0 + float(wall_level) * SiegeCatalog.WALL_DEFENSE_PER_LEVEL), wall_level, 0.0)
	_expect(wall_level == 3, "Wall level 3 is available at metropolitan level")
	_expect(float(wall_result.get("progress", 100.0)) < float(open_result.get("progress", 0.0)), "Walls reduce siege progress")
	_expect(SiegeCatalog.WALL_DAMAGE_REDUCTION_PER_LEVEL > 0.0, "Walls also have a separate final-assault damage modifier")


func _test_relief_and_tribute() -> void:
	var relieved_city := {
		"food": 20,
		"siege_state": {"attacker_id": 1, "started_turn": 2, "last_progress_turn": 2, "progress": 20.0, "ticks": 1, "wall_level": 0},
	}
	var relief_result := SiegeCatalog.advance_siege(relieved_city, 1, 3, 2.0, 1.0, 0, 1.5)
	_expect(str(relief_result.get("outcome", "")) == "relieved", "Strong allied relief ends the siege")
	_expect(SiegeCatalog.can_accept_tribute({"gold": 100}, 5.0, 2.0, 2, 0), "Tribute is available after minimum siege duration")
	_expect(not SiegeCatalog.can_accept_tribute({"gold": 10}, 5.0, 2.0, 2, 0), "Tribute requires sufficient treasury")
	_expect(SiegeCatalog.get_tribute_amount({"gold": 100}, 1) == SiegeCatalog.SIEGE_TRIBUTE_BASE_AMOUNT + SiegeCatalog.SIEGE_TRIBUTE_WALL_SURCHARGE, "Tribute amount uses central wall surcharge")
