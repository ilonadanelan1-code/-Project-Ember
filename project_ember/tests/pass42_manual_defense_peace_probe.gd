extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

func _initialize() -> void:
	call_deferred("_run")

func _force(count: int) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	for _i in range(count):
		units.append({"role":"melee", "health":100.0, "experience":0})
	return units

func _run() -> void:
	var state := CampaignStateScript.new()
	root.add_child(state)
	state.new_campaign(true, 420043)
	state.city_defense_mode = "manual"
	state.city_garrison = _force(3)
	state._save_active_city()
	var attacker: Dictionary = state.kingdoms[0]
	attacker["alive"] = true
	attacker["army"] = _force(4)
	attacker["army_cell"] = WorldGeneratorScript.cell_to_array(state.city_cell + Vector2i(1, 0))
	attacker["pending_player_siege"] = {"city_index":0, "turn":state.turn_number, "cell":WorldGeneratorScript.cell_to_array(state.city_cell)}
	state.kingdoms[0] = attacker
	DiplomacyCatalogScript.set_treaty(state.diplomacy_relations, -1, 0, "peace", state.turn_number)
	state._clear_player_ai_peace_siege_state(0)
	var before_pending: bool = state.kingdoms[0].has("pending_player_siege")
	var started: bool = state.resume_pending_player_city_defense_battle()
	print("RESULT pending_after_peace=%s battle_started=%s battle_in_progress=%s" % [str(before_pending), str(started), str(state.battle_in_progress)])
	var audio := root.get_node_or_null("AudioManager")
	if audio != null and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	state.free()
	quit(0)
