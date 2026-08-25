class_name BalanceRepository
extends RefCounted

const BalanceValidatorScript = preload("res://scripts/core/balance_validator.gd")

const DEFAULT_DIRECTORY := "res://data/balance"
const CONFIG_FILES := [
	{ "id": "core_stats", "file_name": "core_stats.json" },
	{ "id": "progression", "file_name": "progression.json" },
	{ "id": "resources", "file_name": "resources.json" },
	{ "id": "stages", "file_name": "stages.json" },
	{ "id": "boss_mechanics", "file_name": "boss_mechanics.json" },
	{ "id": "equipment_slots", "file_name": "equipment_slots.json" },
	{ "id": "equipment", "file_name": "equipment.json" },
	{ "id": "affixes", "file_name": "affixes.json" },
	{ "id": "professions", "file_name": "professions.json" },
	{ "id": "loot", "file_name": "loot.json" },
	{ "id": "reward_policy", "file_name": "reward_policy.json" },
	{ "id": "combat_runtime", "file_name": "combat_runtime.json" },
	{ "id": "skills", "file_name": "skills.json" },
	{ "id": "session_runtime", "file_name": "session_runtime.json" },
	{ "id": "offline", "file_name": "offline.json" },
	{ "id": "cultivation_domain", "file_name": "cultivation_domain.json" },
	{ "id": "alchemy", "file_name": "alchemy.json" },
	{
		"id": "equipment_evaluation",
		"file_name": "equipment_evaluation.json",
	},
]

var errors: Array[String] = []
var _configs: Dictionary = {}


func load_from_directory(directory_path: String = DEFAULT_DIRECTORY) -> bool:
	errors.clear()
	_configs.clear()
	for file_definition in CONFIG_FILES:
		var config_id := String(file_definition["id"])
		var file_path := directory_path.path_join(String(file_definition["file_name"]))
		var document := _load_json_document(file_path)
		if not document.is_empty():
			_configs[config_id] = document
	if not errors.is_empty():
		_configs.clear()
		return false
	var validation_errors: Array[String] = BalanceValidatorScript.validate_all(_configs)
	errors.append_array(validation_errors)
	if not errors.is_empty():
		_configs.clear()
		return false
	return true


func get_config(config_id: String) -> Dictionary:
	var config: Variant = _configs.get(config_id, {})
	if typeof(config) != TYPE_DICTIONARY:
		return {}
	return (config as Dictionary).duplicate(true)


func get_stage(stage_number: int) -> Dictionary:
	var stages_config: Dictionary = _configs.get("stages", {})
	var stages: Array = stages_config.get("stages", [])
	for stage_value in stages:
		if typeof(stage_value) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = stage_value
		if int(stage.get("number", -1)) == stage_number:
			return stage.duplicate(true)
	return {}


func get_error_report() -> String:
	var report := ""
	for index in range(errors.size()):
		if index > 0:
			report += "\n"
		report += errors[index]
	return report


func _load_json_document(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		errors.append("%s: file not found" % file_path)
		return {}
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		errors.append("%s: unable to open file (error %d)" % [file_path, FileAccess.get_open_error()])
		return {}
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	if parse_error != OK:
		errors.append(
			"%s:%d: JSON parse error: %s"
			% [file_path, parser.get_error_line(), parser.get_error_message()]
		)
		return {}
	if typeof(parser.data) != TYPE_DICTIONARY:
		errors.append("%s: root JSON value must be an object" % file_path)
		return {}
	return (parser.data as Dictionary).duplicate(true)
