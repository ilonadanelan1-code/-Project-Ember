extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	var empty_campaign := CampaignStateScript.new()
	empty_campaign.new_campaign(false, 120034)
	empty_campaign.kingdoms.clear()
	var live_world_result := LiveWorldSimulatorScript.advance_turn(empty_campaign, {})
	_check(live_world_result is Dictionary, "empty Live World returns a structured result")
	_check(not bool(live_world_result.get("success", true)), "empty Live World is rejected cleanly instead of entering a partial turn")
	_check(str(live_world_result.get("message", "")).contains("десять держав"), "empty Live World exposes a stable Russian diagnostic")

	var empty_kingdoms: Array[Dictionary] = []
	var empty_ai_events: Array[String] = KingdomAIScript.process_turns(
		empty_kingdoms,
		1,
		Vector2i.ZERO,
		[],
		120034
	)
	_check(empty_ai_events.is_empty(), "Kingdom AI handles an empty kingdom list without indexing errors")

	empty_campaign.cities.clear()
	empty_campaign.active_city_id = -1
	empty_campaign._load_active_city()
	_check(empty_campaign.active_city_id == -1, "campaign city loader accepts an empty city list")
	_check(empty_campaign.city_population == 0 and empty_campaign.city_gold == 0, "empty city state receives safe zeroed values")
	empty_campaign.free()

	if _failures > 0:
		printerr("Empty-world simulation smoke tests failed: %d" % _failures)
		quit(1)
	else:
		print("All empty-world simulation smoke tests passed.")
		quit(0)
