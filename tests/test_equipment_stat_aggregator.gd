extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentLoadoutSourceScript = preload(
	"res://tests/support/equipment_loadout_source.gd"
)
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const FailingSlotEnhancementStateScript = preload(
	"res://tests/support/failing_slot_enhancement_state.gd"
)
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)

const CONTRIBUTION_FIELD_BY_AFFIX_ID := {
	"attack_percent": "attack_percent",
	"hp_percent": "hp_percent",
	"defense_percent": "defense_percent",
	"crit_rate": "crit_rate",
	"crit_damage": "crit_damage",
	"attack_speed_percent": "attack_speed_percent",
	"penetration_flat": "penetration_flat",
	"haste": "haste",
	"basic_attack_damage": "basic_attack_damage",
	"skill_damage": "skill_damage",
	"boss_damage": "boss_damage",
	"burn_damage": "burn_damage",
	"full_hp_damage": "full_hp_damage",
	"low_hp_damage": "low_hp_damage",
	"crit_heal": "crit_heal_max_hp_ratio",
}

var _equipment_repository
var _affix_repository
var _aggregator
var _equipment_slots_config: Dictionary = {}
var _slot_enhancement_state


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_equipment_repository = EquipmentRepositoryScript.new(
		balance.get_config("equipment"), balance.get_config("equipment_slots")
	)
	_equipment_slots_config = balance.get_config("equipment_slots")
	_affix_repository = AffixRepositoryScript.new(balance.get_config("affixes"))
	_slot_enhancement_state = SlotEnhancementStateScript.new(
		_equipment_slots_config
	)
	_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository,
		_affix_repository,
		_slot_enhancement_state,
	)
	assert_true(_equipment_repository.is_valid(), _equipment_repository.get_error_report())
	assert_true(_affix_repository.is_valid(), _affix_repository.get_error_report())
	assert_true(_aggregator.is_valid(), "formal repositories create a valid aggregator")
	if not _aggregator.is_valid():
		return
	_test_empty_loadout()
	_test_main_stat_aggregation()
	_test_slot_enhancement_multiplies_only_main_stats()
	_test_all_ordinary_affixes_and_additive_merge()
	_test_invalid_equipment_instances()
	_test_repository_mechanic_parameters()
	_test_loadout_shape_and_ownership_validation()
	_test_invalid_slot_enhancement_state_is_not_treated_as_zero()
	_test_deterministic_zero_rng_behavior()


func _test_empty_loadout() -> void:
	var contribution: Dictionary = _aggregator.aggregate(EquipmentLoadoutScript.new())
	assert_equal(
		contribution,
		EquipmentStatAggregatorScript.empty_contribution(),
		"empty Loadout produces the complete zero contribution"
	)
	assert_equal(_aggregator.get_last_error(), "", "empty Loadout has no aggregation error")


func _test_main_stat_aggregation() -> void:
	var single_loadout = EquipmentLoadoutScript.new()
	var single = _new_item(
		"single-main",
		"weapon",
		{"hp": 1.23456789, "atk": 2.34567891, "def": 0.45678912}
	)
	assert_true(
		single_loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, single),
		"single main-stat fixture equips"
	)
	var single_contribution: Dictionary = _aggregator.aggregate(single_loadout)
	assert_approx(single_contribution["flat_hp"], 1.23456789, "single flat HP is preserved")
	assert_approx(single_contribution["flat_atk"], 2.34567891, "single flat ATK is preserved")
	assert_approx(single_contribution["flat_def"], 0.45678912, "single flat DEF is preserved")
	assert_true(
		absf(float(single_contribution["flat_atk"]) - 2.0) > 0.3,
		"main stats are not rounded during aggregation"
	)

	var all_slots = EquipmentLoadoutScript.new()
	var expected_hp := 0.0
	var expected_atk := 0.0
	var expected_def := 0.0
	for slot in EquipmentSlotScript.all_values():
		var slot_id := EquipmentSlotScript.to_id(slot)
		var offset := float(slot + 1)
		var main_stats := {
			"hp": offset + 0.11,
			"atk": offset + 0.22,
			"def": offset + 0.33,
		}
		expected_hp += float(main_stats["hp"])
		expected_atk += float(main_stats["atk"])
		expected_def += float(main_stats["def"])
		assert_true(
			all_slots._set_item_for_transfer(
				slot, _new_item("all-%s" % slot_id, slot_id, main_stats)
			),
			"%s main-stat fixture equips" % slot_id
		)
	var all_contribution: Dictionary = _aggregator.aggregate(all_slots)
	assert_approx(all_contribution["flat_hp"], expected_hp, "eight-slot HP aggregates")
	assert_approx(all_contribution["flat_atk"], expected_atk, "eight-slot ATK aggregates")
	assert_approx(all_contribution["flat_def"], expected_def, "eight-slot DEF aggregates")


func _test_slot_enhancement_multiplies_only_main_stats() -> void:
	var enhancement_state = SlotEnhancementStateScript.new(
		_equipment_slots_config
	)
	_advance_slot_to(enhancement_state, EquipmentSlotScript.WEAPON, 1)
	_advance_slot_to(enhancement_state, EquipmentSlotScript.HELMET, 10)
	_advance_slot_to(enhancement_state, EquipmentSlotScript.RING, 50)
	var aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository,
		_affix_repository,
		enhancement_state,
	)
	assert_true(aggregator.is_valid(), "legal multi-slot enhancement state initializes")
	var loadout = EquipmentLoadoutScript.new()
	var weapon_affixes: Array[Dictionary] = [
		_affix("attack_percent", 0.05)
	]
	assert_true(
		loadout._set_item_for_transfer(
			EquipmentSlotScript.WEAPON,
			_new_item(
				"enhanced-weapon",
				"weapon",
				{"atk": 10.0},
				weapon_affixes,
				EquipmentRarityScript.RARE,
			)
		),
		"+1 enhanced weapon fixture equips",
	)
	assert_true(
		loadout._set_item_for_transfer(
			EquipmentSlotScript.HELMET,
			_new_item("enhanced-helmet", "helmet", {"hp": 20.0}),
		),
		"+10 enhanced helmet fixture equips",
	)
	assert_true(
		loadout._set_item_for_transfer(
			EquipmentSlotScript.BOOTS,
			_new_item("baseline-boots", "boots", {"def": 4.0}),
		),
		"+0 boots fixture equips",
	)
	var state_before: Dictionary = enhancement_state.levels_snapshot()
	var contribution: Dictionary = aggregator.aggregate(loadout)
	assert_approx(
		contribution["flat_atk"],
		10.2,
		"+1 weapon applies the configured 1.02 multiplier to main ATK",
	)
	assert_approx(
		contribution["flat_hp"],
		25.0,
		"+10 helmet includes the first interval bonus and applies 1.25 to main HP",
	)
	assert_approx(
		contribution["flat_def"],
		4.0,
		"+0 boots remain byte-compatible with the M3 flat-stat baseline",
	)
	assert_approx(
		contribution["attack_percent"],
		0.05,
		"ordinary Affix value is not multiplied by slot enhancement",
	)
	assert_equal(
		enhancement_state.levels_snapshot(),
		state_before,
		"aggregation does not mutate the shared SlotEnhancementState",
	)
	assert_approx(
		contribution["flat_atk"],
		10.0 * 1.02,
		"each occupied slot uses only its own enhancement level",
	)
	assert_equal(
		loadout.get_item(EquipmentSlotScript.RING),
		null,
		"the +50 ring slot remains empty",
	)
	assert_approx(
		contribution["flat_hp"],
		20.0 * 1.25,
		"an enhanced empty slot creates no phantom equipment contribution",
	)


func _test_all_ordinary_affixes_and_additive_merge() -> void:
	var loadout = EquipmentLoadoutScript.new()
	var affix_ids: Array[String] = []
	for affix_id_value in EquipmentStatAggregatorScript.ORDINARY_AFFIX_IDS:
		affix_ids.append(String(affix_id_value))
	var expected_by_field: Dictionary = {}
	var group_sizes := [4, 4, 4, 3]
	var slot_ids := ["weapon", "helmet", "chest", "gloves"]
	var affix_index := 0
	for group_index in range(group_sizes.size()):
		var affixes: Array[Dictionary] = []
		for _group_item in range(group_sizes[group_index]):
			var affix_id := affix_ids[affix_index]
			var value_range: Dictionary = _affix_repository.get_value_range(affix_id, "t1")
			var value := float(value_range["minimum"])
			affixes.append(_affix(affix_id, value))
			var field := String(CONTRIBUTION_FIELD_BY_AFFIX_ID[affix_id])
			expected_by_field[field] = float(expected_by_field.get(field, 0.0)) + value
			affix_index += 1
		var rarity := (
			EquipmentRarityScript.LEGENDARY
			if affixes.size() == 4
			else EquipmentRarityScript.EPIC
		)
		var slot_id := String(slot_ids[group_index])
		var template = _equipment_repository.get_template(slot_id)
		assert_true(
			loadout._set_item_for_transfer(
				int(template.slot),
				_new_item(
					"ordinary-%s" % slot_id,
					slot_id,
					{},
					affixes,
					rarity
				)
			),
			"ordinary Affix group equips in %s" % slot_id
		)
	var contribution: Dictionary = _aggregator.aggregate(loadout)
	assert_equal(affix_index, 15, "all 15 ordinary Affix IDs enter aggregation")
	for affix_id in affix_ids:
		var field := String(CONTRIBUTION_FIELD_BY_AFFIX_ID[affix_id])
		assert_approx(
			float(contribution[field]),
			float(expected_by_field[field]),
			"%s maps to normalized contribution field %s" % [affix_id, field]
		)

	var additive_loadout = EquipmentLoadoutScript.new()
	var first_affixes: Array[Dictionary] = [_affix("attack_percent", 0.10)]
	var second_affixes: Array[Dictionary] = [_affix("attack_percent", 0.15)]
	assert_true(
		additive_loadout._set_item_for_transfer(
			EquipmentSlotScript.WEAPON,
			_new_item(
				"additive-a",
				"weapon",
				{},
				first_affixes,
				EquipmentRarityScript.RARE
			)
		),
		"first additive Affix fixture equips"
	)
	assert_true(
		additive_loadout._set_item_for_transfer(
			EquipmentSlotScript.RING,
			_new_item(
				"additive-b",
				"ring",
				{},
				second_affixes,
				EquipmentRarityScript.RARE
			)
		),
		"second additive Affix fixture equips"
	)
	assert_approx(
		_aggregator.aggregate(additive_loadout)["attack_percent"],
		0.25,
		"same Affix ID across equipment is summed before multiplication"
	)


func _test_invalid_equipment_instances() -> void:
	_assert_invalid_item(
		_new_item("unknown-template", "missing_template"),
		EquipmentSlotScript.WEAPON,
		"Unknown equipment template_id",
		"unknown Template is rejected"
	)
	_assert_invalid_item(
		_new_item("slot-mismatch", "weapon"),
		EquipmentSlotScript.HELMET,
		"Template requires",
		"Template slot mismatch is rejected"
	)
	var invalid_level = _new_item("invalid-level", "weapon")
	invalid_level.item_level = 0
	_assert_invalid_item(
		invalid_level,
		EquipmentSlotScript.WEAPON,
		"invalid ItemLevel",
		"ItemLevel below the formal range is rejected"
	)
	var uncovered_level = _new_item("uncovered-level", "weapon")
	uncovered_level.item_level = 55
	_assert_invalid_item(
		uncovered_level,
		EquipmentSlotScript.WEAPON,
		"invalid ItemLevel",
		"ItemLevel outside all formal Tiers is rejected"
	)
	var invalid_rarity = _new_item("invalid-rarity", "weapon")
	invalid_rarity.rarity = EquipmentRarityScript.INVALID
	_assert_invalid_item(
		invalid_rarity,
		EquipmentSlotScript.WEAPON,
		"invalid rarity",
		"unknown rarity is rejected"
	)

	var unknown_affixes: Array[Dictionary] = [
		{"affix_id": "unknown_affix", "tier_id": "t1", "value_kind": "ratio", "value": 0.1}
	]
	_assert_invalid_item(
		_new_item(
			"unknown-affix",
			"weapon",
			{},
			unknown_affixes,
			EquipmentRarityScript.RARE
		),
		EquipmentSlotScript.WEAPON,
		"unknown ordinary affix",
		"unknown ordinary Affix is rejected"
	)
	var legendary_rule_affixes: Array[Dictionary] = [
		{"affix_id": "burn_can_crit", "tier_id": "t1", "value_kind": "ratio", "value": 1.0}
	]
	_assert_invalid_item(
		_new_item(
			"legendary-rule",
			"weapon",
			{},
			legendary_rule_affixes,
			EquipmentRarityScript.RARE
		),
		EquipmentSlotScript.WEAPON,
		"unknown ordinary affix",
		"Legendary Rule Affix is rejected"
	)
	var duplicate_affixes: Array[Dictionary] = [
		_affix("attack_percent", 0.03),
		_affix("attack_percent", 0.04),
	]
	_assert_invalid_item(
		_new_item(
			"duplicate-affix",
			"weapon",
			{},
			duplicate_affixes,
			EquipmentRarityScript.RARE
		),
		EquipmentSlotScript.WEAPON,
		"duplicate affix_id",
		"duplicate Affix ID on one item is rejected"
	)
	var kind_mismatch: Array[Dictionary] = [_affix("attack_percent", 0.03)]
	kind_mismatch[0]["value_kind"] = "flat"
	_assert_invalid_item(
		_new_item(
			"kind-mismatch",
			"weapon",
			{},
			kind_mismatch,
			EquipmentRarityScript.RARE
		),
		EquipmentSlotScript.WEAPON,
		"value_kind mismatch",
		"Affix value_kind mismatch is rejected"
	)
	var tier_mismatch: Array[Dictionary] = [_affix("attack_percent", 0.03, "t2")]
	_assert_invalid_item(
		_new_item(
			"tier-mismatch",
			"weapon",
			{},
			tier_mismatch,
			EquipmentRarityScript.RARE
		),
		EquipmentSlotScript.WEAPON,
		"Tier / ItemLevel mismatch",
		"Affix Tier must match EquipmentInstance ItemLevel"
	)
	var negative_affix: Array[Dictionary] = [_affix("attack_percent", -0.1)]
	_assert_invalid_item(
		_new_item(
			"negative-affix",
			"weapon",
			{},
			negative_affix,
			EquipmentRarityScript.RARE
		),
		EquipmentSlotScript.WEAPON,
		"invalid value",
		"negative Affix value is rejected"
	)
	var infinite_affix: Array[Dictionary] = [_affix("attack_percent", INF)]
	_assert_invalid_item(
		_new_item(
			"infinite-affix",
			"weapon",
			{},
			infinite_affix,
			EquipmentRarityScript.RARE
		),
		EquipmentSlotScript.WEAPON,
		"invalid value",
		"non-finite Affix value is rejected"
	)
	_assert_invalid_item(
		_new_item("unknown-main", "weapon", {"speed": 1.0}),
		EquipmentSlotScript.WEAPON,
		"unsupported main stat",
		"unsupported main_stats key is rejected"
	)
	_assert_invalid_item(
		_new_item("negative-main", "weapon", {"atk": -0.1}),
		EquipmentSlotScript.WEAPON,
		"invalid main stat",
		"negative main_stats value is rejected"
	)
	_assert_invalid_item(
		_new_item("nan-main", "weapon", {"atk": NAN}),
		EquipmentSlotScript.WEAPON,
		"invalid main stat",
		"non-finite main_stats value is rejected"
	)
	var wrong_count_affixes: Array[Dictionary] = [_affix("attack_percent", 0.03)]
	_assert_invalid_item(
		_new_item(
			"wrong-count",
			"weapon",
			{},
			wrong_count_affixes,
			EquipmentRarityScript.COMMON
		),
		EquipmentSlotScript.WEAPON,
		"invalid affix count",
		"rarity Affix-count invariant is validated"
	)


func _test_repository_mechanic_parameters() -> void:
	var low_hp_loadout = EquipmentLoadoutScript.new()
	var low_hp_affixes: Array[Dictionary] = [_affix("low_hp_damage", 0.07)]
	assert_true(
		low_hp_loadout._set_item_for_transfer(
			EquipmentSlotScript.WEAPON,
			_new_item(
				"low-hp",
				"weapon",
				{},
				low_hp_affixes,
				EquipmentRarityScript.RARE
			)
		),
		"low-HP fixture equips"
	)
	var low_hp_contribution: Dictionary = _aggregator.aggregate(low_hp_loadout)
	assert_approx(
		low_hp_contribution["low_hp_damage_activation_ratio"],
		float(_affix_repository.get_affix("low_hp_damage")["activation_hp_ratio"]),
		"low-HP threshold comes from AffixRepository"
	)

	var crit_heal_loadout = EquipmentLoadoutScript.new()
	var crit_heal_affixes: Array[Dictionary] = [_affix("crit_heal", 0.002)]
	assert_true(
		crit_heal_loadout._set_item_for_transfer(
			EquipmentSlotScript.WEAPON,
			_new_item(
				"crit-heal",
				"weapon",
				{},
				crit_heal_affixes,
				EquipmentRarityScript.RARE
			)
		),
		"crit-heal fixture equips"
	)
	var crit_heal_contribution: Dictionary = _aggregator.aggregate(crit_heal_loadout)
	assert_approx(
		crit_heal_contribution["crit_heal_internal_cooldown_seconds"],
		float(_affix_repository.get_affix("crit_heal")["internal_cooldown_seconds"]),
		"crit-heal ICD comes from AffixRepository"
	)


func _test_loadout_shape_and_ownership_validation() -> void:
	var valid_slots: Dictionary = EquipmentLoadoutScript.new().get_items_by_slot()
	valid_slots.erase(EquipmentSlotScript.TALISMAN)
	var missing_slot = EquipmentLoadoutSourceScript.new(valid_slots)
	assert_true(_aggregator.aggregate(missing_slot).is_empty(), "missing formal slot fails")
	assert_contains(
		_aggregator.get_last_error(),
		"missing slot",
		"missing formal slot reports a stable aggregation error"
	)
	var duplicate_item = _new_item("duplicate-owner", "weapon")
	var duplicate_slots: Dictionary = EquipmentLoadoutScript.new().get_items_by_slot()
	duplicate_slots[EquipmentSlotScript.WEAPON] = duplicate_item
	duplicate_slots[EquipmentSlotScript.HELMET] = duplicate_item
	var duplicate_loadout = EquipmentLoadoutSourceScript.new(duplicate_slots)
	assert_true(
		_aggregator.aggregate(duplicate_loadout).is_empty(),
		"duplicate Loadout ownership fails"
	)
	assert_contains(
		_aggregator.get_last_error(),
		"duplicate instance_id",
		"duplicate ownership reports the duplicated instance"
	)


func _test_invalid_slot_enhancement_state_is_not_treated_as_zero() -> void:
	var missing_state_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository, _affix_repository, null
	)
	assert_false(
		missing_state_aggregator.is_valid(),
		"missing SlotEnhancementState invalidates the aggregator",
	)
	assert_true(
		missing_state_aggregator.aggregate(EquipmentLoadoutScript.new()).is_empty(),
		"missing SlotEnhancementState never falls back to +0",
	)
	assert_contains(
		missing_state_aggregator.get_last_error(),
		"unavailable",
		"missing SlotEnhancementState reports an actionable error",
	)

	var missing_slot_state = FailingSlotEnhancementStateScript.new(
		_equipment_slots_config
	)
	missing_slot_state.erase_raw_slot(EquipmentSlotScript.WEAPON)
	var missing_slot_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository, _affix_repository, missing_slot_state
	)
	assert_false(
		missing_slot_aggregator.is_valid(),
		"SlotEnhancementState missing a formal slot invalidates aggregation",
	)
	assert_true(
		missing_slot_aggregator.aggregate(EquipmentLoadoutScript.new()).is_empty(),
		"missing enhancement slot cannot silently use +0",
	)

	var invalid_level_state = FailingSlotEnhancementStateScript.new(
		_equipment_slots_config
	)
	invalid_level_state.inject_raw_level(EquipmentSlotScript.WEAPON, 51)
	var invalid_level_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository, _affix_repository, invalid_level_state
	)
	assert_false(
		invalid_level_aggregator.is_valid(),
		"out-of-range enhancement level invalidates the aggregator",
	)
	assert_true(
		invalid_level_aggregator.aggregate(EquipmentLoadoutScript.new()).is_empty(),
		"out-of-range enhancement level cannot silently use +0",
	)
	assert_contains(
		invalid_level_aggregator.get_last_error(),
		"invalid slot level",
		"out-of-range enhancement level reports a stable validation error",
	)

func _test_deterministic_zero_rng_behavior() -> void:
	var loadout = EquipmentLoadoutScript.new()
	var affixes: Array[Dictionary] = [_affix("attack_percent", 0.05)]
	var item = _new_item(
		"deterministic",
		"weapon",
		{"atk": 6.123456789},
		affixes,
		EquipmentRarityScript.RARE
	)
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, item),
		"deterministic aggregation fixture equips"
	)
	var item_before: Dictionary = item.to_dictionary()
	var first: Dictionary = _aggregator.aggregate(loadout)
	var second: Dictionary = _aggregator.aggregate(loadout)
	assert_equal(first, second, "aggregation is deterministic and has no RNG input")
	assert_equal(item.to_dictionary(), item_before, "aggregation does not mutate fixed equipment rolls")


func _assert_invalid_item(
	item,
	slot: int,
	error_fragment: String,
	message: String
) -> void:
	var loadout = EquipmentLoadoutScript.new()
	assert_true(loadout._set_item_for_transfer(slot, item), "%s fixture enters Loadout" % message)
	assert_true(_aggregator.aggregate(loadout).is_empty(), message)
	assert_contains(_aggregator.get_last_error(), error_fragment, "%s reports reason" % message)


func _new_item(
	instance_id: String,
	template_id: String,
	main_stats: Dictionary = {},
	affixes: Array[Dictionary] = [],
	rarity: int = EquipmentRarityScript.COMMON,
	item_level: int = 1
):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		item_level,
		rarity,
		main_stats,
		affixes
	)


func _affix(
	affix_id: String, value: float, tier_id: String = "t1"
) -> Dictionary:
	var definition: Dictionary = _affix_repository.get_affix(affix_id)
	return {
		"affix_id": affix_id,
		"tier_id": tier_id,
		"value_kind": String(definition.get("value_kind", "ratio")),
		"value": value,
	}


func _advance_slot_to(state, slot: int, target_level: int) -> void:
	while int(state.get_level(slot)) < target_level:
		assert_true(
			state.advance_level(slot),
			"slot %s advances to +%d"
			% [EquipmentSlotScript.to_id(slot), int(state.get_level(slot)) + 1],
		)
