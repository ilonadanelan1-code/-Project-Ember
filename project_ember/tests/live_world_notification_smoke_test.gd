extends Node

const NotificationCatalog = preload("res://scripts/live_world_notification_catalog.gd")
const ToastManagerScript = preload("res://scripts/toast_manager.gd")
const LiveWorldScene = preload("res://scenes/live_world.tscn")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _notification_record(priority: String, key: String, message: String = "Тестовое событие") -> Dictionary:
	return {
		"priority": priority,
		"category": "events",
		"message": message,
		"dedupe_key": key,
		"target_kind": "auto",
		"cell": [0, 0],
		"kingdom_ids": [],
	}


func _run() -> void:
	var old_settings := NotificationCatalog.normalize_settings(null)
	_check(bool(old_settings.get("critical", false)), "old saves default to visible critical notifications")
	_check(bool(old_settings.get("important", false)), "old saves default to visible important notifications")
	_check(not bool(old_settings.get("background", true)), "background notifications default to hidden to avoid turn spam")
	_check(bool(old_settings.get("vibration_critical", false)), "critical vibration defaults to enabled")

	var observer_id := WorldGeneratorScript.KINGDOM_COUNT
	_check(NotificationCatalog.resolve_priority("Герой Артур державы «Наблюдатель» погиб в бою.", "war", [observer_id], observer_id) == NotificationCatalog.PRIORITY_CRITICAL, "observer hero death is critical")
	_check(NotificationCatalog.resolve_priority("Осада города «Северный» началась.", "war", [observer_id], observer_id) == NotificationCatalog.PRIORITY_CRITICAL, "observer city siege is critical")
	_check(NotificationCatalog.resolve_priority("Держава напала на город игрока.", "war", [], observer_id) == NotificationCatalog.PRIORITY_CRITICAL, "explicit attack on the player is critical")
	_check(NotificationCatalog.resolve_priority("Держава: захватил незащищённый город «Тверь».", "war", [], observer_id) == NotificationCatalog.PRIORITY_CRITICAL, "capture of an undefended player city is critical even without the explicit player wording")
	_check(NotificationCatalog.resolve_priority("Держава: захватил незащищенный город «Тверь».", "war", [], observer_id) == NotificationCatalog.PRIORITY_CRITICAL, "capture of an undefended player city without ё remains critical")
	_check(NotificationCatalog.resolve_priority("Поселение выросло до уровня города.", "growth", [], observer_id) == NotificationCatalog.PRIORITY_IMPORTANT, "city growth is important")
	_check(NotificationCatalog.resolve_priority("СРАЖЕНИЕ: Враг победил Наблюдателя.", "war", [observer_id], observer_id, true) == NotificationCatalog.PRIORITY_CRITICAL, "battle defending the observer realm is critical")
	_check(NotificationCatalog.resolve_priority("СРАЖЕНИЕ: Наблюдатель победил врага.", "war", [observer_id], observer_id, false) == NotificationCatalog.PRIORITY_IMPORTANT, "observer-initiated battle is not misclassified as an incoming attack")
	_check(NotificationCatalog.resolve_priority("Империя напала на Наблюдателя.", "war", [observer_id], observer_id, false, true) == NotificationCatalog.PRIORITY_CRITICAL, "named incoming attack on the observer realm is critical")
	_check(NotificationCatalog.resolve_priority("Державы заключили торговый договор.", "diplomacy", [], observer_id) == NotificationCatalog.PRIORITY_IMPORTANT, "treaties are important")
	_check(NotificationCatalog.resolve_priority("Ход 25 · Держава получила обычный доход.", "economy", [], observer_id) == NotificationCatalog.PRIORITY_BACKGROUND, "ordinary turn reports are background")
	_check(NotificationCatalog.make_dedupe_key("Ход 10 · Осада города «Северный»: 20%", "war", "settlement") == NotificationCatalog.make_dedupe_key("Ход 11 · Осада города «Северный»: 35%", "war", "settlement"), "repeated siege progress shares one notification key")

	var manager := ToastManagerScript.new()
	manager.name = "NotificationToastManagerSmoke"
	add_child(manager)
	manager.call("configure_notifications", old_settings)
	_check(not manager.is_processing(), "ToastManager does no idle per-frame work when no toasts are visible")

	manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_CRITICAL, "critical_one", "Герой погиб"))
	_check(int(manager.call("get_notification_count")) == 1, "critical notification is accepted")
	manager.call("_process", 60.0)
	_check(int(manager.call("get_notification_count")) == 1, "critical notification remains until tapped")

	manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_CRITICAL, "critical_two", "Город под осадой"))
	manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_CRITICAL, "critical_three", "На тебя напали"))
	manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_CRITICAL, "critical_four", "Погиб ещё один герой"))
	_check(int(manager.call("get_notification_count")) == 4, "critical overflow is queued instead of deleting a persistent alert")
	var visible_cards := 0
	for index in range(3):
		var card := manager.get_node_or_null("LiveWorldNotificationCard%d" % index) as Button
		if is_instance_valid(card) and card.visible:
			visible_cards += 1
	_check(visible_cards == NotificationCatalog.MAX_VISIBLE_NOTIFICATIONS, "no more than three notification cards are visible")
	manager.call("_on_notification_card_pressed", 0)
	_check(int(manager.call("get_notification_count")) == 3, "tapping a critical card dismisses it and reveals the queued alert")

	var settings := NotificationCatalog.default_settings()
	settings["critical"] = false
	manager.call("set_notification_settings", settings)
	_check(int(manager.call("get_notification_count")) == 0, "disabling a category removes its pending notifications")
	manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_CRITICAL, "filtered", "Фильтрованный сигнал"))
	_check(int(manager.call("get_notification_count")) == 0, "disabled categories reject new notifications")

	settings["critical"] = true
	settings["important"] = true
	manager.call("set_notification_settings", settings)
	manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_IMPORTANT, "priority_important", "Важное событие"))
	manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_CRITICAL, "priority_critical", "Критичное событие"))
	var priority_card := manager.get_node("LiveWorldNotificationCard0/NotificationText") as Label
	_check(is_instance_valid(priority_card) and priority_card.text.begins_with("⚠"), "critical alerts are promoted above important alerts")

	settings["critical"] = false
	settings["important"] = false
	manager.call("set_notification_settings", settings)
	settings["important"] = true
	manager.call("set_notification_settings", settings)
	for index in range(4):
		manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_IMPORTANT, "queued_%d" % index, "Событие очереди %d" % index))
	_check(int(manager.call("get_notification_count")) == 4, "notifications beyond the three visible cards remain queued")
	manager.call("_process", NotificationCatalog.NOTIFICATION_LIFETIME_SECONDS + 0.1)
	_check(int(manager.call("get_notification_count")) == 0, "queued and visible non-critical notifications both expire after six seconds")

	manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_IMPORTANT, "merge_key", "Важное событие"))
	manager.call("notify_event", _notification_record(NotificationCatalog.PRIORITY_IMPORTANT, "merge_key", "Важное событие"))
	_check(int(manager.call("get_notification_count")) == 1, "duplicate notifications merge into one card")
	var merged_card := manager.get_node("LiveWorldNotificationCard0/NotificationText") as Label
	_check(is_instance_valid(merged_card) and merged_card.text.contains("×2"), "merged notification displays its event counter")
	manager.call("_process", NotificationCatalog.NOTIFICATION_LIFETIME_SECONDS + 0.1)
	_check(int(manager.call("get_notification_count")) == 0, "non-critical notifications expire after six seconds")

	var live_world := LiveWorldScene.instantiate()
	_check(is_instance_valid(live_world), "production Live World scene can be instantiated")
	var live_world_script := live_world.get_script() as Script
	var constant_map: Dictionary = live_world_script.get_script_constant_map() if is_instance_valid(live_world_script) else {}
	_check(int(constant_map.get("SAVE_VERSION", -1)) == 1, "Live World SAVE_VERSION remains one")
	_check(live_world.has_method("_on_live_world_notification_activated"), "notification click is wired to Live World navigation and event cards")
	_check(live_world.has_method("_on_live_world_notification_settings_changed"), "notification preferences are persisted through Live World save flow")

	manager.queue_free()
	live_world.free()
	for _frame in range(2):
		await get_tree().process_frame
	if _failures == 0:
		print("All %d Live World notification smoke checks passed." % _checks)
		get_tree().quit(0)
	else:
		push_error("%d of %d Live World notification smoke checks failed." % [_failures, _checks])
		get_tree().quit(1)
