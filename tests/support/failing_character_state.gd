extends "res://scripts/character/character_state.gd"

var successful_level_ups_before_failure: int = 1
var level_up_call_count: int = 0


func level_up(foundation_growth: Dictionary, maximum_level: int) -> bool:
	if level_up_call_count >= successful_level_ups_before_failure:
		return false
	level_up_call_count += 1
	return super.level_up(foundation_growth, maximum_level)
