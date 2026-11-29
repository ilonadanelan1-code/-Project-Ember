extends RefCounted
class_name HeroAbilityCatalog

const FEATURE_SETTING: String = "ember_features/hero_abilities_enabled"

const ABILITY_RALLY: String = "hero_rally"
const ABILITY_HEAL: String = "hero_heal"
const ABILITY_BREAKTHROUGH: String = "hero_breakthrough"
const ABILITY_FEAR: String = "hero_fear"

const RESOURCE_MAX: float = 100.0
const RESOURCE_INITIAL: float = 80.0
const RESOURCE_REGEN_PER_SECOND: float = 3.0

const RALLY_COST: int = 30
const RALLY_COOLDOWN: float = 14.0
const RALLY_DURATION: float = 5.0
const RALLY_DAMAGE_MULTIPLIER: float = 1.25
const RALLY_ATTACK_SPEED_MULTIPLIER: float = 1.20

const HEAL_COST: int = 50
const HEAL_COOLDOWN: float = 20.0
const HEAL_HEALTH_PERCENT: float = 0.25
const HEAL_USES_PER_BATTLE: int = 1

const BREAKTHROUGH_COST: int = 35
const BREAKTHROUGH_COOLDOWN: float = 12.0
const BREAKTHROUGH_DURATION: float = 4.0
const BREAKTHROUGH_MOVE_SPEED_MULTIPLIER: float = 1.25
const BREAKTHROUGH_DAMAGE_MULTIPLIER: float = 1.25

const FEAR_COST: int = 40
const FEAR_COOLDOWN: float = 16.0
const FEAR_DURATION: float = 5.0
const FEAR_MOVE_SPEED_MULTIPLIER: float = 0.75
const FEAR_ATTACK_SPEED_MULTIPLIER: float = 0.80


static func is_feature_enabled() -> bool:
	if not bool(ProjectSettings.get_setting(FEATURE_SETTING, true)):
		return false

	# Runtime uses the persisted GameSettings Autoload. Standalone --script
	# smoke tests have no project Autoloads, so read the same config directly.
	var main_loop := Engine.get_main_loop()
	if main_loop is SceneTree:
		var settings_node := (main_loop as SceneTree).root.get_node_or_null("GameSettings")
		if is_instance_valid(settings_node):
			return bool(settings_node.get("hero_abilities_enabled"))

	var config := ConfigFile.new()
	if config.load("user://settings.cfg") == OK:
		return bool(config.get_value("gameplay", "hero_abilities_enabled", true))
	return true


static func get_ability_ids() -> Array[String]:
	return [ABILITY_RALLY, ABILITY_HEAL, ABILITY_BREAKTHROUGH, ABILITY_FEAR]


static func get_data(ability_id: String) -> Dictionary:
	match ability_id:
		ABILITY_RALLY:
			return {
				"id": ABILITY_RALLY,
				"name": "Боевой клич",
				"short_name": "КЛИЧ",
				"icon": "⚔",
				"branch": "leadership",
				"branch_name": "Лидерство",
				"required_rank": 1,
				"cost": RALLY_COST,
				"cooldown": RALLY_COOLDOWN,
				"duration": RALLY_DURATION,
				"damage_multiplier": RALLY_DAMAGE_MULTIPLIER,
				"attack_speed_multiplier": RALLY_ATTACK_SPEED_MULTIPLIER,
				"uses_per_battle": -1,
				"description": "+25% урона и +20% скорости атак всей живой армии на 5 с.",
			}
		ABILITY_HEAL:
			return {
				"id": ABILITY_HEAL,
				"name": "Лечение армии",
				"short_name": "ЛЕЧ",
				"icon": "✚",
				"branch": "leadership",
				"branch_name": "Лидерство",
				"required_rank": 3,
				"cost": HEAL_COST,
				"cooldown": HEAL_COOLDOWN,
				"duration": 0.0,
				"health_percent": HEAL_HEALTH_PERCENT,
				"uses_per_battle": HEAL_USES_PER_BATTLE,
				"description": "Восстанавливает живым союзникам до 25% максимального здоровья. Не воскрешает.",
			}
		ABILITY_BREAKTHROUGH:
			return {
				"id": ABILITY_BREAKTHROUGH,
				"name": "Прорыв",
				"short_name": "РЫВОК",
				"icon": "➤",
				"branch": "tactics",
				"branch_name": "Тактика",
				"required_rank": 2,
				"cost": BREAKTHROUGH_COST,
				"cooldown": BREAKTHROUGH_COOLDOWN,
				"duration": BREAKTHROUGH_DURATION,
				"move_speed_multiplier": BREAKTHROUGH_MOVE_SPEED_MULTIPLIER,
				"damage_multiplier": BREAKTHROUGH_DAMAGE_MULTIPLIER,
				"uses_per_battle": -1,
				"description": "Пехота и кавалерия получают +25% скорости и урона на 4 с.",
			}
		ABILITY_FEAR:
			return {
				"id": ABILITY_FEAR,
				"name": "Страх",
				"short_name": "СТРАХ",
				"icon": "☠",
				"branch": "might",
				"branch_name": "Сила",
				"required_rank": 2,
				"cost": FEAR_COST,
				"cooldown": FEAR_COOLDOWN,
				"duration": FEAR_DURATION,
				"move_speed_multiplier": FEAR_MOVE_SPEED_MULTIPLIER,
				"attack_speed_multiplier": FEAR_ATTACK_SPEED_MULTIPLIER,
				"uses_per_battle": -1,
				"description": "Замедляет движение врагов на 25% и скорость атак на 20% на 5 с.",
			}
	return {}


static func is_unlocked(skills: Dictionary, ability_id: String) -> bool:
	var data := get_data(ability_id)
	if data.is_empty():
		return false
	var branch := str(data.get("branch", ""))
	return not branch.is_empty() and int(skills.get(branch, 0)) >= int(data.get("required_rank", 99))


static func get_unlocked_ids(hero_record: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var skills_value: Variant = hero_record.get("skills", {})
	var skills: Dictionary = skills_value if skills_value is Dictionary else {}
	for ability_id in get_ability_ids():
		if is_unlocked(skills, ability_id):
			result.append(ability_id)
	return result


static func get_requirement_text(ability_id: String) -> String:
	var data := get_data(ability_id)
	if data.is_empty():
		return "Неизвестная способность"
	return "%s %d" % [str(data.get("branch_name", "Навык")), int(data.get("required_rank", 1))]
