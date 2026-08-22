extends "res://scripts/character/character_state.gd"

const MODE_REJECT_AFTER_MUTATION := "reject_after_mutation"
const MODE_COMMIT_MISMATCH := "commit_mismatch"

var failure_mode: String = MODE_REJECT_AFTER_MUTATION


func copy_from(source, minimum_character_level: int = 1) -> void:
	level = source.level
	current_exp = source.current_exp
	global_layer = source.global_layer
	major_realm = source.major_realm
	minor_layer = source.minor_layer
	cultivation = source.cultivation
	foundation_hp = source.foundation_hp
	foundation_atk = source.foundation_atk
	foundation_def = source.foundation_def
	profession_id = source.profession_id
	profession_level = source.profession_level
	profession_exp = source.profession_exp
	profession_progress = source.profession_progress.duplicate(true)
	equipped_items = source.equipped_items.duplicate(true)
	slot_enhancement_levels = source.slot_enhancement_levels.duplicate(true)
	_minimum_character_level = minimum_character_level
	_minimum_minor_layer = 1


func apply_layer_breakthrough(
	new_global_layer: int, new_major_realm: String, new_minor_layer: int
) -> bool:
	var applied := super.apply_layer_breakthrough(
		new_global_layer, new_major_realm, new_minor_layer
	)
	if not applied:
		return false
	if failure_mode == MODE_REJECT_AFTER_MUTATION:
		return false
	if failure_mode == MODE_COMMIT_MISMATCH:
		minor_layer += 1
	return true
