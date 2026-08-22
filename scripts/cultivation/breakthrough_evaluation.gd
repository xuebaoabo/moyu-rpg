class_name BreakthroughEvaluation
extends RefCounted

var breakthrough_kind: String = ""
var source_global_layer: int = 0
var target_global_layer: int = 0
var source_major_realm: String = ""
var source_minor_layer: int = 0
var target_major_realm: String = ""
var target_minor_layer: int = 0
var required_level: int = 0
var current_level: int = 0
var required_cultivation: int = 0
var current_cultivation: int = 0
var readiness_percent: int = 0
var is_eligible: bool = false

var _required_materials: Array = []
var _current_materials: Dictionary = {}
var _blockers: Array = []

var required_materials: Array:
	get:
		return _required_materials.duplicate(true)

var current_materials: Dictionary:
	get:
		return _current_materials.duplicate(true)

var blockers: Array:
	get:
		return _blockers.duplicate(true)


func _init(data: Dictionary = {}) -> void:
	breakthrough_kind = String(data.get("breakthrough_kind", ""))
	source_global_layer = int(data.get("source_global_layer", 0))
	target_global_layer = int(data.get("target_global_layer", 0))
	source_major_realm = String(data.get("source_major_realm", ""))
	source_minor_layer = int(data.get("source_minor_layer", 0))
	target_major_realm = String(data.get("target_major_realm", ""))
	target_minor_layer = int(data.get("target_minor_layer", 0))
	required_level = int(data.get("required_level", 0))
	current_level = int(data.get("current_level", 0))
	required_cultivation = int(data.get("required_cultivation", 0))
	current_cultivation = int(data.get("current_cultivation", 0))
	readiness_percent = int(data.get("readiness_percent", 0))
	is_eligible = bool(data.get("is_eligible", false))
	var required_materials_value: Variant = data.get("required_materials", [])
	if typeof(required_materials_value) == TYPE_ARRAY:
		_required_materials = (required_materials_value as Array).duplicate(true)
	var current_materials_value: Variant = data.get("current_materials", {})
	if typeof(current_materials_value) == TYPE_DICTIONARY:
		_current_materials = (current_materials_value as Dictionary).duplicate(true)
	var blockers_value: Variant = data.get("blockers", [])
	if typeof(blockers_value) == TYPE_ARRAY:
		_blockers = (blockers_value as Array).duplicate(true)


func to_dictionary() -> Dictionary:
	return {
		"breakthrough_kind": breakthrough_kind,
		"source_global_layer": source_global_layer,
		"target_global_layer": target_global_layer,
		"source_major_realm": source_major_realm,
		"source_minor_layer": source_minor_layer,
		"target_major_realm": target_major_realm,
		"target_minor_layer": target_minor_layer,
		"required_level": required_level,
		"current_level": current_level,
		"required_cultivation": required_cultivation,
		"current_cultivation": current_cultivation,
		"required_materials": _required_materials.duplicate(true),
		"current_materials": _current_materials.duplicate(true),
		"readiness_percent": readiness_percent,
		"is_eligible": is_eligible,
		"blockers": _blockers.duplicate(true),
	}
