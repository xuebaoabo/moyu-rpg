class_name SkillRepository
extends RefCounted

var _skills_by_id: Dictionary = {}
var _primary_skill_ids_by_profession: Dictionary = {}
var _secondary_skill_ids_by_profession: Dictionary = {}
var _skill_ids_by_profession: Dictionary = {}
var _statuses_by_id: Dictionary = {}


func _init(skills_config: Dictionary = {}) -> void:
	var statuses_value: Variant = skills_config.get("statuses", [])
	if typeof(statuses_value) == TYPE_ARRAY:
		for status_value in statuses_value:
			if typeof(status_value) != TYPE_DICTIONARY:
				continue
			var status: Dictionary = status_value
			var status_id := String(status.get("id", ""))
			if not status_id.is_empty():
				_statuses_by_id[status_id] = status.duplicate(true)
	var skills_value: Variant = skills_config.get("skills", [])
	if typeof(skills_value) != TYPE_ARRAY:
		return
	for skill_value in skills_value:
		if typeof(skill_value) != TYPE_DICTIONARY:
			continue
		var skill: Dictionary = skill_value
		var skill_id := String(skill.get("id", ""))
		if skill_id.is_empty():
			continue
		_skills_by_id[skill_id] = skill.duplicate(true)
		var profession_id := String(skill.get("profession_id", ""))
		if not profession_id.is_empty():
			if not _skill_ids_by_profession.has(profession_id):
				_skill_ids_by_profession[profession_id] = []
			(_skill_ids_by_profession[profession_id] as Array).append(skill_id)
			var slot_id := String(skill.get("slot_id", ""))
			if slot_id == "primary":
				_primary_skill_ids_by_profession[profession_id] = skill_id
			elif slot_id == "secondary":
				_secondary_skill_ids_by_profession[profession_id] = skill_id


func get_primary_skill(profession_id: String) -> Dictionary:
	var skill_id := String(_primary_skill_ids_by_profession.get(profession_id, ""))
	return get_skill(skill_id)


func get_secondary_skill(profession_id: String) -> Dictionary:
	var skill_id := String(_secondary_skill_ids_by_profession.get(profession_id, ""))
	return get_skill(skill_id)


func get_skills_for_profession(profession_id: String) -> Array[Dictionary]:
	var skills: Array[Dictionary] = []
	var skill_ids_value: Variant = _skill_ids_by_profession.get(profession_id, [])
	if typeof(skill_ids_value) != TYPE_ARRAY:
		return skills
	for skill_id_value in skill_ids_value as Array:
		var skill := get_skill(String(skill_id_value))
		if not skill.is_empty():
			skills.append(skill)
	return skills


func get_skill(skill_id: String) -> Dictionary:
	var skill_value: Variant = _skills_by_id.get(skill_id, {})
	if typeof(skill_value) != TYPE_DICTIONARY:
		return {}
	var skill: Dictionary = (skill_value as Dictionary).duplicate(true)
	var status_id := String(skill.get("status_on_hit_id", ""))
	if not status_id.is_empty():
		skill["status_on_hit"] = get_status(status_id)
	return skill


func get_status(status_id: String) -> Dictionary:
	var status_value: Variant = _statuses_by_id.get(status_id, {})
	if typeof(status_value) != TYPE_DICTIONARY:
		return {}
	return (status_value as Dictionary).duplicate(true)
