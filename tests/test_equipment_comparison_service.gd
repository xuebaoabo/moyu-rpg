extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const CultivationContributionCalculatorScript = preload(
	"res://scripts/cultivation/cultivation_contribution_calculator.gd"
)
const CultivationDomainStateScript = preload(
	"res://scripts/cultivation/cultivation_domain_state.gd"
)
const CultivationRulesScript = preload(
	"res://scripts/cultivation/cultivation_rules.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const EquipmentComparisonServiceScript = preload(
	"res://scripts/equipment/equipment_comparison_service.gd"
)
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

var _configs: Dictionary = {}
var _equipment_repository
var _affix_repository
var _aggregator
var _slot_enhancement_state
var _combat_math
var _comparison_combat_rng


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in [
		"core_stats",
		"progression",
		"resources",
		"reward_policy",
		"equipment",
		"equipment_slots",
		"affixes",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
		"cultivation_domain",
		"alchemy",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	_slot_enhancement_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository,
		_affix_repository,
		_slot_enhancement_state,
	)
	_combat_math = CombatMathScript.new(_configs["core_stats"])
	assert_true(_equipment_repository.is_valid(), "comparison equipment Repository initializes")
	assert_true(_affix_repository.is_valid(), "comparison Affix Repository initializes")
	assert_true(_aggregator.is_valid(), "comparison aggregator initializes")
	_test_empty_slot_preview_uses_formal_math()
	_test_replacement_preview_is_detached()
	_test_current_and_preview_share_slot_enhancement_state()
	_test_current_and_preview_share_cultivation_contribution()
	_test_build_only_affix_keeps_battle_power_formula()
	_test_preview_is_pure_and_consumes_no_rng()
	_test_invalid_candidate_fails_without_mutation()


func _test_empty_slot_preview_uses_formal_math() -> void:
	var character = _new_character("warrior", 1)
	var loadout = EquipmentLoadoutScript.new()
	var service = _new_service(character, loadout)
	var candidate = _common_item(
		"preview-empty", "weapon", {"hp": 10.0, "atk": 5.0, "def": 2.0}
	)
	var result: Dictionary = service.preview(candidate)
	assert_true(service.is_valid(), "comparison service accepts formal dependencies")
	assert_false(result.is_empty(), "empty-slot candidate produces a preview")
	assert_equal(result["slot"], EquipmentSlotScript.WEAPON, "preview resolves the candidate slot")
	assert_equal(result["current_equipment"], null, "empty slot exposes no current equipment")
	assert_true(result["candidate_equipment"] == candidate, "preview retains the candidate identity")
	assert_true(loadout.is_empty(), "preview never equips into the real Loadout")

	var detached = EquipmentLoadoutScript.new()
	assert_true(
		detached._set_item_for_transfer(EquipmentSlotScript.WEAPON, candidate),
		"expected preview fixture equips only in a detached Loadout"
	)
	var expected_current := _final_stats(character, loadout)
	var expected_preview := _final_stats(character, detached)
	assert_equal(result["current_final_stats"], expected_current, "current FinalCombatStats use StatCalculator")
	assert_equal(result["preview_final_stats"], expected_preview, "preview FinalCombatStats use StatCalculator")
	for stat_id in ["hp", "atk", "def", "aps", "crit_rate", "crit_damage_multiplier", "penetration", "haste"]:
		assert_approx(
			float(result["stat_deltas"][stat_id]),
			float(expected_preview[stat_id]) - float(expected_current[stat_id]),
			"preview reports exact final-stat delta for %s" % stat_id
		)
	assert_approx(
		float(result["stat_deltas"]["hp"]),
		11.8,
		"+10 equipment HP previews as +11.8 after the warrior multiplier"
	)
	assert_approx(
		float(result["stat_deltas"]["atk"]),
		5.15,
		"+5 equipment ATK previews as +5.15 after the warrior multiplier"
	)
	assert_approx(
		float(result["stat_deltas"]["def"]),
		2.24,
		"+2 equipment DEF previews as +2.24 after the warrior multiplier"
	)
	assert_equal(
		result["current_battle_power"],
		_combat_math.battle_power(expected_current),
		"current BattlePower delegates to CombatMath"
	)
	assert_equal(
		result["preview_battle_power"],
		_combat_math.battle_power(expected_preview),
		"preview BattlePower delegates to CombatMath"
	)
	assert_equal(
		result["battle_power_delta"],
		int(result["preview_battle_power"]) - int(result["current_battle_power"]),
		"BattlePower delta is derived from the two formal values"
	)


func _test_replacement_preview_is_detached() -> void:
	var character = _new_character("warrior", 20)
	var loadout = EquipmentLoadoutScript.new()
	var current = _common_item("current-weapon", "weapon", {"atk": 2.0})
	var candidate = _common_item("candidate-weapon", "weapon", {"atk": 8.0})
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, current),
		"replacement fixture equips the current item"
	)
	var before := loadout.get_items_by_slot()
	var result: Dictionary = _new_service(character, loadout).preview(candidate)
	assert_false(result.is_empty(), "occupied-slot candidate produces a replacement preview")
	assert_true(result["current_equipment"] == current, "comparison returns the replaced equipment")
	assert_true(loadout.get_item(EquipmentSlotScript.WEAPON) == current, "real Loadout keeps the old item")
	assert_equal(loadout.get_items_by_slot(), before, "replacement preview leaves every real slot unchanged")
	assert_approx(
		float(result["stat_deltas"]["atk"]),
		float(result["preview_final_stats"]["atk"])
		- float(result["current_final_stats"]["atk"]),
		"replacement reports the net final ATK difference"
	)
	assert_true(float(result["stat_deltas"]["atk"]) > 0.0, "stronger replacement has a positive ATK delta")


func _test_current_and_preview_share_slot_enhancement_state() -> void:
	var character = _new_character("warrior", 1)
	character.slot_enhancement_levels["weapon"] = 50
	var loadout = EquipmentLoadoutScript.new()
	var current = _common_item("enhanced-current", "weapon", {"atk": 2.0})
	var candidate = _common_item("enhanced-candidate", "weapon", {"atk": 8.0})
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, current),
		"enhanced comparison current item equips",
	)
	var enhancement_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	for _level in range(10):
		assert_true(
			enhancement_state.advance_level(EquipmentSlotScript.WEAPON),
			"comparison weapon enhancement advances toward +10",
		)
	var aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository,
		_affix_repository,
		enhancement_state,
	)
	var service = _new_service(
		character, loadout, aggregator, enhancement_state
	)
	var state_before: Dictionary = enhancement_state.levels_snapshot()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	var result: Dictionary = service.preview(candidate)
	assert_true(service.is_valid(), "comparison accepts its aggregator's exact enhancement state")
	assert_false(result.is_empty(), "+10 comparison produces a formal preview")
	assert_approx(
		float(result["stat_deltas"]["atk"]),
		(8.0 - 2.0) * 1.25 * 1.03,
		"current and candidate both use the same slot's +10 multiplier",
	)
	assert_equal(
		enhancement_state.levels_snapshot(),
		state_before,
		"comparison does not mutate SlotEnhancementState",
	)
	assert_equal(
		loadout.get_items_by_slot(),
		loadout_before,
		"enhanced detached preview leaves the real Loadout unchanged",
	)
	assert_equal(
		character.slot_enhancement_levels["weapon"],
		50,
		"legacy CharacterState enhancement remains ignored by comparison",
	)
	var different_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	assert_false(
		_new_service(character, loadout, aggregator, different_state).is_valid(),
		"comparison rejects an enhancement state different from its aggregator",
	)


func _test_current_and_preview_share_cultivation_contribution() -> void:
	var character = _new_character("warrior", 1)
	var loadout = EquipmentLoadoutScript.new()
	var cultivation = CultivationDomainStateScript.new(
		_configs["cultivation_domain"], _configs["alchemy"]
	)
	var cultivation_state: Dictionary = cultivation.to_dictionary()
	cultivation_state["pill_consumed_counts"]["body_tempering_pill"] = 2
	assert_true(cultivation.restore_snapshot(cultivation_state), "comparison cultivation fixture restores")
	var rules = CultivationRulesScript.new(
		_configs["cultivation_domain"],
		_configs["alchemy"],
		_configs["progression"],
	)
	var calculator = CultivationContributionCalculatorScript.new(rules)
	var contribution: Dictionary = calculator.calculate(cultivation_state)
	var service = _new_service(
		character,
		loadout,
		null,
		null,
		cultivation,
		calculator,
	)
	var candidate = _common_item("cultivation-preview", "weapon", {"hp": 10.0})
	var result: Dictionary = service.preview(candidate)
	assert_false(result.is_empty(), "cultivation-aware comparison produces preview")
	var preview_loadout = EquipmentLoadoutScript.new()
	assert_true(preview_loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, candidate), "cultivation expected preview equips detached candidate")
	var expected_current := StatCalculator.calculate(
		character,
		_configs["core_stats"],
		_configs["professions"],
		_aggregator.aggregate(loadout),
		contribution,
	)
	var expected_preview := StatCalculator.calculate(
		character,
		_configs["core_stats"],
		_configs["professions"],
		_aggregator.aggregate(preview_loadout),
		contribution,
	)
	assert_equal(result["current_final_stats"], expected_current, "M9 current uses formal cultivation contribution")
	assert_equal(result["preview_final_stats"], expected_preview, "M9 preview uses the same formal cultivation contribution")
	assert_approx(result["stat_deltas"]["hp"], 12.036, "candidate HP delta includes the shared cultivation layer on both sides")


func _test_build_only_affix_keeps_battle_power_formula() -> void:
	var character = _new_character("", 1)
	var loadout = EquipmentLoadoutScript.new()
	var affixes: Array[Dictionary] = [_affix("boss_damage", 0.05)]
	var candidate = EquipmentInstanceScript.new(
		"build-only",
		"weapon",
		1,
		EquipmentRarityScript.RARE,
		{},
		affixes
	)
	var result: Dictionary = _new_service(character, loadout).preview(candidate)
	assert_false(result.is_empty(), "valid build-only Affix produces a preview")
	assert_approx(
		float(result["build_modifier_deltas"]["boss_damage_multiplier"]),
		0.05,
		"comparison exposes the boss-damage build delta"
	)
	assert_equal(
		result["preview_battle_power"],
		result["current_battle_power"],
		"build-only Affix does not alter the existing BattlePower formula"
	)
	assert_equal(result["battle_power_delta"], 0, "build-only BattlePower delta remains zero")


func _test_preview_is_pure_and_consumes_no_rng() -> void:
	var character = _new_character("ranger", 20)
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var current = _common_item("pure-current", "helmet", {"hp": 5.0})
	var candidate = _common_item("pure-candidate", "weapon", {"atk": 4.0})
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.HELMET, current),
		"purity fixture equips an unrelated current item"
	)
	assert_true(inventory.add_item(candidate), "purity fixture stores candidate in Inventory")
	var session_rng = ScriptedSeedRNGScript.new([101])
	_comparison_combat_rng = ScriptedRNGScript.new(
		[0.25, 0.75, 0.50, 0.10], 101
	)
	var session = BattleSessionControllerScript.new(
		{
			"character_state": character,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_runtime": _configs["combat_runtime"],
			"session_runtime": _configs["session_runtime"],
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"enemy_factory": EnemyFactoryScript.new(_configs["combat_runtime"]),
			"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
			"session_rng": session_rng,
			"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(
				_configs
			),
			"combat_rng_factory": Callable(self, "_create_comparison_combat_rng"),
			"equipment_loadout": loadout,
			"equipment_stat_aggregator": _aggregator,
			"slot_enhancement_state": _slot_enhancement_state,
		}
	)
	assert_true(session.start_auto_battle(), "purity fixture starts a real battle snapshot")
	var loot_rng = ScriptedSeedRNGScript.new([303])
	var character_before: Dictionary = character.to_dictionary()
	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	var session_before: Dictionary = session.get_state()
	var combat_before: Dictionary = session.get_current_combat_state()
	var session_rng_calls_before: int = session_rng.call_count
	var combat_rng_calls_before: int = _comparison_combat_rng.call_count
	var result: Dictionary = _new_service(character, loadout).preview(candidate)
	assert_false(result.is_empty(), "pure comparison succeeds")
	assert_equal(character.to_dictionary(), character_before, "comparison does not mutate CharacterState")
	assert_equal(inventory.get_items(), inventory_before, "comparison does not mutate Inventory or its order")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "comparison does not mutate Loadout ownership")
	assert_equal(session.get_state(), session_before, "comparison does not mutate BattleSession state")
	assert_equal(session.get_current_combat_state(), combat_before, "comparison does not mutate current CombatState")
	assert_equal(session_rng.call_count, session_rng_calls_before, "comparison consumes no Session RNG")
	assert_equal(_comparison_combat_rng.call_count, combat_rng_calls_before, "comparison consumes no Combat RNG")
	assert_equal(loot_rng.call_count, 0, "comparison consumes no Loot RNG")


func _test_invalid_candidate_fails_without_mutation() -> void:
	var character = _new_character("warrior", 1)
	var loadout = EquipmentLoadoutScript.new()
	var before := loadout.get_items_by_slot()
	var invalid = _common_item("invalid-preview", "unknown-template", {"atk": 1.0})
	var service = _new_service(character, loadout)
	var result: Dictionary = service.preview(invalid)
	assert_true(result.is_empty(), "unknown candidate Template is rejected")
	assert_contains(service.get_last_error(), "unknown Template", "comparison exposes an actionable validation error")
	assert_equal(loadout.get_items_by_slot(), before, "failed comparison leaves the real Loadout unchanged")


func _new_service(
	character,
	loadout,
	aggregator = null,
	slot_enhancement_state = null,
	cultivation_state = null,
	cultivation_contribution_calculator = null,
):
	if aggregator == null:
		aggregator = _aggregator
	if slot_enhancement_state == null:
		slot_enhancement_state = _slot_enhancement_state
	return EquipmentComparisonServiceScript.new(
		{
			"character_state": character,
			"equipment_loadout": loadout,
			"equipment_repository": _equipment_repository,
			"affix_repository": _affix_repository,
			"equipment_stat_aggregator": aggregator,
			"slot_enhancement_state": slot_enhancement_state,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_math": _combat_math,
			"cultivation_state": cultivation_state,
			"cultivation_contribution_calculator": cultivation_contribution_calculator,
		}
	)


func _new_character(profession_id: String, profession_level: int):
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		profession_id
	)
	if not profession_id.is_empty():
		character.set_active_profession_progress(profession_level, 0)
	return character


func _common_item(instance_id: String, template_id: String, main_stats: Dictionary):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		EquipmentRarityScript.COMMON,
		main_stats,
		[]
	)


func _affix(affix_id: String, value: float) -> Dictionary:
	var definition: Dictionary = _affix_repository.get_affix(affix_id)
	return {
		"affix_id": affix_id,
		"tier_id": "t1",
		"value_kind": String(definition["value_kind"]),
		"value": value,
	}


func _final_stats(character, loadout) -> Dictionary:
	return StatCalculator.calculate(
		character,
		_configs["core_stats"],
		_configs["professions"],
		_aggregator.aggregate(loadout)
	)


func _create_comparison_combat_rng(_seed_value: int):
	return _comparison_combat_rng
