class_name AutoSalvageService
extends RefCounted

const AutoSalvageResultScript = preload(
	"res://scripts/equipment/auto_salvage_result.gd"
)
const AutoSalvageSettingsResultScript = preload(
	"res://scripts/equipment/auto_salvage_settings_result.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

const FEATURE_ID := "auto_salvage"

const SKIP_FEATURE_LOCKED := "feature_locked"
const SKIP_SETTINGS_DISABLED := "safe_common_disabled"

const REASON_ITEM_LOCKED := "item_locked"
const REASON_SAFE_COMMON_DISABLED := "safe_common_disabled"
const REASON_RARE_DISABLED := "rare_clear_downgrade_disabled"
const REASON_PROTECTED_RARITY := "protected_rarity"
const REASON_EVALUATION_UNAVAILABLE := "evaluation_unavailable"
const REASON_NOT_CLEAR_DOWNGRADE := "not_clear_downgrade"
const REASON_CLEAR_DOWNGRADE := "clear_downgrade"

const ERROR_INVALID_REQUEST := "invalid_request"
const ERROR_FEATURE_LOCKED := "feature_locked"
const ERROR_INVALID_DEPENDENCY := "invalid_dependency"
const ERROR_INVALID_FEATURE_STATE := "invalid_feature_state"
const ERROR_INVALID_SETTINGS_STATE := "invalid_settings_state"
const ERROR_SETTINGS_COMMIT_FAILED := "settings_commit_failed"
const ERROR_SETTINGS_ROLLBACK_FAILED := "settings_rollback_failed"
const ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID := "newly_collected_ownership_invalid"
const ERROR_POLICY_FAILURE := "policy_failure"
const ERROR_SALVAGE_FAILED := "auto_salvage_item_failed"

const SOURCE_REQUEST := "request"
const SOURCE_SETTINGS := "auto_salvage_settings"
const SOURCE_FEATURE_UNLOCK := "feature_unlock"
const SOURCE_CHARACTER_STATE := "character_state"
const SOURCE_INVENTORY := "inventory"
const SOURCE_LOADOUT := "loadout"
const SOURCE_POLICY := "safe_common_policy"
const SOURCE_EVALUATION := "equipment_evaluation"
const SOURCE_CLASSIFIER := "equipment_recommendation_classifier"
const SOURCE_SALVAGE := "equipment_salvage_service"

const DECISION_KEPT := "kept"
const DECISION_SALVAGED := "salvaged"
const DECISION_SALVAGE_FAILED := "salvage_failed"

var _settings
var _feature_unlock_resolver
var _character_state
var _inventory
var _loadout
var _equipment_repository
var _policy
var _salvage_service
var _evaluation_service
var _recommendation_classifier


func _init(dependencies: Dictionary = {}) -> void:
	_settings = dependencies.get("settings")
	_feature_unlock_resolver = dependencies.get("feature_unlock_resolver")
	_character_state = dependencies.get("character_state")
	_inventory = dependencies.get("inventory")
	_loadout = dependencies.get("loadout")
	_equipment_repository = dependencies.get("equipment_repository")
	_policy = dependencies.get("policy")
	_salvage_service = dependencies.get("salvage_service")
	_evaluation_service = dependencies.get("evaluation_service")
	_recommendation_classifier = dependencies.get("recommendation_classifier")


func uses_runtime_dependencies(
	settings,
	feature_unlock_resolver,
	character_state,
	inventory,
	loadout,
	equipment_repository,
	policy,
	salvage_service,
	evaluation_service = null,
	recommendation_classifier = null
) -> bool:
	return (
		_settings == settings
		and _feature_unlock_resolver == feature_unlock_resolver
		and _character_state == character_state
		and _inventory == inventory
		and _loadout == loadout
		and _equipment_repository == equipment_repository
		and _policy == policy
		and _salvage_service == salvage_service
		and _evaluation_service == evaluation_service
		and _recommendation_classifier == recommendation_classifier
	)


func request_safe_common_enabled(enabled_value: Variant) -> AutoSalvageSettingsResultScript:
	var settings_before := _settings_snapshot()
	var enabled_before := bool(settings_before.get("safe_common_enabled", false))
	if typeof(enabled_value) != TYPE_BOOL:
		return _settings_result(
			AutoSalvageSettingsResultScript.STATUS_GAMEPLAY_REJECTION,
			ERROR_INVALID_REQUEST,
			SOURCE_REQUEST,
			"safe_common_enabled must be a boolean",
			false,
			enabled_before,
			enabled_before,
			false,
		)
	var requested_enabled := bool(enabled_value)
	var dependency_error := _validate_settings_dependencies()
	if not dependency_error.is_empty():
		return _settings_error_result(
			dependency_error,
			requested_enabled,
			enabled_before,
		)
	if not _is_settings_snapshot_valid(settings_before):
		return _settings_result(
			AutoSalvageSettingsResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_INVALID_SETTINGS_STATE,
			SOURCE_SETTINGS,
			"AutoSalvageSettings returned an invalid snapshot",
			requested_enabled,
			enabled_before,
			enabled_before,
			false,
		)

	var unlock := _resolve_unlock()
	if not String(unlock.get("error", "")).is_empty():
		return _settings_error_result(unlock, requested_enabled, enabled_before)
	var feature_unlocked := bool(unlock["is_unlocked"])
	if requested_enabled and not feature_unlocked:
		return _settings_result(
			AutoSalvageSettingsResultScript.STATUS_GAMEPLAY_REJECTION,
			ERROR_FEATURE_LOCKED,
			SOURCE_FEATURE_UNLOCK,
			"Safe Auto Salvage is not unlocked at the current global_layer",
			requested_enabled,
			enabled_before,
			enabled_before,
			false,
		)

	var commit_accepted := bool(
		_settings.call("_set_safe_common_enabled", requested_enabled)
	)
	var settings_after := _settings_snapshot()
	if (
		commit_accepted
		and _is_settings_snapshot_valid(settings_after)
		and bool(settings_after["safe_common_enabled"]) == requested_enabled
	):
		return _settings_result(
			AutoSalvageSettingsResultScript.STATUS_SUCCESS,
			"",
			"",
			"",
			requested_enabled,
			enabled_before,
			requested_enabled,
			feature_unlocked,
		)

	var rollback_accepted := bool(
		_settings.call("_set_safe_common_enabled", enabled_before)
	)
	var rollback_matches := (
		rollback_accepted and _settings_snapshot() == settings_before
	)
	return _settings_result(
		AutoSalvageSettingsResultScript.STATUS_TECHNICAL_FAILURE,
		ERROR_SETTINGS_COMMIT_FAILED if rollback_matches else ERROR_SETTINGS_ROLLBACK_FAILED,
		SOURCE_SETTINGS,
		(
			"Settings mutation failed and the original state was restored"
			if rollback_matches
			else "Settings mutation failed and rollback did not restore the original state"
		),
		requested_enabled,
		enabled_before,
		bool(_settings_snapshot().get("safe_common_enabled", enabled_before)),
		feature_unlocked,
	)


func request_rare_clear_downgrade_enabled(
	enabled_value: Variant
) -> AutoSalvageSettingsResultScript:
	var settings_before := _settings_snapshot()
	var enabled_before := bool(
		settings_before.get("rare_clear_downgrade_enabled", false)
	)
	if typeof(enabled_value) != TYPE_BOOL:
		return _settings_result(
			AutoSalvageSettingsResultScript.STATUS_GAMEPLAY_REJECTION,
			ERROR_INVALID_REQUEST,
			SOURCE_REQUEST,
			"rare_clear_downgrade_enabled must be a boolean",
			false,
			enabled_before,
			enabled_before,
			false,
		)
	var requested_enabled := bool(enabled_value)
	var dependency_error := _validate_settings_dependencies()
	if not dependency_error.is_empty():
		return _settings_error_result(
			dependency_error, requested_enabled, enabled_before
		)
	if not _is_settings_snapshot_valid(settings_before):
		return _settings_result(
			AutoSalvageSettingsResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_INVALID_SETTINGS_STATE,
			SOURCE_SETTINGS,
			"AutoSalvageSettings returned an invalid snapshot",
			requested_enabled,
			enabled_before,
			enabled_before,
			false,
		)
	var unlock := _resolve_unlock()
	if not String(unlock.get("error", "")).is_empty():
		return _settings_error_result(unlock, requested_enabled, enabled_before)
	var feature_unlocked := bool(unlock["is_unlocked"])
	if requested_enabled and not feature_unlocked:
		return _settings_result(
			AutoSalvageSettingsResultScript.STATUS_GAMEPLAY_REJECTION,
			ERROR_FEATURE_LOCKED,
			SOURCE_FEATURE_UNLOCK,
			"Rare clear-downgrade Auto Salvage is not unlocked",
			requested_enabled,
			enabled_before,
			enabled_before,
			false,
		)
	var commit_accepted := bool(
		_settings.call("_set_rare_clear_downgrade_enabled", requested_enabled)
	)
	var settings_after := _settings_snapshot()
	if (
		commit_accepted
		and _is_settings_snapshot_valid(settings_after)
		and bool(settings_after["rare_clear_downgrade_enabled"])
		== requested_enabled
	):
		return _settings_result(
			AutoSalvageSettingsResultScript.STATUS_SUCCESS,
			"",
			"",
			"",
			requested_enabled,
			enabled_before,
			requested_enabled,
			feature_unlocked,
		)
	var rollback_accepted := bool(
		_settings.call("_set_rare_clear_downgrade_enabled", enabled_before)
	)
	var rollback_matches := rollback_accepted and _settings_snapshot() == settings_before
	return _settings_result(
		AutoSalvageSettingsResultScript.STATUS_TECHNICAL_FAILURE,
		ERROR_SETTINGS_COMMIT_FAILED if rollback_matches else ERROR_SETTINGS_ROLLBACK_FAILED,
		SOURCE_SETTINGS,
		"Settings mutation failed and rollback was checked",
		requested_enabled,
		enabled_before,
		bool(
			_settings_snapshot().get(
				"rare_clear_downgrade_enabled", enabled_before
			)
		),
		feature_unlocked,
	)


func process_newly_collected(instance_ids_value: Variant) -> AutoSalvageResultScript:
	var request := _parse_instance_ids(instance_ids_value)
	if not String(request.get("error", "")).is_empty():
		return _process_result(
			AutoSalvageResultScript.STATUS_GAMEPLAY_REJECTION,
			String(request["error"]),
			SOURCE_REQUEST,
			String(request.get("diagnostic", "")),
			false,
			"",
			(request.get("instance_ids", []) as Array[String]),
			[],
			0,
		)
	var requested_ids: Array[String] = request["instance_ids"]
	var dependency_error := _validate_dependencies()
	if not dependency_error.is_empty():
		return _process_error_result(dependency_error, requested_ids)
	var unlock := _resolve_unlock()
	if not String(unlock.get("error", "")).is_empty():
		return _process_error_result(unlock, requested_ids)
	var settings_snapshot := _settings_snapshot()
	if not _is_settings_snapshot_valid(settings_snapshot):
		return _process_result(
			AutoSalvageResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_INVALID_SETTINGS_STATE,
			SOURCE_SETTINGS,
			"AutoSalvageSettings returned an invalid snapshot",
			false,
			"",
			requested_ids,
			[],
			0,
		)
	if not bool(unlock["is_unlocked"]):
		return _process_result(
			AutoSalvageResultScript.STATUS_SUCCESS,
			"",
			"",
			"",
			false,
			SKIP_FEATURE_LOCKED,
			requested_ids,
			[],
			0,
		)
	if (
		not bool(settings_snapshot["safe_common_enabled"])
		and not bool(settings_snapshot["rare_clear_downgrade_enabled"])
	):
		return _process_result(
			AutoSalvageResultScript.STATUS_SUCCESS,
			"",
			"",
			"",
			false,
			SKIP_SETTINGS_DISABLED,
			requested_ids,
			[],
			0,
		)
	if bool(settings_snapshot["rare_clear_downgrade_enabled"]):
		var rare_dependency_error := _validate_rare_dependencies()
		if not rare_dependency_error.is_empty():
			return _process_error_result(rare_dependency_error, requested_ids)

	var entries: Array[Dictionary] = []
	var total_essence := 0
	var result_status := AutoSalvageResultScript.STATUS_SUCCESS
	var first_error := ""
	var first_error_source := ""
	var first_diagnostic := ""
	for instance_id in requested_ids:
		var ownership := _build_ownership()
		if not String(ownership.get("error", "")).is_empty():
			entries.append(
				_failure_entry(
					instance_id,
					ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
					String(ownership.get("source", SOURCE_INVENTORY)),
					String(ownership.get("diagnostic", "Equipment ownership is inconsistent")),
				)
			)
			if first_error.is_empty():
				first_error = ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID
				first_error_source = String(ownership.get("source", SOURCE_INVENTORY))
				first_diagnostic = String(ownership.get("diagnostic", ""))
			result_status = AutoSalvageResultScript.STATUS_TECHNICAL_FAILURE
			continue

		var inventory_by_id: Dictionary = ownership["inventory_by_id"]
		if not inventory_by_id.has(instance_id):
			var missing_diagnostic := (
				"Newly-collected instance_id is no longer owned by Inventory"
			)
			entries.append(
				_failure_entry(
					instance_id,
					ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
					SOURCE_INVENTORY,
					missing_diagnostic,
				)
			)
			if first_error.is_empty():
				first_error = ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID
				first_error_source = SOURCE_INVENTORY
				first_diagnostic = missing_diagnostic
			result_status = AutoSalvageResultScript.STATUS_TECHNICAL_FAILURE
			continue

		var candidate = inventory_by_id[instance_id]
		var candidate_slot := _resolve_candidate_slot(candidate)
		var equipped_item = null
		if EquipmentSlotScript.is_valid(candidate_slot):
			equipped_item = _loadout.call("get_item", candidate_slot)
		var decision := _evaluate_candidate(
			candidate, equipped_item, settings_snapshot
		)
		if not String(decision.get("error", "")).is_empty():
			var policy_diagnostic := String(decision.get("diagnostic", ""))
			entries.append(
				_failure_entry(
					instance_id,
					ERROR_POLICY_FAILURE,
					String(decision.get("source", SOURCE_POLICY)),
					policy_diagnostic,
				)
			)
			if first_error.is_empty():
				first_error = ERROR_POLICY_FAILURE
				first_error_source = String(
					decision.get("source", SOURCE_POLICY)
				)
				first_diagnostic = policy_diagnostic
			result_status = AutoSalvageResultScript.STATUS_TECHNICAL_FAILURE
			continue

		var evaluation: Dictionary = decision["evaluation"]
		if not bool(evaluation.get("should_salvage", false)):
			entries.append(
				{
					"instance_id": instance_id,
					"decision": DECISION_KEPT,
					"reason": String(evaluation.get("reason", "")),
					"diagnostic": String(evaluation.get("diagnostic", "")),
					"policy_evaluation": evaluation.duplicate(true),
					"salvage_result": {},
					"essence_gained": 0,
					"item_retained": true,
				}
			)
			continue

		var salvage_result = _salvage_service.call("salvage_one", instance_id)
		if not _object_has_methods(
			salvage_result,
			["is_success", "is_gameplay_rejection", "is_technical_failure", "to_dictionary"],
		):
			var invalid_result_diagnostic := "EquipmentSalvageService returned an invalid result"
			entries.append(
				_failure_entry(
					instance_id,
					ERROR_SALVAGE_FAILED,
					SOURCE_SALVAGE,
					invalid_result_diagnostic,
					evaluation,
				)
			)
			if first_error.is_empty():
				first_error = ERROR_SALVAGE_FAILED
				first_error_source = SOURCE_SALVAGE
				first_diagnostic = invalid_result_diagnostic
			result_status = AutoSalvageResultScript.STATUS_TECHNICAL_FAILURE
			continue

		var salvage_data: Dictionary = salvage_result.call("to_dictionary")
		if bool(salvage_result.call("is_success")):
			var essence_gained := int(salvage_data.get("total_essence", 0))
			total_essence += essence_gained
			entries.append(
				{
					"instance_id": instance_id,
					"decision": DECISION_SALVAGED,
					"reason": String(evaluation.get("reason", "")),
					"diagnostic": "",
					"policy_evaluation": evaluation.duplicate(true),
					"salvage_result": salvage_data.duplicate(true),
					"essence_gained": essence_gained,
					"item_retained": false,
				}
			)
			continue

		var item_retained: bool = (
			bool(_inventory.call("has_item", instance_id))
			and _inventory.call("get_item", instance_id) == candidate
		)
		var salvage_error := String(salvage_data.get("error", ERROR_SALVAGE_FAILED))
		var salvage_diagnostic := String(salvage_data.get("diagnostic", ""))
		entries.append(
			{
				"instance_id": instance_id,
				"decision": DECISION_SALVAGE_FAILED,
				"reason": ERROR_SALVAGE_FAILED,
				"diagnostic": salvage_diagnostic,
				"policy_evaluation": evaluation.duplicate(true),
				"salvage_result": salvage_data.duplicate(true),
				"essence_gained": 0,
				"item_retained": item_retained,
				"rollback_failed": salvage_error == "rollback_failed",
			}
		)
		if first_error.is_empty():
			first_error = ERROR_SALVAGE_FAILED
			first_error_source = SOURCE_SALVAGE
			first_diagnostic = (
				salvage_diagnostic
				if not salvage_diagnostic.is_empty()
				else "EquipmentSalvageService rejected an eligible auto-salvage target"
			)
		if bool(salvage_result.call("is_technical_failure")) or not item_retained:
			result_status = AutoSalvageResultScript.STATUS_TECHNICAL_FAILURE
		elif result_status == AutoSalvageResultScript.STATUS_SUCCESS:
			result_status = AutoSalvageResultScript.STATUS_GAMEPLAY_REJECTION

	return _process_result(
		result_status,
		first_error,
		first_error_source,
		first_diagnostic,
		true,
		"",
		requested_ids,
		entries,
		total_essence,
	)


func _evaluate_candidate(
	candidate, equipped_item, settings_snapshot: Dictionary
) -> Dictionary:
	var candidate_before := _item_snapshot(candidate)
	var equipped_before := _item_snapshot(equipped_item)
	if bool(candidate.locked):
		return _decision(false, REASON_ITEM_LOCKED)

	match int(candidate.rarity):
		EquipmentRarityScript.COMMON:
			if not bool(settings_snapshot["safe_common_enabled"]):
				return _decision(false, REASON_SAFE_COMMON_DISABLED)
			var policy_evaluation = _policy.call(
				"evaluate", candidate, equipped_item, true, true
			)
			var policy_data := _result_dictionary(policy_evaluation)
			if (
				policy_data.is_empty()
				or not _evaluation_is_read_only(
					candidate,
					equipped_item,
					candidate_before,
					equipped_before,
					settings_snapshot,
				)
			):
				return _decision_failure(
					SOURCE_POLICY,
					"Safe Common policy returned an invalid or mutating evaluation",
				)
			return {"error": "", "evaluation": policy_data}
		EquipmentRarityScript.RARE:
			if not bool(settings_snapshot["rare_clear_downgrade_enabled"]):
				return _decision(false, REASON_RARE_DISABLED)
			var equipment_evaluation = _evaluation_service.call(
				"evaluate", candidate
			)
			var equipment_data := _result_dictionary(equipment_evaluation)
			if (
				equipment_data.is_empty()
				or not _evaluation_is_read_only(
					candidate,
					equipped_item,
					candidate_before,
					equipped_before,
					settings_snapshot,
				)
			):
				return _decision_failure(
					SOURCE_EVALUATION,
					"Equipment evaluation returned an invalid or mutating result",
				)
			if not bool(equipment_data.get("evaluation_valid", false)):
				return _rare_decision(
					false,
					REASON_EVALUATION_UNAVAILABLE,
					equipment_data,
					{},
				)
			var recommendation = _recommendation_classifier.call(
				"classify", equipment_evaluation
			)
			var recommendation_data := _result_dictionary(recommendation)
			if (
				recommendation_data.is_empty()
				or not _evaluation_is_read_only(
					candidate,
					equipped_item,
					candidate_before,
					equipped_before,
					settings_snapshot,
				)
			):
				return _decision_failure(
					SOURCE_CLASSIFIER,
					"Recommendation classifier returned an invalid or mutating result",
				)
			if not bool(recommendation_data.get("recommendation_valid", false)):
				return _rare_decision(
					false,
					REASON_EVALUATION_UNAVAILABLE,
					equipment_data,
					recommendation_data,
				)
			var clear_downgrade := (
				String(recommendation_data.get("classification", ""))
				== "clear_downgrade"
			)
			return _rare_decision(
				clear_downgrade,
				REASON_CLEAR_DOWNGRADE if clear_downgrade else REASON_NOT_CLEAR_DOWNGRADE,
				equipment_data,
				recommendation_data,
			)
		EquipmentRarityScript.EPIC, EquipmentRarityScript.LEGENDARY:
			return _decision(false, REASON_PROTECTED_RARITY)
	return _decision(false, REASON_EVALUATION_UNAVAILABLE)


func _evaluation_is_read_only(
	candidate,
	equipped_item,
	candidate_before: Dictionary,
	equipped_before: Dictionary,
	settings_snapshot: Dictionary
) -> bool:
	return (
		_item_snapshot(candidate) == candidate_before
		and _item_snapshot(equipped_item) == equipped_before
		and _settings_snapshot() == settings_snapshot
	)


static func _decision(should_salvage: bool, reason: String) -> Dictionary:
	return {
		"error": "",
		"evaluation": {
			"should_salvage": should_salvage,
			"reason": reason,
			"diagnostic": "",
		},
	}


static func _rare_decision(
	should_salvage: bool,
	reason: String,
	equipment_evaluation: Dictionary,
	recommendation: Dictionary
) -> Dictionary:
	var result := _decision(should_salvage, reason)
	var evaluation: Dictionary = result["evaluation"]
	evaluation["equipment_evaluation"] = equipment_evaluation.duplicate(true)
	evaluation["recommendation"] = recommendation.duplicate(true)
	return result


static func _decision_failure(source: String, diagnostic: String) -> Dictionary:
	return {"error": ERROR_POLICY_FAILURE, "source": source, "diagnostic": diagnostic}


func _validate_rare_dependencies() -> Dictionary:
	if not _object_has_methods(_evaluation_service, ["is_valid", "evaluate"]):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_EVALUATION,
			"EquipmentEvaluationService is unavailable",
		)
	if not bool(_evaluation_service.call("is_valid")):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_EVALUATION,
			"EquipmentEvaluationService is invalid",
		)
	if not _object_has_methods(
		_recommendation_classifier, ["is_valid", "classify"]
	) or not bool(_recommendation_classifier.call("is_valid")):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_CLASSIFIER,
			"EquipmentRecommendationClassifier is unavailable or invalid",
		)
	return {}


func _validate_settings_dependencies() -> Dictionary:
	if not _object_has_methods(
		_settings,
		[
			"is_valid",
			"to_dictionary",
			"_set_safe_common_enabled",
			"_set_rare_clear_downgrade_enabled",
		],
	) or not bool(_settings.call("is_valid")):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_SETTINGS,
			"AutoSalvageSettings is unavailable or invalid",
		)
	if not _object_has_methods(
		_feature_unlock_resolver, ["is_valid", "resolve"]
	) or not bool(_feature_unlock_resolver.call("is_valid")):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_FEATURE_UNLOCK,
			"FeatureUnlockResolver is unavailable or invalid",
		)
	if not _object_has_property(_character_state, "global_layer"):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_CHARACTER_STATE,
			"CharacterState.global_layer is unavailable",
		)
	return {}


func _validate_dependencies() -> Dictionary:
	var settings_error := _validate_settings_dependencies()
	if not settings_error.is_empty():
		return settings_error
	if not _object_has_methods(
		_inventory, ["get_items", "get_item", "has_item"]
	):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_INVENTORY,
			"EquipmentInventory is unavailable",
		)
	if not _object_has_methods(
		_loadout, ["get_items_by_slot", "get_item"]
	):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_LOADOUT,
			"EquipmentLoadout is unavailable",
		)
	if not _object_has_methods(
		_equipment_repository,
		["is_valid", "get_template", "get_minimum_item_level", "get_quality"],
	) or not bool(_equipment_repository.call("is_valid")):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			"equipment_repository",
			"EquipmentRepository is unavailable or invalid",
		)
	if (
		not _object_has_methods(
			_policy, ["is_valid", "uses_equipment_repository", "evaluate"]
		)
		or not bool(_policy.call("is_valid"))
		or not bool(
			_policy.call("uses_equipment_repository", _equipment_repository)
		)
	):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_POLICY,
			"Safe Common policy is unavailable or uses a different repository",
		)
	if not _object_has_methods(_salvage_service, ["salvage_one"]):
		return _error(
			ERROR_INVALID_DEPENDENCY,
			SOURCE_SALVAGE,
			"EquipmentSalvageService is unavailable",
		)
	return {}


func _resolve_unlock() -> Dictionary:
	var global_layer_value: Variant = _character_state.get("global_layer")
	if typeof(global_layer_value) != TYPE_INT:
		return _error(
			ERROR_INVALID_FEATURE_STATE,
			SOURCE_CHARACTER_STATE,
			"CharacterState.global_layer must be an integer",
		)
	var unlock_value: Variant = _feature_unlock_resolver.call(
		"resolve", FEATURE_ID, int(global_layer_value)
	)
	if typeof(unlock_value) != TYPE_DICTIONARY:
		return _error(
			ERROR_INVALID_FEATURE_STATE,
			SOURCE_FEATURE_UNLOCK,
			"FeatureUnlockResolver returned an invalid result",
		)
	var unlock: Dictionary = unlock_value
	if (
		unlock.is_empty()
		or String(unlock.get("feature_id", "")) != FEATURE_ID
		or typeof(unlock.get("is_unlocked")) != TYPE_BOOL
	):
		return _error(
			ERROR_INVALID_FEATURE_STATE,
			SOURCE_FEATURE_UNLOCK,
			"auto_salvage feature cannot be resolved for the current global_layer",
		)
	return {
		"error": "",
		"is_unlocked": bool(unlock["is_unlocked"]),
	}


func _build_ownership() -> Dictionary:
	var inventory_value: Variant = _inventory.call("get_items")
	if typeof(inventory_value) != TYPE_ARRAY:
		return _error(
			ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
			SOURCE_INVENTORY,
			"EquipmentInventory returned an invalid ordered collection",
		)
	var inventory_by_id: Dictionary = {}
	for item in inventory_value as Array:
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _error(
				ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
				SOURCE_INVENTORY,
				"EquipmentInventory contains a non-EquipmentInstance",
			)
		var instance_id := String(item.instance_id)
		if (
			instance_id.is_empty()
			or inventory_by_id.has(instance_id)
			or not bool(_inventory.call("has_item", instance_id))
			or _inventory.call("get_item", instance_id) != item
		):
			return _error(
				ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
				SOURCE_INVENTORY,
				"EquipmentInventory ordered storage and id lookup are inconsistent",
			)
		inventory_by_id[instance_id] = item

	var loadout_value: Variant = _loadout.call("get_items_by_slot")
	if typeof(loadout_value) != TYPE_DICTIONARY:
		return _error(
			ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
			SOURCE_LOADOUT,
			"EquipmentLoadout returned an invalid slot collection",
		)
	var loadout_items: Dictionary = loadout_value
	for slot_value in loadout_items:
		if typeof(slot_value) != TYPE_INT or not EquipmentSlotScript.is_valid(int(slot_value)):
			return _error(
				ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
				SOURCE_LOADOUT,
				"EquipmentLoadout contains an unknown slot",
			)
	var equipped_ids: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		if not loadout_items.has(slot):
			return _error(
				ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
				SOURCE_LOADOUT,
				"EquipmentLoadout is missing a formal slot",
			)
		var item: Variant = loadout_items[slot]
		if _loadout.call("get_item", slot) != item:
			return _error(
				ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
				SOURCE_LOADOUT,
				"EquipmentLoadout ordered slot storage and lookup are inconsistent",
			)
		if item == null:
			continue
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return _error(
				ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
				SOURCE_LOADOUT,
				"EquipmentLoadout contains a non-EquipmentInstance",
			)
		var instance_id := String(item.instance_id)
		if (
			instance_id.is_empty()
			or inventory_by_id.has(instance_id)
			or equipped_ids.has(instance_id)
		):
			return _error(
				ERROR_NEWLY_COLLECTED_OWNERSHIP_INVALID,
				SOURCE_LOADOUT,
				"Equipment ownership is duplicated or invalid",
			)
		equipped_ids[instance_id] = true
	return {
		"error": "",
		"inventory_by_id": inventory_by_id,
	}


func _resolve_candidate_slot(candidate) -> int:
	if not EquipmentInventoryScript.is_equipment_instance(candidate):
		return EquipmentSlotScript.INVALID
	var template = _equipment_repository.call(
		"get_template", String(candidate.template_id)
	)
	if template == null or not EquipmentSlotScript.is_valid(int(template.slot)):
		return EquipmentSlotScript.INVALID
	return int(template.slot)


func _parse_instance_ids(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_ARRAY:
		return {
			"error": ERROR_INVALID_REQUEST,
			"diagnostic": "newly-collected instance_ids must be an Array",
			"instance_ids": [] as Array[String],
		}
	var parsed: Array[String] = []
	var seen: Dictionary = {}
	for id_value in value as Array:
		if (
			typeof(id_value) != TYPE_STRING
			and typeof(id_value) != TYPE_STRING_NAME
		):
			return {
				"error": ERROR_INVALID_REQUEST,
				"diagnostic": "Every newly-collected target must be a string instance_id",
				"instance_ids": parsed,
			}
		var instance_id := String(id_value)
		if instance_id.is_empty() or seen.has(instance_id):
			return {
				"error": ERROR_INVALID_REQUEST,
				"diagnostic": "Newly-collected instance_ids must be non-empty and unique",
				"instance_ids": parsed,
			}
		seen[instance_id] = true
		parsed.append(instance_id)
	return {
		"error": "",
		"instance_ids": parsed,
	}


func _settings_snapshot() -> Dictionary:
	if not _object_has_methods(_settings, ["to_dictionary"]):
		return {}
	var value: Variant = _settings.call("to_dictionary")
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


func _item_snapshot(item) -> Dictionary:
	if not _object_has_methods(item, ["to_dictionary"]):
		return {}
	var value: Variant = item.call("to_dictionary")
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _result_dictionary(value: Variant) -> Dictionary:
	if typeof(value) == TYPE_DICTIONARY:
		return (value as Dictionary).duplicate(true)
	if not _object_has_methods(value, ["to_dictionary"]):
		return {}
	var data_value: Variant = value.call("to_dictionary")
	if typeof(data_value) != TYPE_DICTIONARY:
		return {}
	return (data_value as Dictionary).duplicate(true)


func _failure_entry(
	instance_id: String,
	reason: String,
	error_source: String,
	diagnostic: String,
	policy_evaluation: Dictionary = {}
) -> Dictionary:
	return {
		"instance_id": instance_id,
		"decision": DECISION_KEPT,
		"reason": reason,
		"error_source": error_source,
		"diagnostic": diagnostic,
		"policy_evaluation": policy_evaluation.duplicate(true),
		"salvage_result": {},
		"essence_gained": 0,
		"item_retained": true,
	}


func _settings_error_result(
	error_data: Dictionary, requested_enabled: bool, enabled_before: bool
) -> AutoSalvageSettingsResultScript:
	return _settings_result(
		AutoSalvageSettingsResultScript.STATUS_TECHNICAL_FAILURE,
		String(error_data.get("error", ERROR_INVALID_DEPENDENCY)),
		String(error_data.get("source", SOURCE_SETTINGS)),
		String(error_data.get("diagnostic", "")),
		requested_enabled,
		enabled_before,
		enabled_before,
		false,
	)


func _settings_result(
	status: String,
	error: String,
	error_source: String,
	diagnostic: String,
	requested_enabled: bool,
	enabled_before: bool,
	enabled_after: bool,
	feature_unlocked: bool
) -> AutoSalvageSettingsResultScript:
	return AutoSalvageSettingsResultScript.new(
		{
			"status": status,
			"error": error,
			"error_source": error_source,
			"diagnostic": diagnostic,
			"requested_enabled": requested_enabled,
			"enabled_before": enabled_before,
			"enabled_after": enabled_after,
			"feature_unlocked": feature_unlocked,
		}
	)


func _process_error_result(
	error_data: Dictionary, requested_ids: Array[String]
) -> AutoSalvageResultScript:
	return _process_result(
		AutoSalvageResultScript.STATUS_TECHNICAL_FAILURE,
		String(error_data.get("error", ERROR_INVALID_DEPENDENCY)),
		String(error_data.get("source", "")),
		String(error_data.get("diagnostic", "")),
		false,
		"",
		requested_ids,
		[],
		0,
	)


func _process_result(
	status: String,
	error: String,
	error_source: String,
	diagnostic: String,
	active: bool,
	skip_reason: String,
	requested_ids: Array[String],
	entries: Array[Dictionary],
	total_essence: int
) -> AutoSalvageResultScript:
	return AutoSalvageResultScript.new(
		{
			"status": status,
			"error": error,
			"error_source": error_source,
			"diagnostic": diagnostic,
			"active": active,
			"skip_reason": skip_reason,
			"requested_instance_ids": requested_ids,
			"entries": entries,
			"total_essence": total_essence,
		}
	)


static func _is_settings_snapshot_valid(snapshot: Dictionary) -> bool:
	return (
		snapshot.size() == 2
		and typeof(snapshot.get("safe_common_enabled")) == TYPE_BOOL
		and typeof(snapshot.get("rare_clear_downgrade_enabled")) == TYPE_BOOL
	)


static func _object_has_property(value: Variant, property_name: String) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for property_data in value.get_property_list():
		if String(property_data.get("name", "")) == property_name:
			return true
	return false


static func _object_has_methods(value: Variant, methods: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in methods:
		if not value.has_method(String(method_name)):
			return false
	return true


static func _error(error: String, source: String, diagnostic: String) -> Dictionary:
	return {
		"error": error,
		"source": source,
		"diagnostic": diagnostic,
	}
