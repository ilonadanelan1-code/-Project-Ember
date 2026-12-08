extends RefCounted
class_name EmberWorldRandomEventCatalog

## Все балансные параметры и описания случайных событий Live World.
## Новые эффекты применяются отдельно от штатных формул экономики и роста.

const DEFAULT_CITY_LOYALTY := 70
const MIN_CITY_LOYALTY := 0
const MAX_CITY_LOYALTY := 100
const MAX_EVENT_DURATION := 10
const MIN_WORLD_SEED := 1
const MAX_WORLD_SEED := 2147483000
const MAX_EVENT_TURN := 100000000

# Единственная точка настройки системного баланса случайных событий.
const BASE_WORLD_EVENT_CHANCE := 0.055
const CHANCE_PER_EVENTLESS_TURN := 0.022
const MAX_WORLD_EVENT_CHANCE := 0.38
const EVENTLESS_TURNS_PER_EXTRA_EVENT := 5
const MAX_NEW_EVENTS_PER_TURN := 3
const MAX_ACTIVE_EVENTS_PER_CITY := 3
const MAX_ACTIVE_POSITIVE_EVENTS_PER_CITY := 2
const TRADE_LINK_MAX_DISTANCE := 8
const BORDER_LINK_MAX_DISTANCE := 5
const TRADE_LINK_MIN_RELATION := 12
const SPREAD_DISTANCE_DECAY := 0.14
const PROPAGATED_DURATION_SCALE := 0.75
const MIN_SPREAD_DURATION_SCALE := 0.10
const MAX_SPREAD_DURATION_SCALE := 1.0
const PLAGUE_TRADE_LINK_STRENGTH_MULTIPLIER := 1.10
const BORDER_EPIDEMIC_LINK_STRENGTH_MULTIPLIER := 0.95
const MAX_EVENT_SPREAD_CHANCE := 0.95
const EXTRA_GROWTH_FOOD_COST := 6
const EVENT_GROWTH_PROGRESS_LIMIT := 1.5
const EVENT_LOYALTY_PROGRESS_LIMIT := 0.99
const MAX_ABS_FOOD_DELTA_PER_TURN := 5
const MAX_ABS_GOLD_DELTA_PER_TURN := 5
const MAX_ABS_LOYALTY_DELTA_PER_TURN := 5.0
const MAX_ABS_ARMY_SPEED_MODIFIER := 0.45
const MIN_ARMY_SPEED_MULTIPLIER := 0.60
const MAX_ARMY_SPEED_MULTIPLIER := 1.40
const MAX_ARMY_MOVE_DELAY := 8
const MAX_SAVED_SEQUENCE := 1000000000

const EVENT_ORDER: Array[String] = [
	"drought",
	"poor_harvest",
	"plague",
	"festival",
	"uprising",
	"fire",
	"good_trade",
	"discovery",
	"beast_raid",
	"garrison_mutiny",
	"merchant_visit",
	"border_epidemic",
]

const EVENTS := {
	"drought": {
		"id": "drought",
		"name": "Засуха",
		"map_code": "ЗС",
		"map_color": "#b77b45",
		"negative": true,
		"category": "economy",
		"weight": 16.0,
		"duration_min": 3,
		"duration_max": 5,
		"conditions": {
			"min_city_level": 1,
			"max_city_level": 3,
			"biomes": ["plain", "farmland"],
			"min_population": 4,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 100,
			"relation_min": -100,
			"relation_max": 100,
			"relation_mode": "any",
		},
		"effects": {
			"food_per_turn": -2,
			"gold_per_turn": 0,
			"growth_modifier": -0.10,
			"loyalty_per_turn": -0.3,
			"army_speed_modifier": -0.05,
		},
		"feed_text": "В «{city}» державы «{kingdom}» началась засуха. Запасы пищи и рост населения под давлением.",
	},
	"poor_harvest": {
		"id": "poor_harvest",
		"name": "Неурожай",
		"map_code": "НУ",
		"map_color": "#a76d45",
		"negative": true,
		"category": "economy",
		"weight": 15.0,
		"duration_min": 2,
		"duration_max": 4,
		"conditions": {
			"min_city_level": 1,
			"max_city_level": 3,
			"biomes": ["plain", "farmland", "marsh"],
			"min_population": 3,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 100,
			"relation_min": -100,
			"relation_max": 100,
			"relation_mode": "any",
		},
		"effects": {
			"food_per_turn": -3,
			"gold_per_turn": 0,
			"growth_modifier": -0.20,
			"loyalty_per_turn": -0.5,
			"army_speed_modifier": -0.04,
		},
		"feed_text": "В окрестностях «{city}» державы «{kingdom}» случился неурожай. Поступление еды сокращено.",
	},
	"plague": {
		"id": "plague",
		"name": "Чума",
		"map_code": "ЧМ",
		"map_color": "#a74755",
		"negative": true,
		"category": "health",
		"weight": 7.0,
		"duration_min": 4,
		"duration_max": 7,
		"spread_chance": 0.52,
		"spread_duration_scale": 0.75,
		"conditions": {
			"min_city_level": 2,
			"max_city_level": 3,
			"biomes": ["plain", "forest", "hills", "marsh", "farmland"],
			"min_population": 8,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 100,
			"relation_min": -100,
			"relation_max": 100,
			"relation_mode": "any",
		},
		"effects": {
			"food_per_turn": -1,
			"gold_per_turn": -1,
			"growth_modifier": -0.42,
			"loyalty_per_turn": -1.0,
			"army_speed_modifier": -0.22,
		},
		"feed_text": "В «{city}» державы «{kingdom}» вспыхнула чума. Болезнь угрожает населению и торговле.",
	},
	"festival": {
		"id": "festival",
		"name": "Праздник",
		"map_code": "ПР",
		"map_color": "#6eaa83",
		"negative": false,
		"category": "growth",
		"weight": 11.0,
		"duration_min": 1,
		"duration_max": 2,
		"conditions": {
			"min_city_level": 2,
			"max_city_level": 3,
			"biomes": ["plain", "forest", "hills", "marsh", "farmland"],
			"min_population": 6,
			"max_population": 20,
			"min_loyalty": 35,
			"max_loyalty": 100,
			"relation_min": -10,
			"relation_max": 100,
			"relation_mode": "friendly",
		},
		"effects": {
			"food_per_turn": 1,
			"gold_per_turn": 1,
			"growth_modifier": 0.18,
			"loyalty_per_turn": 2.0,
			"army_speed_modifier": 0.16,
		},
		"feed_text": "В «{city}» державы «{kingdom}» устроен праздник. Настроение жителей и темп городской жизни улучшились.",
	},
	"uprising": {
		"id": "uprising",
		"name": "Восстание",
		"map_code": "ВС",
		"map_color": "#b34343",
		"negative": true,
		"category": "war",
		"weight": 8.0,
		"duration_min": 2,
		"duration_max": 4,
		"conditions": {
			"min_city_level": 1,
			"max_city_level": 3,
			"biomes": ["plain", "forest", "hills", "marsh", "farmland"],
			"min_population": 3,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 45,
			"relation_min": -100,
			"relation_max": -25,
			"relation_mode": "hostile",
		},
		"effects": {
			"food_per_turn": -1,
			"gold_per_turn": -2,
			"growth_modifier": -0.20,
			"loyalty_per_turn": -3.0,
			"army_speed_modifier": -0.28,
		},
		"feed_text": "В «{city}» державы «{kingdom}» вспыхнуло восстание. Снабжение и верность горожан падают.",
	},
	"fire": {
		"id": "fire",
		"name": "Пожар",
		"map_code": "ПЖ",
		"map_color": "#c56b3d",
		"negative": true,
		"category": "economy",
		"weight": 9.0,
		"duration_min": 1,
		"duration_max": 3,
		"conditions": {
			"min_city_level": 1,
			"max_city_level": 3,
			"biomes": ["forest", "hills", "plain", "farmland"],
			"min_population": 3,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 100,
			"relation_min": -100,
			"relation_max": 100,
			"relation_mode": "any",
		},
		"effects": {
			"food_per_turn": -1,
			"gold_per_turn": -1,
			"growth_modifier": -0.14,
			"loyalty_per_turn": -1.0,
			"army_speed_modifier": -0.16,
		},
		"feed_text": "В «{city}» державы «{kingdom}» произошёл пожар. Часть городских ресурсов потеряна.",
	},
	"good_trade": {
		"id": "good_trade",
		"name": "Хорошая торговля",
		"map_code": "ТГ",
		"map_color": "#5c9d88",
		"negative": false,
		"category": "economy",
		"weight": 13.0,
		"duration_min": 2,
		"duration_max": 4,
		"conditions": {
			"min_city_level": 2,
			"max_city_level": 3,
			"biomes": ["plain", "forest", "hills", "marsh", "farmland"],
			"min_population": 5,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 100,
			"relation_min": 15,
			"relation_max": 100,
			"relation_mode": "friendly",
			"requires_trade_link": true,
		},
		"effects": {
			"food_per_turn": 1,
			"gold_per_turn": 3,
			"growth_modifier": 0.12,
			"loyalty_per_turn": 0.5,
			"army_speed_modifier": 0.14,
		},
		"feed_text": "Торговля в «{city}» державы «{kingdom}» идёт особенно успешно. Казна получает дополнительный доход.",
	},
	"discovery": {
		"id": "discovery",
		"name": "Находка",
		"map_code": "НХ",
		"map_color": "#7d9bb8",
		"negative": false,
		"category": "economy",
		"weight": 10.0,
		"duration_min": 1,
		"duration_max": 2,
		"conditions": {
			"min_city_level": 1,
			"max_city_level": 3,
			"biomes": ["forest", "hills", "marsh"],
			"min_population": 4,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 100,
			"relation_min": -100,
			"relation_max": 100,
			"relation_mode": "any",
		},
		"effects": {
			"food_per_turn": 0,
			"gold_per_turn": 3,
			"growth_modifier": 0.08,
			"loyalty_per_turn": 0.5,
			"army_speed_modifier": 0.08,
		},
		"feed_text": "В окрестностях «{city}» державы «{kingdom}» обнаружена ценная находка. Находка пополнит казну.",
	},
	"beast_raid": {
		"id": "beast_raid",
		"name": "Нашествие зверей",
		"map_code": "ЗВ",
		"map_color": "#a25c52",
		"negative": true,
		"category": "war",
		"weight": 10.0,
		"duration_min": 2,
		"duration_max": 3,
		"conditions": {
			"min_city_level": 1,
			"max_city_level": 3,
			"biomes": ["forest", "marsh", "hills"],
			"min_population": 4,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 100,
			"relation_min": -100,
			"relation_max": 100,
			"relation_mode": "any",
		},
		"effects": {
			"food_per_turn": -1,
			"gold_per_turn": -1,
			"growth_modifier": -0.16,
			"loyalty_per_turn": -1.0,
			"army_speed_modifier": -0.22,
		},
		"feed_text": "Окрестности «{city}» державы «{kingdom}» заполонили дикие звери. Дороги и снабжение нарушены.",
	},
	"garrison_mutiny": {
		"id": "garrison_mutiny",
		"name": "Мятеж гарнизона",
		"map_code": "МГ",
		"map_color": "#a94343",
		"negative": true,
		"category": "war",
		"weight": 7.0,
		"duration_min": 2,
		"duration_max": 4,
		"conditions": {
			"min_city_level": 2,
			"max_city_level": 3,
			"biomes": ["plain", "forest", "hills", "marsh", "farmland"],
			"min_population": 5,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 58,
			"relation_min": -100,
			"relation_max": 100,
			"relation_mode": "any",
		},
		"effects": {
			"food_per_turn": -1,
			"gold_per_turn": -2,
			"growth_modifier": -0.12,
			"loyalty_per_turn": -2.5,
			"army_speed_modifier": -0.40,
		},
		"feed_text": "Гарнизон «{city}» державы «{kingdom}» поднял мятеж. Перемещение войск державы замедлено.",
	},
	"merchant_visit": {
		"id": "merchant_visit",
		"name": "Визит торговцев",
		"map_code": "КУ",
		"map_color": "#5c9c91",
		"negative": false,
		"category": "economy",
		"weight": 14.0,
		"duration_min": 1,
		"duration_max": 3,
		"conditions": {
			"min_city_level": 1,
			"max_city_level": 3,
			"biomes": ["plain", "forest", "hills", "marsh", "farmland"],
			"min_population": 2,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 100,
			"relation_min": 5,
			"relation_max": 100,
			"relation_mode": "friendly",
		},
		"effects": {
			"food_per_turn": 1,
			"gold_per_turn": 2,
			"growth_modifier": 0.08,
			"loyalty_per_turn": 0.5,
			"army_speed_modifier": 0.08,
		},
		"feed_text": "В «{city}» державы «{kingdom}» прибыли торговцы. Город получает дополнительные товары и золото.",
	},
	"border_epidemic": {
		"id": "border_epidemic",
		"name": "Эпидемия на границе",
		"map_code": "ЭП",
		"map_color": "#9b4c61",
		"negative": true,
		"category": "health",
		"weight": 8.0,
		"duration_min": 3,
		"duration_max": 5,
		"spread_chance": 0.42,
		"spread_duration_scale": 0.75,
		"conditions": {
			"min_city_level": 1,
			"max_city_level": 3,
			"biomes": ["plain", "forest", "hills", "marsh", "farmland"],
			"min_population": 3,
			"max_population": 20,
			"min_loyalty": 0,
			"max_loyalty": 100,
			"relation_min": -100,
			"relation_max": 100,
			"relation_mode": "any",
			"requires_border_link": true,
		},
		"effects": {
			"food_per_turn": -1,
			"gold_per_turn": 0,
			"growth_modifier": -0.30,
			"loyalty_per_turn": -0.8,
			"army_speed_modifier": -0.15,
		},
		"feed_text": "У границ «{kingdom}» обнаружена эпидемия, затронувшая город «{city}». Болезнь может перейти к соседям.",
	},
}


static func get_event(event_id: String) -> Dictionary:
	var value: Variant = EVENTS.get(event_id, {})
	return value.duplicate(true) if value is Dictionary else {}


static func get_all_events() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event_id in EVENT_ORDER:
		var value: Variant = EVENTS.get(event_id, {})
		if value is Dictionary:
			result.append(value.duplicate(true))
	return result


static func has_event(event_id: String) -> bool:
	return EVENTS.has(event_id)
