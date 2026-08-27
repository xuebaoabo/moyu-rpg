extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSalvageResultScript = preload(
	"res://scripts/equipment/equipment_salvage_result.gd"
)
const EquipmentSalvageServiceScript = preload(
	"res://scripts/equipment/equipment_salvage_service.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const FailingEquipmentInventoryScript = preload(
	"res://tests/support/failing_equipment_inventory.gd"
)
const FailingResourceWalletScript = preload(
	"res://tests/support/failing_resource_wallet.gd"
)
const MissingSalvageYieldRepositoryScript = preload(
	"res://tests/support/missing_salvage_yield_repository.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")

var _equipment_config: Dictionary = {}
var _equipment_slots_config: Dictionary = {}
var _resources_config: Dictionary = {}
var _equipment_repository


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_equipment_config = balance.get_config("equipment")
	_equipment_slots_config = balance.get_config("equipment_slots")
	_resources_config = balance.get_config("resources")
	_equipment_repository = EquipmentRepositoryScript.new(
		_equipment_config, _equipment_slots_config
	)
	assert_true(_equipment_repository.is_valid(), _equipment_repository.get_error_report())
	if not _equipment_repository.is_valid():
		return

	_test_single_salvage_all_rarities()
	_test_single_and_batch_share_rules_and_preserve_order()
	_test_request_rejections_are_atomic()
	_test_equipped_and_non_inventory_rejections()
	_test_locked_items_are_hard_protected()
	_test_batch_preflight_rejects_any_invalid_target()
	_test_invalid_equipment_and_salvage_metadata_are_technical()
	_test_wallet_overflow_preserves_ownership()
	_test_inventory_commit_failures_rollback()
	_test_stale_inventory_lookup_triggers_rollback()
	_test_wallet_commit_failures_rollback()
	_test_final_validation_failure_rolls_back()
	_test_rollback_failure_is_explicit()
	_test_ownership_inconsistency_is_technical()
	_test_result_snapshots_are_isolated()
	_test_salvage_does_not_consume_rng()


func _test_single_salvage_all_rarities() -> void:
	var cases := [
		{"rarity": EquipmentRarityScript.COMMON, "rarity_id": "common", "yield": 1},
		{"rarity": EquipmentRarityScript.RARE, "rarity_id": "rare", "yield": 3},
		{"rarity": EquipmentRarityScript.EPIC, "rarity_id": "epic", "yield": 12},
		{"rarity": EquipmentRarityScript.LEGENDARY, "rarity_id": "legendary", "yield": 50},
	]
	for case in cases:
		var context := _new_context()
		var instance_id := "single-%s" % String(case["rarity_id"])
		assert_true(
			context.inventory.add_item(_item(instance_id, int(case["rarity"]))),
			"single salvage fixture adds %s" % case["rarity_id"],
		)
		var result = context.service.salvage_one(instance_id)
		assert_true(result.is_success(), "%s single salvage succeeds" % case["rarity_id"])
		assert_equal(result.status, EquipmentSalvageResultScript.STATUS_SUCCESS, "success status is typed")
		assert_equal(result.error, "", "successful salvage has no error")
		assert_equal(result.total_essence, int(case["yield"]), "%s uses configured yield" % case["rarity_id"])
		assert_equal(result.salvaged_items.size(), 1, "single result contains one item summary")
		assert_equal(
			String(result.salvaged_items[0]["rarity_id"]),
			String(case["rarity_id"]),
			"single result preserves rarity metadata",
		)
		assert_equal(
			int(result.salvaged_items[0]["essence_yield"]),
			int(case["yield"]),
			"single result exposes exact configured yield",
		)
		assert_false(context.inventory.has_item(instance_id), "successful single removes its item")
		assert_equal(
			context.wallet.get_material("equipment_essence"),
			int(case["yield"]),
			"successful single grants exact Equipment Essence",
		)


func _test_single_and_batch_share_rules_and_preserve_order() -> void:
	var context := _new_context()
	var items := [
		_item("keep-a", EquipmentRarityScript.COMMON, "helmet"),
		_item("take-rare", EquipmentRarityScript.RARE, "weapon"),
		_item("keep-b", EquipmentRarityScript.COMMON, "boots"),
		_item("take-epic", EquipmentRarityScript.EPIC, "ring"),
		_item("keep-c", EquipmentRarityScript.COMMON, "talisman"),
	]
	assert_true(context.inventory.add_items(items), "batch fixture adds stable Inventory order")
	var result = context.service.salvage_batch(["take-rare", "take-epic"])
	assert_true(result.is_success(), "valid batch salvage succeeds")
	assert_equal(result.requested_instance_ids, ["take-rare", "take-epic"], "result keeps request order")
	assert_equal(result.total_essence, 15, "batch adds the same 3 + 12 rarity yields")
	assert_equal(_inventory_ids(context.inventory), ["keep-a", "keep-b", "keep-c"], "survivors keep relative order")
	assert_equal(context.wallet.get_material("equipment_essence"), 15, "batch grants aggregate yield once")
	assert_equal(result.inventory_before, ["keep-a", "take-rare", "keep-b", "take-epic", "keep-c"], "result captures before order")
	assert_equal(result.inventory_after, ["keep-a", "keep-b", "keep-c"], "result captures committed order")
	for survivor_index in [0, 2, 4]:
		var survivor = items[survivor_index]
		var survivor_id := String(survivor.instance_id)
		assert_true(context.inventory.has_item(survivor_id), "survivor remains in Inventory id lookup")
		assert_true(context.inventory.get_item(survivor_id) == survivor, "survivor lookup keeps the ordered EquipmentInstance")
	for removed_index in [1, 3]:
		var removed_id := String(items[removed_index].instance_id)
		assert_false(context.inventory.has_item(removed_id), "salvaged target is absent from Inventory id lookup")
		assert_equal(context.inventory.get_item(removed_id), null, "salvaged target lookup returns null")

	var single_context := _new_context()
	single_context.inventory.add_item(_item("same-rule", EquipmentRarityScript.RARE))
	var single_result = single_context.service.salvage_one("same-rule")
	assert_equal(single_result.total_essence, 3, "single wrapper uses the batch rarity rule")
	assert_equal(single_result.requested_instance_ids, ["same-rule"], "single wrapper produces one batch target")


func _test_request_rejections_are_atomic() -> void:
	var context := _new_context()
	context.inventory.add_item(_item("request-item", EquipmentRarityScript.COMMON))
	var inventory_before: Array = context.inventory.get_items()
	var wallet_before: Dictionary = context.wallet.to_dictionary()
	var cases := [
		{"request": [], "error": EquipmentSalvageServiceScript.ERROR_EMPTY_REQUEST},
		{"request": null, "error": EquipmentSalvageServiceScript.ERROR_INVALID_INSTANCE_ID},
		{"request": [""], "error": EquipmentSalvageServiceScript.ERROR_INVALID_INSTANCE_ID},
		{"request": ["request-item", "request-item"], "error": EquipmentSalvageServiceScript.ERROR_DUPLICATE_INSTANCE_ID},
	]
	for case in cases:
		var result = context.service.salvage_batch(case["request"])
		assert_true(result.is_gameplay_rejection(), "invalid request is a gameplay/invalid-request rejection")
		assert_equal(result.error, String(case["error"]), "invalid request has a stable typed error")
		assert_equal(result.error_source, EquipmentSalvageServiceScript.SOURCE_REQUEST, "invalid request identifies request source")
		assert_equal(context.inventory.get_items(), inventory_before, "invalid request never mutates Inventory")
		assert_equal(context.wallet.to_dictionary(), wallet_before, "invalid request never mutates Wallet")


func _test_equipped_and_non_inventory_rejections() -> void:
	var context := _new_context()
	context.inventory.add_item(_item("equipped-item", EquipmentRarityScript.LEGENDARY))
	var manager = EquipmentManagerScript.new(
		{
			"inventory": context.inventory,
			"loadout": context.loadout,
			"equipment_repository": _equipment_repository,
		}
	)
	assert_true(manager.equip("equipped-item"), "equipped rejection fixture uses EquipmentManager")
	var loadout_before: Dictionary = context.loadout.get_items_by_slot()
	var wallet_before: Dictionary = context.wallet.to_dictionary()
	var equipped_result = context.service.salvage_one("equipped-item")
	assert_true(equipped_result.is_gameplay_rejection(), "equipped item is a gameplay rejection")
	assert_equal(equipped_result.error, EquipmentSalvageServiceScript.ERROR_ITEM_EQUIPPED, "equipped error is stable")
	assert_equal(context.loadout.get_items_by_slot(), loadout_before, "equipped rejection preserves Loadout")
	assert_equal(context.wallet.to_dictionary(), wallet_before, "equipped rejection grants no Essence")

	var missing_result = context.service.salvage_one("not-owned")
	assert_true(missing_result.is_gameplay_rejection(), "non-Inventory id is rejected normally")
	assert_equal(missing_result.error, EquipmentSalvageServiceScript.ERROR_ITEM_NOT_IN_INVENTORY, "missing ownership error is stable")
	assert_equal(missing_result.failed_instance_id, "not-owned", "missing result identifies failed target")
	assert_equal(context.loadout.get_items_by_slot(), loadout_before, "missing rejection preserves Loadout")
	assert_equal(context.wallet.to_dictionary(), wallet_before, "missing rejection preserves Wallet")


func _test_locked_items_are_hard_protected() -> void:
	var context := _new_context()
	var locked = _item("locked-common", EquipmentRarityScript.COMMON)
	var unlocked = _item("unlocked-rare", EquipmentRarityScript.RARE)
	locked.locked = true
	assert_true(context.inventory.add_items([locked, unlocked]), "locked fixtures enter Inventory")
	var inventory_before: Array = context.inventory.get_items()
	var wallet_before: Dictionary = context.wallet.to_dictionary()
	var single = context.service.salvage_one(locked.instance_id)
	assert_true(single.is_gameplay_rejection(), "single salvage rejects locked item")
	assert_equal(single.error, EquipmentSalvageServiceScript.ERROR_ITEM_LOCKED, "single locked rejection is typed")
	var batch = context.service.salvage_batch([unlocked.instance_id, locked.instance_id])
	assert_true(batch.is_gameplay_rejection(), "batch salvage rejects any locked target")
	assert_equal(batch.error, EquipmentSalvageServiceScript.ERROR_ITEM_LOCKED, "batch locked rejection is typed")
	assert_equal(context.inventory.get_items(), inventory_before, "locked rejection keeps the whole batch atomic")
	assert_equal(context.wallet.to_dictionary(), wallet_before, "locked rejection grants no Essence")


func _test_batch_preflight_rejects_any_invalid_target() -> void:
	var inventory = FailingEquipmentInventoryScript.new()
	var context := _new_context(inventory)
	inventory.add_items([
		_item("preflight-valid", EquipmentRarityScript.RARE),
		_item("preflight-tail", EquipmentRarityScript.COMMON, "boots"),
	])
	var inventory_before: Array = inventory.get_items()
	var wallet_before: Dictionary = context.wallet.to_dictionary()
	var result = context.service.salvage_batch(["preflight-valid", "missing-target"])
	assert_true(result.is_gameplay_rejection(), "one missing batch target rejects the whole batch")
	assert_equal(result.error, EquipmentSalvageServiceScript.ERROR_ITEM_NOT_IN_INVENTORY, "invalid target error is stable")
	assert_true(result.salvaged_items.is_empty(), "rejected batch reports no successfully salvaged items")
	assert_equal(inventory.take_call_count, 0, "full preflight runs before any Inventory commit")
	assert_equal(inventory.get_items(), inventory_before, "failed batch preflight preserves every item")
	assert_equal(context.wallet.to_dictionary(), wallet_before, "failed batch preflight grants no Essence")


func _test_invalid_equipment_and_salvage_metadata_are_technical() -> void:
	var context := _new_context()
	var valid = _item("valid-before-invalid", EquipmentRarityScript.COMMON)
	var invalid = _item("invalid-rarity", EquipmentRarityScript.COMMON, "helmet")
	invalid.rarity = 999
	context.inventory.add_items([valid, invalid])
	var inventory_before: Array = context.inventory.get_items()
	var wallet_before: Dictionary = context.wallet.to_dictionary()
	var invalid_result = context.service.salvage_batch(["valid-before-invalid", "invalid-rarity"])
	assert_true(invalid_result.is_technical_failure(), "invalid EquipmentInstance is technical")
	assert_equal(invalid_result.error, EquipmentSalvageServiceScript.ERROR_INVALID_EQUIPMENT_STATE, "invalid equipment error is stable")
	assert_equal(context.inventory.get_items(), inventory_before, "invalid EquipmentInstance rejects before any removal")
	assert_equal(context.wallet.to_dictionary(), wallet_before, "invalid EquipmentInstance grants no Essence")

	var repository = MissingSalvageYieldRepositoryScript.new(
		_equipment_config, _equipment_slots_config
	)
	assert_true(repository.is_valid(), "yield failure fixture keeps Repository schema valid")
	var missing_yield_context := _new_context(null, null, null, repository)
	missing_yield_context.inventory.add_item(_item("missing-yield", EquipmentRarityScript.EPIC))
	var yield_result = missing_yield_context.service.salvage_one("missing-yield")
	assert_true(yield_result.is_technical_failure(), "unresolvable rarity yield is technical")
	assert_equal(yield_result.error, EquipmentSalvageServiceScript.ERROR_SALVAGE_YIELD_INVALID, "missing yield error is stable")
	assert_true(missing_yield_context.inventory.has_item("missing-yield"), "missing yield preserves item")
	assert_equal(missing_yield_context.wallet.get_material("equipment_essence"), 0, "missing yield grants nothing")


func _test_wallet_overflow_preserves_ownership() -> void:
	var wallet = FailingResourceWalletScript.new(_resources_config)
	assert_true(wallet.add_material("equipment_essence", ResourceWalletScript.MAX_BALANCE), "overflow fixture fills Essence")
	var context := _new_context(null, null, wallet)
	context.inventory.add_item(_item("overflow-common", EquipmentRarityScript.COMMON))
	var inventory_before: Array = context.inventory.get_items()
	var wallet_before: Dictionary = wallet.to_dictionary()
	var result = context.service.salvage_one("overflow-common")
	assert_true(result.is_technical_failure(), "Wallet overflow is a technical transaction failure")
	assert_equal(result.error, EquipmentSalvageServiceScript.ERROR_WALLET_PREFLIGHT_FAILED, "overflow fails at Wallet preflight")
	assert_equal(wallet.can_apply_delta_call_count, 1, "overflow performs one pure Wallet preflight")
	assert_equal(wallet.apply_delta_call_count, 0, "overflow never attempts Wallet commit")
	assert_equal(context.inventory.get_items(), inventory_before, "overflow keeps all target equipment")
	assert_equal(wallet.to_dictionary(), wallet_before, "overflow preserves exact Wallet state")


func _test_inventory_commit_failures_rollback() -> void:
	var inventory = FailingEquipmentInventoryScript.new()
	var wallet = FailingResourceWalletScript.new(_resources_config)
	var context := _new_context(inventory, null, wallet)
	inventory.add_items([
		_item("inventory-fail-a", EquipmentRarityScript.RARE),
		_item("inventory-fail-b", EquipmentRarityScript.EPIC, "ring"),
		_item("inventory-fail-tail", EquipmentRarityScript.COMMON, "boots"),
	])
	var inventory_before: Array = inventory.get_items()
	var wallet_before: Dictionary = wallet.to_dictionary()
	inventory.fail_take_on_call = 2
	var result = context.service.salvage_batch(["inventory-fail-a", "inventory-fail-b"])
	assert_true(result.is_technical_failure(), "injected Inventory commit failure is technical")
	assert_equal(result.error, EquipmentSalvageServiceScript.ERROR_INVENTORY_COMMIT_FAILED, "Inventory commit error is stable")
	assert_equal(inventory.restore_call_count, 1, "Inventory commit failure invokes controlled restore")
	assert_equal(inventory.get_items(), inventory_before, "Inventory rollback restores exact objects and order")
	assert_equal(wallet.to_dictionary(), wallet_before, "Inventory failure leaves Wallet unchanged")
	assert_equal(wallet.apply_delta_call_count, 0, "Wallet is not committed after Inventory failure")

	var validation_inventory = FailingEquipmentInventoryScript.new()
	var validation_context := _new_context(validation_inventory)
	validation_inventory.add_item(_item("inventory-validation", EquipmentRarityScript.COMMON))
	var validation_before: Array = validation_inventory.get_items()
	validation_inventory.return_without_take_on_call = 1
	var validation_result = validation_context.service.salvage_one("inventory-validation")
	assert_true(validation_result.is_technical_failure(), "Inventory false-success validation is technical")
	assert_equal(validation_result.error, EquipmentSalvageServiceScript.ERROR_FINAL_STATE_MISMATCH, "Inventory final mismatch is stable")
	assert_equal(validation_inventory.get_items(), validation_before, "Inventory validation failure restores before state")
	assert_equal(validation_context.wallet.get_material("equipment_essence"), 0, "Inventory mismatch rolls back Wallet grant")


func _test_wallet_commit_failures_rollback() -> void:
	var wallet = FailingResourceWalletScript.new(_resources_config)
	var context := _new_context(null, null, wallet)
	context.inventory.add_item(_item("wallet-reject", EquipmentRarityScript.RARE))
	var inventory_before: Array = context.inventory.get_items()
	var wallet_before: Dictionary = wallet.to_dictionary()
	wallet.fail_apply_delta_on_call = 1
	var rejected = context.service.salvage_one("wallet-reject")
	assert_true(rejected.is_technical_failure(), "Wallet commit rejection is technical")
	assert_equal(rejected.error, EquipmentSalvageServiceScript.ERROR_WALLET_COMMIT_FAILED, "Wallet rejection error is stable")
	assert_equal(context.inventory.get_items(), inventory_before, "Wallet rejection restores Inventory")
	assert_equal(wallet.to_dictionary(), wallet_before, "Wallet rejection preserves Wallet")

	var mutating_wallet = FailingResourceWalletScript.new(_resources_config)
	var mutating_context := _new_context(null, null, mutating_wallet)
	mutating_context.inventory.add_item(_item("wallet-mutates", EquipmentRarityScript.EPIC))
	var mutating_inventory_before: Array = mutating_context.inventory.get_items()
	var mutating_wallet_before: Dictionary = mutating_wallet.to_dictionary()
	mutating_wallet.mutate_then_fail_apply_delta_on_call = 1
	var mutated = mutating_context.service.salvage_one("wallet-mutates")
	assert_true(mutated.is_technical_failure(), "Wallet mutation-then-failure is technical")
	assert_equal(mutated.error, EquipmentSalvageServiceScript.ERROR_WALLET_COMMIT_FAILED, "mutation failure keeps commit diagnostic")
	assert_equal(mutating_context.inventory.get_items(), mutating_inventory_before, "mutating Wallet failure restores Inventory")
	assert_equal(mutating_wallet.to_dictionary(), mutating_wallet_before, "mutating Wallet failure restores Wallet")
	assert_equal(mutating_wallet.apply_delta_call_count, 2, "mutated Wallet is restored with one inverse delta")


func _test_stale_inventory_lookup_triggers_rollback() -> void:
	var inventory = FailingEquipmentInventoryScript.new()
	var wallet = FailingResourceWalletScript.new(_resources_config)
	var context := _new_context(inventory, null, wallet)
	var target = _item("stale-target", EquipmentRarityScript.RARE)
	var survivor = _item("stale-survivor", EquipmentRarityScript.COMMON, "boots")
	inventory.add_items([target, survivor])
	var inventory_before: Array = inventory.get_items()
	var wallet_before: Dictionary = wallet.to_dictionary()
	inventory.leave_stale_lookup_on_take_call = 1

	var result = context.service.salvage_one("stale-target")

	assert_false(result.is_success(), "stale Inventory lookup never returns salvage success")
	assert_true(result.is_technical_failure(), "stale Inventory lookup is a technical failure")
	assert_equal(result.error, EquipmentSalvageServiceScript.ERROR_FINAL_STATE_MISMATCH, "stale lookup uses the stable final mismatch error")
	assert_equal(wallet.apply_delta_call_count, 2, "stale lookup rolls back the committed Wallet grant")
	assert_equal(wallet.to_dictionary(), wallet_before, "stale lookup restores the exact Wallet state")
	assert_equal(inventory.restore_call_count, 1, "stale lookup invokes controlled Inventory rollback")
	assert_equal(inventory.get_items(), inventory_before, "stale lookup restores Inventory objects and order")
	assert_true(inventory.has_item("stale-target"), "rollback restores target ownership lookup")
	assert_true(inventory.get_item("stale-target") == target, "rollback maps target id to the original EquipmentInstance")
	assert_true(inventory.has_item("stale-survivor"), "rollback preserves survivor ownership lookup")
	assert_true(inventory.get_item("stale-survivor") == survivor, "rollback maps survivor id to the original EquipmentInstance")


func _test_final_validation_failure_rolls_back() -> void:
	var wallet = FailingResourceWalletScript.new(_resources_config)
	var context := _new_context(null, null, wallet)
	context.inventory.add_items([
		_item("final-rare", EquipmentRarityScript.RARE),
		_item("final-keep", EquipmentRarityScript.COMMON, "boots"),
	])
	var inventory_before: Array = context.inventory.get_items()
	var wallet_before: Dictionary = wallet.to_dictionary()
	wallet.corrupt_apply_delta_on_call = 1
	var result = context.service.salvage_one("final-rare")
	assert_true(result.is_technical_failure(), "post-commit validation mismatch is technical")
	assert_equal(result.error, EquipmentSalvageServiceScript.ERROR_FINAL_STATE_MISMATCH, "final mismatch error is stable")
	assert_equal(context.inventory.get_items(), inventory_before, "final mismatch restores Inventory order")
	assert_equal(wallet.to_dictionary(), wallet_before, "final mismatch restores Wallet")
	assert_equal(wallet.apply_delta_call_count, 2, "final mismatch performs commit and inverse rollback")


func _test_rollback_failure_is_explicit() -> void:
	var wallet = FailingResourceWalletScript.new(_resources_config)
	var context := _new_context(null, null, wallet)
	context.inventory.add_item(_item("rollback-wallet", EquipmentRarityScript.LEGENDARY))
	var inventory_before: Array = context.inventory.get_items()
	var wallet_before: Dictionary = wallet.to_dictionary()
	wallet.corrupt_apply_delta_on_call = 1
	wallet.fail_apply_delta_on_call = 2
	var wallet_result = context.service.salvage_one("rollback-wallet")
	assert_true(wallet_result.is_technical_failure(), "Wallet rollback failure remains technical")
	assert_equal(wallet_result.error, EquipmentSalvageServiceScript.ERROR_ROLLBACK_FAILED, "Wallet rollback has stable top-level error")
	assert_equal(wallet_result.error_source, EquipmentSalvageServiceScript.SOURCE_TRANSACTION, "rollback failure identifies transaction source")
	assert_equal(context.inventory.get_items(), inventory_before, "Wallet rollback failure still restores Inventory")
	assert_false(wallet.to_dictionary() == wallet_before, "injected Wallet rollback failure remains observable")
	assert_equal(wallet_result.wallet_before, wallet_before, "rollback Result keeps original Wallet snapshot")
	assert_equal(wallet_result.wallet_after, wallet.to_dictionary(), "rollback Result exposes actual mismatched Wallet")

	var inventory = FailingEquipmentInventoryScript.new()
	var inventory_context := _new_context(inventory)
	inventory.add_items([
		_item("rollback-inventory-a", EquipmentRarityScript.COMMON),
		_item("rollback-inventory-b", EquipmentRarityScript.RARE, "ring"),
	])
	var inventory_snapshot: Array = inventory.get_items()
	inventory.fail_take_on_call = 2
	inventory.fail_restore = true
	var inventory_result = inventory_context.service.salvage_batch([
		"rollback-inventory-a", "rollback-inventory-b"
	])
	assert_true(inventory_result.is_technical_failure(), "Inventory rollback failure remains technical")
	assert_equal(inventory_result.error, EquipmentSalvageServiceScript.ERROR_ROLLBACK_FAILED, "Inventory rollback has stable error")
	assert_true(inventory_result.salvaged_items.is_empty(), "rollback failure never reports a successful partial batch")
	assert_false(inventory.get_items() == inventory_snapshot, "injected Inventory rollback failure remains observable")
	assert_equal(inventory_context.wallet.get_material("equipment_essence"), 0, "Inventory rollback failure never grants Essence")


func _test_ownership_inconsistency_is_technical() -> void:
	var context := _new_context()
	var duplicated = _item("duplicate-owner", EquipmentRarityScript.COMMON, "ring")
	context.inventory.add_item(duplicated)
	assert_true(
		context.loadout._set_item_for_transfer(EquipmentSlotScript.RING, duplicated),
		"ownership test injects an Inventory/Loadout duplicate",
	)
	var inventory_before: Array = context.inventory.get_items()
	var loadout_before: Dictionary = context.loadout.get_items_by_slot()
	var result = context.service.salvage_one("duplicate-owner")
	assert_true(result.is_technical_failure(), "cross-container duplicate ownership is technical")
	assert_equal(result.error, EquipmentSalvageServiceScript.ERROR_OWNERSHIP_INCONSISTENT, "ownership inconsistency error is stable")
	assert_equal(context.inventory.get_items(), inventory_before, "ownership inconsistency preserves Inventory")
	assert_equal(context.loadout.get_items_by_slot(), loadout_before, "ownership inconsistency preserves Loadout")
	assert_equal(context.wallet.get_material("equipment_essence"), 0, "ownership inconsistency grants nothing")

	var index_context := _new_context()
	var mutated_id_item = _item("lookup-before", EquipmentRarityScript.COMMON)
	index_context.inventory.add_item(mutated_id_item)
	mutated_id_item.instance_id = "lookup-after"
	var index_result = index_context.service.salvage_one("lookup-after")
	assert_true(index_result.is_technical_failure(), "Inventory list/id-index mismatch is technical")
	assert_equal(index_result.error, EquipmentSalvageServiceScript.ERROR_OWNERSHIP_INCONSISTENT, "Inventory index mismatch error is stable")
	assert_equal(index_context.inventory.get_count(), 1, "Inventory index mismatch removes no item")
	assert_equal(index_context.wallet.get_material("equipment_essence"), 0, "Inventory index mismatch grants no Essence")


func _test_result_snapshots_are_isolated() -> void:
	var context := _new_context()
	context.inventory.add_item(_item("result-copy", EquipmentRarityScript.EPIC))
	var result = context.service.salvage_one("result-copy")
	var request_copy: Array[String] = result.requested_instance_ids
	request_copy.clear()
	var items_copy: Array[Dictionary] = result.salvaged_items
	items_copy[0]["essence_yield"] = 999
	var wallet_copy: Dictionary = result.wallet_after
	(wallet_copy["materials"] as Dictionary)["equipment_essence"] = 999
	var dictionary_copy: Dictionary = result.to_dictionary()
	(dictionary_copy["inventory_before"] as Array).clear()
	assert_equal(result.requested_instance_ids, ["result-copy"], "Result request snapshot is isolated")
	assert_equal(int(result.salvaged_items[0]["essence_yield"]), 12, "Result item summaries are deep isolated")
	assert_equal(int(result.wallet_after["materials"]["equipment_essence"]), 12, "Result Wallet snapshot is deep isolated")
	assert_equal(result.inventory_before, ["result-copy"], "Result dictionary export is isolated")


func _test_salvage_does_not_consume_rng() -> void:
	var counting_rng := CountingRng.new()
	var context := _new_context(null, null, null, null, {"loot_rng": counting_rng})
	context.inventory.add_item(_item("zero-rng", EquipmentRarityScript.LEGENDARY))
	var result = context.service.salvage_one("zero-rng")
	assert_true(result.is_success(), "0 RNG fixture salvage succeeds")
	assert_equal(counting_rng.next_float_calls, 0, "salvage never reads injected Loot RNG")
	assert_equal(counting_rng.next_seed_calls, 0, "salvage never advances injected seed stream")


func _new_context(
	inventory = null,
	loadout = null,
	wallet = null,
	equipment_repository = null,
	extra_dependencies: Dictionary = {}
) -> Dictionary:
	var resolved_inventory = inventory if inventory != null else EquipmentInventoryScript.new()
	var resolved_loadout = loadout if loadout != null else EquipmentLoadoutScript.new()
	var resolved_wallet = wallet if wallet != null else ResourceWalletScript.new(_resources_config)
	var resolved_repository = equipment_repository if equipment_repository != null else _equipment_repository
	var dependencies := {
		"inventory": resolved_inventory,
		"loadout": resolved_loadout,
		"wallet": resolved_wallet,
		"equipment_repository": resolved_repository,
	}
	for key in extra_dependencies:
		dependencies[key] = extra_dependencies[key]
	return {
		"inventory": resolved_inventory,
		"loadout": resolved_loadout,
		"wallet": resolved_wallet,
		"service": EquipmentSalvageServiceScript.new(dependencies),
	}


func _item(
	instance_id: String,
	rarity: int,
	template_id: String = "weapon"
):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		10,
		rarity,
		{"atk": 10.0, "hp": 10.0, "def": 10.0},
		[],
	)


func _inventory_ids(inventory) -> Array[String]:
	var ids: Array[String] = []
	for item in inventory.get_items():
		ids.append(String(item.instance_id))
	return ids


class CountingRng extends RefCounted:
	var next_float_calls: int = 0
	var next_seed_calls: int = 0

	func next_float() -> float:
		next_float_calls += 1
		return 0.5

	func next_seed() -> int:
		next_seed_calls += 1
		return 1
