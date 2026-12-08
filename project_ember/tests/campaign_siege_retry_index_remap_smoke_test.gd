extends SceneTree

const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const World = preload("res://scripts/world_generator.gd")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("TEST FAILED: " + message)


func _make_kingdom(id: int, retry_key: String, retry_after: int) -> Dictionary:
	return {
		"id": id,
		"war_target_kingdom_id": -99,
		"war_target_kind": "",
		"war_target_city_index": -1,
		"war_target_key": "",
		"siege_retry_target_key": retry_key,
		"siege_retry_after_turn": retry_after,
	}


func _run() -> void:
	var removed_cell := Vector2i(2, 1)
	var kingdoms: Array[Dictionary] = [
		_make_kingdom(0, "1:3", 18),
		_make_kingdom(1, "1:1", 21),
		_make_kingdom(2, "2:3", 24),
		_make_kingdom(3, "1:0", 27),
		_make_kingdom(4, "-1:2", 30),
		_make_kingdom(5, "-1:1", 33),
	]
	KingdomAI.remap_war_city_orders_after_city_removal(kingdoms, 1, 1, removed_cell)
	_check(str(kingdoms[0].get("siege_retry_target_key", "")) == "1:2", "retry target after removed index shifts down by one")
	_check(int(kingdoms[0].get("siege_retry_after_turn", 0)) == 18, "remapping preserves the original retry cooldown turn")
	_check(str(kingdoms[1].get("siege_retry_target_key", "")) == "", "retry target pointing at the removed city is cleared")
	_check(int(kingdoms[1].get("siege_retry_after_turn", -1)) == 0, "cooldown is cleared together with a removed retry target")
	_check(str(kingdoms[2].get("siege_retry_target_key", "")) == "2:3", "retry targets belonging to another defender remain unchanged")
	_check(str(kingdoms[3].get("siege_retry_target_key", "")) == "1:0", "retry targets before the removed index remain unchanged")
	_check(int(kingdoms[2].get("siege_retry_after_turn", 0)) == 24, "unrelated cooldown turn remains unchanged")
	KingdomAI.remap_war_city_orders_after_city_removal(kingdoms, -1, 1, removed_cell)
	_check(str(kingdoms[4].get("siege_retry_target_key", "")) == "-1:1", "player-city retry target follows index compaction")
	_check(int(kingdoms[4].get("siege_retry_after_turn", 0)) == 30, "player-city retry cooldown retains its expiry turn")
	_check(str(kingdoms[5].get("siege_retry_target_key", "")) == "", "retry target for a removed player city is cleared")
	_check(int(kingdoms[5].get("siege_retry_after_turn", -1)) == 0, "removed player-city retry cooldown is reset")
	await _finish()


func _finish() -> void:
	var audio := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio) and audio.has_method("_shutdown_audio"):
		audio.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	print("CAMPAIGN_SIEGE_RETRY_INDEX_REMAP_SUMMARY checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
