class_name EquipmentTemplate
extends RefCounted

const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

var id: String = ""
var name: String = ""
var slot: int = EquipmentSlotScript.WEAPON
var base_stats: Dictionary = {}
var affix_pool_id: String = ""


func _init(
	p_id: String = "",
	p_name: String = "",
	p_slot: int = EquipmentSlotScript.WEAPON,
	p_base_stats: Dictionary = {},
	p_affix_pool_id: String = ""
) -> void:
	id = p_id
	name = p_name
	slot = p_slot
	base_stats = p_base_stats.duplicate(true)
	affix_pool_id = p_affix_pool_id


func to_dictionary() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"slot": EquipmentSlotScript.to_id(slot),
		"base_stats": base_stats.duplicate(true),
		"affix_pool_id": affix_pool_id,
	}
