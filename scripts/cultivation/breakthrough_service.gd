class_name BreakthroughService
extends RefCounted

const BreakthroughEvaluationScript = preload(
	"res://scripts/cultivation/breakthrough_evaluation.gd"
)
const BreakthroughResultScript = preload(
	"res://scripts/cultivation/breakthrough_result.gd"
)
const ProgressionMathScript = preload("res://scripts/core/progression_math.gd")
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)

const KIND_MINOR := "minor"
const KIND_MAJOR := "major"
const KIND_CAP := "cap"

const BLOCKER_LEVEL_NOT_MAXIMUM := "level_not_maximum"
const BLOCKER_CULTIVATION_INSUFFICIENT := "cultivation_insufficient"
const BLOCKER_NO_NEXT_LAYER := "no_next_layer"
const BLOCKER_NOT_MINOR_BREAKTHROUGH := "not_minor_breakthrough"
const BLOCKER_INVALID_STATE := "invalid_state"
const BLOCKER_INVALID_CONFIG := "invalid_config"

const ERROR_ELIGIBILITY_REJECTED := "eligibility_rejected"
const ERROR_PLAN_INVALID := "plan_invalid"
const ERROR_COMMIT_REJECTED := "commit_rejected"
const ERROR_COMMIT_STATE_MISMATCH := "commit_state_mismatch"
const ERROR_ROLLBACK_FAILED := "rollback_failed"

const REQUIRED_STATE_PROPERTIES := [
	"level",
	"current_exp",
	"global_layer",
	"major_realm",
	"minor_layer",
	"cultivation",
	"foundation_hp",
	"foundation_atk",
	"foundation_def",
	"profession_id",
	"profession_level",
	"profession_exp",
	"profession_progress",
	"equipped_items",
	"slot_enhancement_levels",
]

var _progression_config: Dictionary = {}
var _progression_math
var _realm_layer_resolver


func _init(progression_config: Dictionary = {}) -> void:
	_progression_config = progression_config.duplicate(true)
	_progression_math = ProgressionMathScript.new(_progression_config)
	_realm_layer_resolver = RealmLayerResolverScript.new(_progression_config)


func evaluate_minor(character_state) -> BreakthroughEvaluationScript:
	var data := _empty_evaluation_data()
	var blockers: Array = data["blockers"]
	var config_is_valid := _is_config_valid()
	var state_is_compatible := _is_character_state_compatible(character_state)
	if not config_is_valid:
		blockers.append(BLOCKER_INVALID_CONFIG)
	if not state_is_compatible:
		blockers.append(BLOCKER_INVALID_STATE)
	if not config_is_valid or not state_is_compatible:
		return BreakthroughEvaluationScript.new(data)

	data["current_level"] = int(character_state.level)
	data["current_cultivation"] = int(character_state.cultivation)
	var level_rules: Dictionary = _progression_config["character_level"]
	data["required_level"] = int(level_rules["maximum"])
	var source_mapping: Dictionary = _realm_layer_resolver.resolve(
		int(character_state.global_layer)
	)
	if not _is_state_valid(character_state, source_mapping):
		blockers.append(BLOCKER_INVALID_STATE)
		return BreakthroughEvaluationScript.new(data)
	_apply_source_mapping(data, source_mapping)

	var target_mapping: Dictionary = _realm_layer_resolver.resolve_next(
		int(character_state.global_layer)
	)
	if target_mapping.is_empty():
		data["breakthrough_kind"] = KIND_CAP
		blockers.append(BLOCKER_NO_NEXT_LAYER)
		return BreakthroughEvaluationScript.new(data)
	_apply_target_mapping(data, target_mapping)
	if (
		String(target_mapping["major_realm_id"])
		!= String(source_mapping["major_realm_id"])
		or int(target_mapping["minor_layer"])
		!= int(source_mapping["minor_layer"]) + 1
	):
		data["breakthrough_kind"] = KIND_MAJOR
		blockers.append(BLOCKER_NOT_MINOR_BREAKTHROUGH)
		return BreakthroughEvaluationScript.new(data)

	data["breakthrough_kind"] = KIND_MINOR
	var required_cultivation: int = int(_progression_math.cultivation_required(
		int(source_mapping["minor_layer"])
	))
	if required_cultivation <= 0:
		blockers.append(BLOCKER_INVALID_CONFIG)
		return BreakthroughEvaluationScript.new(data)
	data["required_cultivation"] = required_cultivation
	var required_level := int(data["required_level"])
	var current_level := int(data["current_level"])
	var current_cultivation := int(data["current_cultivation"])
	var level_ratio := clampf(float(current_level) / float(required_level), 0.0, 1.0)
	var cultivation_ratio := clampf(
		float(current_cultivation) / float(required_cultivation), 0.0, 1.0
	)
	data["readiness_percent"] = floori(
		100.0 * (level_ratio + cultivation_ratio) / 2.0
	)
	if current_level != required_level:
		blockers.append(BLOCKER_LEVEL_NOT_MAXIMUM)
	if current_cultivation < required_cultivation:
		blockers.append(BLOCKER_CULTIVATION_INSUFFICIENT)
	data["is_eligible"] = blockers.is_empty()
	return BreakthroughEvaluationScript.new(data)


func attempt_minor_breakthrough(character_state) -> BreakthroughResultScript:
	var evaluation = evaluate_minor(character_state)
	var evaluation_data: Dictionary = evaluation.to_dictionary()
	if not evaluation.is_eligible:
		var blockers: Array = evaluation.blockers
		var status := BreakthroughResultScript.STATUS_GAMEPLAY_REJECTION
		var error := ERROR_ELIGIBILITY_REJECTED
		if (
			blockers.has(BLOCKER_INVALID_CONFIG)
			or blockers.has(BLOCKER_INVALID_STATE)
		):
			status = BreakthroughResultScript.STATUS_TECHNICAL_FAILURE
			error = String(blockers[0]) if not blockers.is_empty() else ERROR_PLAN_INVALID
		var rejected_state := _snapshot_state_if_compatible(character_state)
		return BreakthroughResultScript.new(
			status,
			error,
			evaluation_data,
			rejected_state,
			rejected_state,
			0,
			int(rejected_state.get("cultivation", 0)),
		)

	var plan := _build_plan(evaluation_data)
	if not _is_plan_valid(character_state, plan):
		var invalid_plan_state := _snapshot_state_if_compatible(character_state)
		return BreakthroughResultScript.new(
			BreakthroughResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_PLAN_INVALID,
			evaluation_data,
			invalid_plan_state,
			invalid_plan_state,
			0,
			int(invalid_plan_state.get("cultivation", 0)),
		)
	var state_before := _snapshot_state(character_state)
	if not _snapshot_matches_evaluation(state_before, evaluation_data):
		return BreakthroughResultScript.new(
			BreakthroughResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_PLAN_INVALID,
			evaluation_data,
			state_before,
			state_before,
			0,
			int(state_before["cultivation"]),
		)

	var commit_accepted := bool(
		character_state.apply_layer_breakthrough(
			int(plan["target_global_layer"]),
			String(plan["target_major_realm"]),
			int(plan["target_minor_layer"]),
		)
	)
	if not commit_accepted:
		return _rollback_failure_result(
			character_state,
			state_before,
			evaluation_data,
			ERROR_COMMIT_REJECTED,
		)
	character_state.cultivation = int(plan["cultivation_after"])
	if not _committed_state_matches_plan(character_state, state_before, plan):
		return _rollback_failure_result(
			character_state,
			state_before,
			evaluation_data,
			ERROR_COMMIT_STATE_MISMATCH,
		)
	var state_after := _snapshot_state(character_state)
	return BreakthroughResultScript.new(
		BreakthroughResultScript.STATUS_SUCCESS,
		"",
		evaluation_data,
		state_before,
		state_after,
		int(plan["cultivation_required"]),
		int(plan["cultivation_after"]),
	)


func _rollback_failure_result(
	character_state,
	state_before: Dictionary,
	evaluation_data: Dictionary,
	commit_error: String
) -> BreakthroughResultScript:
	_restore_state(character_state, state_before)
	var error := commit_error
	if not _state_matches_snapshot(character_state, state_before):
		error = ERROR_ROLLBACK_FAILED
	var state_after := _snapshot_state_if_compatible(character_state)
	return BreakthroughResultScript.new(
		BreakthroughResultScript.STATUS_TECHNICAL_FAILURE,
		error,
		evaluation_data,
		state_before,
		state_after,
		0,
		int(state_after.get("cultivation", 0)),
	)


func _build_plan(evaluation: Dictionary) -> Dictionary:
	return {
		"source_global_layer": int(evaluation["source_global_layer"]),
		"source_major_realm": String(evaluation["source_major_realm"]),
		"source_minor_layer": int(evaluation["source_minor_layer"]),
		"target_global_layer": int(evaluation["target_global_layer"]),
		"target_major_realm": String(evaluation["target_major_realm"]),
		"target_minor_layer": int(evaluation["target_minor_layer"]),
		"level_after": int(
			(_progression_config["character_level"] as Dictionary)["minimum"]
		),
		"current_exp_after": 0,
		"cultivation_required": int(evaluation["required_cultivation"]),
		"cultivation_after": (
			int(evaluation["current_cultivation"])
			- int(evaluation["required_cultivation"])
		),
	}


func _is_plan_valid(character_state, plan: Dictionary) -> bool:
	var source_mapping: Dictionary = _realm_layer_resolver.resolve(
		int(plan.get("source_global_layer", 0))
	)
	var target_mapping: Dictionary = _realm_layer_resolver.resolve_next(
		int(plan.get("source_global_layer", 0))
	)
	if source_mapping.is_empty() or target_mapping.is_empty():
		return false
	if (
		int(character_state.global_layer) != int(plan["source_global_layer"])
		or String(character_state.major_realm) != String(plan["source_major_realm"])
		or int(character_state.minor_layer) != int(plan["source_minor_layer"])
		or int(character_state.level)
		!= int((_progression_config["character_level"] as Dictionary)["maximum"])
		or int(character_state.cultivation) < int(plan["cultivation_required"])
	):
		return false
	return (
		String(source_mapping["major_realm_id"])
		== String(target_mapping["major_realm_id"])
		and int(target_mapping["minor_layer"])
		== int(source_mapping["minor_layer"]) + 1
		and int(target_mapping["global_layer"])
		== int(plan["target_global_layer"])
		and String(target_mapping["major_realm_id"])
		== String(plan["target_major_realm"])
		and int(target_mapping["minor_layer"])
		== int(plan["target_minor_layer"])
		and int(plan["cultivation_required"])
		== _progression_math.cultivation_required(int(source_mapping["minor_layer"]))
		and int(plan["cultivation_after"]) >= 0
	)


func _committed_state_matches_plan(
	character_state, state_before: Dictionary, plan: Dictionary
) -> bool:
	if (
		int(character_state.global_layer) != int(plan["target_global_layer"])
		or String(character_state.major_realm) != String(plan["target_major_realm"])
		or int(character_state.minor_layer) != int(plan["target_minor_layer"])
		or int(character_state.level) != int(plan["level_after"])
		or int(character_state.current_exp) != int(plan["current_exp_after"])
		or int(character_state.cultivation) != int(plan["cultivation_after"])
	):
		return false
	var actual_state := _snapshot_state(character_state)
	for preserved_key in [
		"foundation_hp",
		"foundation_atk",
		"foundation_def",
		"profession_id",
		"profession_level",
		"profession_exp",
		"profession_progress",
		"equipped_items",
		"slot_enhancement_levels",
	]:
		if actual_state[preserved_key] != state_before[preserved_key]:
			return false
	return true


func _is_config_valid() -> bool:
	var state_defaults_value: Variant = _progression_config.get("state_defaults")
	var character_level_value: Variant = _progression_config.get("character_level")
	var cultivation_value: Variant = _progression_config.get("cultivation")
	var realms_value: Variant = _progression_config.get("major_realms")
	if (
		typeof(state_defaults_value) != TYPE_DICTIONARY
		or typeof(character_level_value) != TYPE_DICTIONARY
		or typeof(cultivation_value) != TYPE_DICTIONARY
		or typeof(realms_value) != TYPE_ARRAY
	):
		return false
	var state_defaults: Dictionary = state_defaults_value
	var character_level: Dictionary = character_level_value
	var cultivation: Dictionary = cultivation_value
	var realms: Array = realms_value
	if (
		not _is_integer_value(state_defaults.get("global_layer"))
		or not _is_integer_value(state_defaults.get("minor_layer"))
		or int(state_defaults["global_layer"]) < 1
		or int(state_defaults["minor_layer"]) < 1
		or not _is_integer_value(character_level.get("minimum"))
		or not _is_integer_value(character_level.get("maximum"))
		or int(character_level["minimum"]) < 1
		or int(character_level["maximum"]) < int(character_level["minimum"])
		or not _is_integer_value(cultivation.get("minor_layer_count"))
		or int(cultivation["minor_layer_count"]) < 1
		or int(state_defaults["minor_layer"])
		> int(cultivation["minor_layer_count"])
		or realms.is_empty()
	):
		return false
	var realm_ids: Dictionary = {}
	for realm_value in realms:
		if typeof(realm_value) != TYPE_DICTIONARY:
			return false
		var realm: Dictionary = realm_value
		var realm_id := String(realm.get("id", ""))
		if realm_id.is_empty() or realm_ids.has(realm_id):
			return false
		realm_ids[realm_id] = true
	var minor_rules_value: Variant = cultivation.get("minor_breakthrough")
	if typeof(minor_rules_value) != TYPE_DICTIONARY:
		return false
	var minor_rules: Dictionary = minor_rules_value
	if (
		not _is_integer_value(minor_rules.get("minimum_source_layer"))
		or not _is_integer_value(minor_rules.get("maximum_source_layer"))
		or not _is_number(minor_rules.get("base_required"))
		or not _is_number(minor_rules.get("growth"))
	):
		return false
	var minimum_source := int(minor_rules["minimum_source_layer"])
	var maximum_source := int(minor_rules["maximum_source_layer"])
	var minor_layer_count := int(cultivation["minor_layer_count"])
	if (
		minimum_source < 1
		or maximum_source < minimum_source
		or maximum_source >= minor_layer_count
		or float(minor_rules["base_required"]) <= 0.0
		or float(minor_rules["growth"]) <= 0.0
	):
		return false
	var bounds: Dictionary = _realm_layer_resolver.get_global_layer_bounds()
	return (
		not bounds.is_empty()
		and not _realm_layer_resolver.resolve(int(bounds["minimum"])).is_empty()
		and not _realm_layer_resolver.resolve(int(bounds["maximum"])).is_empty()
	)


func _is_state_valid(character_state, source_mapping: Dictionary) -> bool:
	if source_mapping.is_empty():
		return false
	var level_rules: Dictionary = _progression_config["character_level"]
	if (
		int(character_state.level) < int(level_rules["minimum"])
		or int(character_state.level) > int(level_rules["maximum"])
		or int(character_state.current_exp) < 0
		or int(character_state.cultivation) < 0
		or int(character_state.global_layer) != int(source_mapping["global_layer"])
		or String(character_state.major_realm) != String(source_mapping["major_realm_id"])
		or int(character_state.minor_layer) != int(source_mapping["minor_layer"])
		or typeof(character_state.profession_progress) != TYPE_DICTIONARY
		or typeof(character_state.equipped_items) != TYPE_DICTIONARY
		or typeof(character_state.slot_enhancement_levels) != TYPE_DICTIONARY
	):
		return false
	for number in [
		character_state.foundation_hp,
		character_state.foundation_atk,
		character_state.foundation_def,
	]:
		if not _is_number(number) or not is_finite(float(number)):
			return false
	return true


func _snapshot_state(character_state) -> Dictionary:
	return {
		"level": int(character_state.level),
		"current_exp": int(character_state.current_exp),
		"global_layer": int(character_state.global_layer),
		"major_realm": String(character_state.major_realm),
		"minor_layer": int(character_state.minor_layer),
		"cultivation": int(character_state.cultivation),
		"foundation_hp": float(character_state.foundation_hp),
		"foundation_atk": float(character_state.foundation_atk),
		"foundation_def": float(character_state.foundation_def),
		"profession_id": String(character_state.profession_id),
		"profession_level": int(character_state.profession_level),
		"profession_exp": int(character_state.profession_exp),
		"profession_progress": character_state.profession_progress.duplicate(true),
		"equipped_items": character_state.equipped_items.duplicate(true),
		"slot_enhancement_levels": character_state.slot_enhancement_levels.duplicate(true),
	}


func _snapshot_state_if_compatible(character_state) -> Dictionary:
	if not _is_character_state_compatible(character_state):
		return {}
	return _snapshot_state(character_state)


func _restore_state(character_state, snapshot: Dictionary) -> void:
	character_state.level = int(snapshot["level"])
	character_state.current_exp = int(snapshot["current_exp"])
	character_state.global_layer = int(snapshot["global_layer"])
	character_state.major_realm = String(snapshot["major_realm"])
	character_state.minor_layer = int(snapshot["minor_layer"])
	character_state.cultivation = int(snapshot["cultivation"])
	character_state.foundation_hp = float(snapshot["foundation_hp"])
	character_state.foundation_atk = float(snapshot["foundation_atk"])
	character_state.foundation_def = float(snapshot["foundation_def"])
	character_state.profession_id = String(snapshot["profession_id"])
	character_state.profession_level = int(snapshot["profession_level"])
	character_state.profession_exp = int(snapshot["profession_exp"])
	character_state.profession_progress = snapshot["profession_progress"].duplicate(true)
	character_state.equipped_items = snapshot["equipped_items"].duplicate(true)
	character_state.slot_enhancement_levels = snapshot[
		"slot_enhancement_levels"
	].duplicate(true)


func _state_matches_snapshot(character_state, snapshot: Dictionary) -> bool:
	if not _is_character_state_compatible(character_state):
		return false
	return _snapshot_state(character_state) == snapshot


static func _snapshot_matches_evaluation(
	snapshot: Dictionary, evaluation: Dictionary
) -> bool:
	return (
		int(snapshot["global_layer"]) == int(evaluation["source_global_layer"])
		and String(snapshot["major_realm"]) == String(evaluation["source_major_realm"])
		and int(snapshot["minor_layer"]) == int(evaluation["source_minor_layer"])
		and int(snapshot["level"]) == int(evaluation["current_level"])
		and int(snapshot["cultivation"]) == int(evaluation["current_cultivation"])
	)


static func _is_character_state_compatible(character_state) -> bool:
	if (
		typeof(character_state) != TYPE_OBJECT
		or character_state == null
		or not character_state.has_method("apply_layer_breakthrough")
	):
		return false
	var properties: Dictionary = {}
	for property in character_state.get_property_list():
		properties[String(property.get("name", ""))] = true
	for property_name in REQUIRED_STATE_PROPERTIES:
		if not properties.has(property_name):
			return false
	return true


static func _apply_source_mapping(data: Dictionary, mapping: Dictionary) -> void:
	data["source_global_layer"] = int(mapping["global_layer"])
	data["source_major_realm"] = String(mapping["major_realm_id"])
	data["source_minor_layer"] = int(mapping["minor_layer"])


static func _apply_target_mapping(data: Dictionary, mapping: Dictionary) -> void:
	data["target_global_layer"] = int(mapping["global_layer"])
	data["target_major_realm"] = String(mapping["major_realm_id"])
	data["target_minor_layer"] = int(mapping["minor_layer"])


static func _empty_evaluation_data() -> Dictionary:
	return {
		"breakthrough_kind": "",
		"source_global_layer": 0,
		"target_global_layer": 0,
		"source_major_realm": "",
		"source_minor_layer": 0,
		"target_major_realm": "",
		"target_minor_layer": 0,
		"required_level": 0,
		"current_level": 0,
		"required_cultivation": 0,
		"current_cultivation": 0,
		"required_materials": [],
		"current_materials": {},
		"readiness_percent": 0,
		"is_eligible": false,
		"blockers": [],
	}


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_integer_value(value: Variant) -> bool:
	return _is_number(value) and is_equal_approx(float(value), roundf(float(value)))
