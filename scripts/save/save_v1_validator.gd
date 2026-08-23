class_name SaveV1Validator
extends RefCounted

const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const ProgressionMathScript = preload("res://scripts/core/progression_math.gd")
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)

const SAVE_VERSION := 1
const MAX_SAFE_JSON_INTEGER := 9007199254740991

const ERROR_INVALID_CONFIGURATION := "invalid_configuration"
const ERROR_INVALID_DOCUMENT := "invalid_document"
const ERROR_MISSING_FIELD := "missing_field"
const ERROR_UNEXPECTED_FIELD := "unexpected_field"
const ERROR_UNSUPPORTED_VERSION := "unsupported_version"
const ERROR_INVALID_VALUE := "invalid_value"
const ERROR_UNKNOWN_REFERENCE := "unknown_reference"
const ERROR_DUPLICATE_INSTANCE_ID := "duplicate_instance_id"
const ERROR_DUPLICATE_OWNERSHIP := "duplicate_ownership"
const ERROR_UNOWNED_INSTANCE := "unowned_instance"
const ERROR_ILLEGAL_OWNERSHIP := "illegal_ownership"

const TOP_LEVEL_FIELDS: Array[String] = [
	"save_version",
	"saved_at_unix",
	"character",
	"progression",
	"wallet",
	"equipment",
	"gameplay_settings",
]
const CHARACTER_FIELDS: Array[String] = [
	"level",
	"current_exp",
	"global_layer",
	"cultivation",
	"foundation_hp",
	"foundation_atk",
	"foundation_def",
	"profession_id",
	"profession_progress",
]
const PROGRESSION_FIELDS: Array[String] = [
	"current_stage_number",
	"highest_cleared_stage",
	"highest_stable_normal_stage",
	"progression_complete",
]
const WALLET_FIELDS: Array[String] = ["gold", "materials"]
const EQUIPMENT_FIELDS: Array[String] = [
	"instances",
	"inventory_instance_ids",
	"loadout",
	"slot_enhancement_levels",
	"next_equipment_instance_serial",
]
const EQUIPMENT_INSTANCE_FIELDS: Array[String] = [
	"instance_id",
	"template_id",
	"item_level",
	"rarity",
	"main_stats",
	"affixes",
]
const AFFIX_FIELDS: Array[String] = [
	"affix_id",
	"tier_id",
	"value_kind",
	"value",
]
const GAMEPLAY_SETTINGS_FIELDS: Array[String] = ["safe_common_enabled"]
const PROFESSION_PROGRESS_FIELDS: Array[String] = ["level", "exp"]

var _progression_config: Dictionary = {}
var _professions_config: Dictionary = {}
var _resources_config: Dictionary = {}
var _equipment_slots_config: Dictionary = {}
var _stage_repository
var _equipment_repository
var _affix_repository
var _progression_math
var _realm_layer_resolver
var _profession_ids: Array[String] = []
var _profession_id_set: Dictionary = {}
var _resource_ids: Array[String] = []
var _resource_id_set: Dictionary = {}
var _slot_minimum_level: int = -1
var _slot_maximum_level: int = -1

var _last_error: String = ""
var _last_error_path: String = ""
var _last_message: String = ""


func _init(dependencies: Dictionary = {}) -> void:
	_progression_config = _dictionary_copy(dependencies.get("progression_config"))
	_professions_config = _dictionary_copy(dependencies.get("professions_config"))
	_resources_config = _dictionary_copy(dependencies.get("resources_config"))
	_equipment_slots_config = _dictionary_copy(
		dependencies.get("equipment_slots_config")
	)
	_stage_repository = dependencies.get("stage_repository")
	_equipment_repository = dependencies.get("equipment_repository")
	_affix_repository = dependencies.get("affix_repository")
	_progression_math = ProgressionMathScript.new(_progression_config)
	_realm_layer_resolver = RealmLayerResolverScript.new(_progression_config)
	_index_professions()
	_index_resources()
	_index_slot_bounds()


func validate_and_normalize(document: Variant) -> Dictionary:
	_clear_error()
	var configuration_error := _configuration_error()
	if not configuration_error.is_empty():
		return _failure(ERROR_INVALID_CONFIGURATION, "", configuration_error)
	if typeof(document) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_DOCUMENT, "", "Save root must be an object")
	var source: Dictionary = document
	if not _require_exact_fields(source, TOP_LEVEL_FIELDS, ""):
		return _current_failure()

	var version_value: Variant = _integer_value(
		source.get("save_version"), 0, MAX_SAFE_JSON_INTEGER
	)
	if version_value == null:
		return _failure(ERROR_INVALID_VALUE, "save_version", "save_version must be an integer")
	if int(version_value) != SAVE_VERSION:
		return _failure(
			ERROR_UNSUPPORTED_VERSION,
			"save_version",
			"Unsupported save_version %d" % int(version_value)
		)
	var saved_at_value: Variant = _integer_value(
		source.get("saved_at_unix"), 0, MAX_SAFE_JSON_INTEGER
	)
	if saved_at_value == null:
		return _failure(
			ERROR_INVALID_VALUE,
			"saved_at_unix",
			"saved_at_unix must be a non-negative JSON-safe integer"
		)

	var character_result := _normalize_character(source.get("character"))
	if not bool(character_result.get("success", false)):
		return character_result
	var progression_result := _normalize_progression(source.get("progression"))
	if not bool(progression_result.get("success", false)):
		return progression_result
	var wallet_result := _normalize_wallet(source.get("wallet"))
	if not bool(wallet_result.get("success", false)):
		return wallet_result
	var equipment_result := _normalize_equipment(source.get("equipment"))
	if not bool(equipment_result.get("success", false)):
		return equipment_result
	var settings_result := _normalize_gameplay_settings(
		source.get("gameplay_settings")
	)
	if not bool(settings_result.get("success", false)):
		return settings_result

	return {
		"success": true,
		"error": "",
		"path": "",
		"message": "",
		"data": {
			"save_version": SAVE_VERSION,
			"saved_at_unix": int(saved_at_value),
			"character": character_result["data"],
			"progression": progression_result["data"],
			"wallet": wallet_result["data"],
			"equipment": equipment_result["data"],
			"gameplay_settings": settings_result["data"],
		},
	}


func get_profession_ids() -> Array[String]:
	return _profession_ids.duplicate()


func get_last_error() -> String:
	return _last_error


func get_last_error_path() -> String:
	return _last_error_path


func _normalize_character(value: Variant) -> Dictionary:
	var path := "character"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "character must be an object")
	var character: Dictionary = value
	if not _require_exact_fields(character, CHARACTER_FIELDS, path):
		return _current_failure()
	var level_rules: Dictionary = _progression_config["character_level"]
	var level_value: Variant = _integer_value(
		character.get("level"), int(level_rules["minimum"]), int(level_rules["maximum"])
	)
	if level_value == null:
		return _failure(ERROR_INVALID_VALUE, path + ".level", "Invalid character level")
	var global_bounds: Dictionary = _realm_layer_resolver.get_global_layer_bounds()
	var global_layer_value: Variant = _integer_value(
		character.get("global_layer"),
		int(global_bounds["minimum"]),
		int(global_bounds["maximum"])
	)
	if global_layer_value == null:
		return _failure(
			ERROR_INVALID_VALUE, path + ".global_layer", "Invalid global layer"
		)
	var realm_mapping: Dictionary = _realm_layer_resolver.resolve(int(global_layer_value))
	if realm_mapping.is_empty():
		return _failure(
			ERROR_INVALID_VALUE, path + ".global_layer", "Global layer cannot be resolved"
		)
	var exp_value: Variant = _integer_value(
		character.get("current_exp"), 0, MAX_SAFE_JSON_INTEGER
	)
	if exp_value == null:
		return _failure(ERROR_INVALID_VALUE, path + ".current_exp", "Invalid character EXP")
	var maximum_level := int(level_rules["maximum"])
	if int(level_value) == maximum_level:
		if int(exp_value) != 0:
			return _failure(
				ERROR_INVALID_VALUE,
				path + ".current_exp",
				"Maximum-level character EXP must be zero"
			)
	else:
		var exp_requirement := int(
			_progression_math.exp_to_next_level(int(level_value), int(global_layer_value))
		)
		if exp_requirement <= 0 or int(exp_value) >= exp_requirement:
			return _failure(
				ERROR_INVALID_VALUE,
				path + ".current_exp",
				"Character EXP is not normalized for the saved level"
			)
	var cultivation_value: Variant = _integer_value(
		character.get("cultivation"), 0, MAX_SAFE_JSON_INTEGER
	)
	if cultivation_value == null:
		return _failure(
			ERROR_INVALID_VALUE, path + ".cultivation", "Invalid cultivation"
		)
	var foundations: Dictionary = {}
	for field_id in ["foundation_hp", "foundation_atk", "foundation_def"]:
		var foundation_value: Variant = _number_value(
			character.get(field_id), 0.0, float(MAX_SAFE_JSON_INTEGER)
		)
		if foundation_value == null:
			return _failure(
				ERROR_INVALID_VALUE, path + "." + field_id, "Invalid foundation value"
			)
		foundations[field_id] = float(foundation_value)
	var profession_id_value: Variant = character.get("profession_id")
	if typeof(profession_id_value) != TYPE_STRING:
		return _failure(
			ERROR_INVALID_VALUE, path + ".profession_id", "profession_id must be a string"
		)
	var profession_id := String(profession_id_value)
	if not _profession_id_set.has(profession_id):
		return _failure(
			ERROR_UNKNOWN_REFERENCE,
			path + ".profession_id",
			"Unknown profession_id '%s'" % profession_id
		)
	var progress_result := _normalize_profession_progress(
		character.get("profession_progress"), path + ".profession_progress"
	)
	if not bool(progress_result.get("success", false)):
		return progress_result
	return _success(
		{
			"level": int(level_value),
			"current_exp": int(exp_value),
			"global_layer": int(global_layer_value),
			"cultivation": int(cultivation_value),
			"foundation_hp": foundations["foundation_hp"],
			"foundation_atk": foundations["foundation_atk"],
			"foundation_def": foundations["foundation_def"],
			"profession_id": profession_id,
			"profession_progress": progress_result["data"],
		}
	)


func _normalize_profession_progress(value: Variant, path: String) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "profession_progress must be an object")
	var progress_by_id: Dictionary = value
	if not _require_exact_fields(progress_by_id, _profession_ids, path):
		return _current_failure()
	var level_rules: Dictionary = _progression_config["profession_level"]
	var minimum_level := int(level_rules["minimum"])
	var maximum_level := int(level_rules["alpha_maximum"])
	var normalized: Dictionary = {}
	for profession_id in _profession_ids:
		var entry_path := path + "." + profession_id
		var entry_value: Variant = progress_by_id[profession_id]
		if typeof(entry_value) != TYPE_DICTIONARY:
			return _failure(ERROR_INVALID_VALUE, entry_path, "Profession progress must be an object")
		var entry: Dictionary = entry_value
		if not _require_exact_fields(entry, PROFESSION_PROGRESS_FIELDS, entry_path):
			return _current_failure()
		var level_value: Variant = _integer_value(
			entry.get("level"), minimum_level, maximum_level
		)
		var exp_value: Variant = _integer_value(
			entry.get("exp"), 0, MAX_SAFE_JSON_INTEGER
		)
		if level_value == null or exp_value == null:
			return _failure(ERROR_INVALID_VALUE, entry_path, "Invalid profession progress")
		if int(level_value) == maximum_level:
			if int(exp_value) != 0:
				return _failure(
					ERROR_INVALID_VALUE,
					entry_path + ".exp",
					"Maximum-level profession EXP must be zero"
				)
		else:
			var requirement := int(_progression_math.profession_exp_to_next(int(level_value)))
			if requirement <= 0 or int(exp_value) >= requirement:
				return _failure(
					ERROR_INVALID_VALUE,
					entry_path + ".exp",
					"Profession EXP is not normalized for the saved level"
				)
		normalized[profession_id] = {
			"level": int(level_value),
			"exp": int(exp_value),
		}
	return _success(normalized)


func _normalize_progression(value: Variant) -> Dictionary:
	var path := "progression"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "progression must be an object")
	var progression: Dictionary = value
	if not _require_exact_fields(progression, PROGRESSION_FIELDS, path):
		return _current_failure()
	var stage_numbers: Array = _stage_repository.call("get_stage_numbers")
	if stage_numbers.is_empty():
		return _failure(ERROR_INVALID_CONFIGURATION, path, "Stage repository is empty")
	var maximum_stage := int(stage_numbers[-1])
	var current_value: Variant = _integer_value(
		progression.get("current_stage_number"), 1, maximum_stage
	)
	var cleared_value: Variant = _integer_value(
		progression.get("highest_cleared_stage"), 0, maximum_stage
	)
	var stable_value: Variant = _integer_value(
		progression.get("highest_stable_normal_stage"), 0, maximum_stage
	)
	if current_value == null or cleared_value == null or stable_value == null:
		return _failure(ERROR_INVALID_VALUE, path, "Invalid Stage progression value")
	for stage_number in [int(current_value), int(cleared_value), int(stable_value)]:
		if stage_number > 0 and _stage_repository.call("get_stage", stage_number).is_empty():
			return _failure(
				ERROR_UNKNOWN_REFERENCE, path, "Progression references unknown Stage %d" % stage_number
			)
	var complete_value: Variant = progression.get("progression_complete")
	if typeof(complete_value) != TYPE_BOOL:
		return _failure(
			ERROR_INVALID_VALUE,
			path + ".progression_complete",
			"progression_complete must be a boolean"
		)
	var complete := bool(complete_value)
	if complete != (int(cleared_value) == maximum_stage):
		return _failure(
			ERROR_INVALID_VALUE,
			path + ".progression_complete",
			"progression_complete conflicts with highest_cleared_stage"
		)
	if int(current_value) > int(cleared_value) + 1:
		return _failure(
			ERROR_INVALID_VALUE,
			path + ".current_stage_number",
			"Current Stage cannot skip uncleared progression"
		)
	if int(cleared_value) == 0 and int(current_value) != 1:
		return _failure(
			ERROR_INVALID_VALUE,
			path + ".current_stage_number",
			"New progression must start at Stage 1"
		)
	if complete and int(current_value) != maximum_stage:
		return _failure(
			ERROR_INVALID_VALUE,
			path + ".current_stage_number",
			"Completed progression must remain at the final Stage"
		)
	if int(stable_value) > int(cleared_value):
		return _failure(
			ERROR_INVALID_VALUE,
			path + ".highest_stable_normal_stage",
			"Stable normal Stage cannot exceed cleared progression"
		)
	if int(stable_value) > 0:
		var stable_stage: Dictionary = _stage_repository.call(
			"get_stage", int(stable_value)
		)
		if String(stable_stage.get("enemy_type_id", "")) != "normal":
			return _failure(
				ERROR_INVALID_VALUE,
				path + ".highest_stable_normal_stage",
				"highest_stable_normal_stage must reference a normal Stage"
			)
	return _success(
		{
			"current_stage_number": int(current_value),
			"highest_cleared_stage": int(cleared_value),
			"highest_stable_normal_stage": int(stable_value),
			"progression_complete": complete,
		}
	)


func _normalize_wallet(value: Variant) -> Dictionary:
	var path := "wallet"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "wallet must be an object")
	var wallet: Dictionary = value
	if not _require_exact_fields(wallet, WALLET_FIELDS, path):
		return _current_failure()
	var gold_value: Variant = _integer_value(
		wallet.get("gold"), 0, MAX_SAFE_JSON_INTEGER
	)
	if gold_value == null:
		return _failure(ERROR_INVALID_VALUE, path + ".gold", "Invalid Gold balance")
	var materials_value: Variant = wallet.get("materials")
	if typeof(materials_value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path + ".materials", "materials must be an object")
	var materials: Dictionary = materials_value
	if not _require_exact_fields(materials, _resource_ids, path + ".materials"):
		return _current_failure()
	var normalized_materials: Dictionary = {}
	for resource_id in _resource_ids:
		var amount_value: Variant = _integer_value(
			materials.get(resource_id), 0, MAX_SAFE_JSON_INTEGER
		)
		if amount_value == null:
			return _failure(
				ERROR_INVALID_VALUE,
				path + ".materials." + resource_id,
				"Invalid material balance"
			)
		normalized_materials[resource_id] = int(amount_value)
	return _success({"gold": int(gold_value), "materials": normalized_materials})


func _normalize_equipment(value: Variant) -> Dictionary:
	var path := "equipment"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "equipment must be an object")
	var equipment: Dictionary = value
	if not _require_exact_fields(equipment, EQUIPMENT_FIELDS, path):
		return _current_failure()
	var next_serial_value: Variant = _integer_value(
		equipment.get("next_equipment_instance_serial"), 1, MAX_SAFE_JSON_INTEGER
	)
	if next_serial_value == null:
		return _failure(
			ERROR_INVALID_VALUE,
			path + ".next_equipment_instance_serial",
			"Invalid next Equipment instance serial"
		)
	var instances_value: Variant = equipment.get("instances")
	if typeof(instances_value) != TYPE_ARRAY:
		return _failure(ERROR_INVALID_VALUE, path + ".instances", "instances must be an array")
	var instances_by_id: Dictionary = {}
	for index in range((instances_value as Array).size()):
		var instance_result := _normalize_equipment_instance(
			(instances_value as Array)[index], "%s.instances[%d]" % [path, index]
		)
		if not bool(instance_result.get("success", false)):
			return instance_result
		var instance: Dictionary = instance_result["data"]
		var instance_id := String(instance["instance_id"])
		if instances_by_id.has(instance_id):
			return _failure(
				ERROR_DUPLICATE_INSTANCE_ID,
				"%s.instances[%d].instance_id" % [path, index],
				"Duplicate Equipment instance_id '%s'" % instance_id
			)
		var production_serial := _production_serial_from_id(instance_id)
		if production_serial >= int(next_serial_value):
			return _failure(
				ERROR_INVALID_VALUE,
				path + ".next_equipment_instance_serial",
				"Next serial must be greater than every production Equipment ID"
			)
		instances_by_id[instance_id] = instance

	var inventory_result := _normalize_inventory_ownership(
		equipment.get("inventory_instance_ids"), instances_by_id
	)
	if not bool(inventory_result.get("success", false)):
		return inventory_result
	var ownership: Dictionary = inventory_result["ownership"]
	var loadout_result := _normalize_loadout_ownership(
		equipment.get("loadout"), instances_by_id, ownership
	)
	if not bool(loadout_result.get("success", false)):
		return loadout_result
	ownership = loadout_result["ownership"]
	if ownership.size() != instances_by_id.size():
		for instance_id in instances_by_id:
			if not ownership.has(instance_id):
				return _failure(
					ERROR_UNOWNED_INSTANCE,
					path + ".instances",
					"Equipment instance '%s' has no owner" % instance_id
				)
	var enhancement_result := _normalize_slot_enhancements(
		equipment.get("slot_enhancement_levels")
	)
	if not bool(enhancement_result.get("success", false)):
		return enhancement_result
	var canonical_instances: Array[Dictionary] = []
	for instance_id_value in inventory_result["data"] as Array:
		canonical_instances.append(
			(instances_by_id[String(instance_id_value)] as Dictionary).duplicate(true)
		)
	var normalized_loadout: Dictionary = loadout_result["data"]
	for slot in EquipmentSlotScript.all_values():
		var owned_instance_id: Variant = normalized_loadout[EquipmentSlotScript.to_id(slot)]
		if owned_instance_id != null:
			canonical_instances.append(
				(instances_by_id[String(owned_instance_id)] as Dictionary).duplicate(true)
			)
	return _success(
		{
			"instances": canonical_instances,
			"inventory_instance_ids": inventory_result["data"],
			"loadout": loadout_result["data"],
			"slot_enhancement_levels": enhancement_result["data"],
			"next_equipment_instance_serial": int(next_serial_value),
		}
	)


func _normalize_equipment_instance(value: Variant, path: String) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "Equipment instance must be an object")
	var instance: Dictionary = value
	if not _require_exact_fields(instance, EQUIPMENT_INSTANCE_FIELDS, path):
		return _current_failure()
	var instance_id_value: Variant = instance.get("instance_id")
	var template_id_value: Variant = instance.get("template_id")
	var rarity_id_value: Variant = instance.get("rarity")
	if (
		typeof(instance_id_value) != TYPE_STRING
		or String(instance_id_value).is_empty()
		or String(instance_id_value).strip_edges() != String(instance_id_value)
	):
		return _failure(ERROR_INVALID_VALUE, path + ".instance_id", "Invalid instance_id")
	if typeof(template_id_value) != TYPE_STRING:
		return _failure(ERROR_INVALID_VALUE, path + ".template_id", "Invalid template_id")
	var template_id := String(template_id_value)
	var template = _equipment_repository.call("get_template", template_id)
	if template == null:
		return _failure(
			ERROR_UNKNOWN_REFERENCE,
			path + ".template_id",
			"Unknown Equipment template '%s'" % template_id
		)
	var item_level_value: Variant = _integer_value(
		instance.get("item_level"),
		int(_equipment_repository.call("get_minimum_item_level")),
		MAX_SAFE_JSON_INTEGER
	)
	if item_level_value == null or _affix_repository.call("get_tier", int(item_level_value)).is_empty():
		return _failure(ERROR_INVALID_VALUE, path + ".item_level", "Invalid ItemLevel")
	if typeof(rarity_id_value) != TYPE_STRING:
		return _failure(ERROR_INVALID_VALUE, path + ".rarity", "Invalid rarity")
	var rarity_id := String(rarity_id_value)
	var rarity := EquipmentRarityScript.from_id(rarity_id)
	if (
		rarity == EquipmentRarityScript.INVALID
		or _equipment_repository.call("get_quality", rarity).is_empty()
	):
		return _failure(
			ERROR_UNKNOWN_REFERENCE, path + ".rarity", "Unknown rarity '%s'" % rarity_id
		)
	var main_stats_result := _normalize_main_stats(
		instance.get("main_stats"), template.base_stats, path + ".main_stats"
	)
	if not bool(main_stats_result.get("success", false)):
		return main_stats_result
	var affixes_result := _normalize_affixes(
		instance.get("affixes"), int(item_level_value), rarity, path + ".affixes"
	)
	if not bool(affixes_result.get("success", false)):
		return affixes_result
	return _success(
		{
			"instance_id": String(instance_id_value),
			"template_id": template_id,
			"item_level": int(item_level_value),
			"rarity": rarity_id,
			"main_stats": main_stats_result["data"],
			"affixes": affixes_result["data"],
		}
	)


func _normalize_main_stats(value: Variant, template_stats: Dictionary, path: String) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "main_stats must be an object")
	var main_stats: Dictionary = value
	var stat_ids: Array[String] = []
	for stat_id_value in template_stats:
		stat_ids.append(String(stat_id_value))
	if not _require_exact_fields(main_stats, stat_ids, path):
		return _current_failure()
	var normalized: Dictionary = {}
	for stat_id in stat_ids:
		var stat_value: Variant = _number_value(
			main_stats.get(stat_id), 0.0, float(MAX_SAFE_JSON_INTEGER)
		)
		if stat_value == null:
			return _failure(
				ERROR_INVALID_VALUE, path + "." + stat_id, "Invalid generated main stat"
			)
		normalized[stat_id] = float(stat_value)
	return _success(normalized)


func _normalize_affixes(
	value: Variant, item_level: int, rarity: int, path: String
) -> Dictionary:
	if typeof(value) != TYPE_ARRAY:
		return _failure(ERROR_INVALID_VALUE, path, "affixes must be an array")
	var affixes: Array = value
	var quality: Dictionary = _equipment_repository.call("get_quality", rarity)
	if (
		affixes.size() < int(quality.get("affix_minimum", -1))
		or affixes.size() > int(quality.get("affix_maximum", -1))
	):
		return _failure(ERROR_INVALID_VALUE, path, "Affix count conflicts with rarity")
	var expected_tier: Dictionary = _affix_repository.call("get_tier", item_level)
	var expected_tier_id := String(expected_tier.get("id", ""))
	var seen_affix_ids: Dictionary = {}
	var normalized: Array[Dictionary] = []
	for index in range(affixes.size()):
		var entry_path := "%s[%d]" % [path, index]
		var entry_value: Variant = affixes[index]
		if typeof(entry_value) != TYPE_DICTIONARY:
			return _failure(ERROR_INVALID_VALUE, entry_path, "Affix must be an object")
		var entry: Dictionary = entry_value
		if not _require_exact_fields(entry, AFFIX_FIELDS, entry_path):
			return _current_failure()
		for field_id in ["affix_id", "tier_id", "value_kind"]:
			if typeof(entry.get(field_id)) != TYPE_STRING:
				return _failure(ERROR_INVALID_VALUE, entry_path + "." + field_id, "Invalid affix field")
		var affix_id := String(entry["affix_id"])
		if affix_id.is_empty() or seen_affix_ids.has(affix_id):
			return _failure(ERROR_INVALID_VALUE, entry_path + ".affix_id", "Duplicate or empty affix_id")
		var definition: Dictionary = _affix_repository.call("get_affix", affix_id)
		if definition.is_empty():
			return _failure(
				ERROR_UNKNOWN_REFERENCE,
				entry_path + ".affix_id",
				"Unknown affix '%s'" % affix_id
			)
		if String(entry["tier_id"]) != expected_tier_id:
			return _failure(ERROR_INVALID_VALUE, entry_path + ".tier_id", "Affix tier conflicts with ItemLevel")
		if String(entry["value_kind"]) != String(definition.get("value_kind", "")):
			return _failure(ERROR_INVALID_VALUE, entry_path + ".value_kind", "Affix value_kind conflicts with definition")
		var value_range: Dictionary = _affix_repository.call(
			"get_value_range", affix_id, expected_tier_id
		)
		var affix_value: Variant = _number_value(
			entry.get("value"),
			float(value_range.get("minimum", 1.0)),
			float(value_range.get("maximum", -1.0))
		)
		if affix_value == null:
			return _failure(ERROR_INVALID_VALUE, entry_path + ".value", "Affix roll is outside its generated range")
		seen_affix_ids[affix_id] = true
		normalized.append(
			{
				"affix_id": affix_id,
				"tier_id": expected_tier_id,
				"value_kind": String(entry["value_kind"]),
				"value": float(affix_value),
			}
		)
	return _success(normalized)


func _normalize_inventory_ownership(
	value: Variant, instances_by_id: Dictionary
) -> Dictionary:
	var path := "equipment.inventory_instance_ids"
	if typeof(value) != TYPE_ARRAY:
		return _failure(ERROR_INVALID_VALUE, path, "Inventory ownership must be an array")
	var normalized: Array[String] = []
	var ownership: Dictionary = {}
	for index in range((value as Array).size()):
		var instance_id_value: Variant = (value as Array)[index]
		if typeof(instance_id_value) != TYPE_STRING or String(instance_id_value).is_empty():
			return _failure(ERROR_INVALID_VALUE, "%s[%d]" % [path, index], "Invalid Inventory instance_id")
		var instance_id := String(instance_id_value)
		if not instances_by_id.has(instance_id):
			return _failure(
				ERROR_UNKNOWN_REFERENCE,
				"%s[%d]" % [path, index],
				"Inventory references unknown Equipment '%s'" % instance_id
			)
		if ownership.has(instance_id):
			return _failure(
				ERROR_DUPLICATE_OWNERSHIP,
				"%s[%d]" % [path, index],
				"Duplicate Inventory ownership for '%s'" % instance_id
			)
		ownership[instance_id] = "inventory"
		normalized.append(instance_id)
	return {
		"success": true,
		"error": "",
		"path": "",
		"message": "",
		"data": normalized,
		"ownership": ownership,
	}


func _normalize_loadout_ownership(
	value: Variant, instances_by_id: Dictionary, prior_ownership: Dictionary
) -> Dictionary:
	var path := "equipment.loadout"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "Loadout ownership must be an object")
	var loadout: Dictionary = value
	var slot_ids: Array[String] = []
	for slot in EquipmentSlotScript.all_values():
		slot_ids.append(EquipmentSlotScript.to_id(slot))
	if not _require_exact_fields(loadout, slot_ids, path):
		return _current_failure()
	var normalized: Dictionary = {}
	var ownership := prior_ownership.duplicate(true)
	for slot in EquipmentSlotScript.all_values():
		var slot_id := EquipmentSlotScript.to_id(slot)
		var instance_id_value: Variant = loadout[slot_id]
		if instance_id_value == null:
			normalized[slot_id] = null
			continue
		if typeof(instance_id_value) != TYPE_STRING or String(instance_id_value).is_empty():
			return _failure(ERROR_INVALID_VALUE, path + "." + slot_id, "Invalid Loadout reference")
		var instance_id := String(instance_id_value)
		if not instances_by_id.has(instance_id):
			return _failure(
				ERROR_UNKNOWN_REFERENCE,
				path + "." + slot_id,
				"Loadout references unknown Equipment '%s'" % instance_id
			)
		if ownership.has(instance_id):
			return _failure(
				ERROR_DUPLICATE_OWNERSHIP,
				path + "." + slot_id,
				"Equipment '%s' already has owner '%s'" % [instance_id, ownership[instance_id]]
			)
		var instance: Dictionary = instances_by_id[instance_id]
		var template = _equipment_repository.call("get_template", String(instance["template_id"]))
		if template == null or int(template.slot) != slot:
			return _failure(
				ERROR_ILLEGAL_OWNERSHIP,
				path + "." + slot_id,
				"Equipment '%s' cannot be owned by slot '%s'" % [instance_id, slot_id]
			)
		ownership[instance_id] = slot_id
		normalized[slot_id] = instance_id
	return {
		"success": true,
		"error": "",
		"path": "",
		"message": "",
		"data": normalized,
		"ownership": ownership,
	}


func _normalize_slot_enhancements(value: Variant) -> Dictionary:
	var path := "equipment.slot_enhancement_levels"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "Slot enhancements must be an object")
	var levels: Dictionary = value
	var slot_ids: Array[String] = []
	for slot in EquipmentSlotScript.all_values():
		slot_ids.append(EquipmentSlotScript.to_id(slot))
	if not _require_exact_fields(levels, slot_ids, path):
		return _current_failure()
	var normalized: Dictionary = {}
	for slot_id in slot_ids:
		var level_value: Variant = _integer_value(
			levels.get(slot_id), _slot_minimum_level, _slot_maximum_level
		)
		if level_value == null:
			return _failure(
				ERROR_INVALID_VALUE, path + "." + slot_id, "Invalid slot enhancement level"
			)
		normalized[slot_id] = int(level_value)
	return _success(normalized)


func _normalize_gameplay_settings(value: Variant) -> Dictionary:
	var path := "gameplay_settings"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, path, "gameplay_settings must be an object")
	var settings: Dictionary = value
	if not _require_exact_fields(settings, GAMEPLAY_SETTINGS_FIELDS, path):
		return _current_failure()
	if typeof(settings.get("safe_common_enabled")) != TYPE_BOOL:
		return _failure(
			ERROR_INVALID_VALUE,
			path + ".safe_common_enabled",
			"safe_common_enabled must be a boolean"
		)
	return _success({"safe_common_enabled": bool(settings["safe_common_enabled"])})


func _configuration_error() -> String:
	if (
		typeof(_progression_config.get("character_level")) != TYPE_DICTIONARY
		or typeof(_progression_config.get("profession_level")) != TYPE_DICTIONARY
		or _realm_layer_resolver.get_global_layer_bounds().is_empty()
		or _profession_ids.is_empty()
		or _resource_ids.is_empty()
		or _slot_minimum_level < 0
		or _slot_maximum_level < _slot_minimum_level
	):
		return "Save validator balance configuration is invalid"
	if (
		not _object_has_methods(_stage_repository, ["get_stage", "get_stage_numbers"])
		or not _object_has_methods(
			_equipment_repository,
			["is_valid", "get_template", "get_minimum_item_level", "get_quality"]
		)
		or not bool(_equipment_repository.call("is_valid"))
		or not _object_has_methods(
			_affix_repository,
			["is_valid", "get_tier", "get_affix", "get_value_range"]
		)
		or not bool(_affix_repository.call("is_valid"))
	):
		return "Save validator repositories are unavailable or invalid"
	return ""


func _index_professions() -> void:
	var professions_value: Variant = _professions_config.get("professions")
	if typeof(professions_value) != TYPE_ARRAY:
		return
	for profession_value in professions_value as Array:
		if typeof(profession_value) != TYPE_DICTIONARY:
			_profession_ids.clear()
			_profession_id_set.clear()
			return
		var profession_id := String((profession_value as Dictionary).get("id", ""))
		if profession_id.is_empty() or _profession_id_set.has(profession_id):
			_profession_ids.clear()
			_profession_id_set.clear()
			return
		_profession_ids.append(profession_id)
		_profession_id_set[profession_id] = true


func _index_resources() -> void:
	var resources_value: Variant = _resources_config.get("resources")
	if typeof(resources_value) != TYPE_ARRAY:
		return
	for resource_value in resources_value as Array:
		if typeof(resource_value) != TYPE_DICTIONARY:
			_resource_ids.clear()
			_resource_id_set.clear()
			return
		var resource_id := String((resource_value as Dictionary).get("id", ""))
		if resource_id.is_empty() or _resource_id_set.has(resource_id):
			_resource_ids.clear()
			_resource_id_set.clear()
			return
		_resource_ids.append(resource_id)
		_resource_id_set[resource_id] = true


func _index_slot_bounds() -> void:
	var enhancement_value: Variant = _equipment_slots_config.get("enhancement")
	if typeof(enhancement_value) != TYPE_DICTIONARY:
		return
	var enhancement: Dictionary = enhancement_value
	var minimum_value: Variant = _integer_value(
		enhancement.get("minimum_level"), 0, MAX_SAFE_JSON_INTEGER
	)
	var maximum_value: Variant = _integer_value(
		enhancement.get("maximum_level"), 0, MAX_SAFE_JSON_INTEGER
	)
	if minimum_value == null or maximum_value == null:
		return
	_slot_minimum_level = int(minimum_value)
	_slot_maximum_level = int(maximum_value)


func _production_serial_from_id(instance_id: String) -> int:
	const PREFIX := "equipment-"
	if not instance_id.begins_with(PREFIX):
		return 0
	var suffix := instance_id.substr(PREFIX.length())
	if suffix.is_empty() or suffix.length() > 16:
		return MAX_SAFE_JSON_INTEGER
	for index in range(suffix.length()):
		var code := suffix.unicode_at(index)
		if code < 48 or code > 57:
			return MAX_SAFE_JSON_INTEGER
	if suffix.length() > 1 and suffix.begins_with("0"):
		return MAX_SAFE_JSON_INTEGER
	var serial := suffix.to_int()
	if serial < 1 or str(serial) != suffix:
		return MAX_SAFE_JSON_INTEGER
	return serial


func _require_exact_fields(
	dictionary: Dictionary, expected_fields: Array[String], path: String
) -> bool:
	var expected: Dictionary = {}
	for field_id in expected_fields:
		expected[field_id] = true
		if not dictionary.has(field_id):
			_set_error(
				ERROR_MISSING_FIELD,
				_join_path(path, field_id),
				"Missing required field '%s'" % field_id
			)
			return false
	for field_id_value in dictionary:
		if (
			typeof(field_id_value) != TYPE_STRING
			and typeof(field_id_value) != TYPE_STRING_NAME
		):
			_set_error(ERROR_UNEXPECTED_FIELD, path, "Object contains a non-string field")
			return false
		var field_id := String(field_id_value)
		if not expected.has(field_id):
			_set_error(
				ERROR_UNEXPECTED_FIELD,
				_join_path(path, field_id),
				"Unexpected field '%s'" % field_id
			)
			return false
	return true


func _integer_value(value: Variant, minimum: int, maximum: int) -> Variant:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return null
	var numeric := float(value)
	if not is_finite(numeric) or numeric < float(minimum) or numeric > float(maximum):
		return null
	var integer := int(value)
	if numeric != floor(numeric):
		return null
	return integer


func _number_value(value: Variant, minimum: float, maximum: float) -> Variant:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return null
	var numeric := float(value)
	if not is_finite(numeric) or numeric < minimum or numeric > maximum:
		return null
	return numeric


func _success(data: Variant) -> Dictionary:
	return {
		"success": true,
		"error": "",
		"path": "",
		"message": "",
		"data": data,
	}


func _failure(error_id: String, path: String, message: String) -> Dictionary:
	_set_error(error_id, path, message)
	return _current_failure()


func _current_failure() -> Dictionary:
	return {
		"success": false,
		"error": _last_error,
		"path": _last_error_path,
		"message": _last_message,
	}


func _set_error(error_id: String, path: String, message: String) -> void:
	_last_error = error_id
	_last_error_path = path
	_last_message = message


func _clear_error() -> void:
	_last_error = ""
	_last_error_path = ""
	_last_message = ""


static func _join_path(path: String, field_id: String) -> String:
	return field_id if path.is_empty() else path + "." + field_id


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
