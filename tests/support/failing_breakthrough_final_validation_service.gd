extends "res://scripts/cultivation/breakthrough_service.gd"


func _major_final_state_matches(
	_character_state,
	_wallet,
	_state_before: Dictionary,
	_plan: Dictionary,
	_expected_wallet_after: Dictionary
) -> bool:
	return false
