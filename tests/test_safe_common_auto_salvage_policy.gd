extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const SafeCommonPolicyScript = preload(
	"res://scripts/equipment/safe_common_auto_salvage_policy.gd"
)

var _repository
var _policy


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_repository = EquipmentRepositoryScript.new(
		balance.get_config("equipment"), balance.get_config("equipment_slots")
	)
	_policy = SafeCommonPolicyScript.new(_repository)
	assert_true(_repository.is_valid(), _repository.get_error_report())
	assert_true(_policy.is_valid(), "formal Safe Common policy is valid")
	if not _policy.is_valid():
		return

	_test_dominated_common_is_eligible_without_mutation_or_rng()
	_test_higher_main_stat_and_empty_slot_are_kept()
	_test_rare_plus_is_always_kept()
	_test_uncertain_state_is_kept()
	_test_newly_collected_and_ownership_guards()


func _test_dominated_common_is_eligible_without_mutation_or_rng() -> void:
	var candidate = _item(
		"candidate-dominated",
		"weapon",
		EquipmentRarityScript.COMMON,
		{"atk": 9.0, "hp": 0.0, "def": 0.0},
	)
	var equipped = _item(
		"equipped-dominates",
		"weapon",
		EquipmentRarityScript.EPIC,
		{"atk": 10.0, "hp": 0.0, "def": 0.0},
	)
	var candidate_before: Dictionary = candidate.to_dictionary()
	var equipped_before: Dictionary = equipped.to_dictionary()
	var unrelated_rng = CountingSeedRNGScript.new(1001)
	var evaluation = _policy.evaluate(candidate, equipped, true, true)
	assert_true(evaluation.should_salvage, "dominated Common is eligible")
	assert_equal(evaluation.reason, "eligible", "eligible decision has a stable reason")
	assert_equal(evaluation.slot_id, "weapon", "policy resolves the formal candidate slot")
	assert_equal(candidate.to_dictionary(), candidate_before, "policy does not mutate candidate")
	assert_equal(equipped.to_dictionary(), equipped_before, "policy does not mutate equipped item")
	assert_equal(unrelated_rng.call_count, 0, "policy consumes no RNG")
	var snapshot: Dictionary = evaluation.to_dictionary()
	snapshot["reason"] = "mutated"
	assert_equal(evaluation.reason, "eligible", "evaluation snapshot is isolated")


func _test_higher_main_stat_and_empty_slot_are_kept() -> void:
	var equipped = _item(
		"equipped-weapon",
		"weapon",
		EquipmentRarityScript.LEGENDARY,
		{"atk": 10.0, "hp": 4.0, "def": 2.0},
	)
	var higher = _item(
		"candidate-higher",
		"weapon",
		EquipmentRarityScript.COMMON,
		{"atk": 9.0, "hp": 5.0, "def": 2.0},
	)
	var higher_evaluation = _policy.evaluate(higher, equipped, true, true)
	assert_false(higher_evaluation.should_salvage, "one higher raw main stat keeps Common")
	assert_equal(
		higher_evaluation.reason,
		"candidate_main_stat_higher",
		"higher raw main stat has a stable keep reason",
	)
	var empty_evaluation = _policy.evaluate(higher, null, true, true)
	assert_false(empty_evaluation.should_salvage, "empty slot keeps new Common")
	assert_equal(empty_evaluation.reason, "empty_slot", "empty slot keep reason is stable")


func _test_rare_plus_is_always_kept() -> void:
	var equipped = _item(
		"rarity-equipped",
		"ring",
		EquipmentRarityScript.COMMON,
		{"atk": 100.0, "hp": 100.0, "def": 100.0},
	)
	for rarity in [
		EquipmentRarityScript.RARE,
		EquipmentRarityScript.EPIC,
		EquipmentRarityScript.LEGENDARY,
	]:
		var candidate = _item(
			"rarity-%d" % rarity,
			"ring",
			rarity,
			{"atk": 1.0, "hp": 0.0, "def": 0.0},
		)
		var evaluation = _policy.evaluate(candidate, equipped, true, true)
		assert_false(evaluation.should_salvage, "Rare+ rarity %d is kept" % rarity)
		assert_equal(evaluation.reason, "not_common", "Rare+ uses the formal keep reason")


func _test_uncertain_state_is_kept() -> void:
	var equipped = _item(
		"uncertain-equipped",
		"helmet",
		EquipmentRarityScript.RARE,
		{"atk": 0.0, "hp": 20.0, "def": 2.0},
	)
	var missing_stats = _item(
		"missing-stats",
		"helmet",
		EquipmentRarityScript.COMMON,
		{"atk": 0.0, "hp": 10.0},
	)
	var missing_evaluation = _policy.evaluate(missing_stats, equipped, true, true)
	assert_false(missing_evaluation.should_salvage, "missing raw main stat is kept")
	assert_equal(missing_evaluation.reason, "main_stats_uncertain", "missing stat is explicit")

	var unknown_template = _item(
		"unknown-template",
		"unknown",
		EquipmentRarityScript.COMMON,
		{"atk": 0.0, "hp": 1.0, "def": 0.0},
	)
	assert_false(
		_policy.evaluate(unknown_template, equipped, true, true).should_salvage,
		"unknown candidate template is kept",
	)

	var wrong_slot_equipped = _item(
		"wrong-slot-equipped",
		"weapon",
		EquipmentRarityScript.COMMON,
		{"atk": 100.0, "hp": 100.0, "def": 100.0},
	)
	var slot_mismatch = _policy.evaluate(
		_item(
			"helmet-candidate",
			"helmet",
			EquipmentRarityScript.COMMON,
			{"atk": 0.0, "hp": 1.0, "def": 0.0},
		),
		wrong_slot_equipped,
		true,
		true,
	)
	assert_false(slot_mismatch.should_salvage, "slot mismatch is kept")
	assert_equal(slot_mismatch.reason, "slot_mismatch", "slot mismatch is explicit")


func _test_newly_collected_and_ownership_guards() -> void:
	var candidate = _item(
		"guard-candidate",
		"talisman",
		EquipmentRarityScript.COMMON,
		{"atk": 1.0, "hp": 1.0, "def": 1.0},
	)
	var equipped = _item(
		"guard-equipped",
		"talisman",
		EquipmentRarityScript.RARE,
		{"atk": 2.0, "hp": 2.0, "def": 2.0},
	)
	var historical = _policy.evaluate(candidate, equipped, false, true)
	assert_false(historical.should_salvage, "non-new candidate is kept")
	assert_equal(historical.reason, "not_newly_collected", "historical guard is explicit")
	var ownership = _policy.evaluate(candidate, equipped, true, false)
	assert_false(ownership.should_salvage, "uncertain Inventory ownership is kept")
	assert_equal(ownership.reason, "ownership_uncertain", "ownership guard is explicit")


func _item(
	instance_id: String, template_id: String, rarity: int, main_stats: Dictionary
):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		rarity,
		main_stats,
		[],
	)
