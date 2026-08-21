class_name EquipmentInstance
extends RefCounted

const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")

var instance_id: String = ""
var template_id: String = ""
var item_level: int = 0
var rarity: int = EquipmentRarityScript.COMMON
var main_stats: Dictionary = {}
var affixes: Array[Dictionary] = []


func _init(
	p_instance_id: String = "",
	p_template_id: String = "",
	p_item_level: int = 0,
	p_rarity: int = EquipmentRarityScript.COMMON,
	p_main_stats: Dictionary = {},
	p_affixes: Array[Dictionary] = []
) -> void:
	instance_id = p_instance_id
	template_id = p_template_id
	item_level = p_item_level
	rarity = p_rarity
	main_stats = p_main_stats.duplicate(true)
	for affix in p_affixes:
		affixes.append(affix.duplicate(true))


func to_dictionary() -> Dictionary:
	var affix_copies: Array[Dictionary] = []
	for affix in affixes:
		affix_copies.append(affix.duplicate(true))
	return {
		"instance_id": instance_id,
		"template_id": template_id,
		"item_level": item_level,
		"rarity": EquipmentRarityScript.to_id(rarity),
		"main_stats": main_stats.duplicate(true),
		"affixes": affix_copies,
	}
