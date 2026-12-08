extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")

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


func _ids_are_unique(records: Array[Dictionary]) -> bool:
	var seen: Dictionary = {}
	for record in records:
		var record_id := str(record.get("id", ""))
		if record_id.is_empty() or seen.has(record_id):
			return false
		seen[record_id] = true
	return true


func _run() -> void:
	var state := CampaignStateScript.new()
	var hero_fallback := state._make_hero_record("Правитель", "Правитель")
	hero_fallback["id"] = "hero_ruler"
	hero_fallback["kind"] = "ruler"

	var loaded_heroes: Array[Dictionary] = state._read_hero_roster([
		{"id": "hero_legacy_1", "name": "Первый герой", "title": "Лорд"},
		{"id": "hero_legacy_1", "name": "Второй герой", "title": "Лорд"},
		{"id": "hero_ruler", "name": "Правитель", "title": "Правитель"},
	], hero_fallback)
	_check(loaded_heroes.size() == 3, "hero roster keeps all valid records while repairing duplicate IDs")
	_check(_ids_are_unique(loaded_heroes), "hero roster IDs remain unique even when legacy fallback ID is already occupied")
	_check(str(loaded_heroes[0].get("name", "")) == "Первый герой", "first hero keeps its original ID and identity")
	_check(str(loaded_heroes[1].get("name", "")) == "Второй герой", "second hero is retained after duplicate-ID repair")

	state.hero_roster = loaded_heroes
	var legacy_army_units: Array[Dictionary] = state._make_starting_army()
	var army_fallback := {
		"id": "army_primary",
		"name": "Первая армия",
		"cell": [0, 0],
		"units": legacy_army_units,
		"hero_id": "hero_ruler",
		"upgrades": {},
		"moves_left": 1,
	}
	var loaded_armies: Array[Dictionary] = state._read_player_armies([
		{"id": "army_legacy_1", "name": "Первая", "cell": [0, 0], "units": legacy_army_units, "hero_id": "hero_legacy_1"},
		{"id": "army_legacy_1", "name": "Вторая", "cell": [1, 0], "units": legacy_army_units, "hero_id": "hero_legacy_2"},
		{"id": "army_primary", "name": "Третья", "cell": [2, 0], "units": legacy_army_units, "hero_id": "hero_ruler"},
	], army_fallback)
	_check(loaded_armies.size() == 3, "army loader retains all valid army records")
	_check(_ids_are_unique(loaded_armies), "army IDs remain unique even when fallback ID is already occupied")
	_check(str(loaded_armies[0].get("name", "")) == "Первая", "first army keeps its original record")
	_check(str(loaded_armies[1].get("name", "")) == "Вторая", "second army is retained after duplicate-ID repair")
	_check(str(loaded_armies[2].get("id", "")) == "army_primary", "stable primary army ID remains unchanged")

	state.free()
	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures == 0:
		print("All %d campaign entity ID normalization checks passed." % _checks)
	else:
		push_error("Campaign entity ID normalization failed: %d/%d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
