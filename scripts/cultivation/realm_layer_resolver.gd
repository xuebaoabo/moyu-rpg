class_name RealmLayerResolver
extends RefCounted

var _progression_config: Dictionary = {}


func _init(progression_config: Dictionary = {}) -> void:
	_progression_config = progression_config.duplicate(true)


func resolve(global_layer: int) -> Dictionary:
	var bounds := get_global_layer_bounds()
	if (
		bounds.is_empty()
		or global_layer < int(bounds.get("minimum", 0))
		or global_layer > int(bounds.get("maximum", 0))
	):
		return {}
	var state_defaults: Dictionary = _progression_config.get("state_defaults", {})
	var minimum_global_layer := int(state_defaults.get("global_layer", 0))
	var initial_minor_layer := int(state_defaults.get("minor_layer", 0))
	var cultivation: Dictionary = _progression_config.get("cultivation", {})
	var minor_layer_count := int(cultivation.get("minor_layer_count", 0))
	var absolute_layer_index := (
		(initial_minor_layer - 1) + global_layer - minimum_global_layer
	)
	var realm_index := floori(float(absolute_layer_index) / float(minor_layer_count))
	var minor_layer := absolute_layer_index % minor_layer_count + 1
	var realms: Array = _progression_config.get("major_realms", [])
	if realm_index < 0 or realm_index >= realms.size():
		return {}
	var realm_value: Variant = realms[realm_index]
	if typeof(realm_value) != TYPE_DICTIONARY:
		return {}
	var realm: Dictionary = realm_value
	var realm_id := String(realm.get("id", ""))
	if realm_id.is_empty():
		return {}
	return {
		"global_layer": global_layer,
		"major_realm_id": realm_id,
		"major_realm_display_name_zh": String(realm.get("display_name_zh", realm_id)),
		"minor_layer": minor_layer,
	}.duplicate(true)


func get_global_layer_bounds() -> Dictionary:
	var state_defaults: Dictionary = _progression_config.get("state_defaults", {})
	var minimum_global_layer := int(state_defaults.get("global_layer", 0))
	var initial_minor_layer := int(state_defaults.get("minor_layer", 0))
	var cultivation: Dictionary = _progression_config.get("cultivation", {})
	var minor_layer_count := int(cultivation.get("minor_layer_count", 0))
	var realms_value: Variant = _progression_config.get("major_realms", [])
	if typeof(realms_value) != TYPE_ARRAY:
		return {}
	var realms: Array = realms_value
	if (
		minimum_global_layer <= 0
		or initial_minor_layer <= 0
		or minor_layer_count <= 0
		or initial_minor_layer > minor_layer_count
		or realms.is_empty()
	):
		return {}
	return {
		"minimum": minimum_global_layer,
		"maximum": (
			minimum_global_layer
			+ realms.size() * minor_layer_count
			- initial_minor_layer
		),
	}.duplicate(true)


func resolve_next(global_layer: int) -> Dictionary:
	var current_mapping := resolve(global_layer)
	if current_mapping.is_empty():
		return {}
	var bounds := get_global_layer_bounds()
	if global_layer >= int(bounds.get("maximum", 0)):
		return {}
	return resolve(global_layer + 1).duplicate(true)
