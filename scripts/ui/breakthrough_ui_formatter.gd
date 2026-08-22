class_name BreakthroughUIFormatter
extends RefCounted

const UITextCatalogScript = preload("res://scripts/ui/ui_text_catalog.gd")

var _realm_names: Dictionary = {}
var _resource_names: Dictionary = {}


func _init(
	progression_config: Dictionary = {},
	resources_config: Dictionary = {}
) -> void:
	_realm_names = _display_name_index(progression_config.get("major_realms", []))
	_resource_names = _display_name_index(resources_config.get("resources", []))


func realm_layer_name(realm_id: String, minor_layer: int) -> String:
	var realm_name := String(_realm_names.get(realm_id, "未知境界"))
	return "%s · 第 %d 层" % [realm_name, minor_layer]


func material_requirements(evaluation: Dictionary) -> String:
	var required_value: Variant = evaluation.get("required_materials", [])
	if typeof(required_value) != TYPE_ARRAY:
		return ""
	var current_materials := _dictionary_copy(
		evaluation.get("current_materials")
	)
	var lines: Array[String] = []
	for requirement_value in required_value as Array:
		if typeof(requirement_value) != TYPE_DICTIONARY:
			continue
		var requirement: Dictionary = requirement_value
		var resource_id := String(requirement.get("resource_id", ""))
		lines.append(
			"%s：%d / %d" % [
				_resource_name(resource_id),
				int(current_materials.get(resource_id, 0)),
				int(requirement.get("amount", 0)),
			]
		)
	return "\n".join(lines)


func blockers_text(evaluation: Dictionary) -> String:
	if bool(evaluation.get("is_eligible", false)):
		return "突破条件已满足"
	var blockers_value: Variant = evaluation.get("blockers", [])
	if typeof(blockers_value) != TYPE_ARRAY:
		return "突破条件暂不可用"
	var lines: Array[String] = []
	for blocker_value in blockers_value as Array:
		var text := UITextCatalogScript.breakthrough_blocker_name(
			String(blocker_value)
		)
		if not lines.has(text):
			lines.append(text)
	return "突破条件暂不可用" if lines.is_empty() else "；".join(lines)


func result_feedback(result: Dictionary) -> String:
	var status := String(result.get("status", ""))
	if status == "success":
		return _success_feedback(result)
	if status == "gameplay_rejection":
		return "突破未完成：%s" % blockers_text(
			_dictionary_copy(result.get("evaluation"))
		)
	if status == "technical_failure":
		return "突破发生技术错误：%s" % (
			UITextCatalogScript.breakthrough_technical_error_name(
				String(result.get("error", ""))
			)
		)
	return ""


func pending_feedback() -> String:
	return "已准备突破，将在本场结束后的安全边界执行"


func cap_feedback() -> String:
	return "当前 Alpha 境界上限"


func _success_feedback(result: Dictionary) -> String:
	var evaluation := _dictionary_copy(result.get("evaluation"))
	var lines: Array[String] = [
		"突破成功：%s → %s" % [
			realm_layer_name(
				String(evaluation.get("source_major_realm", "")),
				int(evaluation.get("source_minor_layer", 0)),
			),
			realm_layer_name(
				String(evaluation.get("target_major_realm", "")),
				int(evaluation.get("target_minor_layer", 0)),
			),
		],
		"消耗修为：%d" % int(result.get("cultivation_spent", 0)),
		"剩余修为：%d" % int(result.get("cultivation_after", 0)),
	]
	var materials := _dictionary_copy(result.get("materials_spent"))
	for resource_id_value in materials:
		var resource_id := String(resource_id_value)
		lines.append(
			"消耗材料：%s ×%d" % [
				_resource_name(resource_id),
				int(materials[resource_id_value]),
			]
		)
	return "\n".join(lines)


func _resource_name(resource_id: String) -> String:
	return String(_resource_names.get(resource_id, "未知突破材料"))


static func _display_name_index(entries_value: Variant) -> Dictionary:
	var result: Dictionary = {}
	if typeof(entries_value) != TYPE_ARRAY:
		return result
	for entry_value in entries_value as Array:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value
		var stable_id := String(entry.get("id", ""))
		var display_name := String(entry.get("display_name_zh", ""))
		if not stable_id.is_empty() and not display_name.is_empty():
			result[stable_id] = display_name
	return result


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)
