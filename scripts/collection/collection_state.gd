class_name CollectionState
extends RefCounted

const SNAPSHOT_FIELDS: Array[String] = ["discovered_legendary_rule_ids"]

var _legendary_rule_ids: Array[String] = []
var _legendary_rule_id_set: Dictionary = {}
var _discovered: Dictionary = {}


func _init(legendary_rule_ids: Array[String] = []) -> void:
	for rule_id in legendary_rule_ids:
		if rule_id.is_empty() or _legendary_rule_id_set.has(rule_id):
			continue
		_legendary_rule_ids.append(rule_id)
		_legendary_rule_id_set[rule_id] = true


func is_valid() -> bool:
	return _legendary_rule_ids.size() == 8


func discover_legendary_rule(rule_id: String) -> bool:
	return discover_legendary_rules([rule_id])


func can_discover_legendary_rules(rule_ids: Array) -> bool:
	for rule_id_value in rule_ids:
		if typeof(rule_id_value) != TYPE_STRING:
			return false
		if not _legendary_rule_id_set.has(String(rule_id_value)):
			return false
	return true


func discover_legendary_rules(rule_ids: Array) -> bool:
	if not can_discover_legendary_rules(rule_ids):
		return false
	for rule_id_value in rule_ids:
		_discovered[String(rule_id_value)] = true
	return true


func to_dictionary() -> Dictionary:
	var discovered_ids: Array[String] = []
	for rule_id in _legendary_rule_ids:
		if _discovered.has(rule_id):
			discovered_ids.append(rule_id)
	return {"discovered_legendary_rule_ids": discovered_ids}


func restore_snapshot(snapshot: Dictionary) -> bool:
	if not _has_exact_fields(snapshot, SNAPSHOT_FIELDS):
		return false
	var ids_value: Variant = snapshot.get("discovered_legendary_rule_ids")
	if typeof(ids_value) != TYPE_ARRAY:
		return false
	var restored: Dictionary = {}
	var last_index := -1
	for id_value in ids_value as Array:
		if typeof(id_value) != TYPE_STRING:
			return false
		var rule_id := String(id_value)
		var rule_index := _legendary_rule_ids.find(rule_id)
		if rule_index <= last_index or restored.has(rule_id):
			return false
		restored[rule_id] = true
		last_index = rule_index
	_discovered = restored
	return to_dictionary() == snapshot


static func _has_exact_fields(value: Dictionary, fields: Array[String]) -> bool:
	if value.size() != fields.size():
		return false
	for field in fields:
		if not value.has(field):
			return false
	return true
