extends "res://scripts/character/character_state.gd"

var fail_profession_set: bool = false
var corrupt_profession_set: bool = false


func set_profession_progress(
	target_profession_id: String, new_level: int, new_exp: int
) -> bool:
	var succeeded := super.set_profession_progress(
		target_profession_id, new_level, new_exp
	)
	if not succeeded:
		return false
	if fail_profession_set:
		return false
	if corrupt_profession_set:
		profession_progress[target_profession_id] = {
			"level": new_level,
			"exp": new_exp + 1,
		}
	return true
