class_name CharacterState
extends RefCounted

var level: int = 0
var current_exp: int = 0
var global_layer: int = 0
var major_realm: String = ""
var minor_layer: int = 0
var cultivation: int = 0

var foundation_hp: float = 0.0
var foundation_atk: float = 0.0
var foundation_def: float = 0.0

var profession_id: String = ""
var profession_level: int = 0
var profession_exp: int = 0
var profession_progress: Dictionary = {}

var equipped_items: Dictionary = {}
# M6 keeps this serialized shape only as a legacy placeholder. Production slot
# enhancement reads and mutates the independent SlotEnhancementState instead.
var slot_enhancement_levels: Dictionary = {}

var _minimum_character_level: int = 0
var _minimum_profession_level: int = 0
var _minimum_minor_layer: int = 0


static func create_default(
	core_stats_config: Dictionary,
	progression_config: Dictionary,
	equipment_slots_config: Dictionary,
	initial_profession_id: String = ""
):
	var state := CharacterState.new()
	var initial_stats: Dictionary = core_stats_config.get("initial_stats", {})
	state.foundation_hp = float(initial_stats.get("hp", 0.0))
	state.foundation_atk = float(initial_stats.get("atk", 0.0))
	state.foundation_def = float(initial_stats.get("def", 0.0))
	var level_rules: Dictionary = progression_config.get("character_level", {})
	state._minimum_character_level = int(level_rules.get("minimum", 0))
	state.level = state._minimum_character_level
	var profession_level_rules: Dictionary = progression_config.get("profession_level", {})
	state._minimum_profession_level = int(profession_level_rules.get("minimum", 0))
	state.profession_level = state._minimum_profession_level
	var state_defaults: Dictionary = progression_config.get("state_defaults", {})
	state.global_layer = int(state_defaults.get("global_layer", 0))
	state._minimum_minor_layer = int(state_defaults.get("minor_layer", 0))
	state.minor_layer = state._minimum_minor_layer
	var realms: Array = progression_config.get("major_realms", [])
	if not realms.is_empty() and typeof(realms[0]) == TYPE_DICTIONARY:
		state.major_realm = String((realms[0] as Dictionary).get("id", ""))
	for slot_value in equipment_slots_config.get("slots", []):
		if typeof(slot_value) != TYPE_DICTIONARY:
			continue
		var slot_id := String((slot_value as Dictionary).get("id", ""))
		if slot_id.is_empty():
			continue
		state.equipped_items[slot_id] = null
		state.slot_enhancement_levels[slot_id] = 0
	if not initial_profession_id.is_empty():
		state.profession_id = initial_profession_id
		state.profession_progress[initial_profession_id] = {
			"level": state.profession_level,
			"exp": state.profession_exp,
		}
	return state


func level_up(foundation_growth: Dictionary, maximum_level: int) -> bool:
	if level >= maximum_level:
		return false
	foundation_hp += float(foundation_growth.get("hp", 0.0))
	foundation_atk += float(foundation_growth.get("atk", 0.0))
	foundation_def += float(foundation_growth.get("def", 0.0))
	level += 1
	return true


func apply_layer_breakthrough(
	new_global_layer: int, new_major_realm: String, new_minor_layer: int
) -> bool:
	if new_global_layer <= global_layer or new_minor_layer < _minimum_minor_layer:
		return false
	global_layer = new_global_layer
	major_realm = new_major_realm
	minor_layer = new_minor_layer
	level = _minimum_character_level
	current_exp = 0
	return true


func switch_profession(new_profession_id: String) -> bool:
	if new_profession_id.is_empty():
		return false
	_store_active_profession_progress()
	profession_id = new_profession_id
	var progress: Dictionary = profession_progress.get(
		new_profession_id,
		{
			"level": _minimum_profession_level,
			"exp": 0,
		}
	)
	profession_level = int(progress.get("level", _minimum_profession_level))
	profession_exp = int(progress.get("exp", 0))
	profession_progress[new_profession_id] = {
		"level": profession_level,
		"exp": profession_exp,
	}
	return true


func set_active_profession_progress(new_level: int, new_exp: int) -> void:
	profession_level = maxi(_minimum_profession_level, new_level)
	profession_exp = maxi(0, new_exp)
	_store_active_profession_progress()


func get_profession_progress(target_profession_id: String) -> Dictionary:
	if target_profession_id.is_empty():
		return {}
	if target_profession_id == profession_id:
		return {
			"level": profession_level,
			"exp": profession_exp,
		}
	var progress_value: Variant = profession_progress.get(target_profession_id)
	if typeof(progress_value) != TYPE_DICTIONARY:
		return {
			"level": _minimum_profession_level,
			"exp": 0,
		}
	var progress: Dictionary = progress_value
	return {
		"level": int(progress.get("level", _minimum_profession_level)),
		"exp": int(progress.get("exp", 0)),
	}


func set_profession_progress(
	target_profession_id: String, new_level: int, new_exp: int
) -> bool:
	if (
		target_profession_id.is_empty()
		or new_level < _minimum_profession_level
		or new_exp < 0
	):
		return false
	profession_progress[target_profession_id] = {
		"level": new_level,
		"exp": new_exp,
	}
	if target_profession_id == profession_id:
		profession_level = new_level
		profession_exp = new_exp
	return true


func foundation_snapshot() -> Dictionary:
	return {
		"hp": foundation_hp,
		"atk": foundation_atk,
		"def": foundation_def,
	}


func save_snapshot(profession_ids: Array[String]) -> Dictionary:
	_store_active_profession_progress()
	var saved_profession_progress: Dictionary = {}
	for saved_profession_id in profession_ids:
		if saved_profession_id.is_empty() or saved_profession_progress.has(saved_profession_id):
			return {}
		saved_profession_progress[saved_profession_id] = get_profession_progress(
			saved_profession_id
		)
	return {
		"level": level,
		"current_exp": current_exp,
		"global_layer": global_layer,
		"cultivation": cultivation,
		"foundation_hp": foundation_hp,
		"foundation_atk": foundation_atk,
		"foundation_def": foundation_def,
		"profession_id": profession_id,
		"profession_progress": saved_profession_progress.duplicate(true),
	}


func restore_save_snapshot(snapshot: Dictionary, realm_mapping: Dictionary) -> bool:
	for field_id in ["level", "current_exp", "global_layer", "cultivation"]:
		if typeof(snapshot.get(field_id)) != TYPE_INT:
			return false
	for field_id in ["foundation_hp", "foundation_atk", "foundation_def"]:
		if not _is_number(snapshot.get(field_id)):
			return false
	var restored_profession_id_value: Variant = snapshot.get("profession_id")
	var restored_progress_value: Variant = snapshot.get("profession_progress")
	if (
		typeof(restored_profession_id_value) != TYPE_STRING
		or String(restored_profession_id_value).is_empty()
		or typeof(restored_progress_value) != TYPE_DICTIONARY
	):
		return false
	var restored_global_layer := int(snapshot["global_layer"])
	if (
		int(realm_mapping.get("global_layer", 0)) != restored_global_layer
		or String(realm_mapping.get("major_realm_id", "")).is_empty()
		or int(realm_mapping.get("minor_layer", 0)) < _minimum_minor_layer
	):
		return false
	var restored_progress: Dictionary = restored_progress_value
	var restored_profession_id := String(restored_profession_id_value)
	if typeof(restored_progress.get(restored_profession_id)) != TYPE_DICTIONARY:
		return false
	var active_progress: Dictionary = restored_progress[restored_profession_id]
	if (
		typeof(active_progress.get("level")) != TYPE_INT
		or typeof(active_progress.get("exp")) != TYPE_INT
	):
		return false

	level = int(snapshot["level"])
	current_exp = int(snapshot["current_exp"])
	global_layer = restored_global_layer
	major_realm = String(realm_mapping["major_realm_id"])
	minor_layer = int(realm_mapping["minor_layer"])
	cultivation = int(snapshot["cultivation"])
	foundation_hp = float(snapshot["foundation_hp"])
	foundation_atk = float(snapshot["foundation_atk"])
	foundation_def = float(snapshot["foundation_def"])
	profession_id = restored_profession_id
	profession_progress = restored_progress.duplicate(true)
	profession_level = int(active_progress["level"])
	profession_exp = int(active_progress["exp"])
	return true


func to_dictionary() -> Dictionary:
	_store_active_profession_progress()
	return {
		"level": level,
		"current_exp": current_exp,
		"global_layer": global_layer,
		"major_realm": major_realm,
		"minor_layer": minor_layer,
		"cultivation": cultivation,
		"foundation_hp": foundation_hp,
		"foundation_atk": foundation_atk,
		"foundation_def": foundation_def,
		"profession_id": profession_id,
		"profession_level": profession_level,
		"profession_exp": profession_exp,
		"profession_progress": profession_progress.duplicate(true),
		"equipped_items": equipped_items.duplicate(true),
		"slot_enhancement_levels": slot_enhancement_levels.duplicate(true),
	}


func _store_active_profession_progress() -> void:
	if profession_id.is_empty():
		return
	profession_progress[profession_id] = {
		"level": profession_level,
		"exp": profession_exp,
	}


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT
