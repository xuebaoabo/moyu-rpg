extends RefCounted

var call_count: int = 0
var _seed: int = 0
var _values: Array[float] = []
var _next_index: int = 0


func _init(values: Array = [], seed_value: int = 0) -> void:
	_seed = seed_value
	for value in values:
		_values.append(float(value))


func next_float() -> float:
	var value := 0.999999
	if _next_index < _values.size():
		value = _values[_next_index]
	_next_index += 1
	call_count += 1
	return value


func get_seed() -> int:
	return _seed
