class_name ResourceWallet
extends RefCounted

const ERROR_INVALID_GOLD_AMOUNT := "invalid_gold_amount"
const ERROR_INVALID_MATERIAL_AMOUNT := "invalid_material_amount"
const ERROR_INVALID_DELTA := "invalid_delta"
const ERROR_INVALID_GOLD_DELTA := "invalid_gold_delta"
const ERROR_INVALID_MATERIAL_DELTA := "invalid_material_delta"
const ERROR_UNKNOWN_RESOURCE := "unknown_resource"
const ERROR_INSUFFICIENT_GOLD := "insufficient_gold"
const ERROR_INSUFFICIENT_MATERIAL := "insufficient_material"
const ERROR_INVALID_RESOURCE_CONFIG := "invalid_resource_config"
const ERROR_NUMERIC_OVERFLOW := "numeric_overflow"
const MAX_BALANCE := 9223372036854775807
const MAX_GOLD := MAX_BALANCE

var _gold: int = 0
var _materials: Dictionary = {}
var _known_resource_ids: Dictionary = {}
var _resource_config_valid: bool = true
var _last_error: String = ""


func _init(resources_config: Dictionary = {}) -> void:
	_configure_resources(resources_config)


func is_valid() -> bool:
	return _resource_config_valid


func get_gold() -> int:
	return _gold


func can_add_gold(amount: int) -> bool:
	return _get_add_gold_error(amount).is_empty()


func add_gold(amount: int) -> bool:
	var error := _get_add_gold_error(amount)
	if not error.is_empty():
		_last_error = error
		return false
	_gold += amount
	_last_error = ""
	return true


func get_material(resource_id: String) -> int:
	return int(_materials.get(resource_id, 0))


func materials_snapshot() -> Dictionary:
	return _materials.duplicate(true)


func can_add_material(resource_id: String, amount: int) -> bool:
	return _get_add_material_error(resource_id, amount).is_empty()


func add_material(resource_id: String, amount: int) -> bool:
	var error := _get_add_material_error(resource_id, amount)
	if not error.is_empty():
		_last_error = error
		return false
	_materials[resource_id] = int(_materials[resource_id]) + amount
	_last_error = ""
	return true


func can_spend_material(resource_id: String, amount: int) -> bool:
	return _get_spend_material_error(resource_id, amount).is_empty()


func spend_material(resource_id: String, amount: int) -> bool:
	var error := _get_spend_material_error(resource_id, amount)
	if not error.is_empty():
		_last_error = error
		return false
	_materials[resource_id] = int(_materials[resource_id]) - amount
	_last_error = ""
	return true


func can_apply_delta(delta) -> bool:
	return String(_build_delta_plan(delta).get("error", "")).is_empty()


func apply_delta(delta) -> bool:
	var plan := _build_delta_plan(delta)
	var error := String(plan.get("error", ""))
	if not error.is_empty():
		_last_error = error
		return false
	_gold = int(plan["gold"])
	_materials = (plan["materials"] as Dictionary).duplicate(true)
	_last_error = ""
	return true


func get_last_error() -> String:
	return _last_error


func to_dictionary() -> Dictionary:
	return {
		"gold": _gold,
		"materials": _materials.duplicate(true),
	}


func restore_snapshot(snapshot: Dictionary) -> bool:
	_last_error = ""
	if not _resource_config_valid or typeof(snapshot.get("gold")) != TYPE_INT:
		_last_error = ERROR_INVALID_DELTA
		return false
	var restored_gold := int(snapshot["gold"])
	if restored_gold < 0 or restored_gold > MAX_BALANCE:
		_last_error = ERROR_INVALID_GOLD_AMOUNT
		return false
	var materials_value: Variant = snapshot.get("materials")
	if typeof(materials_value) != TYPE_DICTIONARY:
		_last_error = ERROR_INVALID_MATERIAL_DELTA
		return false
	var restored_materials_value: Dictionary = materials_value
	if restored_materials_value.size() != _known_resource_ids.size():
		_last_error = ERROR_UNKNOWN_RESOURCE
		return false
	var restored_materials: Dictionary = {}
	for resource_id_value in restored_materials_value:
		if (
			(typeof(resource_id_value) != TYPE_STRING
			and typeof(resource_id_value) != TYPE_STRING_NAME)
			or not _known_resource_ids.has(String(resource_id_value))
		):
			_last_error = ERROR_UNKNOWN_RESOURCE
			return false
		var amount_value: Variant = restored_materials_value[resource_id_value]
		if typeof(amount_value) != TYPE_INT:
			_last_error = ERROR_INVALID_MATERIAL_AMOUNT
			return false
		var amount := int(amount_value)
		if amount < 0 or amount > MAX_BALANCE:
			_last_error = ERROR_INVALID_MATERIAL_AMOUNT
			return false
		restored_materials[String(resource_id_value)] = amount
	for resource_id in _known_resource_ids:
		if not restored_materials.has(String(resource_id)):
			_last_error = ERROR_UNKNOWN_RESOURCE
			return false
	_gold = restored_gold
	_materials = restored_materials
	return true


func _configure_resources(resources_config: Dictionary) -> void:
	if resources_config.is_empty():
		return
	var resources_value: Variant = resources_config.get("resources")
	if typeof(resources_value) != TYPE_ARRAY:
		_resource_config_valid = false
		return
	for resource_value in resources_value as Array:
		if typeof(resource_value) != TYPE_DICTIONARY:
			_resource_config_valid = false
			break
		var resource: Dictionary = resource_value
		var resource_id := String(resource.get("id", ""))
		if resource_id.is_empty() or _known_resource_ids.has(resource_id):
			_resource_config_valid = false
			break
		_known_resource_ids[resource_id] = true
		_materials[resource_id] = 0
	if not _resource_config_valid:
		_known_resource_ids.clear()
		_materials.clear()


func _build_delta_plan(delta) -> Dictionary:
	if not _resource_config_valid:
		return {"error": ERROR_INVALID_RESOURCE_CONFIG}
	if typeof(delta) != TYPE_DICTIONARY:
		return {"error": ERROR_INVALID_DELTA}
	var delta_dictionary: Dictionary = delta
	for key in delta_dictionary:
		if key != "gold" and key != "materials":
			return {"error": ERROR_INVALID_DELTA}
	var gold_delta_value: Variant = delta_dictionary.get("gold", 0)
	if typeof(gold_delta_value) != TYPE_INT:
		return {"error": ERROR_INVALID_GOLD_DELTA}
	var materials_delta_value: Variant = delta_dictionary.get("materials", {})
	if typeof(materials_delta_value) != TYPE_DICTIONARY:
		return {"error": ERROR_INVALID_MATERIAL_DELTA}

	var gold_plan := _next_balance(
		_gold,
		int(gold_delta_value),
		ERROR_INSUFFICIENT_GOLD,
	)
	if not String(gold_plan.get("error", "")).is_empty():
		return gold_plan
	var materials_after := _materials.duplicate(true)
	var materials_delta: Dictionary = materials_delta_value
	for resource_key in materials_delta:
		if (
			typeof(resource_key) != TYPE_STRING
			and typeof(resource_key) != TYPE_STRING_NAME
		):
			return {"error": ERROR_UNKNOWN_RESOURCE}
		var resource_id := String(resource_key)
		if not _known_resource_ids.has(resource_id):
			return {"error": ERROR_UNKNOWN_RESOURCE}
		var amount_value: Variant = materials_delta[resource_key]
		if typeof(amount_value) != TYPE_INT:
			return {"error": ERROR_INVALID_MATERIAL_DELTA}
		var material_plan := _next_balance(
			int(_materials[resource_id]),
			int(amount_value),
			ERROR_INSUFFICIENT_MATERIAL,
		)
		if not String(material_plan.get("error", "")).is_empty():
			return material_plan
		materials_after[resource_id] = int(material_plan["balance"])
	return {
		"error": "",
		"gold": int(gold_plan["balance"]),
		"materials": materials_after,
	}


func _get_add_gold_error(amount: int) -> String:
	if amount < 0:
		return ERROR_INVALID_GOLD_AMOUNT
	if amount > MAX_BALANCE - _gold:
		return ERROR_NUMERIC_OVERFLOW
	return ""


func _get_add_material_error(resource_id: String, amount: int) -> String:
	var resource_error := _get_resource_error(resource_id)
	if not resource_error.is_empty():
		return resource_error
	if amount < 0:
		return ERROR_INVALID_MATERIAL_AMOUNT
	if amount > MAX_BALANCE - int(_materials[resource_id]):
		return ERROR_NUMERIC_OVERFLOW
	return ""


func _get_spend_material_error(resource_id: String, amount: int) -> String:
	var resource_error := _get_resource_error(resource_id)
	if not resource_error.is_empty():
		return resource_error
	if amount < 0:
		return ERROR_INVALID_MATERIAL_AMOUNT
	if amount > int(_materials[resource_id]):
		return ERROR_INSUFFICIENT_MATERIAL
	return ""


func _get_resource_error(resource_id: String) -> String:
	if not _resource_config_valid:
		return ERROR_INVALID_RESOURCE_CONFIG
	if not _known_resource_ids.has(resource_id):
		return ERROR_UNKNOWN_RESOURCE
	return ""


static func _next_balance(
	current_balance: int,
	delta: int,
	insufficient_error: String
) -> Dictionary:
	if delta > 0 and delta > MAX_BALANCE - current_balance:
		return {"error": ERROR_NUMERIC_OVERFLOW}
	if delta < 0 and delta < -current_balance:
		return {"error": insufficient_error}
	return {
		"error": "",
		"balance": current_balance + delta,
	}
