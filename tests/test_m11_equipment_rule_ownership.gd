extends "res://tests/support/test_suite.gd"

const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentManagerScript = preload(
	"res://scripts/equipment/equipment_manager.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSalvageServiceScript = preload(
	"res://scripts/equipment/equipment_salvage_service.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")


func run() -> void:
	var factory = SaveRuntimeFactoryScript.new()
	var source: Dictionary = factory.create(false)
	assert_equal(source.get("error", "missing"), "", "Rule ownership fixture initializes")
	if not String(source.get("error", "")).is_empty():
		return
	var runtime: Dictionary = source["runtime"]
	var generator = EquipmentGeneratorScript.new(
		source["equipment_repository"],
		source["affix_repository"],
		runtime["collection_state"],
	)
	var legendary_rng = ScriptedRNGScript.new(
		[0.0, 0.5, 0.1, 0.5, 0.2, 0.5, 0.3, 0.5, 0.74]
	)
	var legendary_id: String = runtime["equipment_instance_serial"].next_id(
		11, 1, 28, 0
	)
	var legendary = generator.generate(
		legendary_id,
		source["equipment_repository"].get_template("ring"),
		30,
		EquipmentRarityScript.LEGENDARY,
		legendary_rng,
	)
	assert_true(legendary != null, "new Legendary generates")
	assert_equal(
		legendary_rng.call_count,
		9,
		"Legendary consumes eight ordinary affix rolls and exactly one Rule roll",
	)
	if legendary == null:
		return
	assert_equal(
		legendary.legendary_rule_id,
		"boss_opening_damage",
		"the declared final Loot RNG roll selects one of eight equal Rules",
	)
	assert_true(legendary.locked, "new Legendary defaults to locked")
	assert_equal(
		runtime["collection_state"].to_dictionary()[
			"discovered_legendary_rule_ids"
		],
		["boss_opening_damage"],
		"acquiring a Rule records it in CollectionState",
	)

	var epic_rng = ScriptedRNGScript.new([0.0, 0.5, 0.1, 0.5, 0.2, 0.5, 0.99])
	var epic = generator.generate(
		"m11-epic-no-rule-roll",
		source["equipment_repository"].get_template("helmet"),
		30,
		EquipmentRarityScript.EPIC,
		epic_rng,
	)
	assert_true(epic != null, "non-Legendary fixture generates")
	assert_equal(
		epic_rng.call_count,
		6,
		"non-Legendary consumes ordinary affix rolls only",
	)
	if epic != null:
		assert_equal(epic.legendary_rule_id, "", "non-Legendary owns no Rule")
		assert_false(epic.locked, "non-Legendary defaults to unlocked")
	assert_equal(
		runtime["collection_state"].to_dictionary()[
			"discovered_legendary_rule_ids"
		],
		["boss_opening_damage"],
		"non-Legendary generation does not change CollectionState",
	)

	assert_true(runtime["inventory"].add_item(legendary), "Legendary enters Inventory")
	var manager = EquipmentManagerScript.new(
		{
			"inventory": runtime["inventory"],
			"loadout": runtime["loadout"],
			"equipment_repository": source["equipment_repository"],
		}
	)
	assert_true(manager.equip(legendary_id), "Legendary transfers to Loadout")
	var serial_before: int = int(
		runtime["equipment_instance_serial"].next_serial_snapshot()
	)
	var build: Dictionary = source["service"].build_save_data(runtime, 1700000300)
	assert_true(build.get("success", false), "new Legendary produces a valid Save v3")
	if not bool(build.get("success", false)):
		return

	var target: Dictionary = factory.create(false)
	assert_equal(target.get("error", "missing"), "", "Rule ownership restore target initializes")
	if not String(target.get("error", "")).is_empty():
		return
	var restore: Dictionary = target["service"].restore_data(
		build["data"], target["runtime"]
	)
	assert_true(restore.get("success", false), "Legendary Save v3 restores")
	if bool(restore.get("success", false)):
		var restored = target["runtime"]["loadout"].get_item(EquipmentSlotScript.RING)
		assert_true(restored != null, "Loadout ownership is preserved")
		if restored != null:
			assert_equal(restored.instance_id, legendary_id, "Equipment identity is preserved")
			assert_equal(
				restored.legendary_rule_id,
				legendary.legendary_rule_id,
				"Legendary Rule identity is restored, never rerolled",
			)
			assert_equal(restored.locked, legendary.locked, "lock fact is restored")
		assert_false(
			target["runtime"]["inventory"].has_item(legendary_id),
			"one EquipmentInstance never gains duplicate Inventory ownership",
		)
		assert_equal(
			target["runtime"]["equipment_instance_serial"].next_serial_snapshot(),
			serial_before,
			"Save/Load does not drift the Equipment instance serial",
		)

	var locked_rng = ScriptedRNGScript.new(
		[0.0, 0.5, 0.1, 0.5, 0.2, 0.5, 0.3, 0.5, 0.1]
	)
	var locked_item = generator.generate(
		"m11-locked-salvage",
		source["equipment_repository"].get_template("weapon"),
		30,
		EquipmentRarityScript.LEGENDARY,
		locked_rng,
	)
	assert_true(locked_item != null, "locked salvage fixture generates")
	if locked_item == null:
		return
	assert_true(runtime["inventory"].add_item(locked_item), "locked fixture enters Inventory")
	var salvage = EquipmentSalvageServiceScript.new(
		{
			"inventory": runtime["inventory"],
			"loadout": runtime["loadout"],
			"wallet": runtime["wallet"],
			"equipment_repository": source["equipment_repository"],
		}
	)
	var salvage_result = salvage.salvage_one(locked_item.instance_id)
	assert_true(salvage_result.is_gameplay_rejection(), "locked item cannot be salvaged")
	assert_equal(
		salvage_result.error,
		EquipmentSalvageServiceScript.ERROR_ITEM_LOCKED,
		"locked salvage uses the stable safety rejection",
	)
	assert_true(
		runtime["inventory"].has_item(locked_item.instance_id),
		"locked salvage preserves Inventory ownership",
	)
