extends RefCounted

const GameRNGScript = preload("res://scripts/core/game_rng.gd")

var call_count: int = 0
var _rng


func _init(seed_value: int) -> void:
	_rng = GameRNGScript.new(seed_value)


func next_seed() -> int:
	call_count += 1
	return int(_rng.next_seed())


func get_seed() -> int:
	return int(_rng.get_seed())
