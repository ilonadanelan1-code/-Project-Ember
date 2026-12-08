extends RefCounted
class_name LiveWorldHeroProgressionCatalog

# All Live World hero balance values live in this catalog. The campaign/tactical
# hero fields (level, experience, skills) remain untouched.
const PROGRESSION_VERSION := 1
const MAX_HERO_LEVEL := 10
const BASE_XP_TO_NEXT_LEVEL := 100
const XP_THRESHOLD_PER_LEVEL := 40
const MAX_STORED_XP := 999999
const MAX_FEAT_HISTORY := 5
const MAX_HERO_FEED_EVENTS_PER_TURN := 4

const XP_BATTLE_VICTORY := 55
const XP_BATTLE_DEFEAT := 25
const XP_SIEGE_PER_TICK := 18
const XP_SIEGE_DEFENCE_PER_TICK := 12
const XP_SIEGE_ASSAULT := 45
const XP_CONSTRUCTION := 28
const XP_DIPLOMACY_ACTION := 30
const MAX_SIEGE_XP_TICKS_PER_TURN := 2

const SKILL_IDS: Array[String] = ["military", "economic", "diplomatic", "intelligence"]
const MAX_SKILL_RANK := 5
const MILITARY_DAMAGE_BONUS_PER_RANK := 0.035
const ECONOMIC_GOLD_BONUS_PER_RANK := 0.04
const ECONOMIC_PRODUCTION_BONUS_PER_RANK := 0.03
const DIPLOMACY_RELATION_BONUS_PER_RANK := 1
const DIPLOMACY_BONUS_INTERVAL_TURNS := 5
const INTELLIGENCE_MOVE_DELAY_REDUCTION_PER_RANK := 1
const MIN_ARMY_MOVE_DELAY := 1

# AI skill-choice weights. Keep these values here for balance iteration.
const AI_MILITARY_BASE_SCORE := 18
const AI_MILITARY_ARMY_SIZE_CAP := 12
const AI_ECONOMIC_BASE_SCORE := 28
const AI_GOLD_PRESSURE_TARGET := 160
const AI_GOLD_SCORE_DIVISOR := 3
const AI_FOOD_PRESSURE_TARGET := 45
const AI_FOOD_SCORE_DIVISOR := 2
const AI_CITY_SHORTAGE_TARGET := 3
const AI_CITY_SHORTAGE_SCORE := 5
const AI_DIPLOMACY_BASE_SCORE := 30
const AI_NEGATIVE_RELATION_THRESHOLD := -20
const AI_NEGATIVE_RELATION_SCORE := 5
const AI_PEACE_DIPLOMACY_SCORE := 8
const AI_WAR_DIPLOMACY_SCORE_PENALTY := 6
const AI_INTELLIGENCE_BASE_SCORE := 20
const AI_WAR_STALL_SCORE := 12
const AI_BORDER_PRESSURE_SCORE := 22
const AI_WAR_MILITARY_PRIORITY := 65
const AI_WAR_ARMY_SIZE_CAP := 10
const AI_WAR_ARMY_SIZE_SCORE := 2
const AI_WAR_INTELLIGENCE_SCORE := 18
const AI_WAR_SKILL_DIPLOMACY_PENALTY := 22
const AI_PEACE_ECONOMIC_SCORE := 14
const AI_SMALL_REALM_CITY_THRESHOLD := 1
const AI_SMALL_REALM_INTELLIGENCE_SCORE := 8

const DEATH_BASE_CHANCE_BPS := 350
const DEATH_LOSS_BONUS_BPS := 2000
const CAPTURE_BASE_CHANCE_BPS := 1400
const CAPTURE_LOSS_BONUS_BPS := 2000
const DEFAULT_HERO_HEALTH := 210.0
const LOW_HEALTH_FATE_THRESHOLD := 70.0
const LOW_HEALTH_FATE_BONUS_BPS := 250
const CAPTURE_LOW_HEALTH_BONUS_BPS := 450
const FATE_ROLL_RANGE := 10000

const RANSOM_BASE_GOLD := 45
const RANSOM_GOLD_PER_LEVEL := 18
const RANSOM_GOLD_RESERVE := 30
const RANSOM_ATTEMPT_CHANCE_BPS := 6500
const RANSOM_DELAY_TURNS := 1
const PRISONER_ESCAPE_AFTER_TURNS := 10
const PRISONER_ESCAPE_CHANCE_BPS := 1800
const STABLE_HASH_PRIME := 2147483629
const STABLE_HASH_MULTIPLIER := 131
const SKILL_OFFER_SALT := 7919
const SKILL_TIE_SALT := 104729
const FATE_SALT := 15485863
const RANSOM_SALT := 32452843
const ESCAPE_SALT := 49979687

const SKILL_NAMES := {
	"military": "Военное дело",
	"economic": "Хозяйственность",
	"diplomatic": "Дипломатия",
	"intelligence": "Разведка",
}
const SKILL_EFFECTS := {
	"military": "Увеличивает урон армии героя на 3,5% за ранг, когда он командует армией или защищает город.",
	"economic": "Даёт назначенному городу дополнительно 4% золота и 3% производства за ранг.",
	"diplomatic": "Раз в пять ходов улучшает отношения с мирными державами на 1 пункт за ранг.",
	"intelligence": "Сокращает задержку стратегического перемещения армии на 1 ход за ранг, но не ниже 1 хода.",
}


static func create_initial_progression_state() -> Dictionary:
	return {
		"version": PROGRESSION_VERSION,
		"status": "active",
		"level": 1,
		"experience": 0,
		"skills": {"military": 0, "economic": 0, "diplomatic": 0, "intelligence": 0},
		"skill_choice_history": [],
		"economic_remainders": {"gold": 0.0, "production": 0.0},
		"feats": [],
		"location_type": "army",
		"location_id": "",
		"location_name": "Полевой армии",
		"captor_kingdom_id": -1,
		"captured_turn": 0,
		"ransom_cost": 0,
	}


static func normalize_hero_record(
		hero_value: Variant,
		kingdom: Dictionary = {},
		kingdom_id: int = -1,
		turn_number: int = 1
) -> Dictionary:
	var hero: Dictionary = hero_value.duplicate(true) if hero_value is Dictionary else {}
	var progression_value: Variant = hero.get("live_world_progression", {})
	var progression: Dictionary = progression_value.duplicate(true) if progression_value is Dictionary else create_initial_progression_state()
	progression["version"] = PROGRESSION_VERSION
	var status := str(progression.get("status", "active"))
	if status not in ["active", "captured", "dead"]:
		status = "active"
	progression["status"] = status
	progression["level"] = clampi(int(progression.get("level", 1)), 1, MAX_HERO_LEVEL)
	progression["experience"] = clampi(int(progression.get("experience", 0)), 0, MAX_STORED_XP)
	var raw_skills: Variant = progression.get("skills", {})
	var raw_skill_map: Dictionary = raw_skills if raw_skills is Dictionary else {}
	var normalized_skills: Dictionary = {}
	for skill_id in SKILL_IDS:
		normalized_skills[skill_id] = clampi(int(raw_skill_map.get(skill_id, 0)), 0, MAX_SKILL_RANK)
	progression["skills"] = normalized_skills
	var raw_history: Variant = progression.get("skill_choice_history", [])
	var history: Array = raw_history if raw_history is Array else []
	progression["skill_choice_history"] = history.slice(maxi(0, history.size() - MAX_SKILL_RANK), history.size())
	var raw_remainders: Variant = progression.get("economic_remainders", {})
	var remainders: Dictionary = raw_remainders if raw_remainders is Dictionary else {}
	progression["economic_remainders"] = {
		"gold": clampf(float(remainders.get("gold", 0.0)), 0.0, 0.999999),
		"production": clampf(float(remainders.get("production", 0.0)), 0.0, 0.999999),
	}
	var raw_feats: Variant = progression.get("feats", [])
	var feats: Array[String] = []
	if raw_feats is Array:
		for feat_value in raw_feats:
			var feat := str(feat_value).strip_edges()
			if not feat.is_empty():
				feats.append(feat)
	progression["feats"] = feats.slice(maxi(0, feats.size() - MAX_FEAT_HISTORY), feats.size())
	progression["captor_kingdom_id"] = clampi(int(progression.get("captor_kingdom_id", -1)), -1, 1000)
	progression["captured_turn"] = clampi(int(progression.get("captured_turn", 0)), 0, 100000000)
	progression["ransom_cost"] = clampi(int(progression.get("ransom_cost", 0)), 0, 100000000)
	progression["location_type"] = str(progression.get("location_type", "army"))
	if progression["location_type"] not in ["army", "city", "prisoner", "dead"]:
		progression["location_type"] = "army"
	progression["location_id"] = str(progression.get("location_id", ""))
	progression["location_name"] = str(progression.get("location_name", "Полевой армии"))
	if status == "captured":
		progression["location_type"] = "prisoner"
		progression["location_name"] = "В плену"
	elif status == "dead":
		progression["location_type"] = "dead"
		progression["location_name"] = "Погиб"
	else:
		progression["captor_kingdom_id"] = -1
		progression["captured_turn"] = 0
		progression["ransom_cost"] = 0
		if str(progression.get("location_type", "army")) in ["prisoner", "dead"]:
			progression["location_type"] = "army"
			progression["location_name"] = "Полевой армии"
	if kingdom_id >= 0 and str(hero.get("name", "")).is_empty():
		hero["name"] = str(kingdom.get("ruler", "Полководец"))
	hero["live_world_progression"] = progression
	return hero


static func get_progression(hero: Dictionary) -> Dictionary:
	var value: Variant = hero.get("live_world_progression", {})
	return value if value is Dictionary else create_initial_progression_state()


static func get_skill_rank(hero: Dictionary, skill_id: String) -> int:
	if not SKILL_IDS.has(skill_id):
		return 0
	var progression := get_progression(hero)
	var skills_value: Variant = progression.get("skills", {})
	var skills: Dictionary = skills_value if skills_value is Dictionary else {}
	return clampi(int(skills.get(skill_id, 0)), 0, MAX_SKILL_RANK)


static func get_next_level_threshold(level: int) -> int:
	var safe_level := clampi(level, 1, MAX_HERO_LEVEL)
	return BASE_XP_TO_NEXT_LEVEL + (safe_level - 1) * XP_THRESHOLD_PER_LEVEL


static func get_experience_remaining(hero: Dictionary) -> int:
	var progression := get_progression(hero)
	var level := clampi(int(progression.get("level", 1)), 1, MAX_HERO_LEVEL)
	if level >= MAX_HERO_LEVEL:
		return 0
	return maxi(0, get_next_level_threshold(level) - int(progression.get("experience", 0)))


static func get_skill_name(skill_id: String) -> String:
	return str(SKILL_NAMES.get(skill_id, "Неизвестный навык"))


static func get_skill_effect(skill_id: String) -> String:
	return str(SKILL_EFFECTS.get(skill_id, "Нет описания."))


static func create_skill_choices(world_seed: int, turn_number: int, kingdom_id: int, hero_name: String, level: int, skills: Dictionary) -> Array[String]:
	var available: Array[String] = []
	for skill_id in SKILL_IDS:
		if int(skills.get(skill_id, 0)) < MAX_SKILL_RANK:
			available.append(skill_id)
	if available.size() <= 3:
		return available
	var excluded_index := _stable_roll(world_seed, turn_number, kingdom_id, hero_name, SKILL_OFFER_SALT + level, available.size())
	var choices: Array[String] = []
	for index in range(available.size()):
		if index != excluded_index:
			choices.append(available[index])
	return choices


static func _choose_ai_skill(
		choices: Array[String],
		situation: Dictionary,
		world_seed: int,
		turn_number: int,
		kingdom_id: int,
		hero_name: String,
		level: int
) -> String:
	if choices.is_empty():
		return ""
	var scores := _get_ai_skill_scores(situation)
	var best_score := -999999
	var best: Array[String] = []
	for skill_id in choices:
		var score := int(scores.get(skill_id, 0))
		if score > best_score:
			best_score = score
			best.clear()
			best.append(skill_id)
		elif score == best_score:
			best.append(skill_id)
	if best.size() == 1:
		return best[0]
	var tie_index := _stable_roll(world_seed, turn_number, kingdom_id, hero_name, SKILL_TIE_SALT + level, best.size())
	return best[tie_index]


static func _get_ai_skill_scores(situation: Dictionary) -> Dictionary:
	var army_size := int(situation.get("army_size", 0))
	var city_count := int(situation.get("city_count", 0))
	var gold := int(situation.get("gold", 0))
	var food := int(situation.get("food", 0))
	var war_count := int(situation.get("war_count", 0))
	var negative_relations := int(situation.get("negative_relations", 0))
	var stalled := int(situation.get("war_stall_count", 0))
	var border_pressure := bool(situation.get("border_pressure", false))
	var military_score := AI_MILITARY_BASE_SCORE + mini(army_size, AI_MILITARY_ARMY_SIZE_CAP)
	var economic_score := AI_ECONOMIC_BASE_SCORE \
		+ maxi(0, AI_GOLD_PRESSURE_TARGET - gold) / AI_GOLD_SCORE_DIVISOR \
		+ maxi(0, AI_FOOD_PRESSURE_TARGET - food) / AI_FOOD_SCORE_DIVISOR \
		+ maxi(0, AI_CITY_SHORTAGE_TARGET - city_count) * AI_CITY_SHORTAGE_SCORE
	var diplomatic_score := AI_DIPLOMACY_BASE_SCORE \
		+ negative_relations * AI_NEGATIVE_RELATION_SCORE \
		+ (AI_PEACE_DIPLOMACY_SCORE if war_count == 0 else -war_count * AI_WAR_DIPLOMACY_SCORE_PENALTY)
	var intelligence_score := AI_INTELLIGENCE_BASE_SCORE \
		+ stalled * AI_WAR_STALL_SCORE \
		+ (AI_BORDER_PRESSURE_SCORE if border_pressure else 0)
	if war_count > 0:
		military_score += AI_WAR_MILITARY_PRIORITY + mini(army_size, AI_WAR_ARMY_SIZE_CAP) * AI_WAR_ARMY_SIZE_SCORE
		intelligence_score += AI_WAR_INTELLIGENCE_SCORE
		diplomatic_score -= AI_WAR_SKILL_DIPLOMACY_PENALTY
	else:
		economic_score += AI_PEACE_ECONOMIC_SCORE
		intelligence_score += AI_SMALL_REALM_INTELLIGENCE_SCORE if city_count <= AI_SMALL_REALM_CITY_THRESHOLD else 0
	return {
		"military": military_score,
		"economic": economic_score,
		"diplomatic": diplomatic_score,
		"intelligence": intelligence_score,
	}


static func grant_experience(
		hero_value: Dictionary,
		amount: int,
		source_id: String,
		feat_text: String,
		world_seed: int,
		turn_number: int,
		kingdom_id: int,
		kingdom: Dictionary,
		situation: Dictionary
) -> Dictionary:
	var hero := hero_value.duplicate(true)
	var progression := get_progression(hero).duplicate(true)
	if str(progression.get("status", "active")) != "active" or amount <= 0:
		return {"hero": hero, "events": []}
	var actual_amount := mini(amount, MAX_STORED_XP - int(progression.get("experience", 0)))
	if int(progression.get("level", 1)) >= MAX_HERO_LEVEL:
		actual_amount = 0
	if actual_amount <= 0:
		return {"hero": hero, "events": [], "experience_gained": 0, "source": source_id}
	progression["experience"] = clampi(int(progression.get("experience", 0)) + actual_amount, 0, MAX_STORED_XP)
	if not feat_text.strip_edges().is_empty():
		_append_feat(progression, "Ход %d · %s" % [turn_number, feat_text])
	var events: Array[String] = []
	var level := clampi(int(progression.get("level", 1)), 1, MAX_HERO_LEVEL)
	var hero_name := str(hero.get("name", "Полководец"))
	var skills_value: Variant = progression.get("skills", {})
	var skills: Dictionary = skills_value if skills_value is Dictionary else {}
	while level < MAX_HERO_LEVEL:
		var threshold := get_next_level_threshold(level)
		if int(progression.get("experience", 0)) < threshold:
			break
		progression["experience"] = int(progression.get("experience", 0)) - threshold
		level += 1
		progression["level"] = level
		var level_message := "%s достиг %d-го уровня." % [hero_name, level]
		if level % 2 == 0:
			var choices := create_skill_choices(world_seed, turn_number, kingdom_id, hero_name, level, skills)
			var chosen_skill := _choose_ai_skill(choices, situation, world_seed, turn_number, kingdom_id, hero_name, level)
			if not chosen_skill.is_empty():
				skills[chosen_skill] = clampi(int(skills.get(chosen_skill, 0)) + 1, 0, MAX_SKILL_RANK)
				var choice_record := {"level": level, "skill_id": chosen_skill, "turn": turn_number}
				var history: Array = progression.get("skill_choice_history", [])
				history.append(choice_record)
				progression["skill_choice_history"] = history.slice(maxi(0, history.size() - (MAX_SKILL_RANK)), history.size())
				level_message += " Навык: %s (%d/5)." % [get_skill_name(chosen_skill), int(skills[chosen_skill])]
				_append_feat(progression, "Уровень %d · навык: %s" % [level, get_skill_name(chosen_skill)])
			else:
				level_message += " Свободных навыков не осталось."
		_append_feat(progression, "Получен %d-й уровень" % level)
		events.append(level_message)
	progression["skills"] = skills
	hero["live_world_progression"] = progression
	return {"hero": hero, "events": events, "experience_gained": actual_amount, "source": source_id}


static func update_ai_assignment(hero_value: Dictionary, kingdom: Dictionary, situation: Dictionary) -> Dictionary:
	var hero := hero_value.duplicate(true)
	var progression := get_progression(hero).duplicate(true)
	if str(progression.get("status", "active")) != "active":
		return hero
	var army_size := int(situation.get("army_size", 0))
	var cities_value: Variant = kingdom.get("cities", [])
	var cities: Array = cities_value if cities_value is Array else []
	var military_rank := get_skill_rank(hero, "military")
	var economic_rank := get_skill_rank(hero, "economic")
	var diplomatic_rank := get_skill_rank(hero, "diplomatic")
	var intelligence_rank := get_skill_rank(hero, "intelligence")
	var at_war := bool(situation.get("at_war", false))
	var should_join_army := army_size > 0 and at_war and (military_rank + intelligence_rank >= economic_rank + diplomatic_rank)
	if not should_join_army and army_size > 0 and cities.is_empty():
		should_join_army = true
	if should_join_army:
		progression["location_type"] = "army"
		progression["location_id"] = "field_army"
		progression["location_name"] = "Полевой армии"
	else:
		if cities.is_empty():
			if army_size > 0:
				progression["location_type"] = "army"
				progression["location_id"] = "field_army"
				progression["location_name"] = "Полевой армии"
			else:
				progression["location_type"] = "city"
				progression["location_id"] = "-1"
				progression["location_name"] = "Без постоянного гарнизона"
		else:
			var selected_city_index := -1
			var weakest_gold := 2147483647
			for city_index in range(cities.size()):
				if not cities[city_index] is Dictionary:
					continue
				var city_gold := int(cities[city_index].get("gold", 0))
				if city_gold < weakest_gold:
					weakest_gold = city_gold
					selected_city_index = city_index
			if selected_city_index < 0:
				progression["location_type"] = "army" if army_size > 0 else "city"
				progression["location_id"] = "field_army" if army_size > 0 else "-1"
				progression["location_name"] = "Полевой армии" if army_size > 0 else "Без постоянного гарнизона"
			else:
				var city: Dictionary = cities[selected_city_index]
				progression["location_type"] = "city"
				progression["location_id"] = str(selected_city_index)
				progression["location_name"] = str(city.get("name", "Поселение"))
	hero["live_world_progression"] = progression
	return hero


static func get_military_damage_bonus(hero: Dictionary, target_location: String) -> float:
	var progression := get_progression(hero)
	if str(progression.get("status", "active")) != "active":
		return 0.0
	if str(progression.get("location_type", "army")) != target_location:
		return 0.0
	return float(get_skill_rank(hero, "military")) * MILITARY_DAMAGE_BONUS_PER_RANK


static func apply_economic_income_bonus(
		hero_value: Dictionary,
		city_index: int,
		base_gold_income: float,
		base_production_income: float
) -> Dictionary:
	var hero := hero_value.duplicate(true)
	var progression := get_progression(hero).duplicate(true)
	if str(progression.get("status", "active")) != "active" or str(progression.get("location_type", "")) != "city":
		return {"hero": hero, "gold_bonus": 0, "production_bonus": 0}
	if int(str(progression.get("location_id", "-1"))) != city_index:
		return {"hero": hero, "gold_bonus": 0, "production_bonus": 0}
	var rank := get_skill_rank(hero, "economic")
	if rank <= 0:
		return {"hero": hero, "gold_bonus": 0, "production_bonus": 0}
	var remainders_value: Variant = progression.get("economic_remainders", {})
	var remainders: Dictionary = remainders_value if remainders_value is Dictionary else {}
	var raw_gold_bonus := maxf(0.0, base_gold_income) * float(rank) * ECONOMIC_GOLD_BONUS_PER_RANK + float(remainders.get("gold", 0.0))
	var raw_production_bonus := maxf(0.0, base_production_income) * float(rank) * ECONOMIC_PRODUCTION_BONUS_PER_RANK + float(remainders.get("production", 0.0))
	var gold_bonus := maxi(0, floori(raw_gold_bonus + 0.000001))
	var production_bonus := maxi(0, floori(raw_production_bonus + 0.000001))
	progression["economic_remainders"] = {
		"gold": clampf(raw_gold_bonus - float(gold_bonus), 0.0, 0.999999),
		"production": clampf(raw_production_bonus - float(production_bonus), 0.0, 0.999999),
	}
	hero["live_world_progression"] = progression
	return {"hero": hero, "gold_bonus": gold_bonus, "production_bonus": production_bonus}


static func get_intelligence_move_delay_reduction(hero: Dictionary) -> int:
	var progression := get_progression(hero)
	if str(progression.get("status", "active")) != "active" or str(progression.get("location_type", "")) != "army":
		return 0
	return get_skill_rank(hero, "intelligence") * INTELLIGENCE_MOVE_DELAY_REDUCTION_PER_RANK


static func get_diplomacy_relation_bonus(hero: Dictionary, kingdom_id: int, turn_number: int) -> int:
	var progression := get_progression(hero)
	if str(progression.get("status", "active")) != "active" or str(progression.get("location_type", "")) != "city":
		return 0
	if posmod(turn_number + kingdom_id, DIPLOMACY_BONUS_INTERVAL_TURNS) != 0:
		return 0
	return get_skill_rank(hero, "diplomatic") * DIPLOMACY_RELATION_BONUS_PER_RANK


static func resolve_battle_fate(
		hero_value: Dictionary,
		was_defeated: bool,
		captor_kingdom_id: int,
		loss_ratio: float,
		world_seed: int,
		turn_number: int,
		kingdom_id: int,
		battle_index: int
) -> Dictionary:
	var hero := hero_value.duplicate(true)
	var progression := get_progression(hero).duplicate(true)
	if str(progression.get("status", "active")) != "active":
		return {"hero": hero, "event": ""}
	var death_chance := 0
	var capture_chance := 0
	if was_defeated:
		var loss_factor := clampf(loss_ratio, 0.0, 1.0)
		death_chance = DEATH_BASE_CHANCE_BPS + roundi(loss_factor * DEATH_LOSS_BONUS_BPS)
		capture_chance = CAPTURE_BASE_CHANCE_BPS + roundi(loss_factor * CAPTURE_LOSS_BONUS_BPS)
		var health := float(hero.get("health", DEFAULT_HERO_HEALTH))
		if health <= LOW_HEALTH_FATE_THRESHOLD:
			death_chance += LOW_HEALTH_FATE_BONUS_BPS
			capture_chance += CAPTURE_LOW_HEALTH_BONUS_BPS
	var total_chance := mini(FATE_ROLL_RANGE, death_chance + capture_chance)
	if (captor_kingdom_id < 0 or captor_kingdom_id == kingdom_id) and was_defeated:
		# A hero cannot be captured by their own realm. Treat malformed self-captor
		# metadata like a battle without an eligible captor.
		capture_chance = 0
		total_chance = death_chance
	var roll := _stable_roll(world_seed, turn_number, kingdom_id, str(hero.get("name", "")), FATE_SALT + battle_index, FATE_ROLL_RANGE)
	var event_text := ""
	if roll < death_chance:
		progression["status"] = "dead"
		progression["location_type"] = "dead"
		progression["location_name"] = "Погиб в бою"
		progression["location_id"] = ""
		event_text = "Герой %s державы «%s» погиб в бою." % [str(hero.get("name", "Полководец")), str(hero.get("title", ""))]
		_append_feat(progression, "Погиб в бою на ходу %d" % turn_number)
	elif was_defeated and roll < total_chance and captor_kingdom_id >= 0:
		progression["status"] = "captured"
		progression["location_type"] = "prisoner"
		progression["location_name"] = "В плену"
		progression["location_id"] = str(captor_kingdom_id)
		progression["captor_kingdom_id"] = captor_kingdom_id
		progression["captured_turn"] = turn_number
		progression["ransom_cost"] = RANSOM_BASE_GOLD + int(progression.get("level", 1)) * RANSOM_GOLD_PER_LEVEL
		event_text = "Герой %s державы «%s» попал в плен." % [str(hero.get("name", "Полководец")), str(hero.get("title", ""))]
		_append_feat(progression, "Попал в плен на ходу %d" % turn_number)
	hero["live_world_progression"] = progression
	return {"hero": hero, "event": event_text}


static func _cell_key(value: Variant) -> String:
	if value is Vector2i:
		return "%d:%d" % [value.x, value.y]
	if not value is Array or value.size() < 2:
		return ""
	var raw_q: Variant = value[0]
	var raw_r: Variant = value[1]
	var valid_q := raw_q is int
	var valid_r := raw_r is int
	if raw_q is float:
		var q_float := float(raw_q)
		valid_q = is_finite(q_float) and is_equal_approx(q_float, roundf(q_float))
	if raw_r is float:
		var r_float := float(raw_r)
		valid_r = is_finite(r_float) and is_equal_approx(r_float, roundf(r_float))
	if not valid_q or not valid_r:
		return ""
	return "%d:%d" % [int(raw_q), int(raw_r)]


static func _find_captor_treasury_city_index(captor: Dictionary, cities: Array) -> int:
	# The permanent capital coordinate is authoritative. City arrays are reindexed
	# after conquest, so element zero is not guaranteed to remain the capital.
	var capital_key := _cell_key(captor.get("capital_cell", []))
	if not capital_key.is_empty():
		for city_index in range(cities.size()):
			var city_value: Variant = cities[city_index]
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			if _cell_key(city.get("cell", [])) == capital_key:
				return city_index
	else:
		# Legacy records without a stable capital coordinate can still use the flag.
		for city_index in range(cities.size()):
			var city_value: Variant = cities[city_index]
			if city_value is Dictionary and bool((city_value as Dictionary).get("is_capital", false)):
				return city_index
	# A realm that has lost its historic capital still needs a valid treasury
	# destination for ransom. Fall back to its first surviving city, not a stale flag.
	for city_index in range(cities.size()):
		if cities[city_index] is Dictionary:
			return city_index
	return -1


static func process_ransoms(kingdoms: Array[Dictionary], world_seed: int, turn_number: int) -> Array[String]:
	var events: Array[String] = []
	for home_id in range(kingdoms.size()):
		var home: Dictionary = kingdoms[home_id]
		var hero_value: Variant = home.get("hero", {})
		if not hero_value is Dictionary:
			continue
		var hero: Dictionary = hero_value
		var progression := get_progression(hero).duplicate(true)
		if str(progression.get("status", "active")) != "captured":
			continue
		var captor_id := int(progression.get("captor_kingdom_id", -1))
		var captured_turn := int(progression.get("captured_turn", turn_number))
		var captivity_age := maxi(0, turn_number - captured_turn)
		if captor_id < 0 or captor_id >= kingdoms.size() or captor_id == home_id or not bool(kingdoms[captor_id].get("alive", true)):
			if captivity_age >= PRISONER_ESCAPE_AFTER_TURNS:
				_release_prisoner(hero, progression, "Сбежал из плена на ходу %d" % turn_number)
				events.append("Герой %s сбежал из плена." % str(hero.get("name", "Полководец")))
				home["hero"] = hero
				kingdoms[home_id] = home
			continue
		var home_cities_value: Variant = home.get("cities", [])
		var home_cities: Array = home_cities_value if home_cities_value is Array else []
		if not bool(home.get("alive", true)) or home_cities.is_empty():
			# An eliminated realm has no treasury and cannot pay a ransom. Its hero
			# keeps the normal deterministic escape chance instead of becoming stuck.
			if captivity_age >= PRISONER_ESCAPE_AFTER_TURNS:
				var orphan_escape_roll := _stable_roll(world_seed, turn_number, home_id, str(hero.get("name", "")), ESCAPE_SALT, FATE_ROLL_RANGE)
				if orphan_escape_roll < PRISONER_ESCAPE_CHANCE_BPS:
					_release_prisoner(hero, progression, "Сбежал из плена после уничтожения державы на ходу %d" % turn_number)
					events.append("Герой %s сбежал из плена после уничтожения своей державы." % str(hero.get("name", "Полководец")))
					home["hero"] = hero
					kingdoms[home_id] = home
			continue
		if captivity_age >= PRISONER_ESCAPE_AFTER_TURNS:
			var escape_roll := _stable_roll(world_seed, turn_number, home_id, str(hero.get("name", "")), ESCAPE_SALT, FATE_ROLL_RANGE)
			if escape_roll < PRISONER_ESCAPE_CHANCE_BPS:
				_release_prisoner(hero, progression, "Сбежал из плена на ходу %d" % turn_number)
				events.append("Герой %s сбежал из плена." % str(hero.get("name", "Полководец")))
				home["hero"] = hero
				kingdoms[home_id] = home
				continue
		if captivity_age < RANSOM_DELAY_TURNS:
			continue
		var captor: Dictionary = kingdoms[captor_id]
		var captor_cities_value: Variant = captor.get("cities", [])
		var captor_cities: Array = captor_cities_value if captor_cities_value is Array else []
		var captor_treasury_city_index := _find_captor_treasury_city_index(captor, captor_cities)
		if captor_treasury_city_index < 0:
			continue
		var ransom_cost := maxi(0, int(progression.get("ransom_cost", 0)))
		var total_gold := 0
		for city_value in home_cities:
			if city_value is Dictionary:
				total_gold += maxi(0, int(city_value.get("gold", 0)))
		if total_gold < ransom_cost + RANSOM_GOLD_RESERVE:
			continue
		var ransom_roll := _stable_roll(world_seed, turn_number, home_id, str(hero.get("name", "")), RANSOM_SALT, FATE_ROLL_RANGE)
		if ransom_roll >= RANSOM_ATTEMPT_CHANCE_BPS:
			continue
		var remaining_payment := ransom_cost
		for city_index in range(home_cities.size()):
			if remaining_payment <= 0:
				break
			if not home_cities[city_index] is Dictionary:
				continue
			var home_city: Dictionary = home_cities[city_index]
			var available := maxi(0, int(home_city.get("gold", 0)))
			var payment := mini(available, remaining_payment)
			home_city["gold"] = available - payment
			remaining_payment -= payment
			home_cities[city_index] = home_city
		if remaining_payment > 0:
			continue
		var captor_capital: Dictionary = captor_cities[captor_treasury_city_index]
		captor_capital["gold"] = maxi(0, int(captor_capital.get("gold", 0))) + ransom_cost
		captor_cities[captor_treasury_city_index] = captor_capital
		captor["cities"] = captor_cities
		_release_prisoner(hero, progression, "Выкуплен за %d золота на ходу %d" % [ransom_cost, turn_number])
		events.append("Герой %s выкуплен из плена за %d золота." % [str(hero.get("name", "Полководец")), ransom_cost])
		home["hero"] = hero
		home["cities"] = home_cities
		kingdoms[home_id] = home
		kingdoms[captor_id] = captor
	return events


static func _release_prisoner(hero: Dictionary, progression: Dictionary, feat_text: String) -> void:
	progression["status"] = "active"
	progression["captor_kingdom_id"] = -1
	progression["captured_turn"] = 0
	progression["ransom_cost"] = 0
	progression["location_type"] = "army"
	progression["location_id"] = "field_army"
	progression["location_name"] = "Вернулся из плена"
	_append_feat(progression, feat_text)
	hero["live_world_progression"] = progression


static func _append_feat(progression: Dictionary, feat_text: String) -> void:
	var feats_value: Variant = progression.get("feats", [])
	var feats: Array = feats_value if feats_value is Array else []
	feats.append(feat_text)
	while feats.size() > MAX_FEAT_HISTORY:
		feats.pop_front()
	progression["feats"] = feats


static func _stable_roll(world_seed: int, turn_number: int, kingdom_id: int, hero_key: String, salt: int, range_size: int) -> int:
	var value := posmod(world_seed, STABLE_HASH_PRIME)
	value = posmod(value * STABLE_HASH_MULTIPLIER + posmod(turn_number, STABLE_HASH_PRIME), STABLE_HASH_PRIME)
	value = posmod(value * STABLE_HASH_MULTIPLIER + posmod(kingdom_id, STABLE_HASH_PRIME), STABLE_HASH_PRIME)
	value = posmod(value * STABLE_HASH_MULTIPLIER + posmod(salt, STABLE_HASH_PRIME), STABLE_HASH_PRIME)
	for byte_value in hero_key.to_utf8_buffer():
		value = posmod(value * STABLE_HASH_MULTIPLIER + int(byte_value), STABLE_HASH_PRIME)
	return posmod(value, maxi(1, range_size))
