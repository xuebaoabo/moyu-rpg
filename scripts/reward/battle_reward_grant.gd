class_name BattleRewardGrant
extends RefCounted

var character_exp: int = 0
var cultivation: int = 0
var gold: int = 0
var profession_exp: int = 0
var boss_first_clear_exp_bonus: int = 0
var _materials: Dictionary = {}

var materials: Dictionary:
	get:
		return _materials.duplicate(true)
	set(value):
		_materials = value.duplicate(true)


func _init(
	p_character_exp: int = 0,
	p_cultivation: int = 0,
	p_gold: int = 0,
	p_profession_exp: int = 0,
	p_boss_first_clear_exp_bonus: int = 0,
	p_materials: Dictionary = {}
) -> void:
	character_exp = p_character_exp
	cultivation = p_cultivation
	gold = p_gold
	profession_exp = p_profession_exp
	boss_first_clear_exp_bonus = p_boss_first_clear_exp_bonus
	_materials = p_materials.duplicate(true)


func to_dictionary() -> Dictionary:
	return {
		"character_exp": character_exp,
		"cultivation": cultivation,
		"gold": gold,
		"profession_exp": profession_exp,
		"boss_first_clear_exp_bonus": boss_first_clear_exp_bonus,
		"materials": _materials.duplicate(true),
	}
