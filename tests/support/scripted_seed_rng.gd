extends RefCounted

var call_count: int = 0
var _seeds: Array[int] = []
var _next_index: int = 0


func _init(seed_values: Array = []) -> void:
	for seed_value in seed_values:
		_seeds.append(int(seed_value))


func next_seed() -> int:
	var seed_value := _next_index + 1
	if _next_index < _seeds.size():
		seed_value = _seeds[_next_index]
	_next_index += 1
	call_count += 1
	return seed_value
