extends RefCounted
class_name LiveWorldTaskResult

var _mutex := Mutex.new()
var _payload: Dictionary = {}
var _has_payload: bool = false


func publish(payload: Dictionary) -> void:
	_mutex.lock()
	_payload = payload
	_has_payload = true
	_mutex.unlock()


func take_result() -> Dictionary:
	_mutex.lock()
	var result := _payload
	_payload = {}
	_has_payload = false
	_mutex.unlock()
	return result


func has_result() -> bool:
	_mutex.lock()
	var result := _has_payload
	_mutex.unlock()
	return result
