class_name EquipmentSalvageService
extends RefCounted

const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentSalvageResultScript = preload(
	"res://scripts/equipment/equipment_salvage_result.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")

const ESSENCE_RESOURCE_ID := "equipment_essence"

const ERROR_EMPTY_REQUEST := "empty_request"
const ERROR_INVALID_INSTANCE_ID := "invalid_instance_id"
const ERROR_DUPLICATE_INSTANCE_ID := "duplicate_instance_id"
const ERROR_ITEM_NOT_IN_INVENTORY := "item_not_in_inventory"
const ERROR_ITEM_EQUIPPED := "item_equipped"
const ERROR_ITEM_LOCKED := "item_locked"
const ERROR_INVALID_DEPENDENCY := "invalid_dependency"
const ERROR_INVALID_REPOSITORY := "invalid_repository"
const ERROR_INVALID_WALLET := "invalid_wallet"
const ERROR_OWNERSHIP_INCONSISTENT := "ownership_inconsistent"
const ERROR_INVALID_EQUIPMENT_STATE := "invalid_equipment_state"
const ERROR_SALVAGE_YIELD_INVALID := "salvage_yield_invalid"
const ERROR_SALVAGE_YIELD_OVERFLOW := "salvage_yield_overflow"
const ERROR_WALLET_PREFLIGHT_FAILED := "wallet_preflight_failed"
const ERROR_PREFLIGHT_STATE_MISMATCH := "preflight_state_mismatch"
const ERROR_INVENTORY_COMMIT_FAILED := "inventory_commit_failed"
const ERROR_WALLET_COMMIT_FAILED := "wallet_commit_failed"
const ERROR_FINAL_STATE_MISMATCH := "final_state_mismatch"
const ERROR_ROLLBACK_FAILED := "rollback_failed"

const SOURCE_REQUEST := "request"
const SOURCE_INVENTORY := "inventory"
const SOURCE_LOADOUT := "loadout"
const SOURCE_REPOSITORY := "equipment_repository"
const SOURCE_WALLET := "resource_wallet"
const SOURCE_TRANSACTION := "transaction"

var _inventory
var _loadout
var _wallet
var _equipment_repository


func _init(dependencies: Dictionary = {}) -> void:
	_inventory = dependencies.get("inventory")
	_loadout = dependencies.get("loadout")
	_wallet = dependencies.get("wallet")
	_equipment_repository = dependencies.get("equipment_repository")


func salvage_one(instance_id) -> EquipmentSalvageResultScript:
	return salvage_batch([instance_id])


func salvage_batch(instance_ids) -> EquipmentSalvageResultScript:
	var request := _parse_request(instance_ids)
	if not String(request.get("error", "")).is_empty():
		return _result(
			EquipmentSalvageResultScript.STATUS_GAMEPLAY_REJECTION,
			String(request["error"]),
			SOURCE_REQUEST,
			String(request.get("diagnostic", "")),
			String(request.get("failed_instance_id", "")),
			(request.get("instance_ids", []) as Array[String]),
		)
	var requested_ids: Array[String] = request["instance_ids"]

	var dependency_error := _validate_dependencies()
	if not dependency_error.is_empty():
		return _result(
			EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
			String(dependency_error["error"]),
			String(dependency_error["source"]),
			String(dependency_error.get("diagnostic", "")),
			"",
			requested_ids,
		)

	var inventory_before: Variant = _snapshot_inventory()
	var loadout_before: Variant = _snapshot_loadout()
	var wallet_before: Dictionary = _snapshot_wallet()
	if inventory_before == null or loadout_before == null or wallet_before.is_empty():
		return _result(
			EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_INVALID_DEPENDENCY,
			SOURCE_TRANSACTION,
			"A transaction dependency returned an invalid snapshot",
			"",
			requested_ids,
		)
	var inventory_before_items: Array = inventory_before
	var loadout_before_items: Dictionary = loadout_before

	var ownership := _build_ownership(inventory_before_items, loadout_before_items)
	if not String(ownership.get("error", "")).is_empty():
		return _result(
			EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
			String(ownership["error"]),
			String(ownership["source"]),
			String(ownership.get("diagnostic", "")),
			String(ownership.get("failed_instance_id", "")),
			requested_ids,
			[],
			0,
			_inventory_ids(inventory_before_items),
			_inventory_ids(inventory_before_items),
			wallet_before,
			wallet_before,
		)

	var inventory_by_id: Dictionary = ownership["inventory_by_id"]
	var equipped_by_id: Dictionary = ownership["equipped_by_id"]
	var planned_items: Array[Dictionary] = []
	var target_ids: Dictionary = {}
	var total_essence := 0
	for instance_id in requested_ids:
		if equipped_by_id.has(instance_id):
			return _gameplay_rejection(
				ERROR_ITEM_EQUIPPED,
				SOURCE_LOADOUT,
				instance_id,
				requested_ids,
				inventory_before_items,
				wallet_before,
			)
		if not inventory_by_id.has(instance_id):
			return _gameplay_rejection(
				ERROR_ITEM_NOT_IN_INVENTORY,
				SOURCE_INVENTORY,
				instance_id,
				requested_ids,
				inventory_before_items,
				wallet_before,
			)
		var item: Variant = inventory_by_id[instance_id]
		if typeof(item) == TYPE_OBJECT and item != null and bool(item.get("locked")):
			return _gameplay_rejection(
				ERROR_ITEM_LOCKED,
				SOURCE_INVENTORY,
				instance_id,
				requested_ids,
				inventory_before_items,
				wallet_before,
			)
		var item_plan := _build_item_plan(item, instance_id)
		if not String(item_plan.get("error", "")).is_empty():
			return _result(
				EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
				String(item_plan["error"]),
				String(item_plan["source"]),
				String(item_plan.get("diagnostic", "")),
				instance_id,
				requested_ids,
				planned_items,
				0,
				_inventory_ids(inventory_before_items),
				_inventory_ids(inventory_before_items),
				wallet_before,
				wallet_before,
			)
		var essence_yield := int(item_plan["essence_yield"])
		if essence_yield > ResourceWalletScript.MAX_BALANCE - total_essence:
			return _result(
				EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
				ERROR_SALVAGE_YIELD_OVERFLOW,
				SOURCE_REPOSITORY,
				"The configured batch salvage yield exceeds the supported integer range",
				instance_id,
				requested_ids,
				planned_items,
				0,
				_inventory_ids(inventory_before_items),
				_inventory_ids(inventory_before_items),
				wallet_before,
				wallet_before,
			)
		total_essence += essence_yield
		target_ids[instance_id] = true
		planned_items.append(item_plan)

	var wallet_delta := {
		"materials": {ESSENCE_RESOURCE_ID: total_essence},
	}
	var wallet_preflight_accepted := bool(_wallet.call("can_apply_delta", wallet_delta))
	if (
		not _inventory_matches_expected_state(inventory_before_items)
		or _snapshot_loadout() != loadout_before_items
		or _snapshot_wallet() != wallet_before
	):
		return _rollback_failure_result(
			ERROR_PREFLIGHT_STATE_MISMATCH,
			SOURCE_TRANSACTION,
			"A pure transaction preflight mutated long-lived state",
			"",
			requested_ids,
			planned_items,
			inventory_before_items,
			wallet_before,
		)
	if not wallet_preflight_accepted:
		return _result(
			EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_WALLET_PREFLIGHT_FAILED,
			SOURCE_WALLET,
			_error_or_default(_wallet, "Wallet rejected the Equipment Essence grant preflight"),
			"",
			requested_ids,
			planned_items,
			0,
			_inventory_ids(inventory_before_items),
			_inventory_ids(inventory_before_items),
			wallet_before,
			wallet_before,
		)

	var expected_inventory_after: Array = []
	for item in inventory_before_items:
		if not target_ids.has(String(item.instance_id)):
			expected_inventory_after.append(item)
	var expected_wallet_after := _wallet_snapshot_after_essence(
		wallet_before, total_essence
	)
	if expected_wallet_after.is_empty():
		return _result(
			EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
			ERROR_INVALID_WALLET,
			SOURCE_WALLET,
			"Wallet snapshot cannot represent the planned Equipment Essence grant",
			"",
			requested_ids,
			planned_items,
			0,
			_inventory_ids(inventory_before_items),
			_inventory_ids(inventory_before_items),
			wallet_before,
			wallet_before,
		)

	for item_plan in planned_items:
		var instance_id := String(item_plan["instance_id"])
		var removed_item = _inventory.call("_take_item_for_transfer", instance_id)
		if removed_item != item_plan["item"]:
			return _rollback_failure_result(
				ERROR_INVENTORY_COMMIT_FAILED,
				SOURCE_INVENTORY,
				_error_or_default(_inventory, "Inventory rejected the salvage transfer"),
				instance_id,
				requested_ids,
				planned_items,
				inventory_before_items,
				wallet_before,
			)

	if not bool(_wallet.call("apply_delta", wallet_delta)):
		return _rollback_failure_result(
			ERROR_WALLET_COMMIT_FAILED,
			SOURCE_WALLET,
			_error_or_default(_wallet, "Wallet rejected the Equipment Essence commit"),
			"",
			requested_ids,
			planned_items,
			inventory_before_items,
			wallet_before,
		)

	if (
		not _inventory_matches_expected_state(expected_inventory_after, requested_ids)
		or _snapshot_loadout() != loadout_before_items
		or _snapshot_wallet() != expected_wallet_after
	):
		return _rollback_failure_result(
			ERROR_FINAL_STATE_MISMATCH,
			SOURCE_TRANSACTION,
			"Salvage commit did not produce the planned Inventory and Wallet state",
			"",
			requested_ids,
			planned_items,
			inventory_before_items,
			wallet_before,
		)

	return _result(
		EquipmentSalvageResultScript.STATUS_SUCCESS,
		"",
		"",
		"",
		"",
		requested_ids,
		planned_items,
		total_essence,
		_inventory_ids(inventory_before_items),
		_inventory_ids(expected_inventory_after),
		wallet_before,
		expected_wallet_after,
	)


func _parse_request(instance_ids) -> Dictionary:
	if typeof(instance_ids) != TYPE_ARRAY:
		return {
			"error": ERROR_INVALID_INSTANCE_ID,
			"diagnostic": "Salvage batch instance_ids must be an Array",
			"instance_ids": [] as Array[String],
		}
	var values: Array = instance_ids
	if values.is_empty():
		return {
			"error": ERROR_EMPTY_REQUEST,
			"diagnostic": "Salvage batch must contain at least one instance_id",
			"instance_ids": [] as Array[String],
		}
	var parsed: Array[String] = []
	var unique_ids: Dictionary = {}
	for value in values:
		if typeof(value) != TYPE_STRING and typeof(value) != TYPE_STRING_NAME:
			return {
				"error": ERROR_INVALID_INSTANCE_ID,
				"diagnostic": "Every salvage target must be a string instance_id",
				"instance_ids": parsed,
			}
		var instance_id := String(value)
		if instance_id.is_empty():
			return {
				"error": ERROR_INVALID_INSTANCE_ID,
				"diagnostic": "Salvage instance_id must not be empty",
				"instance_ids": parsed,
			}
		if unique_ids.has(instance_id):
			return {
				"error": ERROR_DUPLICATE_INSTANCE_ID,
				"diagnostic": "Salvage batch contains a duplicate instance_id",
				"failed_instance_id": instance_id,
				"instance_ids": parsed,
			}
		unique_ids[instance_id] = true
		parsed.append(instance_id)
	return {"error": "", "instance_ids": parsed}


func _validate_dependencies() -> Dictionary:
	if not _object_has_methods(
		_inventory,
		[
			"get_items",
			"get_item",
			"has_item",
			"_take_item_for_transfer",
			"_restore_items",
			"get_last_error",
		],
	):
		return _dependency_error(SOURCE_INVENTORY, "EquipmentInventory is unavailable")
	if not _object_has_methods(_loadout, ["get_items_by_slot"]):
		return _dependency_error(SOURCE_LOADOUT, "EquipmentLoadout is unavailable")
	if not _object_has_methods(
		_wallet,
		["can_apply_delta", "apply_delta", "to_dictionary", "get_last_error"],
	):
		return _dependency_error(SOURCE_WALLET, "ResourceWallet is unavailable")
	if _wallet.has_method("is_valid") and not bool(_wallet.call("is_valid")):
		return {
			"error": ERROR_INVALID_WALLET,
			"source": SOURCE_WALLET,
			"diagnostic": "ResourceWallet configuration is invalid",
		}
	if not _object_has_methods(
		_equipment_repository,
		["is_valid", "get_error_report", "get_minimum_item_level", "get_template", "get_quality"],
	):
		return _dependency_error(
			SOURCE_REPOSITORY, "EquipmentRepository is unavailable"
		)
	if not bool(_equipment_repository.call("is_valid")):
		return {
			"error": ERROR_INVALID_REPOSITORY,
			"source": SOURCE_REPOSITORY,
			"diagnostic": String(_equipment_repository.call("get_error_report")),
		}
	return {}


func _build_ownership(inventory_items: Array, loadout_items: Dictionary) -> Dictionary:
	if not _inventory_matches_expected_state(inventory_items):
		return _ownership_error(
			SOURCE_INVENTORY,
			"EquipmentInventory ordered storage and id lookup are inconsistent",
		)

	var inventory_by_id: Dictionary = {}
	for item in inventory_items:
		var instance_id := String(item.instance_id)
		inventory_by_id[instance_id] = item

	for slot_value in loadout_items:
		if typeof(slot_value) != TYPE_INT or not EquipmentSlotScript.is_valid(int(slot_value)):
			return _ownership_error(
				SOURCE_LOADOUT, "EquipmentLoadout contains an unknown slot"
			)
	var equipped_by_id: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		if not loadout_items.has(slot):
			return _ownership_error(
				SOURCE_LOADOUT,
				"EquipmentLoadout is missing a formal slot",
			)
		var item: Variant = loadout_items[slot]
		if item == null:
			continue
		var state := _validate_equipment_state(item)
		if not String(state.get("error", "")).is_empty():
			return _ownership_error(
				SOURCE_LOADOUT,
				String(state.get("diagnostic", "Invalid equipped EquipmentInstance")),
				String(state.get("instance_id", "")),
			)
		var instance_id := String(item.instance_id)
		if inventory_by_id.has(instance_id) or equipped_by_id.has(instance_id):
			return _ownership_error(
				SOURCE_LOADOUT,
				"Equipment instance has duplicate ownership",
				instance_id,
			)
		var template = state["template"]
		if int(template.slot) != slot:
			return _ownership_error(
				SOURCE_LOADOUT,
				"Equipped EquipmentInstance does not match its Loadout slot",
				instance_id,
			)
		equipped_by_id[instance_id] = item
	return {
		"error": "",
		"inventory_by_id": inventory_by_id,
		"equipped_by_id": equipped_by_id,
	}


func _build_item_plan(item, expected_instance_id: String) -> Dictionary:
	var state := _validate_equipment_state(item)
	if not String(state.get("error", "")).is_empty():
		return state
	if String(item.instance_id) != expected_instance_id:
		return {
			"error": ERROR_INVALID_EQUIPMENT_STATE,
			"source": SOURCE_INVENTORY,
			"diagnostic": "Inventory lookup returned a different EquipmentInstance id",
		}
	var rarity := int(item.rarity)
	var rarity_id := EquipmentRarityScript.to_id(rarity)
	var quality_value: Variant = _equipment_repository.call("get_quality", rarity)
	if typeof(quality_value) != TYPE_DICTIONARY:
		return {
			"error": ERROR_SALVAGE_YIELD_INVALID,
			"source": SOURCE_REPOSITORY,
			"diagnostic": "Equipment rarity metadata is not a Dictionary",
		}
	var quality: Dictionary = quality_value
	if (
		String(quality.get("id", "")) != rarity_id
		or not _is_integer_number(quality.get("salvage_essence"))
		or int(quality.get("salvage_essence", -1)) < 0
	):
		return {
			"error": ERROR_SALVAGE_YIELD_INVALID,
			"source": SOURCE_REPOSITORY,
			"diagnostic": "Equipment rarity has no valid salvage_essence yield",
		}
	return {
		"item": item,
		"instance_id": expected_instance_id,
		"template_id": String(item.template_id),
		"rarity_id": rarity_id,
		"essence_yield": int(quality["salvage_essence"]),
	}


func _validate_equipment_state(item) -> Dictionary:
	if not EquipmentInventoryScript.is_equipment_instance(item):
		return {
			"error": ERROR_INVALID_EQUIPMENT_STATE,
			"source": SOURCE_INVENTORY,
			"diagnostic": "Equipment value is not an EquipmentInstance",
		}
	var instance_id := String(item.instance_id)
	var template_id := String(item.template_id)
	if instance_id.is_empty() or template_id.is_empty():
		return {
			"error": ERROR_INVALID_EQUIPMENT_STATE,
			"source": SOURCE_INVENTORY,
			"diagnostic": "EquipmentInstance has an empty stable id",
			"instance_id": instance_id,
		}
	if int(item.item_level) < int(_equipment_repository.call("get_minimum_item_level")):
		return {
			"error": ERROR_INVALID_EQUIPMENT_STATE,
			"source": SOURCE_INVENTORY,
			"diagnostic": "EquipmentInstance has an invalid ItemLevel",
			"instance_id": instance_id,
		}
	if not EquipmentRarityScript.is_valid(int(item.rarity)):
		return {
			"error": ERROR_INVALID_EQUIPMENT_STATE,
			"source": SOURCE_INVENTORY,
			"diagnostic": "EquipmentInstance has an unknown rarity",
			"instance_id": instance_id,
		}
	if not _has_valid_main_stats(item.main_stats):
		return {
			"error": ERROR_INVALID_EQUIPMENT_STATE,
			"source": SOURCE_INVENTORY,
			"diagnostic": "EquipmentInstance has invalid main_stats",
			"instance_id": instance_id,
		}
	var template = _equipment_repository.call("get_template", template_id)
	if (
		template == null
		or String(template.id) != template_id
		or not EquipmentSlotScript.is_valid(int(template.slot))
	):
		return {
			"error": ERROR_INVALID_EQUIPMENT_STATE,
			"source": SOURCE_REPOSITORY,
			"diagnostic": "EquipmentInstance template cannot be resolved",
			"instance_id": instance_id,
		}
	return {
		"error": "",
		"instance_id": instance_id,
		"template": template,
	}


func _rollback_failure_result(
	commit_error: String,
	error_source: String,
	diagnostic: String,
	failed_instance_id: String,
	requested_ids: Array[String],
	planned_items: Array[Dictionary],
	inventory_before: Array,
	wallet_before: Dictionary
) -> EquipmentSalvageResultScript:
	var inventory_restored := bool(_inventory.call("_restore_items", inventory_before))
	var wallet_restored := _restore_wallet(wallet_before)
	var inventory_matches := _inventory_matches_expected_state(inventory_before)
	var inventory_after: Variant = _snapshot_inventory()
	var wallet_after: Dictionary = _snapshot_wallet()
	var rollback_matches: bool = (
		inventory_restored
		and wallet_restored
		and inventory_matches
		and wallet_after == wallet_before
	)
	var result_error := commit_error if rollback_matches else ERROR_ROLLBACK_FAILED
	var result_source := error_source if rollback_matches else SOURCE_TRANSACTION
	var result_diagnostic := diagnostic
	if not rollback_matches:
		result_diagnostic = "Rollback did not restore the exact pre-transaction Inventory and Wallet state"
	var safe_inventory_after: Array = [] if inventory_after == null else inventory_after
	return _result(
		EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
		result_error,
		result_source,
		result_diagnostic,
		failed_instance_id,
		requested_ids,
		planned_items,
		0,
		_inventory_ids(inventory_before),
		_inventory_ids(safe_inventory_after),
		wallet_before,
		wallet_after,
	)


func _restore_wallet(target_snapshot: Dictionary) -> bool:
	var current_snapshot := _snapshot_wallet()
	if current_snapshot == target_snapshot:
		return true
	if not _is_wallet_snapshot_valid(current_snapshot) or not _is_wallet_snapshot_valid(target_snapshot):
		return false
	var current_materials: Dictionary = current_snapshot["materials"]
	var target_materials: Dictionary = target_snapshot["materials"]
	if current_materials.size() != target_materials.size():
		return false
	var materials_delta: Dictionary = {}
	for resource_key in target_materials:
		if not current_materials.has(resource_key):
			return false
		var amount_delta := int(target_materials[resource_key]) - int(current_materials[resource_key])
		if amount_delta != 0:
			materials_delta[String(resource_key)] = amount_delta
	var rollback_delta := {
		"gold": int(target_snapshot["gold"]) - int(current_snapshot["gold"]),
		"materials": materials_delta,
	}
	if not bool(_wallet.call("can_apply_delta", rollback_delta)):
		return false
	if not bool(_wallet.call("apply_delta", rollback_delta)):
		return false
	return _snapshot_wallet() == target_snapshot


func _gameplay_rejection(
	error: String,
	error_source: String,
	failed_instance_id: String,
	requested_ids: Array[String],
	inventory_before: Array,
	wallet_before: Dictionary
) -> EquipmentSalvageResultScript:
	return _result(
		EquipmentSalvageResultScript.STATUS_GAMEPLAY_REJECTION,
		error,
		error_source,
		"",
		failed_instance_id,
		requested_ids,
		[],
		0,
		_inventory_ids(inventory_before),
		_inventory_ids(inventory_before),
		wallet_before,
		wallet_before,
	)


func _result(
	status: String,
	error: String,
	error_source: String,
	diagnostic: String,
	failed_instance_id: String,
	requested_ids: Array[String],
	planned_items: Array[Dictionary] = [],
	total_essence: int = 0,
	inventory_before: Array[String] = [],
	inventory_after: Array[String] = [],
	wallet_before: Dictionary = {},
	wallet_after: Dictionary = {}
) -> EquipmentSalvageResultScript:
	var public_items: Array[Dictionary] = []
	if status == EquipmentSalvageResultScript.STATUS_SUCCESS:
		for item_plan in planned_items:
			public_items.append(
				{
					"instance_id": String(item_plan.get("instance_id", "")),
					"template_id": String(item_plan.get("template_id", "")),
					"rarity_id": String(item_plan.get("rarity_id", "")),
					"essence_yield": int(item_plan.get("essence_yield", 0)),
				}
			)
	return EquipmentSalvageResultScript.new(
		status,
		error,
		error_source,
		diagnostic,
		failed_instance_id,
		requested_ids,
		public_items,
		total_essence,
		inventory_before,
		inventory_after,
		wallet_before,
		wallet_after,
	)


func _snapshot_inventory():
	var value: Variant = _inventory.call("get_items")
	if typeof(value) != TYPE_ARRAY:
		return null
	return value


func _inventory_matches_expected_state(
	expected_items: Array, expected_absent_instance_ids: Array[String] = []
) -> bool:
	var current_items: Variant = _snapshot_inventory()
	if current_items == null or current_items != expected_items:
		return false

	var expected_ids: Dictionary = {}
	for item in expected_items:
		if not EquipmentInventoryScript.is_equipment_instance(item):
			return false
		var instance_id := String(item.instance_id)
		if instance_id.is_empty() or expected_ids.has(instance_id):
			return false
		if (
			not bool(_inventory.call("has_item", instance_id))
			or _inventory.call("get_item", instance_id) != item
		):
			return false
		expected_ids[instance_id] = true

	for instance_id in expected_absent_instance_ids:
		if instance_id.is_empty() or expected_ids.has(instance_id):
			return false
		if (
			bool(_inventory.call("has_item", instance_id))
			or _inventory.call("get_item", instance_id) != null
		):
			return false
	return true


func _snapshot_loadout():
	var value: Variant = _loadout.call("get_items_by_slot")
	if typeof(value) != TYPE_DICTIONARY:
		return null
	return value


func _snapshot_wallet() -> Dictionary:
	var value: Variant = _wallet.call("to_dictionary")
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _inventory_ids(items: Array) -> Array[String]:
	var ids: Array[String] = []
	for item in items:
		if EquipmentInventoryScript.is_equipment_instance(item):
			ids.append(String(item.instance_id))
	return ids


static func _wallet_snapshot_after_essence(
	wallet_before: Dictionary, essence_delta: int
) -> Dictionary:
	if not _is_wallet_snapshot_valid(wallet_before) or essence_delta < 0:
		return {}
	var materials: Dictionary = wallet_before["materials"]
	if not materials.has(ESSENCE_RESOURCE_ID):
		return {}
	var current_essence := int(materials[ESSENCE_RESOURCE_ID])
	if essence_delta > ResourceWalletScript.MAX_BALANCE - current_essence:
		return {}
	var wallet_after := wallet_before.duplicate(true)
	var materials_after: Dictionary = wallet_after["materials"]
	materials_after[ESSENCE_RESOURCE_ID] = current_essence + essence_delta
	return wallet_after


static func _is_wallet_snapshot_valid(snapshot: Dictionary) -> bool:
	if (
		typeof(snapshot.get("gold")) != TYPE_INT
		or int(snapshot.get("gold", -1)) < 0
		or typeof(snapshot.get("materials")) != TYPE_DICTIONARY
	):
		return false
	for resource_key in snapshot["materials"]:
		if (
			(typeof(resource_key) != TYPE_STRING and typeof(resource_key) != TYPE_STRING_NAME)
			or typeof(snapshot["materials"][resource_key]) != TYPE_INT
			or int(snapshot["materials"][resource_key]) < 0
		):
			return false
	return true


static func _has_valid_main_stats(main_stats: Variant) -> bool:
	if typeof(main_stats) != TYPE_DICTIONARY:
		return false
	for stat_id in ["atk", "hp", "def"]:
		var value: Variant = (main_stats as Dictionary).get(stat_id)
		if (
			(typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT)
			or not is_finite(float(value))
			or float(value) < 0.0
		):
			return false
	return true


static func _is_integer_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_finite(float(value))
		and is_equal_approx(float(value), float(int(value)))
	)


static func _object_has_methods(value: Variant, methods: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in methods:
		if not value.has_method(String(method_name)):
			return false
	return true


static func _dependency_error(source: String, diagnostic: String) -> Dictionary:
	return {
		"error": ERROR_INVALID_DEPENDENCY,
		"source": source,
		"diagnostic": diagnostic,
	}


static func _ownership_error(
	source: String, diagnostic: String, failed_instance_id: String = ""
) -> Dictionary:
	return {
		"error": ERROR_OWNERSHIP_INCONSISTENT,
		"source": source,
		"diagnostic": diagnostic,
		"failed_instance_id": failed_instance_id,
	}


static func _error_or_default(source, fallback: String) -> String:
	var message := String(source.call("get_last_error"))
	return fallback if message.is_empty() else message
