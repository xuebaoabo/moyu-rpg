class_name SessionLootBridge
extends RefCounted

var last_error: String = ""

var _session_controller
var _loot_generator
var _session_event_cursor: int = 0
var _pending_results: Array = []
var _pending_errors: Array[Dictionary] = []


func _init(dependencies: Dictionary = {}) -> void:
	_session_controller = dependencies.get("session_controller")
	_loot_generator = dependencies.get("loot_generator")


func process() -> bool:
	last_error = ""
	if not _object_has_method(_session_controller, "get_session_events_since"):
		return _append_bridge_error({}, "Session event source is unavailable")
	if (
		not _object_has_method(_loot_generator, "generate_for_battle_finished")
		or not _object_has_method(_loot_generator, "get_last_error")
	):
		return _append_bridge_error({}, "LootGenerator is unavailable")
	var events_value: Variant = _session_controller.call(
		"get_session_events_since", _session_event_cursor
	)
	if typeof(events_value) != TYPE_ARRAY:
		return _append_bridge_error({}, "Session event source returned an invalid stream")

	var succeeded := true
	for event_value in events_value:
		if typeof(event_value) != TYPE_DICTIONARY:
			succeeded = _append_bridge_error({}, "Session event stream contains a non-object")
			continue
		var session_event: Dictionary = event_value
		var sequence := int(session_event.get("sequence", 0))
		if sequence <= _session_event_cursor:
			continue
		_session_event_cursor = sequence
		if String(session_event.get("type", "")) != "battle_finished":
			continue
		var payload_value: Variant = session_event.get("payload")
		if typeof(payload_value) != TYPE_DICTIONARY:
			succeeded = _append_bridge_error(
				session_event, "battle_finished event has an invalid payload"
			)
			continue
		var payload: Dictionary = payload_value
		if String(payload.get("outcome", "")) != "victory":
			continue

		var result = _loot_generator.call("generate_for_battle_finished", session_event)
		if result == null:
			var generation_error := String(_loot_generator.call("get_last_error"))
			if generation_error.is_empty():
				generation_error = "LootGenerator returned no result for victory"
			succeeded = _append_bridge_error(session_event, generation_error)
			continue
		_pending_results.append(result)
		if _object_has_method(result, "is_success") and not bool(result.call("is_success")):
			var result_error := String(result.get("error"))
			if result_error.is_empty():
				result_error = "Loot generation failed after seed allocation"
			succeeded = _append_bridge_error(session_event, result_error)
	return succeeded


func get_session_event_cursor() -> int:
	return _session_event_cursor


func get_pending_result_count() -> int:
	return _pending_results.size()


func drain_pending_results() -> Array:
	var drained := _pending_results.duplicate()
	_pending_results.clear()
	return drained


func drain_pending_errors() -> Array[Dictionary]:
	var drained: Array[Dictionary] = []
	for error_entry in _pending_errors:
		drained.append(error_entry.duplicate(true))
	_pending_errors.clear()
	return drained


func get_last_error() -> String:
	return last_error


func _append_bridge_error(session_event: Dictionary, message: String) -> bool:
	last_error = message
	var payload_value: Variant = session_event.get("payload", {})
	var payload: Dictionary = payload_value if typeof(payload_value) == TYPE_DICTIONARY else {}
	_pending_errors.append(
		{
			"source_session_event_sequence": int(session_event.get("sequence", 0)),
			"battle_serial": int(payload.get("battle_serial", 0)),
			"stage_number": int(payload.get("stage_number", 0)),
			"error": message,
		}
	)
	return false


static func _object_has_method(value: Variant, method_name: String) -> bool:
	return typeof(value) == TYPE_OBJECT and value != null and value.has_method(method_name)
