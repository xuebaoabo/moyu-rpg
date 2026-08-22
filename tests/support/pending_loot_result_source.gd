extends RefCounted

var _pending_results: Array = []


func _init(results: Array = []) -> void:
	_pending_results = results.duplicate()


func get_pending_result_count() -> int:
	return _pending_results.size()


func drain_pending_results() -> Array:
	var drained := _pending_results.duplicate()
	_pending_results.clear()
	return drained
