class_name SlotEnhancementService
extends RefCounted

const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const SlotEnhancementEvaluationScript = preload(
	"res://scripts/equipment/slot_enhancement_evaluation.gd"
)
const SlotEnhancementMathScript = preload(
	"res://scripts/equipment/slot_enhancement_math.gd"
)
const SlotEnhancementResultScript = preload(
	"res://scripts/equipment/slot_enhancement_result.gd"
)

const FEATURE_ID := "slot_enhancement"
const ESSENCE_RESOURCE_ID := "equipment_essence"

const BLOCKER_FEATURE_LOCKED := "feature_locked"
const BLOCKER_INVALID_SLOT := "invalid_slot"
const BLOCKER_AT_MAXIMUM := "at_maximum"
const BLOCKER_INSUFFICIENT_GOLD := "insufficient_gold"
const BLOCKER_INSUFFICIENT_EQUIPMENT_ESSENCE := "insufficient_equipment_essence"

const ERROR_INVALID_DEPENDENCY := "invalid_dependency"
const ERROR_INVALID_REPOSITORY := "invalid_repository"
const ERROR_INVALID_ENHANCEMENT_CONFIG := "invalid_enhancement_config"
const ERROR_INVALID_FEATURE_RESOLVER := "invalid_feature_unlock_resolver"
const ERROR_INVALID_CHARACTER_STATE := "invalid_character_state"
const ERROR_INVALID_ENHANCEMENT_STATE := "invalid_enhancement_state"
const ERROR_INVALID_WALLET := "invalid_wallet"
const ERROR_PREFLIGHT_STATE_MISMATCH := "preflight_state_mismatch"
const ERROR_WALLET_PREFLIGHT_FAILED := "wallet_preflight_failed"
const ERROR_STATE_PREFLIGHT_FAILED := "enhancement_state_preflight_failed"
const ERROR_WALLET_COMMIT_FAILED := "wallet_commit_failed"
const ERROR_STATE_COMMIT_FAILED := "enhancement_state_commit_failed"
const ERROR_FINAL_STATE_MISMATCH := "final_state_mismatch"
const ERROR_ROLLBACK_FAILED := "rollback_failed"

const SOURCE_REQUEST := "request"
const SOURCE_REPOSITORY := "equipment_repository"
const SOURCE_FEATURE_UNLOCK := "feature_unlock"
const SOURCE_CHARACTER_STATE := "character_state"
const SOURCE_ENHANCEMENT_STATE := "slot_enhancement_state"
const SOURCE_WALLET := "resource_wallet"
const SOURCE_TRANSACTION := "transaction"

var _equipment_repository
var _feature_unlock_resolver
var _character_state
var _enhancement_state
var _wallet
var _enhancement_math


func _init(dependencies: Dictionary = {}) -> void:
	_equipment_repository = dependencies.get("equipment_repository")
	_feature_unlock_resolver = dependencies.get("feature_unlock_resolver")
	_character_state = dependencies.get("character_state")
	_enhancement_state = dependencies.get("slot_enhancement_state")
	_wallet = dependencies.get("wallet")
	var enhancement_config: Dictionary = {}
	if _object_has_methods(_equipment_repository, ["get_enhancement_config"]):
		var config_value: Variant = _equipment_repository.call("get_enhancement_config")
		if typeof(config_value) == TYPE_DICTIONARY:
			enhancement_config = config_value
	_enhancement_math = SlotEnhancementMathScript.new(enhancement_config)


func uses_runtime_dependencies(
	equipment_repository,
	feature_unlock_resolver,
	character_state,
	slot_enhancement_state,
	wallet
) -> bool:
	return (
		_equipment_repository == equipment_repository
		and _feature_unlock_resolver == feature_unlock_resolver
		and _character_state == character_state
		and _enhancement_state == slot_enhancement_state
		and _wallet == wallet
	)


func evaluate(slot: int) -> SlotEnhancementEvaluationScript:
	var data := _empty_evaluation_data(slot)
	var blockers: Array[String] = data["blockers"]
	var dependency_error := _validate_dependencies()
	if not dependency_error.is_empty():
		return _technical_evaluation(data, dependency_error)
	if not EquipmentSlotScript.is_valid(slot):
		blockers.append(BLOCKER_INVALID_SLOT)
		return SlotEnhancementEvaluationScript.new(data)

	var global_layer_value: Variant = _character_state.get("global_layer")
	if typeof(global_layer_value) != TYPE_INT:
		return _technical_evaluation(
			data,
			_dependency_error(
				ERROR_INVALID_CHARACTER_STATE,
				SOURCE_CHARACTER_STATE,
				"CharacterState.global_layer must be an integer",
			),
		)
	var unlock: Dictionary = _feature_unlock_resolver.call(
		"resolve", FEATURE_ID, int(global_layer_value)
	)
	if unlock.is_empty() or String(unlock.get("feature_id", "")) != FEATURE_ID:
		return _technical_evaluation(
			data,
			_dependency_error(
				ERROR_INVALID_CHARACTER_STATE,
				SOURCE_CHARACTER_STATE,
				"CharacterState.global_layer cannot be resolved for slot enhancement",
			),
		)

	var state_snapshot := _snapshot_enhancement_state()
	if not _is_enhancement_snapshot_valid(state_snapshot):
		return _technical_evaluation(
			data,
			_dependency_error(
				ERROR_INVALID_ENHANCEMENT_STATE,
				SOURCE_ENHANCEMENT_STATE,
				"SlotEnhancementState returned an invalid snapshot",
			),
		)
	if not _enhancement_state_matches_expected(state_snapshot):
		return _technical_evaluation(
			data,
			_dependency_error(
				ERROR_INVALID_ENHANCEMENT_STATE,
				SOURCE_ENHANCEMENT_STATE,
				"SlotEnhancementState query and snapshot are inconsistent",
			),
		)

	var wallet_snapshot := _snapshot_wallet()
	if not _is_wallet_snapshot_valid(wallet_snapshot):
		return _technical_evaluation(
			data,
			_dependency_error(
				ERROR_INVALID_WALLET,
				SOURCE_WALLET,
				"ResourceWallet returned an invalid Equipment Essence snapshot",
			),
		)

	var slot_id := EquipmentSlotScript.to_id(slot)
	var current_level := int(state_snapshot[slot_id])
	var current_multiplier := float(
		_enhancement_math.multiplier_for_level(current_level)
	)
	if current_multiplier < 0.0:
		return _technical_evaluation(
			data,
			_dependency_error(
				ERROR_INVALID_ENHANCEMENT_CONFIG,
				SOURCE_REPOSITORY,
				"Enhancement multiplier cannot be calculated for the current level",
			),
		)

	data["slot_id"] = slot_id
	data["current_level"] = current_level
	data["current_multiplier"] = current_multiplier
	data["feature_unlocked"] = bool(unlock.get("is_unlocked", false))
	data["current_gold"] = int(wallet_snapshot["gold"])
	var materials: Dictionary = wallet_snapshot["materials"]
	data["current_equipment_essence"] = int(materials[ESSENCE_RESOURCE_ID])
	data["is_at_cap"] = not _enhancement_math.has_next_level(current_level)

	if bool(data["is_at_cap"]):
		data["has_enough_gold"] = true
		data["has_enough_equipment_essence"] = true
	else:
		var next_level := current_level + 1
		var next_multiplier := float(
			_enhancement_math.multiplier_for_level(next_level)
		)
		var gold_cost := int(
			_enhancement_math.gold_cost_for_next_level(current_level)
		)
		var essence_cost := int(
			_enhancement_math.equipment_essence_cost_for_next_level(current_level)
		)
		if next_multiplier < 0.0 or gold_cost < 0 or essence_cost < 0:
			return _technical_evaluation(
				data,
				_dependency_error(
					ERROR_INVALID_ENHANCEMENT_CONFIG,
					SOURCE_REPOSITORY,
					"Enhancement cost or next multiplier cannot be calculated",
				),
			)
		data["next_level"] = next_level
		data["next_multiplier"] = next_multiplier
		data["gold_cost"] = gold_cost
		data["equipment_essence_cost"] = essence_cost
		data["has_enough_gold"] = int(data["current_gold"]) >= gold_cost
		data["has_enough_equipment_essence"] = (
			int(data["current_equipment_essence"]) >= essence_cost
		)

	if not bool(data["feature_unlocked"]):
		blockers.append(BLOCKER_FEATURE_LOCKED)
	if bool(data["is_at_cap"]):
		blockers.append(BLOCKER_AT_MAXIMUM)
	if not bool(data["has_enough_gold"]):
		blockers.append(BLOCKER_INSUFFICIENT_GOLD)
	if not bool(data["has_enough_equipment_essence"]):
		blockers.append(BLOCKER_INSUFFICIENT_EQUIPMENT_ESSENCE)
	data["is_eligible"] = blockers.is_empty()
	return SlotEnhancementEvaluationScript.new(data)


func enhance(slot: int) -> SlotEnhancementResultScript:
	var state_before := _snapshot_enhancement_state_if_compatible()
	var wallet_before := _snapshot_wallet_if_compatible()
	var evaluation := evaluate(slot)
	var evaluation_data := evaluation.to_dictionary()

	if (
		(not state_before.is_empty() and not _enhancement_state_matches_expected(state_before))
		or (not wallet_before.is_empty() and _snapshot_wallet_if_compatible() != wallet_before)
	):
		return _rollback_failure_result(
			ERROR_PREFLIGHT_STATE_MISMATCH,
			SOURCE_TRANSACTION,
			"Enhancement evaluation mutated long-lived state",
			evaluation_data,
			state_before,
			wallet_before,
		)

	if evaluation.has_technical_failure():
		return _result(
			SlotEnhancementResultScript.STATUS_TECHNICAL_FAILURE,
			evaluation.technical_error,
			evaluation.error_source,
			evaluation.diagnostic,
			evaluation_data,
			state_before,
			state_before,
			wallet_before,
			wallet_before,
		)
	if not evaluation.is_eligible:
		var blockers := evaluation.blockers
		var rejection := BLOCKER_INVALID_SLOT if blockers.is_empty() else blockers[0]
		return _result(
			SlotEnhancementResultScript.STATUS_GAMEPLAY_REJECTION,
			rejection,
			_gameplay_rejection_source(rejection),
			"",
			evaluation_data,
			state_before,
			state_before,
			wallet_before,
			wallet_before,
		)

	if (
		not _evaluation_matches_snapshots(evaluation_data, state_before, wallet_before)
		or not _is_enhancement_snapshot_valid(state_before)
		or not _is_wallet_snapshot_valid(wallet_before)
	):
		return _rollback_failure_result(
			ERROR_PREFLIGHT_STATE_MISMATCH,
			SOURCE_TRANSACTION,
			"Eligible enhancement evaluation does not match transaction snapshots",
			evaluation_data,
			state_before,
			wallet_before,
		)

	var wallet_delta := {
		"gold": -evaluation.gold_cost,
		"materials": {
			ESSENCE_RESOURCE_ID: -evaluation.equipment_essence_cost,
		},
	}
	var wallet_preflight_accepted := bool(_wallet.call("can_apply_delta", wallet_delta))
	var state_preflight_accepted := bool(
		_enhancement_state.call("can_advance_level", slot)
	)
	if (
		not _enhancement_state_matches_expected(state_before)
		or _snapshot_wallet() != wallet_before
	):
		return _rollback_failure_result(
			ERROR_PREFLIGHT_STATE_MISMATCH,
			SOURCE_TRANSACTION,
			"Enhancement transaction preflight mutated long-lived state",
			evaluation_data,
			state_before,
			wallet_before,
		)
	if not wallet_preflight_accepted:
		return _result(
			SlotEnhancementResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_WALLET_PREFLIGHT_FAILED,
			SOURCE_WALLET,
			_error_or_default(_wallet, "Wallet rejected an eligible enhancement preflight"),
			evaluation_data,
			state_before,
			state_before,
			wallet_before,
			wallet_before,
		)
	if not state_preflight_accepted:
		return _result(
			SlotEnhancementResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_STATE_PREFLIGHT_FAILED,
			SOURCE_ENHANCEMENT_STATE,
			_error_or_default(
				_enhancement_state,
				"SlotEnhancementState rejected an eligible enhancement preflight",
			),
			evaluation_data,
			state_before,
			state_before,
			wallet_before,
			wallet_before,
		)

	var expected_state_after := state_before.duplicate(true)
	expected_state_after[evaluation.slot_id] = evaluation.next_level
	var expected_wallet_after := _wallet_snapshot_after_delta(wallet_before, wallet_delta)
	if expected_wallet_after.is_empty():
		return _rollback_failure_result(
			ERROR_PREFLIGHT_STATE_MISMATCH,
			SOURCE_TRANSACTION,
			"Enhancement transaction cannot build its expected Wallet state",
			evaluation_data,
			state_before,
			wallet_before,
		)

	if not bool(_wallet.call("apply_delta", wallet_delta)):
		return _rollback_failure_result(
			ERROR_WALLET_COMMIT_FAILED,
			SOURCE_WALLET,
			_error_or_default(_wallet, "Wallet rejected the enhancement commit"),
			evaluation_data,
			state_before,
			wallet_before,
		)
	if not bool(_enhancement_state.call("advance_level", slot)):
		return _rollback_failure_result(
			ERROR_STATE_COMMIT_FAILED,
			SOURCE_ENHANCEMENT_STATE,
			_error_or_default(
				_enhancement_state,
				"SlotEnhancementState rejected the enhancement commit",
			),
			evaluation_data,
			state_before,
			wallet_before,
		)

	if (
		not _enhancement_state_matches_expected(expected_state_after)
		or _snapshot_wallet() != expected_wallet_after
	):
		return _rollback_failure_result(
			ERROR_FINAL_STATE_MISMATCH,
			SOURCE_TRANSACTION,
			"Enhancement commit did not produce the exact planned state",
			evaluation_data,
			state_before,
			wallet_before,
		)

	return _result(
		SlotEnhancementResultScript.STATUS_SUCCESS,
		"",
		"",
		"",
		evaluation_data,
		state_before,
		expected_state_after,
		wallet_before,
		expected_wallet_after,
		evaluation.gold_cost,
		evaluation.equipment_essence_cost,
	)


func _validate_dependencies() -> Dictionary:
	if not _object_has_methods(
		_equipment_repository,
		["is_valid", "get_error_report", "get_enhancement_config"],
	):
		return _dependency_error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_REPOSITORY,
			"EquipmentRepository is unavailable",
		)
	if not bool(_equipment_repository.call("is_valid")):
		return _dependency_error(
			ERROR_INVALID_REPOSITORY,
			SOURCE_REPOSITORY,
			String(_equipment_repository.call("get_error_report")),
		)
	if _enhancement_math == null or not _enhancement_math.is_valid():
		return _dependency_error(
			ERROR_INVALID_ENHANCEMENT_CONFIG,
			SOURCE_REPOSITORY,
			"Enhancement config is invalid: %s" % _enhancement_math.get_error_report(),
		)
	if not _object_has_methods(
		_feature_unlock_resolver,
		["is_valid", "resolve", "is_unlocked"],
	) or not bool(_feature_unlock_resolver.call("is_valid")):
		return _dependency_error(
			ERROR_INVALID_FEATURE_RESOLVER,
			SOURCE_FEATURE_UNLOCK,
			"FeatureUnlockResolver is unavailable or invalid",
		)
	if not _object_has_property(_character_state, "global_layer"):
		return _dependency_error(
			ERROR_INVALID_CHARACTER_STATE,
			SOURCE_CHARACTER_STATE,
			"CharacterState.global_layer is unavailable",
		)
	if not _object_has_methods(
		_enhancement_state,
		[
			"is_valid",
			"get_level",
			"get_level_bounds",
			"levels_snapshot",
			"can_advance_level",
			"advance_level",
			"_restore_levels",
			"get_last_error",
		],
	) or not bool(_enhancement_state.call("is_valid")):
		return _dependency_error(
			ERROR_INVALID_ENHANCEMENT_STATE,
			SOURCE_ENHANCEMENT_STATE,
			"SlotEnhancementState is unavailable or invalid",
		)
	if _enhancement_state.call("get_level_bounds") != _enhancement_math.get_level_bounds():
		return _dependency_error(
			ERROR_INVALID_ENHANCEMENT_STATE,
			SOURCE_ENHANCEMENT_STATE,
			"SlotEnhancementState level bounds differ from EquipmentRepository",
		)
	if not _object_has_methods(
		_wallet,
		[
			"is_valid",
			"can_apply_delta",
			"apply_delta",
			"to_dictionary",
			"get_last_error",
		],
	) or not bool(_wallet.call("is_valid")):
		return _dependency_error(
			ERROR_INVALID_WALLET,
			SOURCE_WALLET,
			"ResourceWallet is unavailable or invalid",
		)
	return {}


func _rollback_failure_result(
	commit_error: String,
	error_source: String,
	diagnostic: String,
	evaluation: Dictionary,
	state_before: Dictionary,
	wallet_before: Dictionary
) -> SlotEnhancementResultScript:
	var state_restored := _restore_enhancement_state(state_before)
	var wallet_restored := _restore_wallet(wallet_before)
	var state_matches := _enhancement_state_matches_expected(state_before)
	var wallet_after := _snapshot_wallet_if_compatible()
	var wallet_matches := wallet_after == wallet_before
	var rollback_matches := (
		state_restored and wallet_restored and state_matches and wallet_matches
	)
	var result_error := commit_error if rollback_matches else ERROR_ROLLBACK_FAILED
	var result_source := error_source if rollback_matches else SOURCE_TRANSACTION
	var result_diagnostic := diagnostic
	if not rollback_matches:
		result_diagnostic = (
			"Rollback failed after '%s': SlotEnhancementState and ResourceWallet "
			+ "did not restore their exact pre-transaction snapshots"
		) % commit_error
	return _result(
		SlotEnhancementResultScript.STATUS_TECHNICAL_FAILURE,
		result_error,
		result_source,
		result_diagnostic,
		evaluation,
		state_before,
		_snapshot_enhancement_state_if_compatible(),
		wallet_before,
		wallet_after,
	)


func _restore_enhancement_state(target_snapshot: Dictionary) -> bool:
	if target_snapshot.is_empty():
		return false
	if _enhancement_state_matches_expected(target_snapshot):
		return true
	if not bool(_enhancement_state.call("_restore_levels", target_snapshot)):
		return false
	return _enhancement_state_matches_expected(target_snapshot)


func _restore_wallet(target_snapshot: Dictionary) -> bool:
	var current_snapshot := _snapshot_wallet_if_compatible()
	if current_snapshot == target_snapshot:
		return true
	if (
		not _is_wallet_snapshot_valid(current_snapshot)
		or not _is_wallet_snapshot_valid(target_snapshot)
	):
		return false
	var current_materials: Dictionary = current_snapshot["materials"]
	var target_materials: Dictionary = target_snapshot["materials"]
	if current_materials.size() != target_materials.size():
		return false
	var material_delta: Dictionary = {}
	for resource_key in target_materials:
		if not current_materials.has(resource_key):
			return false
		var amount_delta := int(target_materials[resource_key]) - int(current_materials[resource_key])
		if amount_delta != 0:
			material_delta[String(resource_key)] = amount_delta
	var rollback_delta := {
		"gold": int(target_snapshot["gold"]) - int(current_snapshot["gold"]),
		"materials": material_delta,
	}
	if not bool(_wallet.call("can_apply_delta", rollback_delta)):
		return false
	if not bool(_wallet.call("apply_delta", rollback_delta)):
		return false
	return _snapshot_wallet_if_compatible() == target_snapshot


func _result(
	status: String,
	error: String,
	error_source: String,
	diagnostic: String,
	evaluation: Dictionary,
	state_before: Dictionary,
	state_after: Dictionary,
	wallet_before: Dictionary,
	wallet_after: Dictionary,
	gold_spent: int = 0,
	essence_spent: int = 0
) -> SlotEnhancementResultScript:
	var slot_id := String(evaluation.get("slot_id", ""))
	var level_before := -1
	var level_after := -1
	if not slot_id.is_empty():
		if state_before.has(slot_id):
			level_before = int(state_before[slot_id])
		if state_after.has(slot_id):
			level_after = int(state_after[slot_id])
	return SlotEnhancementResultScript.new(
		status,
		error,
		error_source,
		diagnostic,
		int(evaluation.get("slot", EquipmentSlotScript.INVALID)),
		slot_id,
		level_before,
		level_after,
		gold_spent,
		essence_spent,
		evaluation,
		state_before,
		state_after,
		wallet_before,
		wallet_after,
	)


static func _gameplay_rejection_source(error: String) -> String:
	match error:
		BLOCKER_INVALID_SLOT:
			return SOURCE_REQUEST
		BLOCKER_FEATURE_LOCKED:
			return SOURCE_FEATURE_UNLOCK
		BLOCKER_AT_MAXIMUM:
			return SOURCE_ENHANCEMENT_STATE
		BLOCKER_INSUFFICIENT_GOLD, BLOCKER_INSUFFICIENT_EQUIPMENT_ESSENCE:
			return SOURCE_WALLET
	return SOURCE_TRANSACTION


func _technical_evaluation(
	data: Dictionary, dependency_error: Dictionary
) -> SlotEnhancementEvaluationScript:
	data["technical_error"] = String(dependency_error.get("error", ERROR_INVALID_DEPENDENCY))
	data["error_source"] = String(dependency_error.get("source", SOURCE_TRANSACTION))
	data["diagnostic"] = String(dependency_error.get("diagnostic", ""))
	var blockers: Array[String] = data["blockers"]
	blockers.append(String(data["technical_error"]))
	return SlotEnhancementEvaluationScript.new(data)


func _snapshot_enhancement_state() -> Dictionary:
	var snapshot_value: Variant = _enhancement_state.call("levels_snapshot")
	if typeof(snapshot_value) != TYPE_DICTIONARY:
		return {}
	return (snapshot_value as Dictionary).duplicate(true)


func _snapshot_enhancement_state_if_compatible() -> Dictionary:
	if not _object_has_methods(_enhancement_state, ["levels_snapshot"]):
		return {}
	return _snapshot_enhancement_state()


func _enhancement_state_matches_expected(expected_snapshot: Dictionary) -> bool:
	if not _is_enhancement_snapshot_valid(expected_snapshot):
		return false
	var actual_snapshot := _snapshot_enhancement_state_if_compatible()
	if actual_snapshot != expected_snapshot:
		return false
	for slot in EquipmentSlotScript.all_values():
		var slot_id := EquipmentSlotScript.to_id(slot)
		if int(_enhancement_state.call("get_level", slot)) != int(expected_snapshot[slot_id]):
			return false
	return true


func _is_enhancement_snapshot_valid(snapshot: Dictionary) -> bool:
	if _enhancement_math == null or not _enhancement_math.is_valid():
		return false
	if snapshot.size() != EquipmentSlotScript.all_values().size():
		return false
	for slot_id_value in snapshot:
		if typeof(slot_id_value) != TYPE_STRING and typeof(slot_id_value) != TYPE_STRING_NAME:
			return false
		var slot := EquipmentSlotScript.from_id(String(slot_id_value))
		var level_value: Variant = snapshot[slot_id_value]
		if (
			not EquipmentSlotScript.is_valid(slot)
			or typeof(level_value) != TYPE_INT
			or not _enhancement_math.is_level_valid(int(level_value))
		):
			return false
	for slot in EquipmentSlotScript.all_values():
		if not snapshot.has(EquipmentSlotScript.to_id(slot)):
			return false
	return true


func _snapshot_wallet() -> Dictionary:
	var snapshot_value: Variant = _wallet.call("to_dictionary")
	if typeof(snapshot_value) != TYPE_DICTIONARY:
		return {}
	return (snapshot_value as Dictionary).duplicate(true)


func _snapshot_wallet_if_compatible() -> Dictionary:
	if not _object_has_methods(_wallet, ["to_dictionary"]):
		return {}
	return _snapshot_wallet()


static func _is_wallet_snapshot_valid(snapshot: Dictionary) -> bool:
	if (
		typeof(snapshot.get("gold")) != TYPE_INT
		or int(snapshot.get("gold", -1)) < 0
		or typeof(snapshot.get("materials")) != TYPE_DICTIONARY
	):
		return false
	var materials: Dictionary = snapshot["materials"]
	if not materials.has(ESSENCE_RESOURCE_ID):
		return false
	for resource_key in materials:
		if (
			(typeof(resource_key) != TYPE_STRING and typeof(resource_key) != TYPE_STRING_NAME)
			or typeof(materials[resource_key]) != TYPE_INT
			or int(materials[resource_key]) < 0
		):
			return false
	return true


static func _wallet_snapshot_after_delta(
	wallet_before: Dictionary, delta: Dictionary
) -> Dictionary:
	if not _is_wallet_snapshot_valid(wallet_before):
		return {}
	var gold_delta_value: Variant = delta.get("gold", 0)
	var material_delta_value: Variant = delta.get("materials", {})
	if typeof(gold_delta_value) != TYPE_INT or typeof(material_delta_value) != TYPE_DICTIONARY:
		return {}
	var wallet_after := wallet_before.duplicate(true)
	var next_gold := int(wallet_before["gold"]) + int(gold_delta_value)
	if next_gold < 0 or next_gold > ResourceWalletScript.MAX_BALANCE:
		return {}
	wallet_after["gold"] = next_gold
	var materials_after: Dictionary = wallet_after["materials"]
	for resource_key in material_delta_value as Dictionary:
		if (
			not materials_after.has(resource_key)
			or typeof((material_delta_value as Dictionary)[resource_key]) != TYPE_INT
		):
			return {}
		var next_amount := int(materials_after[resource_key]) + int((material_delta_value as Dictionary)[resource_key])
		if next_amount < 0 or next_amount > ResourceWalletScript.MAX_BALANCE:
			return {}
		materials_after[resource_key] = next_amount
	return wallet_after


static func _evaluation_matches_snapshots(
	evaluation: Dictionary,
	state_snapshot: Dictionary,
	wallet_snapshot: Dictionary
) -> bool:
	if not _is_wallet_snapshot_valid(wallet_snapshot):
		return false
	var slot_id := String(evaluation.get("slot_id", ""))
	var materials: Dictionary = wallet_snapshot["materials"]
	return (
		state_snapshot.has(slot_id)
		and int(state_snapshot[slot_id]) == int(evaluation.get("current_level", -1))
		and int(wallet_snapshot["gold"]) == int(evaluation.get("current_gold", -1))
		and int(materials[ESSENCE_RESOURCE_ID])
		== int(evaluation.get("current_equipment_essence", -1))
	)


static func _empty_evaluation_data(slot: int) -> Dictionary:
	return {
		"slot": slot,
		"slot_id": EquipmentSlotScript.to_id(slot),
		"current_level": -1,
		"next_level": -1,
		"current_multiplier": -1.0,
		"next_multiplier": -1.0,
		"gold_cost": 0,
		"equipment_essence_cost": 0,
		"current_gold": 0,
		"current_equipment_essence": 0,
		"feature_unlocked": false,
		"has_enough_gold": false,
		"has_enough_equipment_essence": false,
		"is_at_cap": false,
		"is_eligible": false,
		"blockers": [] as Array[String],
		"technical_error": "",
		"error_source": "",
		"diagnostic": "",
	}


static func _dependency_error(
	error: String, source: String, diagnostic: String
) -> Dictionary:
	return {
		"error": error,
		"source": source,
		"diagnostic": diagnostic,
	}


static func _error_or_default(dependency, fallback: String) -> String:
	if _object_has_methods(dependency, ["get_last_error"]):
		var error := String(dependency.call("get_last_error"))
		if not error.is_empty():
			return error
	return fallback


static func _object_has_methods(value, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(StringName(method_name)):
			return false
	return true


static func _object_has_property(value, property_name: String) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for property in value.get_property_list():
		if String(property.get("name", "")) == property_name:
			return true
	return false
