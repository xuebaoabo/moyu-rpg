class_name ActiveSkillResolver
extends RefCounted

const SECONDARY_SKILL_FEATURE_ID := "secondary_skill"

var _skill_repository
var _feature_unlock_resolver


func _init(dependencies: Dictionary = {}) -> void:
	_skill_repository = dependencies.get("skill_repository")
	_feature_unlock_resolver = dependencies.get("feature_unlock_resolver")


func is_valid() -> bool:
	return (
		_object_has_methods(
			_skill_repository,
			["get_skills_for_profession", "get_primary_skill"],
		)
		and _object_has_methods(
			_feature_unlock_resolver,
			["is_valid", "is_unlocked"],
		)
		and bool(_feature_unlock_resolver.call("is_valid"))
	)


func resolve(profession_id: String, global_layer: int) -> Array[Dictionary]:
	var active_skills: Array[Dictionary] = []
	if not is_valid() or profession_id.is_empty() or global_layer <= 0:
		return active_skills
	var skills_value: Variant = _skill_repository.call(
		"get_skills_for_profession", profession_id
	)
	if typeof(skills_value) != TYPE_ARRAY:
		return active_skills
	var has_primary := false
	var has_secondary := false
	var secondary_unlocked := bool(
		_feature_unlock_resolver.call(
			"is_unlocked", SECONDARY_SKILL_FEATURE_ID, global_layer
		)
	)
	for skill_value in skills_value as Array:
		if typeof(skill_value) != TYPE_DICTIONARY:
			return []
		var skill: Dictionary = (skill_value as Dictionary).duplicate(true)
		if String(skill.get("profession_id", "")) != profession_id:
			return []
		match String(skill.get("slot_id", "")):
			"primary":
				if has_primary:
					return []
				has_primary = true
				active_skills.append(skill)
			"secondary":
				if has_secondary:
					return []
				has_secondary = true
				if secondary_unlocked:
					active_skills.append(skill)
			_:
				return []
	if not has_primary or not has_secondary:
		return []
	return active_skills


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
