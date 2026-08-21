class_name EquipmentRepository
extends RefCounted

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentTemplateScript = preload("res://scripts/equipment/equipment_template.gd")

var errors: Array[String] = []

var _minimum_item_level: int = 0
var _main_stat_growth: float = 0.0
var _qualities_by_id: Dictionary = {}
var _templates_by_id: Dictionary = {}
var _template_ids: Array[String] = []


func _init(equipment_config: Dictionary = {}, equipment_slots_config: Dictionary = {}) -> void:
	_load_equipment(equipment_config)
	_load_templates(equipment_slots_config)


func is_valid() -> bool:
	return errors.is_empty()


func get_error_report() -> String:
	return "\n".join(errors)


func get_minimum_item_level() -> int:
	return _minimum_item_level


func get_main_stat_growth() -> float:
	return _main_stat_growth


func get_template(template_id: String):
	var template_value: Variant = _templates_by_id.get(template_id, {})
	if typeof(template_value) != TYPE_DICTIONARY:
		return null
	var template_data: Dictionary = template_value
	if template_data.is_empty():
		return null
	return EquipmentTemplateScript.new(
		String(template_data["id"]),
		String(template_data["name"]),
		int(template_data["slot"]),
		(template_data["base_stats"] as Dictionary).duplicate(true),
		String(template_data["affix_pool_id"])
	)


func get_template_for_slot(slot: int):
	return get_template(EquipmentSlotScript.to_id(slot))


func get_template_ids() -> Array[String]:
	return _template_ids.duplicate()


func get_quality(rarity: int) -> Dictionary:
	var rarity_id := EquipmentRarityScript.to_id(rarity)
	var quality_value: Variant = _qualities_by_id.get(rarity_id, {})
	if typeof(quality_value) != TYPE_DICTIONARY:
		return {}
	return (quality_value as Dictionary).duplicate(true)


func _load_equipment(config: Dictionary) -> void:
	var item_level_value: Variant = config.get("item_level")
	if typeof(item_level_value) != TYPE_DICTIONARY:
		errors.append("equipment.item_level: expected an object")
	else:
		var item_level: Dictionary = item_level_value
		if (
			not _is_integer_number(item_level.get("minimum"))
			or int(item_level.get("minimum", 0)) < 1
		):
			errors.append("equipment.item_level.minimum: expected an integer of at least 1")
		else:
			_minimum_item_level = int(item_level["minimum"])
		if (
			not _is_number(item_level.get("main_stat_growth"))
			or float(item_level.get("main_stat_growth", 0.0)) <= 0.0
		):
			errors.append("equipment.item_level.main_stat_growth: expected a positive number")
		else:
			_main_stat_growth = float(item_level["main_stat_growth"])
	var qualities_value: Variant = config.get("qualities")
	if typeof(qualities_value) != TYPE_ARRAY:
		errors.append("equipment.qualities: expected an array")
		return
	var qualities: Array = qualities_value
	for index in range(qualities.size()):
		var quality_value: Variant = qualities[index]
		var path := "equipment.qualities[%d]" % index
		if typeof(quality_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var quality: Dictionary = quality_value
		var quality_id := String(quality.get("id", ""))
		if EquipmentRarityScript.from_id(quality_id) == EquipmentRarityScript.INVALID:
			errors.append("%s.id: unknown equipment rarity '%s'" % [path, quality_id])
			continue
		if _qualities_by_id.has(quality_id):
			errors.append("%s.id: duplicate id '%s'" % [path, quality_id])
			continue
		if (
			not _is_number(quality.get("main_stat_multiplier"))
			or float(quality.get("main_stat_multiplier", 0.0)) < 0.0
		):
			errors.append("%s.main_stat_multiplier: expected a non-negative number" % path)
			continue
		if (
			not _is_integer_number(quality.get("affix_minimum"))
			or not _is_integer_number(quality.get("affix_maximum"))
		):
			errors.append("%s: affix_minimum and affix_maximum must be integers" % path)
			continue
		var affix_minimum := int(quality["affix_minimum"])
		var affix_maximum := int(quality["affix_maximum"])
		if affix_minimum < 0 or affix_maximum < affix_minimum:
			errors.append(
				"%s: invalid affix count range %d..%d"
				% [path, affix_minimum, affix_maximum]
			)
			continue
		_qualities_by_id[quality_id] = quality.duplicate(true)
	for rarity in EquipmentRarityScript.all_values():
		var rarity_id := EquipmentRarityScript.to_id(rarity)
		if not _qualities_by_id.has(rarity_id):
			errors.append("equipment.qualities: missing rarity '%s'" % rarity_id)


func _load_templates(config: Dictionary) -> void:
	var slots_value: Variant = config.get("slots")
	if typeof(slots_value) != TYPE_ARRAY:
		errors.append("equipment_slots.slots: expected an array")
		return
	var slots: Array = slots_value
	for index in range(slots.size()):
		var slot_value: Variant = slots[index]
		var path := "equipment_slots.slots[%d]" % index
		if typeof(slot_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var slot_data: Dictionary = slot_value
		var slot_id := String(slot_data.get("id", ""))
		var slot := EquipmentSlotScript.from_id(slot_id)
		if slot == EquipmentSlotScript.INVALID:
			errors.append("%s.id: unknown equipment slot '%s'" % [path, slot_id])
			continue
		if _templates_by_id.has(slot_id):
			errors.append("%s.id: duplicate id '%s'" % [path, slot_id])
			continue
		var name := String(slot_data.get("display_name_zh", ""))
		if name.is_empty():
			errors.append("%s.display_name_zh: expected a non-empty string" % path)
			continue
		var base_stats_value: Variant = slot_data.get("base_stats")
		if typeof(base_stats_value) != TYPE_DICTIONARY:
			errors.append("%s.base_stats: expected an object" % path)
			continue
		var base_stats: Dictionary = base_stats_value
		var base_stats_valid := true
		for stat_id in ["atk", "hp", "def"]:
			if not _is_number(base_stats.get(stat_id)) or float(base_stats.get(stat_id, -1.0)) < 0.0:
				errors.append("%s.base_stats.%s: expected a non-negative number" % [path, stat_id])
				base_stats_valid = false
		if not base_stats_valid:
			continue
		_templates_by_id[slot_id] = {
			"id": slot_id,
			"name": name,
			"slot": slot,
			"base_stats": base_stats.duplicate(true),
			"affix_pool_id": AffixRepositoryScript.DEFAULT_POOL_ID,
		}
	for slot in EquipmentSlotScript.all_values():
		var slot_id := EquipmentSlotScript.to_id(slot)
		if not _templates_by_id.has(slot_id):
			errors.append("equipment_slots.slots: missing slot '%s'" % slot_id)
		else:
			_template_ids.append(slot_id)


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_integer_number(value: Variant) -> bool:
	return _is_number(value) and is_equal_approx(float(value), float(int(value)))
