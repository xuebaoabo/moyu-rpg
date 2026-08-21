class_name GameRNG
extends RefCounted

var _initial_seed: int = 0
var _random: RandomNumberGenerator


func _init(seed_value: int = 0) -> void:
	_initial_seed = seed_value
	_random = RandomNumberGenerator.new()
	_random.seed = seed_value


func next_float() -> float:
	return _random.randf()


func next_seed() -> int:
	return int(_random.randi())


func get_seed() -> int:
	return _initial_seed
