class_name WarriorFightingSpiritRuntime
extends RefCounted

var _interval_seconds := 0.0
var _damage_per_stack := 0.0
var _maximum_stacks := 0
var _stack_count := 0
var _next_stack_at := INF
var _time_epsilon := 0.0


func _init(
	_profession_level: int,
	profession_parameters: Dictionary,
	time_epsilon: float
) -> void:
	_interval_seconds = float(
		profession_parameters.get("fighting_spirit_interval_seconds", 0.0)
	)
	_damage_per_stack = float(
		profession_parameters.get("fighting_spirit_damage_per_stack", 0.0)
	)
	_maximum_stacks = int(
		profession_parameters.get("fighting_spirit_max_stacks", 0)
	)
	_time_epsilon = time_epsilon
	if is_valid():
		_next_stack_at = _interval_seconds


func is_valid() -> bool:
	return (
		_interval_seconds > 0.0
		and _damage_per_stack > 0.0
		and _maximum_stacks > 0
		and _time_epsilon > 0.0
	)


func get_next_scheduled_time() -> float:
	return _next_stack_at


func process_due(current_time: float) -> Dictionary:
	if (
		not is_valid()
		or _next_stack_at > current_time + _time_epsilon
	):
		return {}
	if _stack_count < _maximum_stacks:
		_stack_count += 1
	_next_stack_at = (
		INF
		if _stack_count >= _maximum_stacks
		else _next_stack_at + _interval_seconds
	)
	return {
		"action": "fighting_spirit_stack",
		"stack_count": _stack_count,
		"maximum_stacks": _maximum_stacks,
		"damage_multiplier": get_outgoing_damage_multiplier(),
	}


func get_outgoing_damage_multiplier() -> float:
	return 1.0 + _damage_per_stack * _stack_count


func get_snapshot() -> Dictionary:
	return {
		"passive_id": "warrior_fighting_spirit",
		"stack_count": _stack_count,
		"maximum_stacks": _maximum_stacks,
		"damage_per_stack": _damage_per_stack,
		"damage_multiplier": get_outgoing_damage_multiplier(),
		"next_stack_at": _next_stack_at,
	}
