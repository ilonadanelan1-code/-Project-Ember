class_name EmberDiagnostics
extends RefCounted

## Безопасный мост к журналу приложения.
## При запуске изолированных CLI-тестов без Autoload вызовы становятся пустыми.

static func record_error(message: String, context: String = "", notify_user: bool = false) -> void:
	_dispatch("record_error", [message, context, notify_user])


static func record_error_once(key: String, message: String, context: String = "", notify_user: bool = false) -> void:
	_dispatch("record_error_once", [key, message, context, notify_user])


static func record_warning(message: String, context: String = "", notify_user: bool = false) -> void:
	_dispatch("record_warning", [message, context, notify_user])


static func record_warning_once(key: String, message: String, context: String = "", notify_user: bool = false) -> void:
	_dispatch("record_warning_once", [key, message, context, notify_user])


static func record_info(message: String, context: String = "") -> void:
	_dispatch("record_info", [message, context])


static func _dispatch(method_name: String, arguments: Array) -> void:
	var main_loop := Engine.get_main_loop()
	if not main_loop is SceneTree:
		return
	var scene_tree := main_loop as SceneTree
	if scene_tree.root == null:
		return
	var journal := scene_tree.root.get_node_or_null("ErrorJournal")
	if is_instance_valid(journal) and journal.has_method(method_name):
		journal.callv(method_name, arguments)
