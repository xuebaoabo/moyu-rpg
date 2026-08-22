extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)

var _configs: Dictionary = {}


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	for config_id in ["core_stats", "progression", "equipment_slots"]:
		_configs[config_id] = repository.get_config(config_id)
	_test_formal_defaults_and_advancement()
	_test_snapshot_isolation_and_restore_validation()
	_test_invalid_configuration()
	_test_character_state_legacy_boundary()


func _test_formal_defaults_and_advancement() -> void:
	var state = SlotEnhancementStateScript.new(_configs["equipment_slots"])
	assert_true(state.is_valid(), "formal equipment slots create a valid enhancement state")
	assert_equal(
		state.get_level_bounds(),
		{"minimum": 0, "maximum": 50},
		"enhancement state reads the configured level range",
	)
	var snapshot: Dictionary = state.levels_snapshot()
	assert_equal(snapshot.size(), 8, "enhancement state owns all eight formal slots")
	for slot in EquipmentSlotScript.all_values():
		var slot_id := EquipmentSlotScript.to_id(slot)
		assert_true(snapshot.has(slot_id), "%s has a stable snapshot key" % slot_id)
		assert_equal(state.get_level(slot), 0, "%s defaults to +0" % slot_id)

	assert_true(
		state.can_advance_level(EquipmentSlotScript.WEAPON),
		"a +0 formal slot can advance",
	)
	assert_true(
		state.advance_level(EquipmentSlotScript.WEAPON),
		"the production mutation gateway advances exactly one level",
	)
	assert_equal(
		state.get_level(EquipmentSlotScript.WEAPON),
		1,
		"one advancement changes +0 to +1",
	)
	assert_equal(
		state.get_level(EquipmentSlotScript.INVALID),
		SlotEnhancementStateScript.INVALID_LEVEL,
		"invalid slots do not expose a level",
	)
	assert_false(
		state.advance_level(EquipmentSlotScript.INVALID),
		"invalid slots cannot mutate enhancement state",
	)
	assert_equal(
		state.get_last_error(),
		SlotEnhancementStateScript.ERROR_INVALID_SLOT,
		"invalid slot mutation reports a stable error",
	)


func _test_snapshot_isolation_and_restore_validation() -> void:
	var state = SlotEnhancementStateScript.new(_configs["equipment_slots"])
	var isolated_snapshot: Dictionary = state.levels_snapshot()
	isolated_snapshot["weapon"] = 40
	assert_equal(
		state.get_level(EquipmentSlotScript.WEAPON),
		0,
		"mutating a snapshot cannot change production state",
	)

	var valid_restore := state.levels_snapshot()
	valid_restore["weapon"] = 50
	valid_restore["ring"] = 12
	assert_true(state._restore_levels(valid_restore), "a complete legal snapshot can be restored")
	assert_equal(state.get_level(EquipmentSlotScript.WEAPON), 50, "restore applies legal cap level")
	assert_equal(state.get_level(EquipmentSlotScript.RING), 12, "restore applies each legal slot level")
	assert_false(
		state.can_advance_level(EquipmentSlotScript.WEAPON),
		"a configured maximum-level slot cannot advance",
	)
	assert_false(
		state.advance_level(EquipmentSlotScript.WEAPON),
		"advancing beyond the configured maximum is rejected",
	)
	assert_equal(
		state.get_last_error(),
		SlotEnhancementStateScript.ERROR_MAXIMUM_LEVEL,
		"maximum-level rejection reports a stable error",
	)

	for invalid_snapshot in _invalid_snapshots(state.levels_snapshot()):
		var before: Dictionary = state.levels_snapshot()
		assert_false(
			state._restore_levels(invalid_snapshot),
			"invalid slot or level snapshots are rejected",
		)
		assert_equal(
			state.get_last_error(),
			SlotEnhancementStateScript.ERROR_INVALID_SNAPSHOT,
			"invalid restore reports a stable error",
		)
		assert_equal(
			state.levels_snapshot(),
			before,
			"invalid restore preserves every slot level",
		)


func _test_invalid_configuration() -> void:
	var reversed_range: Dictionary = _configs["equipment_slots"].duplicate(true)
	(reversed_range["enhancement"] as Dictionary)["minimum_level"] = 51
	var reversed_state = SlotEnhancementStateScript.new(reversed_range)
	assert_false(reversed_state.is_valid(), "reversed enhancement level range is invalid")
	assert_true(reversed_state.levels_snapshot().is_empty(), "invalid state exposes no snapshot")
	assert_false(
		reversed_state.advance_level(EquipmentSlotScript.WEAPON),
		"invalid configuration cannot mutate state",
	)
	assert_equal(
		reversed_state.get_last_error(),
		SlotEnhancementStateScript.ERROR_INVALID_CONFIG,
		"invalid configuration reports a stable mutation error",
	)

	var missing_slot: Dictionary = _configs["equipment_slots"].duplicate(true)
	(missing_slot["slots"] as Array).pop_back()
	assert_false(
		SlotEnhancementStateScript.new(missing_slot).is_valid(),
		"missing formal slot configuration is rejected",
	)

	var isolated_config: Dictionary = _configs["equipment_slots"].duplicate(true)
	var isolated_state = SlotEnhancementStateScript.new(isolated_config)
	(isolated_config["enhancement"] as Dictionary)["maximum_level"] = 1
	assert_equal(
		isolated_state.get_level_bounds().get("maximum"),
		50,
		"state does not retain mutable configuration references",
	)


func _test_character_state_legacy_boundary() -> void:
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	var enhancement_state = SlotEnhancementStateScript.new(_configs["equipment_slots"])
	character.slot_enhancement_levels["weapon"] = 40
	assert_equal(
		enhancement_state.get_level(EquipmentSlotScript.WEAPON),
		0,
		"CharacterState legacy placeholder cannot change production enhancement truth",
	)
	assert_true(
		enhancement_state.advance_level(EquipmentSlotScript.WEAPON),
		"independent production enhancement can advance",
	)
	assert_equal(
		character.slot_enhancement_levels["weapon"],
		40,
		"production enhancement does not synchronize back to the legacy placeholder",
	)


func _invalid_snapshots(valid_snapshot: Dictionary) -> Array[Dictionary]:
	var missing_slot := valid_snapshot.duplicate(true)
	missing_slot.erase("talisman")
	var unknown_slot := valid_snapshot.duplicate(true)
	unknown_slot["belt"] = 0
	unknown_slot.erase("talisman")
	var below_minimum := valid_snapshot.duplicate(true)
	below_minimum["weapon"] = -1
	var above_maximum := valid_snapshot.duplicate(true)
	above_maximum["weapon"] = 51
	var fractional_level := valid_snapshot.duplicate(true)
	fractional_level["weapon"] = 1.0
	return [missing_slot, unknown_slot, below_minimum, above_maximum, fractional_level]
