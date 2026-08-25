class_name SaveV3Validator
extends RefCounted

const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)
const SaveV1ValidatorScript = preload("res://scripts/save/save_v1_validator.gd")
const SaveV2ValidatorScript = preload("res://scripts/save/save_v2_validator.gd")

const SAVE_VERSION := 3
const MAX_SAFE_JSON_INTEGER := 9007199254740991

const ERROR_INVALID_CONFIGURATION := "invalid_configuration"
const ERROR_INVALID_DOCUMENT := "invalid_document"
const ERROR_MISSING_FIELD := "missing_field"
const ERROR_UNEXPECTED_FIELD := "unexpected_field"
const ERROR_UNSUPPORTED_VERSION := "unsupported_version"
const ERROR_INVALID_VALUE := "invalid_value"
const ERROR_UNKNOWN_REFERENCE := "unknown_reference"

const TOP_LEVEL_FIELDS: Array[String] = [
	"save_version",
	"saved_at_unix",
	"character",
	"progression",
	"wallet",
	"equipment",
	"cultivation",
	"collection",
	"gameplay_settings",
]
const WALLET_FIELDS: Array[String] = ["gold", "materials"]
const MATERIAL_IDS: Array[String] = [
	"equipment_essence",
	"body_refinement_core",
	"qi_gathering_core",
	"foundation_establishment_core",
	"spirit_gathering_herb",
	"body_tempering_flower",
	"insight_fruit",
	"cultivation_pill",
	"body_tempering_pill",
	"bone_forging_pill",
	"insight_pill",
]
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
	"legendary_rule_id",
	"locked",
]
const CULTIVATION_FIELDS: Array[String] = [
	"selected_path_id",
	"selected_study_technique_id",
	"spirit_gathering_array_level",
	"techniques",
	"spiritual_root_allocations",
	"equipped_inheritance_technique_ids",
	"garden_plots",
	"pill_consumed_counts",
]
const TECHNIQUE_STATE_FIELDS: Array[String] = ["level", "insight"]
const ROOT_IDS: Array[String] = ["metal", "wood", "water", "fire", "earth"]
const PERMANENT_PILL_IDS: Array[String] = [
	"body_tempering_pill",
	"bone_forging_pill",
]
const GARDEN_PLOT_FIELDS: Array[String] = ["crop_id", "progress_seconds"]
const COLLECTION_FIELDS: Array[String] = ["discovered_legendary_rule_ids"]
const GAMEPLAY_SETTINGS_FIELDS: Array[String] = [
	"safe_common_enabled",
	"rare_clear_downgrade_enabled",
]

var _v2_validator
var _progression_config: Dictionary = {}
var _cultivation_config: Dictionary = {}
var _alchemy_config: Dictionary = {}
var _realm_layer_resolver
var _affix_repository
var _path_ids: Dictionary = {}
var _techniques_by_id: Dictionary = {}
var _technique_ids: Array[String] = []
var _inheritance_technique_ids: Dictionary = {}
var _crops_by_id: Dictionary = {}
var _permanent_pill_caps: Dictionary = {}
var _garden_plot_feature_ids: Array = []
var _feature_minimum_layers: Dictionary = {}
var _legendary_rule_ids: Array[String] = []
var _legendary_rule_id_set: Dictionary = {}
var _array_caps: Dictionary = {}
var _major_realm_index: Dictionary = {}
var _insight_requirement_base: float = 0.0
var _insight_requirement_growth: float = 0.0


func _init(dependencies: Dictionary = {}) -> void:
	_v2_validator = SaveV2ValidatorScript.new(dependencies)
	_progression_config = _dictionary_copy(dependencies.get("progression_config"))
	_cultivation_config = _dictionary_copy(dependencies.get("cultivation_config"))
	_alchemy_config = _dictionary_copy(dependencies.get("alchemy_config"))
	_affix_repository = dependencies.get("affix_repository")
	_realm_layer_resolver = RealmLayerResolverScript.new(_progression_config)
	_index_configuration()


func validate_and_normalize(document: Variant) -> Dictionary:
	if typeof(document) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_DOCUMENT, "", "Save root must be an object")
	if not _configuration_valid():
		return _failure(
			ERROR_INVALID_CONFIGURATION,
			"",
			"Save v3 validator configuration is invalid",
		)
	var source: Dictionary = document
	var exact_error := _exact_fields_error(source, TOP_LEVEL_FIELDS, "")
	if not exact_error.is_empty():
		return exact_error
	var version_value: Variant = _integer_value(
		source.get("save_version"), 0, MAX_SAFE_JSON_INTEGER
	)
	if version_value == null:
		return _failure(ERROR_INVALID_VALUE, "save_version", "save_version must be an integer")
	if int(version_value) != SAVE_VERSION:
		return _failure(
			ERROR_UNSUPPORTED_VERSION,
			"save_version",
			"Unsupported save_version %d" % int(version_value),
		)

	var wallet_result := _normalize_wallet(source.get("wallet"))
	if not bool(wallet_result.get("success", false)):
		return wallet_result
	var equipment_result := _prepare_equipment(source.get("equipment"))
	if not bool(equipment_result.get("success", false)):
		return equipment_result
	var collection_result := _normalize_collection(source.get("collection"))
	if not bool(collection_result.get("success", false)):
		return collection_result
	var settings_result := _normalize_settings(source.get("gameplay_settings"))
	if not bool(settings_result.get("success", false)):
		return settings_result

	var common_document := {
		"save_version": SaveV2ValidatorScript.SAVE_VERSION,
		"saved_at_unix": source.get("saved_at_unix"),
		"character": source.get("character"),
		"progression": source.get("progression"),
		"wallet": (wallet_result["legacy_wallet"] as Dictionary).duplicate(true),
		"equipment": (equipment_result["legacy_equipment"] as Dictionary).duplicate(true),
		"gameplay_settings": {
			"safe_common_enabled": bool(
				(settings_result["data"] as Dictionary)["safe_common_enabled"]
			),
		},
	}
	var common_result: Dictionary = _v2_validator.validate_and_normalize(common_document)
	if not bool(common_result.get("success", false)):
		return common_result
	var common: Dictionary = common_result["data"]
	var global_layer := int((common["character"] as Dictionary)["global_layer"])
	var cultivation_result := _normalize_cultivation(
		source.get("cultivation"), global_layer
	)
	if not bool(cultivation_result.get("success", false)):
		return cultivation_result

	var facts_by_id: Dictionary = equipment_result["facts_by_id"]
	var normalized_equipment: Dictionary = (common["equipment"] as Dictionary).duplicate(true)
	var instances: Array[Dictionary] = []
	var owned_legendary_rule_ids: Dictionary = {}
	for legacy_instance_value in normalized_equipment["instances"] as Array:
		var instance: Dictionary = (legacy_instance_value as Dictionary).duplicate(true)
		var instance_id := String(instance["instance_id"])
		var facts: Dictionary = facts_by_id[instance_id]
		instance["legendary_rule_id"] = String(facts["legendary_rule_id"])
		instance["locked"] = bool(facts["locked"])
		if not String(facts["legendary_rule_id"]).is_empty():
			owned_legendary_rule_ids[String(facts["legendary_rule_id"])] = true
		instances.append(instance)
	normalized_equipment["instances"] = instances
	var normalized_collection: Dictionary = collection_result["data"]
	var discovered: Dictionary = {}
	for rule_id_value in normalized_collection["discovered_legendary_rule_ids"] as Array:
		discovered[String(rule_id_value)] = true
	for rule_id_value in owned_legendary_rule_ids:
		if not discovered.has(String(rule_id_value)):
			return _failure(
				ERROR_INVALID_VALUE,
				"collection.discovered_legendary_rule_ids",
				"Every owned Legendary rule must be discovered",
			)

	return _success(
		{
			"save_version": SAVE_VERSION,
			"saved_at_unix": int(common["saved_at_unix"]),
			"character": (common["character"] as Dictionary).duplicate(true),
			"progression": (common["progression"] as Dictionary).duplicate(true),
			"wallet": (wallet_result["data"] as Dictionary).duplicate(true),
			"equipment": normalized_equipment,
			"cultivation": (cultivation_result["data"] as Dictionary).duplicate(true),
			"collection": normalized_collection.duplicate(true),
			"gameplay_settings": (settings_result["data"] as Dictionary).duplicate(true),
		}
	)


func get_profession_ids() -> Array[String]:
	return _v2_validator.get_profession_ids()


func get_legendary_rule_ids() -> Array[String]:
	return _legendary_rule_ids.duplicate()


func _normalize_wallet(value: Variant) -> Dictionary:
	const PATH := "wallet"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH, "wallet must be an object")
	var wallet: Dictionary = value
	var exact_error := _exact_fields_error(wallet, WALLET_FIELDS, PATH)
	if not exact_error.is_empty():
		return exact_error
	var gold_value: Variant = _integer_value(wallet.get("gold"), 0, MAX_SAFE_JSON_INTEGER)
	if gold_value == null:
		return _failure(ERROR_INVALID_VALUE, PATH + ".gold", "Invalid Gold balance")
	var materials_value: Variant = wallet.get("materials")
	if typeof(materials_value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH + ".materials", "materials must be an object")
	var materials: Dictionary = materials_value
	exact_error = _exact_fields_error(materials, MATERIAL_IDS, PATH + ".materials")
	if not exact_error.is_empty():
		return exact_error
	var normalized_materials: Dictionary = {}
	for resource_id in MATERIAL_IDS:
		var amount_value: Variant = _integer_value(
			materials.get(resource_id), 0, MAX_SAFE_JSON_INTEGER
		)
		if amount_value == null:
			return _failure(
				ERROR_INVALID_VALUE,
				PATH + ".materials." + resource_id,
				"Invalid material balance",
			)
		normalized_materials[resource_id] = int(amount_value)
	var legacy_materials: Dictionary = {}
	for resource_id in SaveV1ValidatorScript.LEGACY_RESOURCE_IDS:
		legacy_materials[resource_id] = normalized_materials[resource_id]
	return {
		"success": true,
		"data": {"gold": int(gold_value), "materials": normalized_materials},
		"legacy_wallet": {"gold": int(gold_value), "materials": legacy_materials},
	}


func _normalize_cultivation(value: Variant, global_layer: int) -> Dictionary:
	const PATH := "cultivation"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH, "cultivation must be an object")
	var cultivation: Dictionary = value
	var exact_error := _exact_fields_error(cultivation, CULTIVATION_FIELDS, PATH)
	if not exact_error.is_empty():
		return exact_error
	var path_id_value: Variant = cultivation.get("selected_path_id")
	var study_id_value: Variant = cultivation.get("selected_study_technique_id")
	if typeof(path_id_value) != TYPE_STRING or not _path_ids.has(String(path_id_value)):
		return _failure(ERROR_UNKNOWN_REFERENCE, PATH + ".selected_path_id", "Unknown cultivation path")
	if typeof(study_id_value) != TYPE_STRING or not _techniques_by_id.has(String(study_id_value)):
		return _failure(ERROR_UNKNOWN_REFERENCE, PATH + ".selected_study_technique_id", "Unknown study technique")
	var realm_mapping: Dictionary = _realm_layer_resolver.resolve(global_layer)
	if realm_mapping.is_empty():
		return _failure(ERROR_INVALID_VALUE, "character.global_layer", "Invalid global_layer")
	var array_level_value: Variant = _integer_value(
		cultivation.get("spirit_gathering_array_level"), 0, MAX_SAFE_JSON_INTEGER
	)
	var array_cap := int(_array_caps.get(String(realm_mapping["major_realm_id"]), -1))
	if array_level_value == null or int(array_level_value) > array_cap:
		return _failure(ERROR_INVALID_VALUE, PATH + ".spirit_gathering_array_level", "Spirit Gathering Array level exceeds the current realm cap")
	var roots_result := _normalize_roots(cultivation.get("spiritual_root_allocations"), global_layer)
	if not bool(roots_result.get("success", false)):
		return roots_result
	var roots: Dictionary = roots_result["data"]
	var techniques_result := _normalize_techniques(cultivation.get("techniques"), global_layer)
	if not bool(techniques_result.get("success", false)):
		return techniques_result
	var techniques: Dictionary = techniques_result["data"]
	var study_id := String(study_id_value)
	if _inheritance_technique_ids.has(study_id) and not _root_qualified(study_id, roots):
		return _failure(ERROR_INVALID_VALUE, PATH + ".selected_study_technique_id", "Selected inheritance technique does not meet its root requirement")
	var equipped_result := _normalize_equipped(cultivation.get("equipped_inheritance_technique_ids"), techniques, roots)
	if not bool(equipped_result.get("success", false)):
		return equipped_result
	var garden_result := _normalize_garden(cultivation.get("garden_plots"), global_layer)
	if not bool(garden_result.get("success", false)):
		return garden_result
	var pill_result := _normalize_pill_counts(cultivation.get("pill_consumed_counts"), realm_mapping)
	if not bool(pill_result.get("success", false)):
		return pill_result
	return _success({
		"selected_path_id": String(path_id_value),
		"selected_study_technique_id": study_id,
		"spirit_gathering_array_level": int(array_level_value),
		"techniques": techniques,
		"spiritual_root_allocations": roots,
		"equipped_inheritance_technique_ids": equipped_result["data"],
		"garden_plots": garden_result["data"],
		"pill_consumed_counts": pill_result["data"],
	})


func _normalize_techniques(value: Variant, global_layer: int) -> Dictionary:
	const PATH := "cultivation.techniques"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH, "techniques must be an object")
	var techniques: Dictionary = value
	var exact_error := _exact_fields_error(techniques, _technique_ids, PATH)
	if not exact_error.is_empty():
		return exact_error
	var normalized: Dictionary = {}
	for technique_id in _technique_ids:
		var state_value: Variant = techniques[technique_id]
		var state_path := PATH + "." + technique_id
		if typeof(state_value) != TYPE_DICTIONARY:
			return _failure(ERROR_INVALID_VALUE, state_path, "Technique state must be an object")
		var state: Dictionary = state_value
		exact_error = _exact_fields_error(state, TECHNIQUE_STATE_FIELDS, state_path)
		if not exact_error.is_empty():
			return exact_error
		var minimum_level := 0 if _inheritance_technique_ids.has(technique_id) else 1
		var level_value: Variant = _integer_value(state.get("level"), minimum_level, global_layer)
		var insight_value: Variant = _integer_value(state.get("insight"), 0, MAX_SAFE_JSON_INTEGER)
		if level_value == null:
			return _failure(ERROR_INVALID_VALUE, state_path + ".level", "Technique level conflicts with global_layer")
		if insight_value == null:
			return _failure(ERROR_INVALID_VALUE, state_path + ".insight", "Invalid insight")
		var requirement := _insight_requirement(int(level_value) + 1)
		if (int(level_value) < global_layer and int(insight_value) >= requirement) or (int(level_value) == global_layer and int(insight_value) > requirement):
			return _failure(ERROR_INVALID_VALUE, state_path + ".insight", "Technique insight exceeds the normalized cap")
		normalized[technique_id] = {
			"level": int(level_value),
			"insight": int(insight_value),
		}
	return _success(normalized)


func _normalize_roots(value: Variant, global_layer: int) -> Dictionary:
	const PATH := "cultivation.spiritual_root_allocations"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH, "root allocations must be an object")
	var roots: Dictionary = value
	var exact_error := _exact_fields_error(roots, ROOT_IDS, PATH)
	if not exact_error.is_empty():
		return exact_error
	var normalized: Dictionary = {}
	var total := 0
	for root_id in ROOT_IDS:
		var allocation_value: Variant = _integer_value(
			roots.get(root_id), 0, MAX_SAFE_JSON_INTEGER
		)
		if allocation_value == null:
			return _failure(ERROR_INVALID_VALUE, PATH + "." + root_id, "Root allocation must be a non-negative integer")
		total += int(allocation_value)
		normalized[root_id] = int(allocation_value)
	if total > maxi(0, global_layer - 1):
		return _failure(ERROR_INVALID_VALUE, PATH, "Allocated root points exceed global_layer")
	return _success(normalized)


func _normalize_equipped(
	value: Variant, techniques: Dictionary, roots: Dictionary
) -> Dictionary:
	const PATH := "cultivation.equipped_inheritance_technique_ids"
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != 2:
		return _failure(ERROR_INVALID_VALUE, PATH, "Inheritance loadout must have length 2")
	var normalized: Array = []
	var seen: Dictionary = {}
	for index in range(2):
		var technique_id_value: Variant = (value as Array)[index]
		if technique_id_value == null:
			normalized.append(null)
			continue
		if typeof(technique_id_value) != TYPE_STRING:
			return _failure(ERROR_INVALID_VALUE, "%s[%d]" % [PATH, index], "Invalid technique id")
		var technique_id := String(technique_id_value)
		if not _inheritance_technique_ids.has(technique_id):
			return _failure(ERROR_UNKNOWN_REFERENCE, "%s[%d]" % [PATH, index], "Unknown inheritance technique")
		if seen.has(technique_id):
			return _failure(ERROR_INVALID_VALUE, PATH, "Equipped techniques must be unique")
		if int((techniques[technique_id] as Dictionary)["level"]) <= 0:
			return _failure(ERROR_INVALID_VALUE, "%s[%d]" % [PATH, index], "Equipped technique is not learned")
		if not _root_qualified(technique_id, roots):
			return _failure(ERROR_INVALID_VALUE, "%s[%d]" % [PATH, index], "Equipped technique is not root-qualified")
		seen[technique_id] = true
		normalized.append(technique_id)
	return _success(normalized)


func _normalize_garden(value: Variant, global_layer: int) -> Dictionary:
	const PATH := "cultivation.garden_plots"
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != 3:
		return _failure(ERROR_INVALID_VALUE, PATH, "garden_plots must have length 3")
	var normalized: Array[Dictionary] = []
	for index in range(3):
		var plot_value: Variant = (value as Array)[index]
		var plot_path := "%s[%d]" % [PATH, index]
		if typeof(plot_value) != TYPE_DICTIONARY:
			return _failure(ERROR_INVALID_VALUE, plot_path, "Garden plot must be an object")
		var plot: Dictionary = plot_value
		var exact_error := _exact_fields_error(plot, GARDEN_PLOT_FIELDS, plot_path)
		if not exact_error.is_empty():
			return exact_error
		var crop_id_value: Variant = plot.get("crop_id")
		if crop_id_value != null and (
			typeof(crop_id_value) != TYPE_STRING
			or not _crops_by_id.has(String(crop_id_value))
		):
			return _failure(ERROR_UNKNOWN_REFERENCE, plot_path + ".crop_id", "Unknown crop")
		var progress_value: Variant = _finite_number_value(plot.get("progress_seconds"))
		if progress_value == null or float(progress_value) < 0.0:
			return _failure(ERROR_INVALID_VALUE, plot_path + ".progress_seconds", "Invalid garden progress")
		var progress := float(progress_value)
		var feature_id: Variant = _garden_plot_feature_ids[index]
		var unlocked := (
			feature_id == null
			or global_layer >= int(_feature_minimum_layers.get(String(feature_id), MAX_SAFE_JSON_INTEGER))
		)
		if not unlocked and (crop_id_value != null or not is_zero_approx(progress)):
			return _failure(ERROR_INVALID_VALUE, plot_path, "Locked garden plot must be empty")
		if crop_id_value == null:
			if not is_zero_approx(progress):
				return _failure(ERROR_INVALID_VALUE, plot_path + ".progress_seconds", "Empty plot progress must be zero")
			normalized.append({"crop_id": null, "progress_seconds": 0.0})
			continue
		var crop: Dictionary = _crops_by_id[String(crop_id_value)]
		if progress >= float(crop["base_cycle_seconds"]):
			return _failure(ERROR_INVALID_VALUE, plot_path + ".progress_seconds", "Garden progress must be below the crop cycle")
		normalized.append({"crop_id": String(crop_id_value), "progress_seconds": progress})
	return _success(normalized)


func _normalize_pill_counts(value: Variant, realm_mapping: Dictionary) -> Dictionary:
	const PATH := "cultivation.pill_consumed_counts"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH, "pill counts must be an object")
	var counts: Dictionary = value
	var exact_error := _exact_fields_error(counts, PERMANENT_PILL_IDS, PATH)
	if not exact_error.is_empty():
		return exact_error
	var realm_index := int(_major_realm_index.get(String(realm_mapping["major_realm_id"]), -1))
	var reached_major_realm_count := realm_index + 1
	var normalized: Dictionary = {}
	for pill_id in PERMANENT_PILL_IDS:
		var maximum := (
			reached_major_realm_count * int(_permanent_pill_caps[pill_id])
		)
		var count_value: Variant = _integer_value(counts.get(pill_id), 0, maximum)
		if count_value == null:
			return _failure(ERROR_INVALID_VALUE, PATH + "." + pill_id, "Pill count exceeds the current cumulative cap")
		normalized[pill_id] = int(count_value)
	return _success(normalized)


func _normalize_collection(value: Variant) -> Dictionary:
	const PATH := "collection"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH, "collection must be an object")
	var collection: Dictionary = value
	var exact_error := _exact_fields_error(collection, COLLECTION_FIELDS, PATH)
	if not exact_error.is_empty():
		return exact_error
	var ids_value: Variant = collection.get("discovered_legendary_rule_ids")
	if typeof(ids_value) != TYPE_ARRAY:
		return _failure(ERROR_INVALID_VALUE, PATH + ".discovered_legendary_rule_ids", "Discovered rules must be an array")
	var discovered: Dictionary = {}
	for index in range((ids_value as Array).size()):
		var id_value: Variant = (ids_value as Array)[index]
		if typeof(id_value) != TYPE_STRING:
			return _failure(ERROR_INVALID_VALUE, "%s.discovered_legendary_rule_ids[%d]" % [PATH, index], "Rule id must be a string")
		var rule_id := String(id_value)
		if not _legendary_rule_id_set.has(rule_id):
			return _failure(ERROR_UNKNOWN_REFERENCE, "%s.discovered_legendary_rule_ids[%d]" % [PATH, index], "Unknown Legendary rule")
		if discovered.has(rule_id):
			return _failure(ERROR_INVALID_VALUE, PATH + ".discovered_legendary_rule_ids", "Discovered rules must be unique")
		discovered[rule_id] = true
	var normalized_ids: Array[String] = []
	for rule_id in _legendary_rule_ids:
		if discovered.has(rule_id):
			normalized_ids.append(rule_id)
	return _success({"discovered_legendary_rule_ids": normalized_ids})


func _normalize_settings(value: Variant) -> Dictionary:
	const PATH := "gameplay_settings"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH, "gameplay_settings must be an object")
	var settings: Dictionary = value
	var exact_error := _exact_fields_error(settings, GAMEPLAY_SETTINGS_FIELDS, PATH)
	if not exact_error.is_empty():
		return exact_error
	for field_id in GAMEPLAY_SETTINGS_FIELDS:
		if typeof(settings.get(field_id)) != TYPE_BOOL:
			return _failure(ERROR_INVALID_VALUE, PATH + "." + field_id, "%s must be a boolean" % field_id)
	return _success({
		"safe_common_enabled": bool(settings["safe_common_enabled"]),
		"rare_clear_downgrade_enabled": bool(settings["rare_clear_downgrade_enabled"]),
	})


func _index_configuration() -> void:
	for path_value in _cultivation_config.get("paths", []) as Array:
		if typeof(path_value) == TYPE_DICTIONARY:
			var path_id := String((path_value as Dictionary).get("id", ""))
			_path_ids[path_id] = true
	for technique_value in _cultivation_config.get("techniques", []) as Array:
		if typeof(technique_value) != TYPE_DICTIONARY:
			continue
		var technique: Dictionary = technique_value
		var technique_id := String(technique.get("id", ""))
		_technique_ids.append(technique_id)
		_techniques_by_id[technique_id] = technique.duplicate(true)
		if String(technique.get("category", "")) == "inheritance":
			_inheritance_technique_ids[technique_id] = true
	var requirement: Dictionary = _cultivation_config.get("insight_requirement", {})
	_insight_requirement_base = float(requirement.get("base", 0.0))
	_insight_requirement_growth = float(requirement.get("growth", 0.0))
	var array_config: Dictionary = _cultivation_config.get("spirit_gathering_array", {})
	_array_caps = _dictionary_copy(array_config.get("level_caps_by_major_realm"))
	for crop_value in _alchemy_config.get("crops", []) as Array:
		if typeof(crop_value) == TYPE_DICTIONARY:
			var crop: Dictionary = crop_value
			_crops_by_id[String(crop.get("id", ""))] = crop.duplicate(true)
	for pill_value in _alchemy_config.get("pills", []) as Array:
		if typeof(pill_value) != TYPE_DICTIONARY:
			continue
		var pill: Dictionary = pill_value
		var pill_id := String(pill.get("resource_id", ""))
		if not pill_id in PERMANENT_PILL_IDS:
			continue
		var cap_value: Variant = pill.get("maximum_consumptions_per_major_realm")
		var normalized_cap: Variant = _integer_value(
			cap_value, 1, MAX_SAFE_JSON_INTEGER
		)
		if normalized_cap != null:
			_permanent_pill_caps[pill_id] = int(normalized_cap)
	for plot_value in _alchemy_config.get("garden_plots", []) as Array:
		if typeof(plot_value) == TYPE_DICTIONARY:
			_garden_plot_feature_ids.append((plot_value as Dictionary).get("unlock_feature_id"))
	for feature_value in _progression_config.get("feature_unlocks", []) as Array:
		if typeof(feature_value) == TYPE_DICTIONARY:
			var feature: Dictionary = feature_value
			_feature_minimum_layers[String(feature.get("id", ""))] = int(feature.get("minimum_global_layer", 0))
	var realms: Array = _progression_config.get("major_realms", [])
	for index in range(realms.size()):
		if typeof(realms[index]) == TYPE_DICTIONARY:
			_major_realm_index[String((realms[index] as Dictionary).get("id", ""))] = index
	if typeof(_affix_repository) == TYPE_OBJECT and _affix_repository != null and _affix_repository.has_method("get_legendary_rule_ids"):
		_legendary_rule_ids = _affix_repository.call("get_legendary_rule_ids")
		for rule_id in _legendary_rule_ids:
			_legendary_rule_id_set[rule_id] = true


func _configuration_valid() -> bool:
	return (
		_path_ids.size() == 3
		and _technique_ids.size() == 8
		and _inheritance_technique_ids.size() == 5
		and _crops_by_id.size() == 3
		and _permanent_pill_caps.size() == PERMANENT_PILL_IDS.size()
		and _garden_plot_feature_ids.size() == 3
		and _legendary_rule_ids.size() == 8
		and _array_caps.size() == _major_realm_index.size()
		and _insight_requirement_base > 0.0
		and _insight_requirement_growth >= 1.0
	)


func _root_qualified(technique_id: String, roots: Dictionary) -> bool:
	var technique: Dictionary = _techniques_by_id[technique_id]
	var root_id := String(technique.get("root_affinity_id", ""))
	return (
		roots.has(root_id)
		and 1 + int(roots[root_id]) >= int(technique.get("required_effective_root_level", 0))
	)


func _insight_requirement(target_level: int) -> int:
	return roundi(
		_insight_requirement_base
		* pow(_insight_requirement_growth, float(target_level - 1))
	)


static func _exact_fields_error(
	dictionary: Dictionary, expected_fields: Array[String], path: String
) -> Dictionary:
	var expected: Dictionary = {}
	for field_id in expected_fields:
		expected[field_id] = true
		if not dictionary.has(field_id):
			return _failure(
				ERROR_MISSING_FIELD,
				_join_path(path, field_id),
				"Missing required field '%s'" % field_id,
			)
	for field_id_value in dictionary:
		if typeof(field_id_value) != TYPE_STRING and typeof(field_id_value) != TYPE_STRING_NAME:
			return _failure(ERROR_UNEXPECTED_FIELD, path, "Object contains a non-string field")
		var field_id := String(field_id_value)
		if not expected.has(field_id):
			return _failure(
				ERROR_UNEXPECTED_FIELD,
				_join_path(path, field_id),
				"Unexpected field '%s'" % field_id,
			)
	return {}


static func _integer_value(value: Variant, minimum: int, maximum: int) -> Variant:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return null
	var numeric := float(value)
	if not is_finite(numeric) or numeric < float(minimum) or numeric > float(maximum):
		return null
	if numeric != floor(numeric):
		return null
	return int(value)


static func _finite_number_value(value: Variant) -> Variant:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return null
	var numeric := float(value)
	return numeric if is_finite(numeric) else null


static func _join_path(path: String, field_id: String) -> String:
	return field_id if path.is_empty() else path + "." + field_id


static func _success(data: Variant) -> Dictionary:
	return {
		"success": true,
		"error": "",
		"path": "",
		"message": "",
		"data": data,
	}


static func _failure(error_id: String, path: String, message: String) -> Dictionary:
	return {
		"success": false,
		"error": error_id,
		"path": path,
		"message": message,
	}


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)

func _prepare_equipment(value: Variant) -> Dictionary:
	const PATH := "equipment"
	if typeof(value) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_VALUE, PATH, "equipment must be an object")
	var equipment: Dictionary = value
	var exact_error := _exact_fields_error(equipment, EQUIPMENT_FIELDS, PATH)
	if not exact_error.is_empty():
		return exact_error
	var instances_value: Variant = equipment.get("instances")
	if typeof(instances_value) != TYPE_ARRAY:
		return _failure(ERROR_INVALID_VALUE, PATH + ".instances", "instances must be an array")
	var legacy_instances: Array[Dictionary] = []
	var facts_by_id: Dictionary = {}
	for index in range((instances_value as Array).size()):
		var instance_value: Variant = (instances_value as Array)[index]
		var instance_path := "%s.instances[%d]" % [PATH, index]
		if typeof(instance_value) != TYPE_DICTIONARY:
			return _failure(ERROR_INVALID_VALUE, instance_path, "Equipment instance must be an object")
		var instance: Dictionary = instance_value
		exact_error = _exact_fields_error(instance, EQUIPMENT_INSTANCE_FIELDS, instance_path)
		if not exact_error.is_empty():
			return exact_error
		var instance_id_value: Variant = instance.get("instance_id")
		if typeof(instance_id_value) != TYPE_STRING or String(instance_id_value).is_empty():
			return _failure(ERROR_INVALID_VALUE, instance_path + ".instance_id", "Invalid instance_id")
		var rarity_value: Variant = instance.get("rarity")
		var rule_value: Variant = instance.get("legendary_rule_id")
		var locked_value: Variant = instance.get("locked")
		if typeof(rarity_value) != TYPE_STRING:
			return _failure(ERROR_INVALID_VALUE, instance_path + ".rarity", "Invalid rarity")
		if typeof(rule_value) != TYPE_STRING:
			return _failure(
				ERROR_INVALID_VALUE,
				instance_path + ".legendary_rule_id",
				"legendary_rule_id must be a string",
			)
		if typeof(locked_value) != TYPE_BOOL:
			return _failure(
				ERROR_INVALID_VALUE,
				instance_path + ".locked",
				"locked must be a boolean",
			)
		var rarity := EquipmentRarityScript.from_id(String(rarity_value))
		var rule_id := String(rule_value)
		if rarity == EquipmentRarityScript.LEGENDARY:
			if not _legendary_rule_id_set.has(rule_id):
				return _failure(
					ERROR_UNKNOWN_REFERENCE,
					instance_path + ".legendary_rule_id",
					"Legendary Equipment must reference one configured rule",
				)
		elif not rule_id.is_empty():
			return _failure(
				ERROR_INVALID_VALUE,
				instance_path + ".legendary_rule_id",
				"Non-Legendary Equipment must not reference a rule",
			)
		facts_by_id[String(instance_id_value)] = {
			"legendary_rule_id": rule_id,
			"locked": bool(locked_value),
		}
		var legacy_instance := instance.duplicate(true)
		legacy_instance.erase("legendary_rule_id")
		legacy_instance.erase("locked")
		legacy_instances.append(legacy_instance)
	var legacy_equipment := equipment.duplicate(true)
	legacy_equipment["instances"] = legacy_instances
	return {
		"success": true,
		"legacy_equipment": legacy_equipment,
		"facts_by_id": facts_by_id,
	}
