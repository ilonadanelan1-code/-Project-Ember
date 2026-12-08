extends RefCounted

const MAX_VISIBLE_NOTIFICATIONS := 3
const MAX_QUEUED_NOTIFICATIONS := 24
const NOTIFICATION_LIFETIME_SECONDS := 6.0
const CRITICAL_VIBRATION_MSEC := 100
const NOTIFICATION_CARD_WIDTH := 312.0
const NOTIFICATION_CARD_HEIGHT := 52.0
const NOTIFICATION_CARD_GAP := 5.0
const NOTIFICATION_BADGE_WIDTH := 116.0
const NOTIFICATION_BADGE_HEIGHT := 48.0
const SETTINGS_PANEL_WIDTH := 244.0
const SETTINGS_PANEL_HEIGHT := 284.0

const PRIORITY_CRITICAL := "critical"
const PRIORITY_IMPORTANT := "important"
const PRIORITY_BACKGROUND := "background"

static func default_settings() -> Dictionary:
	return {
		"critical": true,
		"important": true,
		"background": false,
		"vibration_critical": true,
	}


static func normalize_settings(value: Variant) -> Dictionary:
	var result := default_settings()
	if not value is Dictionary:
		return result
	var source: Dictionary = value
	for key in ["critical", "important", "background", "vibration_critical"]:
		if source.has(key):
			result[key] = bool(source.get(key, result[key]))
	return result


static func is_priority_enabled(settings_value: Variant, priority: String) -> bool:
	var settings := normalize_settings(settings_value)
	return bool(settings.get(priority, false))


static func resolve_priority(message: String, category: String, kingdom_ids: Array, observer_id: int, observer_is_defender: bool = false, observer_is_attack_target: bool = false) -> String:
	var text_value := message.to_lower()
	var concerns_observer := kingdom_ids.has(observer_id)
	var hero_died := text_value.contains("герой") and (
		text_value.contains("погиб") or text_value.contains("убит") or text_value.contains("умер")
	)
	var siege_event := text_value.contains("осад")
	var observer_battle := concerns_observer and text_value.contains("сраж")
	var attack_event := (
		text_value.contains("атак") or text_value.contains("напал") or text_value.contains("напад") or
		text_value.contains("вторг") or text_value.contains("захватил город игрока") or
		text_value.contains("незащищённый город") or text_value.contains("незащищенный город") or
		(text_value.contains("город") and text_value.contains("захват"))
	)
	var explicit_player_target := (
		text_value.contains("твоей держав") or text_value.contains("державу игрока") or
		text_value.contains("державе игрока") or text_value.contains("на тебя") or
		text_value.contains("армии игрока") or text_value.contains("город игрока") or
		text_value.contains("города игрока") or
		text_value.contains("незащищённый город") or text_value.contains("незащищенный город")
	)
	if (hero_died or siege_event) and concerns_observer:
		return PRIORITY_CRITICAL
	if observer_is_defender or observer_is_attack_target or explicit_player_target:
		return PRIORITY_CRITICAL
	if hero_died or siege_event or attack_event or observer_battle:
		return PRIORITY_IMPORTANT
	if category == "growth":
		return PRIORITY_IMPORTANT
	if category in ["events", "diplomacy"]:
		return PRIORITY_IMPORTANT
	if text_value.contains("договор") or text_value.contains("союз") or text_value.contains("перемир"):
		return PRIORITY_IMPORTANT
	return PRIORITY_BACKGROUND


static func infer_target_kind(message: String, priority: String) -> String:
	var text_value := message.to_lower()
	if text_value.contains("герой") or text_value.contains("полковод"):
		return "kingdom"
	if text_value.contains("город") or text_value.contains("столиц") or text_value.contains("поселен") or text_value.contains("осад"):
		return "settlement"
	if text_value.contains("сраж") or text_value.contains("бой") or text_value.contains("атак") or text_value.contains("напал") or text_value.contains("вторг"):
		return "army"
	if priority == PRIORITY_IMPORTANT and (text_value.contains("договор") or text_value.contains("союз")):
		return "kingdom"
	return "auto"


static func make_dedupe_key(message: String, category: String, target_kind: String) -> String:
	var normalized := message.strip_edges().to_lower()
	if normalized.begins_with("ход "):
		var separator := normalized.find(" · ")
		if separator >= 0:
			normalized = normalized.substr(separator + 3)
	if target_kind == "settlement" and normalized.contains("осад"):
		var quoted_city := _first_quoted_name(normalized)
		if not quoted_city.is_empty():
			return "siege:%s" % quoted_city
	if target_kind == "kingdom" and normalized.contains("герой"):
		var hero_start := normalized.find("герой ")
		var hero_end := normalized.find(" державы", hero_start + 6)
		if hero_start >= 0 and hero_end > hero_start:
			var hero_name := normalized.substr(hero_start + 6, hero_end - hero_start - 6).strip_edges()
			if not hero_name.is_empty():
				return "hero:%s" % hero_name
	return "%s:%s" % [category, normalized]


static func _first_quoted_name(value: String) -> String:
	var opening := value.find("«")
	if opening < 0:
		return ""
	var closing := value.find("»", opening + 1)
	if closing <= opening:
		return ""
	return value.substr(opening + 1, closing - opening - 1).strip_edges()


static func priority_icon(priority: String) -> String:
	match priority:
		PRIORITY_CRITICAL:
			return "⚠"
		PRIORITY_IMPORTANT:
			return "◆"
		_:
			return "•"
