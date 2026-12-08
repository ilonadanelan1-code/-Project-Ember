extends Node

const HeroCatalog = preload("res://scripts/live_world_hero_progression_catalog.gd")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const LiveWorldScene = preload("res://scenes/live_world.tscn")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")

var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _sum_skill_ranks(skills: Dictionary) -> int:
	var total := 0
	for skill_id in HeroCatalog.SKILL_IDS:
		total += int(skills.get(skill_id, 0))
	return total


func _run() -> void:
	var tactical_hero := {
		"name": "Тестовый герой",
		"title": "Полководец",
		"level": 27,
		"experience": 83,
		"skill_points": 4,
		"skills": {"leadership": 2, "tactics": 1, "might": 1},
		"health": 210.0,
	}
	var normalized := HeroCatalog.normalize_hero_record(tactical_hero, {"ruler": "Тестовый герой"}, 0, 1)
	var live_progression: Dictionary = normalized.get("live_world_progression", {})
	_check(int(normalized.get("level", 0)) == 27, "Live World migration does not overwrite the tactical hero level")
	_check(int(normalized.get("experience", 0)) == 83, "Live World migration does not overwrite tactical hero experience")
	_check(int(normalized.get("skills", {}).get("leadership", 0)) == 2, "Live World migration preserves the tactical skill tree")
	_check(int(live_progression.get("level", 0)) == 1 and int(live_progression.get("experience", -1)) == 0, "legacy hero records receive an independent level-one Live World progression")
	_check(int(live_progression.get("version", 0)) == HeroCatalog.PROGRESSION_VERSION, "new progression data is versioned independently from campaign saves")
	_check(HeroCatalog.get_next_level_threshold(1) == 100 and HeroCatalog.get_next_level_threshold(2) == 140, "Live World level thresholds use their own tuning formula")

	var choices_a := HeroCatalog.create_skill_choices(7331, 4, 0, "Тестовый герой", 2, {"military": 0, "economic": 0, "diplomatic": 0, "intelligence": 0})
	var choices_b := HeroCatalog.create_skill_choices(7331, 4, 0, "Тестовый герой", 2, {"military": 0, "economic": 0, "diplomatic": 0, "intelligence": 0})
	_check(choices_a.size() == 3, "each even level offers three of the four skill branches")
	_check(choices_a == choices_b, "skill offers are deterministic for the same world seed and hero")

	var level_result := HeroCatalog.grant_experience(
		normalized,
		100,
		"test_level_up",
		"Одержал победу в испытании",
		7331,
		4,
		0,
		{"name": "Тестовая держава", "cities": []},
		{"at_war": true, "war_count": 1, "army_size": 6, "city_count": 1, "gold": 60, "food": 25}
	)
	var level_hero: Dictionary = level_result.get("hero", {})
	var level_state: Dictionary = level_hero.get("live_world_progression", {})
	var level_skills: Dictionary = level_state.get("skills", {})
	_check(int(level_state.get("level", 0)) == 2, "event experience raises the Live World hero to level two")
	_check(_sum_skill_ranks(level_skills) == 1, "the level-up automatically selects one real skill rank")
	var skill_history_value: Variant = level_state.get("skill_choice_history", [])
	var skill_history: Array = skill_history_value if skill_history_value is Array else []
	var level_events_value: Variant = level_result.get("events", [])
	var level_events: Array = level_events_value if level_events_value is Array else []
	_check(skill_history.size() == 1, "skill choice is recorded in the hero history")
	_check(level_events.size() == 1, "level-up produces a hero feed event")
	_check(int(level_hero.get("level", 0)) == 27 and int(level_hero.get("experience", 0)) == 83, "Live World level-up leaves tactical hero progression unchanged")
	var war_choice := HeroCatalog._choose_ai_skill(
		["military", "economic", "diplomatic", "intelligence"],
		{"at_war": true, "war_count": 2, "army_size": 8, "city_count": 2, "gold": 60, "food": 25},
		7331,
		4,
		0,
		"Тестовый герой",
		2
	)
	_check(war_choice == "military", "AI prioritizes military skill while the realm is fighting multiple wars")

	var kingdom_with_city := {
		"cities": [
			{"name": "Богатый город", "gold": 80},
			{"name": "Нуждающийся город", "gold": 8},
		],
	}
	var peaceful_assignment := HeroCatalog.update_ai_assignment(normalized, kingdom_with_city, {"at_war": false, "army_size": 5})
	var peaceful_state: Dictionary = peaceful_assignment.get("live_world_progression", {})
	_check(str(peaceful_state.get("location_type", "")) == "city" and str(peaceful_state.get("location_id", "")) == "1", "peaceful AI assigns its hero to the city with the lowest gold reserve")
	var wartime_assignment := HeroCatalog.update_ai_assignment(normalized, kingdom_with_city, {"at_war": true, "army_size": 5})
	_check(str(wartime_assignment.get("live_world_progression", {}).get("location_type", "")) == "army", "AI transfers its hero to the field army when war requires command")

	var economic_hero := normalized.duplicate(true)
	var economic_state: Dictionary = economic_hero.get("live_world_progression", {}).duplicate(true)
	economic_state["location_type"] = "city"
	economic_state["location_id"] = "1"
	economic_state["skills"] = {"military": 0, "economic": 1, "diplomatic": 0, "intelligence": 0}
	economic_hero["live_world_progression"] = economic_state
	var gold_bonus_total := 0
	var production_bonus_total := 0
	for _turn in range(9):
		var income_result := HeroCatalog.apply_economic_income_bonus(economic_hero, 1, 4.0, 4.0)
		economic_hero = income_result.get("hero", economic_hero)
		gold_bonus_total += int(income_result.get("gold_bonus", 0))
		production_bonus_total += int(income_result.get("production_bonus", 0))
	_check(gold_bonus_total == 1, "fractional economic gold bonuses accumulate into real additional gold")
	_check(production_bonus_total == 1, "fractional economic production bonuses accumulate into real additional production")
	var wrong_city_bonus := HeroCatalog.apply_economic_income_bonus(economic_hero, 0, 100.0, 100.0)
	_check(int(wrong_city_bonus.get("gold_bonus", 0)) == 0 and int(wrong_city_bonus.get("production_bonus", 0)) == 0, "economic hero bonuses apply only to the assigned city")

	var military_hero := normalized.duplicate(true)
	var military_state: Dictionary = military_hero.get("live_world_progression", {}).duplicate(true)
	military_state["location_type"] = "army"
	military_state["skills"] = {"military": 2, "economic": 0, "diplomatic": 0, "intelligence": 0}
	military_hero["live_world_progression"] = military_state
	_check(is_equal_approx(HeroCatalog.get_military_damage_bonus(military_hero, "army"), 0.07), "military skill modifies field army damage")
	_check(is_equal_approx(HeroCatalog.get_military_damage_bonus(military_hero, "city"), 0.0), "military bonus does not leak into an unassigned city")

	var intelligence_hero := normalized.duplicate(true)
	var intelligence_state: Dictionary = intelligence_hero.get("live_world_progression", {}).duplicate(true)
	intelligence_state["location_type"] = "army"
	intelligence_state["skills"] = {"military": 0, "economic": 0, "diplomatic": 0, "intelligence": 1}
	intelligence_hero["live_world_progression"] = intelligence_state
	_check(HeroCatalog.get_intelligence_move_delay_reduction(intelligence_hero) == 1, "first intelligence rank provides a whole-turn movement benefit")
	var diplomat_hero := normalized.duplicate(true)
	var diplomat_state: Dictionary = diplomat_hero.get("live_world_progression", {}).duplicate(true)
	diplomat_state["location_type"] = "city"
	diplomat_state["skills"] = {"military": 0, "economic": 0, "diplomatic": 2, "intelligence": 0}
	diplomat_hero["live_world_progression"] = diplomat_state
	_check(HeroCatalog.get_diplomacy_relation_bonus(diplomat_hero, 1, 4) == 2, "diplomacy skill improves peaceful relations on its deterministic interval")
	_check(HeroCatalog.get_diplomacy_relation_bonus(diplomat_hero, 1, 5) == 0, "diplomatic modifier does not apply outside its interval")

	var captured_seed := -1
	var dead_seed := -1
	for candidate_seed in range(1, 20000):
		var fate_roll := HeroCatalog._stable_roll(candidate_seed, 12, 0, "Тестовый герой", HeroCatalog.FATE_SALT + 3, HeroCatalog.FATE_ROLL_RANGE)
		if fate_roll >= 2350 and fate_roll < 5750 and captured_seed < 0:
			captured_seed = candidate_seed
		if fate_roll < 2350 and dead_seed < 0:
			dead_seed = candidate_seed
		if captured_seed >= 0 and dead_seed >= 0:
			break
	_check(captured_seed >= 0 and dead_seed >= 0, "test fixtures can select deterministic capture and death outcomes")
	if captured_seed >= 0:
		var capture_a := HeroCatalog.resolve_battle_fate(normalized, true, 1, 1.0, captured_seed, 12, 0, 3)
		var capture_b := HeroCatalog.resolve_battle_fate(normalized, true, 1, 1.0, captured_seed, 12, 0, 3)
		var capture_state: Dictionary = capture_a.get("hero", {}).get("live_world_progression", {})
		_check(str(capture_state.get("status", "")) == "captured", "a deterministic losing battle can capture the hero")
		_check(capture_a == capture_b, "hero capture outcome is identical for the same simulation seed")
		var self_capture := HeroCatalog.resolve_battle_fate(normalized, true, 0, 1.0, captured_seed, 12, 0, 3)
		_check(str(self_capture.get("hero", {}).get("live_world_progression", {}).get("status", "")) == "active", "a malformed self-captor ID cannot put a hero into their own realm's prison")
	if dead_seed >= 0:
		var death_result := HeroCatalog.resolve_battle_fate(normalized, true, 1, 1.0, dead_seed, 12, 0, 3)
		_check(str(death_result.get("hero", {}).get("live_world_progression", {}).get("status", "")) == "dead", "a deterministic losing battle can permanently kill the hero")

	var prisoner := normalized.duplicate(true)
	var prisoner_state: Dictionary = prisoner.get("live_world_progression", {}).duplicate(true)
	prisoner_state["status"] = "captured"
	prisoner_state["location_type"] = "prisoner"
	prisoner_state["location_id"] = "1"
	prisoner_state["captor_kingdom_id"] = 1
	prisoner_state["captured_turn"] = 1
	prisoner_state["ransom_cost"] = 100
	prisoner["live_world_progression"] = prisoner_state
	var ransom_seed := -1
	for candidate_seed in range(1, 20000):
		var escape_roll := HeroCatalog._stable_roll(candidate_seed, 12, 0, "Тестовый герой", HeroCatalog.ESCAPE_SALT, HeroCatalog.FATE_ROLL_RANGE)
		var ransom_roll := HeroCatalog._stable_roll(candidate_seed, 12, 0, "Тестовый герой", HeroCatalog.RANSOM_SALT, HeroCatalog.FATE_ROLL_RANGE)
		if escape_roll >= HeroCatalog.PRISONER_ESCAPE_CHANCE_BPS and ransom_roll < HeroCatalog.RANSOM_ATTEMPT_CHANCE_BPS:
			ransom_seed = candidate_seed
			break
	_check(ransom_seed >= 0, "test fixture can select a deterministic ransom payment")
	if ransom_seed >= 0:
		var same_turn_prisoner := prisoner.duplicate(true)
		var same_turn_state: Dictionary = same_turn_prisoner.get("live_world_progression", {}).duplicate(true)
		same_turn_state["captured_turn"] = 12
		same_turn_prisoner["live_world_progression"] = same_turn_state
		var same_turn_world: Array[Dictionary] = [
			{"id": 0, "alive": true, "hero": same_turn_prisoner, "cities": [{"name": "Дом героя", "gold": 500}]},
			{"id": 1, "alive": true, "hero": normalized, "cities": [{"name": "Столица захватчика", "gold": 25}]},
		]
		var same_turn_events := HeroCatalog.process_ransoms(same_turn_world, ransom_seed, 12)
		_check(same_turn_events.is_empty(), "a hero cannot be ransomed during the same turn as capture")
		_check(int(same_turn_world[0].get("cities", [])[0].get("gold", 0)) == 500, "same-turn ransom delay preserves the home treasury")
		var ransom_world: Array[Dictionary] = [
			{"id": 0, "alive": true, "hero": prisoner.duplicate(true), "cities": [{"name": "Дом героя", "gold": 500}]},
			{
				"id": 1,
				"alive": true,
				"capital_cell": [5, 5],
				"hero": normalized,
				"cities": [
					{"name": "Провинция захватчика", "cell": [4, 5], "gold": 7},
					{"name": "Столица захватчика", "cell": [5, 5], "is_capital": true, "gold": 25},
				],
			},
		]
		var ransom_events := HeroCatalog.process_ransoms(ransom_world, ransom_seed, 12)
		var returned_hero: Dictionary = ransom_world[0].get("hero", {})
		var returned_state: Dictionary = returned_hero.get("live_world_progression", {})
		_check(ransom_events.size() == 1 and str(returned_state.get("status", "")) == "active", "AI can automatically pay ransom and return its captive hero")
		_check(int(ransom_world[0].get("cities", [])[0].get("gold", 0)) == 400, "ransom payment is deducted from the captive hero's realm")
		_check(int(ransom_world[1].get("cities", [])[0].get("gold", 0)) == 7, "ransom does not credit the first city when it is not the capital")
		_check(int(ransom_world[1].get("cities", [])[1].get("gold", 0)) == 125, "ransom payment is credited to the captor's saved capital coordinate")
		_check(str(prisoner.get("live_world_progression", {}).get("status", "")) == "captured", "ransom scenario uses an isolated captive hero fixture")

	var no_captor_city_world: Array[Dictionary] = [
		{"id": 0, "alive": true, "hero": prisoner.duplicate(true), "cities": [{"name": "Дом героя", "gold": 500}]},
		{"id": 1, "alive": true, "hero": normalized, "cities": []},
	]
	if ransom_seed >= 0:
		var no_captor_events := HeroCatalog.process_ransoms(no_captor_city_world, ransom_seed, 12)
		_check(no_captor_events.is_empty(), "ransom is not charged if the captor has no treasury city")
		_check(int(no_captor_city_world[0].get("cities", [])[0].get("gold", 0)) == 500, "failed ransom routing never consumes the home treasury")

	var orphan_escape_seed := -1
	for candidate_seed in range(1, 20000):
		var orphan_escape_roll := HeroCatalog._stable_roll(candidate_seed, 12, 0, "Тестовый герой", HeroCatalog.ESCAPE_SALT, HeroCatalog.FATE_ROLL_RANGE)
		if orphan_escape_roll < HeroCatalog.PRISONER_ESCAPE_CHANCE_BPS:
			orphan_escape_seed = candidate_seed
			break
	_check(orphan_escape_seed >= 0, "test fixture can select a deterministic escape after the home realm is eliminated")
	if orphan_escape_seed >= 0:
		var eliminated_realm: Array[Dictionary] = [
			{"id": 0, "alive": false, "hero": prisoner.duplicate(true), "cities": []},
			{"id": 1, "alive": true, "capital_cell": [2, 2], "cities": [{"name": "Столица пленителя", "cell": [2, 2], "gold": 25}]},
		]
		var orphan_events := HeroCatalog.process_ransoms(eliminated_realm, orphan_escape_seed, 12)
		var orphan_hero: Dictionary = eliminated_realm[0].get("hero", {})
		var orphan_progression: Dictionary = orphan_hero.get("live_world_progression", {})
		_check(orphan_events.size() == 1 and str(orphan_progression.get("status", "")) == "active", "a captive hero can escape when their home kingdom has been eliminated and cannot pay ransom")
		_check(int(eliminated_realm[1].get("cities", [])[0].get("gold", 0)) == 25, "eliminated realms never pay or transfer ransom gold")

	var lost_capital_world: Array[Dictionary] = [
		{"id": 0, "alive": true, "hero": prisoner.duplicate(true), "cities": [{"name": "Дом героя", "gold": 500}]},
		{
			"id": 1,
			"alive": true,
			"capital_cell": [9, 9],
			"cities": [
				{"name": "Первый оставшийся город", "cell": [4, 5], "gold": 7},
				{"name": "Город с устаревшим флагом", "cell": [5, 5], "is_capital": true, "gold": 25},
			],
		},
	]
	if ransom_seed >= 0:
		HeroCatalog.process_ransoms(lost_capital_world, ransom_seed, 12)
		_check(int(lost_capital_world[1].get("cities", [])[0].get("gold", 0)) == 107, "ransom falls back to the first surviving city after the historical capital is lost")
		_check(int(lost_capital_world[1].get("cities", [])[1].get("gold", 0)) == 25, "ransom ignores a stale capital flag when the saved capital coordinate is no longer owned")

	var self_captive := prisoner.duplicate(true)
	var self_captive_state: Dictionary = self_captive.get("live_world_progression", {}).duplicate(true)
	self_captive_state["captor_kingdom_id"] = 0
	self_captive["live_world_progression"] = self_captive_state
	var self_captor_world: Array[Dictionary] = [
		{"id": 0, "alive": true, "hero": self_captive, "cities": [{"name": "Дом героя", "gold": 500}]},
	]
	var self_captor_events := HeroCatalog.process_ransoms(self_captor_world, ransom_seed, 12)
	var self_captor_hero: Dictionary = self_captor_world[0].get("hero", {})
	_check(self_captor_events.size() == 1 and str(self_captor_hero.get("live_world_progression", {}).get("status", "")) == "active", "a malformed self-captor reference releases the hero instead of trapping them")
	_check(int(self_captor_world[0].get("cities", [])[0].get("gold", 0)) == 500, "a kingdom never pays ransom to itself")

	# The same display name can exist in two realms; battle ownership must use stable realm IDs.
	var duplicate_name_hero_a := HeroCatalog.normalize_hero_record({"name": "Одинаковое имя"}, {"ruler": "Одинаковое имя"}, 0, 1)
	var duplicate_name_hero_b := HeroCatalog.normalize_hero_record({"name": "Одинаковое имя"}, {"ruler": "Одинаковое имя"}, 1, 1)
	var duplicate_name_kingdoms: Array[Dictionary] = [
		{"id": 0, "name": "Северная держава", "alive": true, "hero": duplicate_name_hero_a, "cities": []},
		{"id": 1, "name": "Южная держава", "alive": true, "hero": duplicate_name_hero_b, "cities": []},
	]
	var duplicate_name_reports: Array[Dictionary] = []
	var duplicate_name_leader: Dictionary = {"name": "Одинаковое имя", "title": "Полководец"}
	KingdomAIScript._append_ai_battle_report(
		duplicate_name_reports, 4, "field", "Северная держава", "Южная держава", true,
		4, 4, 4, 3, [], [], duplicate_name_leader, duplicate_name_leader, {}, {}, "", 0.0, 12345, 0, 1
	)
	_check(int(duplicate_name_reports[0].get("attacker_kingdom_id", -1)) == 0 and int(duplicate_name_reports[0].get("defender_kingdom_id", -1)) == 1, "battle report stores stable kingdom IDs even when both heroes share a name")
	var duplicate_name_feed: Array[String] = []
	LiveWorldSimulatorScript._award_battle_experience(duplicate_name_kingdoms, duplicate_name_reports, {}, 7331, 4, duplicate_name_feed)
	var duplicate_xp_a := int(duplicate_name_kingdoms[0].get("hero", {}).get("live_world_progression", {}).get("experience", -1))
	var duplicate_xp_b := int(duplicate_name_kingdoms[1].get("hero", {}).get("live_world_progression", {}).get("experience", -1))
	_check(duplicate_xp_a == HeroCatalog.XP_BATTLE_VICTORY and duplicate_xp_b == HeroCatalog.XP_BATTLE_DEFEAT, "battle experience is credited to the actual realms, not the first matching hero name")
	_check(str(duplicate_name_kingdoms[1].get("hero", {}).get("live_world_progression", {}).get("status", "")) != "captured" or int(duplicate_name_kingdoms[1].get("hero", {}).get("live_world_progression", {}).get("captor_kingdom_id", -1)) == 0, "a defeated duplicate-name hero is captured by the opposing realm, never by itself")

	var feat_state: Dictionary = HeroCatalog.create_initial_progression_state()
	for feat_index in range(8):
		HeroCatalog._append_feat(feat_state, "Подвиг %d" % feat_index)
	var stored_feats: Array = feat_state.get("feats", [])
	_check(stored_feats.size() == 5 and str(stored_feats[0]) == "Подвиг 3" and str(stored_feats[4]) == "Подвиг 7", "hero record keeps exactly the last five feats")

	var hero_feed: Array[String] = []
	for event_index in range(6):
		LiveWorldSimulatorScript._add_hero_feed_event(hero_feed, "Событие героя %d" % event_index)
	_check(hero_feed.size() == HeroCatalog.MAX_HERO_FEED_EVENTS_PER_TURN, "hero feed never exceeds four hero notices per turn")

	var live_world_node: Node = LiveWorldScene.instantiate()
	var card_kingdoms: Array[Dictionary] = [
		{"id": 0, "name": "Дом героя"},
		{"id": 1, "name": "Держава захватчика"},
	]
	var card_kingdom: Dictionary = {"hero": prisoner}
	var card_text := str(live_world_node.call("get_live_world_hero_card_text", card_kingdom, card_kingdoms))
	_check(card_text.contains("Уровень") and card_text.contains("опыт"), "hero card displays level and experience progress")
	_check(card_text.contains("Военное дело") and card_text.contains("Разведка"), "hero card lists the four skill branches")
	_check(card_text.contains("плен") and card_text.contains("100 золота"), "hero card explains captivity and ransom cost")
	live_world_node.free()

	if _failures > 0:
		printerr("Live World hero progression smoke tests failed: %d" % _failures)
		get_tree().quit(1)
	else:
		print("All Live World hero progression smoke tests passed.")
		get_tree().quit(0)
