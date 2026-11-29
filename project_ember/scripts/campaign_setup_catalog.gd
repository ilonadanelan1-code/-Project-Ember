extends RefCounted
class_name EmberCampaignSetupCatalog

## Central presets for the new-campaign flow. The largest profile remains the
## legacy world so old saves keep their original map bounds and capital layout.

const DEFAULT_WORLD_SIZE_ID := "large"
const DEFAULT_DIFFICULTY_ID := "standard"

const WORLD_SIZES := {
	"small": {
		"id": "small",
		"name": "Компактный",
		"radius": 72,
		"hex_count": 15769,
		"description": "Меньше расстояния между рубежами и быстрее исследование. Все девять держав остаются в игре.",
	},
	"standard": {
		"id": "standard",
		"name": "Стандартный",
		"radius": 81,
		"hex_count": 19927,
		"description": "Средний размер мира с пространством для расширения и несколькими фронтами.",
	},
	"large": {
		"id": "large",
		"name": "Большой",
		"radius": 89,
		"hex_count": 24031,
		"description": "Полный исходный размер мира. Максимум пространства для долгой кампании.",
	},
}

const DIFFICULTIES := {
	"story": {
		"id": "story",
		"name": "История",
		"description": "Больше стартовых запасов, AI получает меньше дохода и платит больше за содержание войск.",
		"player_starting_gold_bonus": 80,
		"player_starting_food_bonus": 10,
		"ai_income_multiplier": 0.90,
		"ai_upkeep_multiplier": 1.15,
	},
	"standard": {
		"id": "standard",
		"name": "Стандартная",
		"description": "Исходный баланс Project Ember без дополнительных бонусов игроку или AI.",
		"player_starting_gold_bonus": 0,
		"player_starting_food_bonus": 0,
		"ai_income_multiplier": 1.0,
		"ai_upkeep_multiplier": 1.0,
	},
	"veteran": {
		"id": "veteran",
		"name": "Ветеран",
		"description": "AI быстрее накапливает ресурсы и дешевле содержит войска. Старт игрока без бонусов.",
		"player_starting_gold_bonus": 0,
		"player_starting_food_bonus": 0,
		"ai_income_multiplier": 1.15,
		"ai_upkeep_multiplier": 0.90,
	},
}


static func world_size_ids() -> Array[String]:
	return ["small", "standard", "large"]


static func difficulty_ids() -> Array[String]:
	return ["story", "standard", "veteran"]


static func normalize_world_size_id(value: Variant) -> String:
	var candidate := str(value)
	return candidate if WORLD_SIZES.has(candidate) else DEFAULT_WORLD_SIZE_ID


static func normalize_difficulty_id(value: Variant) -> String:
	var candidate := str(value)
	return candidate if DIFFICULTIES.has(candidate) else DEFAULT_DIFFICULTY_ID


static func get_world_size(world_size_id: String) -> Dictionary:
	return WORLD_SIZES[normalize_world_size_id(world_size_id)].duplicate(true)


static func get_difficulty(difficulty_id: String) -> Dictionary:
	return DIFFICULTIES[normalize_difficulty_id(difficulty_id)].duplicate(true)


static func get_world_radius(world_size_id: String) -> int:
	return int(get_world_size(world_size_id).get("radius", 89))


static func get_world_hex_count(world_size_id: String) -> int:
	return int(get_world_size(world_size_id).get("hex_count", 24031))


static func get_ai_income_multiplier(difficulty_id: String) -> float:
	return clampf(float(get_difficulty(difficulty_id).get("ai_income_multiplier", 1.0)), 0.5, 2.0)


static func get_ai_upkeep_multiplier(difficulty_id: String) -> float:
	return clampf(float(get_difficulty(difficulty_id).get("ai_upkeep_multiplier", 1.0)), 0.5, 2.0)


static func get_player_starting_bonus(difficulty_id: String) -> Dictionary:
	var value := get_difficulty(difficulty_id)
	return {
		"gold": maxi(0, int(value.get("player_starting_gold_bonus", 0))),
		"food": maxi(0, int(value.get("player_starting_food_bonus", 0))),
	}
