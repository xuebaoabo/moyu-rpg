class_name DebugProgressionService
extends RefCounted

const ERROR_INVALID_DEPENDENCY := "invalid_dependency"
const ERROR_UNSAFE_SESSION_STATE := "unsafe_session_state"
const ERROR_INVALID_CHARACTER_REQUEST := "invalid_character_request"
const ERROR_INVALID_MATERIAL_TARGET := "invalid_material_target"
const ERROR_WALLET_PREFLIGHT_FAILED := "wallet_preflight_failed"
const ERROR_WALLET_COMMIT_FAILED := "wallet_commit_failed"
const ERROR_FINAL_STATE_MISMATCH := "final_state_mismatch"
const ERROR_ROLLBACK_FAILED := "rollback_failed"

var _character_state
var _session_controller
var _resource_wallet
var _builder
var _progression_resources: Array[Dictionary] = []
var _last_error: String = ""


func _init(dependencies: Dictionary = {}) -> void:
	_character_state = dependencies.get("character_state")
	_session_controller = dependencies.get("session_controller")
	_resource_wallet = dependencies.get("resource_wallet")
	_builder = dependencies.get("builder")
	var resources_config := _dictionary_copy(dependencies.get("resources"))
	for resource_value in resources_config.get("resources", []):
		if typeof(resource_value) != TYPE_DICTIONARY:
			continue
		var resource: Dictionary = resource_value
		if String(resource.get("kind", "")) != "progression_material":
			continue
		_progression_resources.append(
			{
				"id": String(resource.get("id", "")),
				"display_name_zh": String(resource.get("display_name_zh", "")),
			}
		)


func is_valid() -> bool:
	return (
		_object_has_method(_character_state, "to_dictionary")
		and _object_has_method(
			_session_controller, "can_debug_mutate_progression"
		)
		and _object_has_method(_resource_wallet, "get_material")
		and _object_has_method(_resource_wallet, "can_apply_delta")
		and _object_has_method(_resource_wallet, "apply_delta")
		and _object_has_method(_builder, "build")
		and not _progression_resources.is_empty()
	)


func progression_resources() -> Array[Dictionary]:
	return _progression_resources.duplicate(true)


func material_snapshot() -> Dictionary:
	var result: Dictionary = {}
	if not is_valid():
		return result
	for resource in _progression_resources:
		var resource_id := String(resource.get("id", ""))
		result[resource_id] = int(_resource_wallet.call("get_material", resource_id))
	return result


func apply_live_state(
	request: Dictionary,
	material_targets: Dictionary
) -> bool:
	_last_error = ""
	if not is_valid():
		return _reject(ERROR_INVALID_DEPENDENCY)
	if not bool(_session_controller.call("can_debug_mutate_progression")):
		return _reject(ERROR_UNSAFE_SESSION_STATE)
	var live_snapshot := _character_snapshot()
	var builder_request := request.duplicate(true)
	builder_request["profession_id"] = String(
		live_snapshot.get("profession_id", "")
	)
	builder_request["profession_level"] = int(
		live_snapshot.get("profession_level", 0)
	)
	var candidate = _builder.call("build", builder_request)
	if candidate == null:
		return _reject(ERROR_INVALID_CHARACTER_REQUEST)
	var target_character := _progression_snapshot(candidate)
	var delta_plan := _material_delta(material_targets)
	if not String(delta_plan.get("error", "")).is_empty():
		return _reject(String(delta_plan["error"]))
	var wallet_delta := {
		"gold": 0,
		"materials": (delta_plan.get("materials", {}) as Dictionary).duplicate(true),
	}
	if not bool(_resource_wallet.call("can_apply_delta", wallet_delta)):
		return _reject(ERROR_WALLET_PREFLIGHT_FAILED)
	if not bool(_resource_wallet.call("apply_delta", wallet_delta)):
		return _reject(ERROR_WALLET_COMMIT_FAILED)
	_apply_character_progression(target_character)
	if (
		_progression_snapshot(_character_state) != target_character
		or material_snapshot() != material_targets
	):
		_apply_character_progression(live_snapshot)
		var rollback_delta := {
			"gold": 0,
			"materials": _negated_delta(
				_dictionary_copy(wallet_delta.get("materials"))
			),
		}
		if (
			not bool(_resource_wallet.call("can_apply_delta", rollback_delta))
			or not bool(_resource_wallet.call("apply_delta", rollback_delta))
			or _character_snapshot() != live_snapshot
		):
			return _reject(ERROR_ROLLBACK_FAILED)
		return _reject(ERROR_FINAL_STATE_MISMATCH)
	_last_error = ""
	return true


func get_last_error() -> String:
	return _last_error


func _material_delta(material_targets: Dictionary) -> Dictionary:
	var known_ids: Dictionary = {}
	var delta: Dictionary = {}
	for resource in _progression_resources:
		var resource_id := String(resource.get("id", ""))
		known_ids[resource_id] = true
		if not material_targets.has(resource_id):
			return {"error": ERROR_INVALID_MATERIAL_TARGET}
		var target_value: Variant = material_targets[resource_id]
		if typeof(target_value) != TYPE_INT or int(target_value) < 0:
			return {"error": ERROR_INVALID_MATERIAL_TARGET}
		delta[resource_id] = int(target_value) - int(
			_resource_wallet.call("get_material", resource_id)
		)
	for resource_id_value in material_targets:
		if not known_ids.has(String(resource_id_value)):
			return {"error": ERROR_INVALID_MATERIAL_TARGET}
	return {"error": "", "materials": delta}


func _apply_character_progression(snapshot: Dictionary) -> void:
	_character_state.level = int(snapshot.get("level", 0))
	_character_state.current_exp = int(snapshot.get("current_exp", 0))
	_character_state.global_layer = int(snapshot.get("global_layer", 0))
	_character_state.major_realm = String(snapshot.get("major_realm", ""))
	_character_state.minor_layer = int(snapshot.get("minor_layer", 0))
	_character_state.cultivation = int(snapshot.get("cultivation", 0))


func _character_snapshot() -> Dictionary:
	return {
		"level": int(_character_state.get("level")),
		"current_exp": int(_character_state.get("current_exp")),
		"global_layer": int(_character_state.get("global_layer")),
		"major_realm": String(_character_state.get("major_realm")),
		"minor_layer": int(_character_state.get("minor_layer")),
		"cultivation": int(_character_state.get("cultivation")),
		"profession_id": String(_character_state.get("profession_id")),
		"profession_level": int(_character_state.get("profession_level")),
	}


static func _progression_snapshot(character_state) -> Dictionary:
	return {
		"level": int(character_state.get("level")),
		"current_exp": int(character_state.get("current_exp")),
		"global_layer": int(character_state.get("global_layer")),
		"major_realm": String(character_state.get("major_realm")),
		"minor_layer": int(character_state.get("minor_layer")),
		"cultivation": int(character_state.get("cultivation")),
	}


static func _negated_delta(delta: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id in delta:
		result[resource_id] = -int(delta[resource_id])
	return result


func _reject(error_id: String) -> bool:
	_last_error = error_id
	return false


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _object_has_method(value: Variant, method_name: String) -> bool:
	return typeof(value) == TYPE_OBJECT and value != null and value.has_method(method_name)
