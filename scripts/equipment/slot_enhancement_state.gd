class_name SlotEnhancementState
extends RefCounted

const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

const INVALID_LEVEL := -1
const ERROR_INVALID_CONFIG := "invalid_config"
const ERROR_INVALID_SLOT := "invalid_slot"
const ERROR_INVALID_SNAPSHOT := "invalid_snapshot"
const ERROR_MAXIMUM_LEVEL := "maximum_level"

var errors: Array[String] = []

var _minimum_level: int = 0
var _maximum_level: int = INVALID_LEVEL
var _levels_by_slot: Dictionary = {}
var _last_error: String = ""


func _init(equipment_slots_config: Dictionary = {}) -> void:
	_configure_slots(equipment_slots_config.get("slots"))
	_configure_level_bounds(equipment_slots_config.get("enhancement"))
	if errors.is_empty():
		for slot in EquipmentSlotScript.all_values():
			_levels_by_slot[slot] = _minimum_level


func is_valid() -> bool:
	return (
		errors.is_empty()
		and _maximum_level >= _minimum_level
		and _levels_by_slot.size() == EquipmentSlotScript.all_values().size()
	)


func get_level(slot: int) -> int:
	if not is_valid() or not EquipmentSlotScript.is_valid(slot):
		return INVALID_LEVEL
	return int(_levels_by_slot[slot])


func get_level_bounds() -> Dictionary:
	if not is_valid():
		return {}
	return {
		"minimum": _minimum_level,
		"maximum": _maximum_level,
	}


func levels_snapshot() -> Dictionary:
	if not is_valid():
		return {}
	var snapshot: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		snapshot[EquipmentSlotScript.to_id(slot)] = int(_levels_by_slot[slot])
	return snapshot.duplicate(true)


func can_advance_level(slot: int) -> bool:
	return (
		is_valid()
		and EquipmentSlotScript.is_valid(slot)
		and int(_levels_by_slot[slot]) < _maximum_level
	)


func advance_level(slot: int) -> bool:
	_last_error = ""
	if not is_valid():
		return _fail(ERROR_INVALID_CONFIG)
	if not EquipmentSlotScript.is_valid(slot):
		return _fail(ERROR_INVALID_SLOT)
	if int(_levels_by_slot[slot]) >= _maximum_level:
		return _fail(ERROR_MAXIMUM_LEVEL)
	_levels_by_slot[slot] = int(_levels_by_slot[slot]) + 1
	return true


func get_last_error() -> String:
	return _last_error


func restore_snapshot(snapshot: Dictionary) -> bool:
	return _restore_levels(snapshot)


# Transaction services may use this after taking levels_snapshot(). The method
# validates the complete replacement before changing any production state.
func _restore_levels(snapshot: Dictionary) -> bool:
	_last_error = ""
	if not is_valid():
		return _fail(ERROR_INVALID_CONFIG)
	if snapshot.size() != EquipmentSlotScript.all_values().size():
		return _fail(ERROR_INVALID_SNAPSHOT)
	var restored_levels: Dictionary = {}
	for slot_id_value in snapshot:
		if typeof(slot_id_value) != TYPE_STRING and typeof(slot_id_value) != TYPE_STRING_NAME:
			return _fail(ERROR_INVALID_SNAPSHOT)
		var slot := EquipmentSlotScript.from_id(String(slot_id_value))
		if not EquipmentSlotScript.is_valid(slot) or restored_levels.has(slot):
			return _fail(ERROR_INVALID_SNAPSHOT)
		var level_value: Variant = snapshot[slot_id_value]
		if (
			typeof(level_value) != TYPE_INT
			or int(level_value) < _minimum_level
			or int(level_value) > _maximum_level
		):
			return _fail(ERROR_INVALID_SNAPSHOT)
		restored_levels[slot] = int(level_value)
	for slot in EquipmentSlotScript.all_values():
		if not restored_levels.has(slot):
			return _fail(ERROR_INVALID_SNAPSHOT)
	_levels_by_slot = restored_levels
	return true


func _configure_slots(slots_value: Variant) -> void:
	if typeof(slots_value) != TYPE_ARRAY:
		errors.append("equipment_slots.slots: expected an array")
		return
	var configured_slots: Dictionary = {}
	for index in range((slots_value as Array).size()):
		var slot_value: Variant = (slots_value as Array)[index]
		if typeof(slot_value) != TYPE_DICTIONARY:
			errors.append("equipment_slots.slots[%d]: expected an object" % index)
			continue
		var slot_id := String((slot_value as Dictionary).get("id", ""))
		var slot := EquipmentSlotScript.from_id(slot_id)
		if not EquipmentSlotScript.is_valid(slot):
			errors.append("equipment_slots.slots[%d].id: unknown slot '%s'" % [index, slot_id])
			continue
		if configured_slots.has(slot):
			errors.append("equipment_slots.slots[%d].id: duplicate slot '%s'" % [index, slot_id])
			continue
		configured_slots[slot] = true
	for slot in EquipmentSlotScript.all_values():
		if not configured_slots.has(slot):
			errors.append(
				"equipment_slots.slots: missing slot '%s'" % EquipmentSlotScript.to_id(slot)
			)


func _configure_level_bounds(enhancement_value: Variant) -> void:
	if typeof(enhancement_value) != TYPE_DICTIONARY:
		errors.append("equipment_slots.enhancement: expected an object")
		return
	var enhancement: Dictionary = enhancement_value
	if (
		not _is_integer_number(enhancement.get("minimum_level"))
		or int(enhancement.get("minimum_level", -1)) < 0
	):
		errors.append("equipment_slots.enhancement.minimum_level: invalid level")
	if (
		not _is_integer_number(enhancement.get("maximum_level"))
		or int(enhancement.get("maximum_level", -1)) < 0
	):
		errors.append("equipment_slots.enhancement.maximum_level: invalid level")
	if not errors.is_empty():
		return
	_minimum_level = int(enhancement["minimum_level"])
	_maximum_level = int(enhancement["maximum_level"])
	if _minimum_level > _maximum_level:
		errors.append(
			"equipment_slots.enhancement: minimum_level must not exceed maximum_level"
		)


func _fail(error_id: String) -> bool:
	_last_error = error_id
	return false


static func _is_integer_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_equal_approx(float(value), float(int(value)))
	)
