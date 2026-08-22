extends "res://scripts/cultivation/breakthrough_service.gd"

var evaluate_call_count: int = 0
var attempt_call_count: int = 0


func evaluate_breakthrough(character_state, wallet = null):
	evaluate_call_count += 1
	return super.evaluate_breakthrough(character_state, wallet)


func attempt_breakthrough(character_state, wallet = null):
	attempt_call_count += 1
	return super.attempt_breakthrough(character_state, wallet)
