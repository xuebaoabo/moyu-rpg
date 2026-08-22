class_name FeatureUnlockResolver
extends RefCounted

const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)

var errors: Array[String] = []

var _feature_ids: Array[String] = []
var _requirements_by_id: Dictionary = {}
var _realm_layer_resolver


func _init(progression_config: Dictionary = {}) -> void:
	_realm_layer_resolver = RealmLayerResolverScript.new(progression_config)
	_load_feature_unlocks(progression_config.get("feature_unlocks"))


func is_valid() -> bool:
	return errors.is_empty() and not _requirements_by_id.is_empty()


func get_feature_ids() -> Array[String]:
	return _feature_ids.duplicate()


func get_requirement(feature_id: String) -> Dictionary:
	var requirement_value: Variant = _requirements_by_id.get(feature_id)
	if typeof(requirement_value) != TYPE_DICTIONARY:
		return {}
	return (requirement_value as Dictionary).duplicate(true)


func resolve(feature_id: String, global_layer: int) -> Dictionary:
	if not is_valid():
		return {}
	var requirement := get_requirement(feature_id)
	if requirement.is_empty() or _realm_layer_resolver.resolve(global_layer).is_empty():
		return {}
	requirement["current_global_layer"] = global_layer
	requirement["is_unlocked"] = global_layer >= int(requirement["minimum_global_layer"])
	return requirement.duplicate(true)


func is_unlocked(feature_id: String, global_layer: int) -> bool:
	return bool(resolve(feature_id, global_layer).get("is_unlocked", false))


func _load_feature_unlocks(feature_unlocks_value: Variant) -> void:
	var bounds: Dictionary = _realm_layer_resolver.get_global_layer_bounds()
	if bounds.is_empty():
		errors.append("progression: cannot resolve global layer bounds")
		return
	if typeof(feature_unlocks_value) != TYPE_ARRAY:
		errors.append("progression.feature_unlocks: expected an array")
		return
	var feature_unlocks: Array = feature_unlocks_value
	if feature_unlocks.is_empty():
		errors.append("progression.feature_unlocks: must not be empty")
		return
	for index in range(feature_unlocks.size()):
		var feature_value: Variant = feature_unlocks[index]
		var path := "progression.feature_unlocks[%d]" % index
		if typeof(feature_value) != TYPE_DICTIONARY:
			errors.append("%s: expected an object" % path)
			continue
		var feature: Dictionary = feature_value
		var feature_id := String(feature.get("id", ""))
		if feature_id.is_empty():
			errors.append("%s.id: expected a non-empty string" % path)
			continue
		if _requirements_by_id.has(feature_id):
			errors.append("%s.id: duplicate id '%s'" % [path, feature_id])
			continue
		var minimum_global_layer_value: Variant = feature.get("minimum_global_layer")
		if not _is_integer_number(minimum_global_layer_value):
			errors.append("%s.minimum_global_layer: expected an integer" % path)
			continue
		var minimum_global_layer := int(minimum_global_layer_value)
		if (
			minimum_global_layer < int(bounds["minimum"])
			or minimum_global_layer > int(bounds["maximum"])
		):
			errors.append(
				"%s.minimum_global_layer: expected a configured global layer" % path
			)
			continue
		var realm_mapping: Dictionary = _realm_layer_resolver.resolve(minimum_global_layer)
		if realm_mapping.is_empty():
			errors.append("%s.minimum_global_layer: cannot resolve requirement" % path)
			continue
		_requirements_by_id[feature_id] = {
			"feature_id": feature_id,
			"minimum_global_layer": minimum_global_layer,
			"minimum_major_realm_id": String(realm_mapping["major_realm_id"]),
			"minimum_major_realm_display_name_zh": String(
				realm_mapping["major_realm_display_name_zh"]
			),
			"minimum_minor_layer": int(realm_mapping["minor_layer"]),
		}
		_feature_ids.append(feature_id)


static func _is_integer_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_equal_approx(float(value), float(int(value)))
	)
