class_name LegendaryRuleActiveSetResolver
extends RefCounted

const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

const FEATURE_ID := "legendary_rule"

var _equipment_loadout
var _feature_unlock_resolver
var _affix_repository


func _init(dependencies: Dictionary = {}) -> void:
	_equipment_loadout = dependencies.get("equipment_loadout")
	_feature_unlock_resolver = dependencies.get("feature_unlock_resolver")
	_affix_repository = dependencies.get("affix_repository")


func is_valid() -> bool:
	if not _object_has_methods(_equipment_loadout, ["get_items_by_slot"]):
		return false
	if not _object_has_methods(
		_feature_unlock_resolver,
		["is_valid", "get_requirement", "is_unlocked"],
	):
		return false
	if not bool(_feature_unlock_resolver.call("is_valid")):
		return false
	var requirement_value: Variant = _feature_unlock_resolver.call(
		"get_requirement", FEATURE_ID
	)
	if (
		typeof(requirement_value) != TYPE_DICTIONARY
		or String((requirement_value as Dictionary).get("feature_id", ""))
		!= FEATURE_ID
	):
		return false
	if not _object_has_methods(
		_affix_repository,
		["is_valid", "get_legendary_rule_ids", "get_legendary_rule"],
	):
		return false
	if not bool(_affix_repository.call("is_valid")):
		return false
	return not _canonical_rule_ids().is_empty()


func resolve(global_layer: int) -> Dictionary:
	if not is_valid() or global_layer <= 0:
		return _failure("Legendary Rule resolver is unavailable")
	var items_value: Variant = _equipment_loadout.call("get_items_by_slot")
	if typeof(items_value) != TYPE_DICTIONARY:
		return _failure("EquipmentLoadout returned an invalid slot collection")
	var items_by_slot: Dictionary = items_value
	for slot_value in items_by_slot:
		if typeof(slot_value) != TYPE_INT or not EquipmentSlotScript.is_valid(int(slot_value)):
			return _failure("EquipmentLoadout contains an unknown slot")

	var canonical_rule_ids := _canonical_rule_ids()
	var canonical_rule_id_set: Dictionary = {}
	for rule_id in canonical_rule_ids:
		canonical_rule_id_set[rule_id] = true
	var equipped_rule_id_set: Dictionary = {}
	var equipped_instance_ids: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		if not items_by_slot.has(slot):
			return _failure(
				"EquipmentLoadout is missing slot '%s'"
				% EquipmentSlotScript.to_id(slot)
			)
		var item: Variant = items_by_slot[slot]
		if item == null:
			continue
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _failure("EquipmentLoadout contains a non-EquipmentInstance")
		var instance_id := String(item.instance_id)
		if instance_id.is_empty() or equipped_instance_ids.has(instance_id):
			return _failure("EquipmentLoadout contains invalid instance ownership")
		equipped_instance_ids[instance_id] = true
		var rule_id := String(item.legendary_rule_id)
		if int(item.rarity) == EquipmentRarityScript.LEGENDARY:
			if not canonical_rule_id_set.has(rule_id) or not bool(item.locked):
				return _failure("Equipped Legendary has invalid Rule ownership")
			equipped_rule_id_set[rule_id] = true
		elif not rule_id.is_empty() or bool(item.locked):
			return _failure("Equipped non-Legendary has invalid Rule ownership")

	if not bool(
		_feature_unlock_resolver.call("is_unlocked", FEATURE_ID, global_layer)
	):
		return _success([], [])
	var active_rule_ids: Array[String] = []
	var active_rules: Array[Dictionary] = []
	for rule_id in canonical_rule_ids:
		if equipped_rule_id_set.has(rule_id):
			var definition_value: Variant = _affix_repository.call(
				"get_legendary_rule", rule_id
			)
			if (
				typeof(definition_value) != TYPE_DICTIONARY
				or String((definition_value as Dictionary).get("id", "")) != rule_id
			):
				return _failure("Active Legendary Rule definition is invalid")
			active_rule_ids.append(rule_id)
			active_rules.append((definition_value as Dictionary).duplicate(true))
	return _success(active_rule_ids, active_rules)


func _canonical_rule_ids() -> Array[String]:
	var ids: Array[String] = []
	var value: Variant = _affix_repository.call("get_legendary_rule_ids")
	if typeof(value) != TYPE_ARRAY:
		return ids
	var seen: Dictionary = {}
	for id_value in value as Array:
		if typeof(id_value) != TYPE_STRING:
			return []
		var rule_id := String(id_value)
		if rule_id.is_empty() or seen.has(rule_id):
			return []
		seen[rule_id] = true
		ids.append(rule_id)
	return ids


static func _success(
	active_rule_ids: Array[String], active_rules: Array[Dictionary]
) -> Dictionary:
	return {
		"success": true,
		"error": "",
		"active_rule_ids": active_rule_ids.duplicate(),
		"active_rules": active_rules.duplicate(true),
	}


static func _failure(message: String) -> Dictionary:
	return {
		"success": false,
		"error": message,
		"active_rule_ids": [],
		"active_rules": [],
	}


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
