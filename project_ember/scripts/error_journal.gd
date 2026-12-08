extends Node

## Ограниченный журнал ошибок для диагностики релизной Android-сборки.
## Записывает только явно переданные приложением события; не перехватывает произвольный logcat.

const LOG_PATH := "user://project_ember_errors.log"
const MAX_LOG_BYTES := 128 * 1024
const MAX_ENTRY_CHARS := 2048
const MAX_PENDING_NOTICES := 4

var _pending_notices: Array[String] = []
var _once_keys: Dictionary = {}


func record_error(message: String, context: String = "", notify_user: bool = false) -> void:
	_append_entry("ОШИБКА", message, context)
	if notify_user:
		queue_user_notice("Произошла ошибка. Подробности доступны в журнале диагностики.")


func record_error_once(key: String, message: String, context: String = "", notify_user: bool = false) -> void:
	if _once_keys.has(key):
		return
	_once_keys[key] = true
	record_error(message, context, notify_user)


func record_warning(message: String, context: String = "", notify_user: bool = false) -> void:
	_append_entry("ПРЕДУПРЕЖДЕНИЕ", message, context)
	if notify_user:
		queue_user_notice(message)


func record_warning_once(key: String, message: String, context: String = "", notify_user: bool = false) -> void:
	if _once_keys.has(key):
		return
	_once_keys[key] = true
	record_warning(message, context, notify_user)


func record_info(message: String, context: String = "") -> void:
	_append_entry("ИНФО", message, context)


func get_log_text() -> String:
	if not FileAccess.file_exists(LOG_PATH):
		return "Журнал ошибок пуст. Ошибок приложения пока не зарегистрировано."
	var file := FileAccess.open(LOG_PATH, FileAccess.READ)
	if file == null:
		return "Не удалось прочитать журнал ошибок приложения."
	var content := file.get_as_text()
	file.close()
	return content if not content.strip_edges().is_empty() else "Журнал ошибок пуст."


func get_log_file_path() -> String:
	return LOG_PATH


func copy_log_to_clipboard() -> bool:
	DisplayServer.clipboard_set(get_log_text())
	return true


func queue_user_notice(message: String) -> void:
	var clean_message := message.strip_edges()
	if clean_message.is_empty() or _pending_notices.has(clean_message):
		return
	var toast := get_tree().get_first_node_in_group("ember_toast_manager") if is_inside_tree() else null
	if is_instance_valid(toast) and toast.has_method("show_toast"):
		toast.call_deferred("show_toast", clean_message, 4.0, "!")
		return
	while _pending_notices.size() >= MAX_PENDING_NOTICES:
		_pending_notices.pop_front()
	_pending_notices.append(clean_message)


func flush_pending_notices(toast: Node) -> void:
	if not is_instance_valid(toast) or not toast.has_method("show_toast"):
		return
	for message in _pending_notices:
		toast.call_deferred("show_toast", message, 4.0, "!")
	_pending_notices.clear()


func _append_entry(level: String, message: String, context: String) -> void:
	var safe_message := message.replace("\r", " ").replace("\n", " ").strip_edges()
	var safe_context := context.replace("\r", " ").replace("\n", " ").strip_edges()
	if safe_message.length() > MAX_ENTRY_CHARS:
		safe_message = safe_message.substr(0, MAX_ENTRY_CHARS)
	var timestamp := Time.get_datetime_string_from_system(false, true)
	var version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	var context_prefix := " [%s]" % safe_context if not safe_context.is_empty() else ""
	var entry := "[%s] [%s] [v%s]%s %s\n" % [timestamp, level, version, context_prefix, safe_message]
	var content := ""
	if FileAccess.file_exists(LOG_PATH):
		var existing := FileAccess.open(LOG_PATH, FileAccess.READ)
		if existing != null:
			content = existing.get_as_text()
			existing.close()
	content += entry
	while content.to_utf8_buffer().size() > MAX_LOG_BYTES:
		var newline_index := content.find("\n")
		if newline_index < 0:
			content = content.substr(maxi(0, content.length() - 4096))
			break
		content = content.substr(newline_index + 1)
	var output := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if output == null:
		push_warning("Не удалось записать журнал ошибок приложения.")
		return
	output.store_string(content)
	output.flush()
	output.close()
