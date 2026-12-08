extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _failures := 0
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	_checks += 1
	print(("PASS: " if condition else "FAIL: ") + label)
	if not condition:
		_failures += 1

func _make_state() -> Variant:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(false, 420042)
	return state

func _find_far_cell(state: Variant) -> Vector2i:
	for radius in range(3, 12):
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var cell: Vector2i = state.player_cell + Vector2i(q, r)
				if WorldGeneratorScript.is_inside_world(cell) and WorldGeneratorScript.hex_distance(state.player_cell, cell) >= 3:
					return cell
	return Vector2i(9999, 9999)

func _run() -> void:
	# Direct begin_battle call must not bypass estimator's alive guard.
	var dead_state: Variant = _make_state()
	var dead_kingdom: Dictionary = dead_state.kingdoms[0]
	dead_kingdom["alive"] = false
	dead_kingdom["army"] = [{"role":"melee", "health":100.0}]
	dead_kingdom["army_cell"] = WorldGeneratorScript.cell_to_array(dead_state.player_cell + Vector2i(1, 0))
	dead_state.kingdoms[0] = dead_kingdom
	var dead_battle_started: bool = dead_state.begin_battle("", 0)
	_check(not dead_battle_started, "direct field-battle entry rejects an eliminated kingdom with stale army data")
	_check(not dead_state.battle_in_progress, "rejected eliminated target does not enter battle state")
	dead_state.free()

	# Vassal treaty must not be overwritten by direct entry.
	var vassal_state: Variant = _make_state()
	var vassal_kingdom: Dictionary = vassal_state.kingdoms[0]
	vassal_kingdom["army"] = [{"role":"melee", "health":100.0}]
	vassal_kingdom["army_cell"] = WorldGeneratorScript.cell_to_array(vassal_state.player_cell + Vector2i(1, 0))
	vassal_state.kingdoms[0] = vassal_kingdom
	DiplomacyCatalogScript.set_treaty(vassal_state.diplomacy_relations, -1, 0, "vassal", vassal_state.turn_number, 5)
	var vassal_battle_started: bool = vassal_state.begin_battle("", 0)
	var vassal_record: Dictionary = DiplomacyCatalogScript.get_record(vassal_state.diplomacy_relations, -1, 0)
	_check(not vassal_battle_started, "direct field-battle entry rejects an active vassal treaty")
	_check(str(vassal_record.get("treaty", "")) == "vassal", "rejected vassal attack preserves the treaty")
	vassal_state.free()

	# Non-adjacent target must not begin battle or declare war.
	var distant_state: Variant = _make_state()
	var distant_kingdom: Dictionary = distant_state.kingdoms[0]
	var far_cell := _find_far_cell(distant_state)
	distant_kingdom["army"] = [{"role":"melee", "health":100.0}]
	distant_kingdom["army_cell"] = WorldGeneratorScript.cell_to_array(far_cell)
	distant_state.kingdoms[0] = distant_kingdom
	DiplomacyCatalogScript.set_treaty(distant_state.diplomacy_relations, -1, 0, "peace", distant_state.turn_number)
	var distant_battle_started: bool = distant_state.begin_battle("", 0)
	var distant_record: Dictionary = DiplomacyCatalogScript.get_record(distant_state.diplomacy_relations, -1, 0)
	_check(WorldGeneratorScript.hex_distance(distant_state.player_cell, far_cell) > 1, "distance fixture places the enemy beyond field-battle range")
	_check(not distant_battle_started, "direct field-battle entry rejects a non-adjacent army")
	_check(not distant_state.battle_in_progress, "rejected distant target does not enter battle state")
	_check(str(distant_record.get("treaty", "")) == "peace", "rejected distant attack does not declare war")
	distant_state.free()

	var audio := root.get_node_or_null("AudioManager")
	if audio != null and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	print("FIELD_BATTLE_GUARD_PROBE checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
