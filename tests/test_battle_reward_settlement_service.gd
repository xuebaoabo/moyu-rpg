extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleRewardResolverScript = preload(
	"res://scripts/reward/battle_reward_resolver.gd"
)
const BattleRewardSettlementServiceScript = preload(
	"res://scripts/reward/battle_reward_settlement_service.gd"
)
const CharacterProgressionServiceScript = preload(
	"res://scripts/reward/character_progression_service.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const FailingCharacterStateScript = preload(
	"res://tests/support/failing_character_state.gd"
)
const FailingProfessionStateScript = preload(
	"res://tests/support/failing_profession_state.gd"
)
const FailingResourceWalletScript = preload(
	"res://tests/support/failing_resource_wallet.gd"
)
const ProgressionMathScript = preload("res://scripts/core/progression_math.gd")
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const RewardSettlementResultScript = preload(
	"res://scripts/reward/reward_settlement_result.gd"
)
const VictoryRewardContextScript = preload(
	"res://scripts/reward/victory_reward_context.gd"
)

var _core_stats: Dictionary = {}
var _progression: Dictionary = {}
var _professions: Dictionary = {}
var _equipment_slots: Dictionary = {}
var _reward_policy: Dictionary = {}
var _resources: Dictionary = {}
var _stages: Dictionary = {}
var _progression_math


class PreviewMismatchProgressionService:
	extends RefCounted

	var _delegate

	func _init(delegate) -> void:
		_delegate = delegate

	func preview_character_growth(
		character_state, character_exp: int, base_cultivation: int
	):
		return _delegate.preview_character_growth(
			character_state, character_exp, base_cultivation
		)

	func preview_profession_growth(
		character_state, profession_id: String, profession_exp: int
	):
		return _delegate.preview_profession_growth(
			character_state, profession_id, profession_exp
		)

	func apply_character_growth(
		character_state, character_exp: int, base_cultivation: int
	):
		return _delegate.apply_character_growth(
			character_state, character_exp, base_cultivation
		)

	func apply_profession_growth(
		character_state, profession_id: String, profession_exp: int
	):
		var result = _delegate.apply_profession_growth(
			character_state, profession_id, profession_exp
		)
		if result.is_success():
			result.profession_exp_after += 1
		return result


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	_core_stats = repository.get_config("core_stats")
	_progression = repository.get_config("progression")
	_professions = repository.get_config("professions")
	_equipment_slots = repository.get_config("equipment_slots")
	_reward_policy = repository.get_config("reward_policy")
	_resources = repository.get_config("resources")
	_stages = repository.get_config("stages")
	_progression_math = ProgressionMathScript.new(_progression)

	_test_normal_victory_settlement()
	_test_character_growth_results()
	_test_profession_growth_results()
	_test_snapshot_profession_ownership()
	_test_gold_and_core_settle_atomically()
	_test_preflight_failures_are_atomic()
	_test_commit_failures_are_atomic()
	_test_preview_commit_mismatch_is_atomic()
	_test_result_isolation_and_determinism()
	_test_dependency_and_rng_boundaries()


func _test_normal_victory_settlement() -> void:
	var wallet = ResourceWalletScript.new()
	var service = _new_settlement_service(wallet)
	var state = _new_state()
	state.equipped_items["weapon"] = {"instance_id": "equipment_probe"}
	state.slot_enhancement_levels["weapon"] = 4
	var equipment_before := _equipment_snapshot(state)
	var context = _context(_stage(1, "normal", 40, 1, 8, 3), "warrior")
	var result = service.settle_victory(state, context)

	assert_equal(result.get_script(), RewardSettlementResultScript, "settlement returns RewardSettlementResult")
	assert_true(result.is_success(), "normal victory settlement succeeds")
	assert_equal(result.error_source, "", "successful settlement has no error source")
	assert_equal(state.current_exp, 40, "Character EXP is committed")
	assert_equal(state.cultivation, 1, "cultivation is committed")
	assert_equal(state.profession_exp, 3, "Profession EXP is committed")
	assert_equal(wallet.get_gold(), 8, "Gold is committed")
	assert_equal(result.grant["character_exp"], 40, "result snapshots Character EXP grant")
	assert_equal(result.character_progression["character_exp_after"], 40, "result snapshots Character Growth")
	assert_equal(result.profession_progression["profession_exp_after"], 3, "result snapshots Profession Growth")
	assert_equal(result.gold_before, 0, "result records Gold before")
	assert_equal(result.gold_after, 8, "result records Gold after")
	assert_equal(result.gold_gained, 8, "result records Gold gained")
	assert_equal(_equipment_snapshot(state), equipment_before, "settlement does not modify Equipment state")


func _test_character_growth_results() -> void:
	var wallet = ResourceWalletScript.new()
	var service = _new_settlement_service(wallet)
	var state = _new_state()
	var multi_exp := _character_requirements(1, 3) + 7
	var multi_result = service.settle_victory(
		state,
		_context(_stage(2, "normal", multi_exp, 2, 0, 0), "warrior"),
	)
	assert_true(multi_result.is_success(), "Character multi-level settlement succeeds")
	assert_equal(state.level, 4, "Character settlement gains multiple levels")
	assert_equal(state.current_exp, 7, "Character multi-level remainder is preserved")
	assert_equal(multi_result.character_progression["character_levels_gained"], 3, "result preserves Character levels gained")
	assert_equal(multi_result.character_progression["total_cultivation_gained"], 2, "result preserves base cultivation")

	var overflow_wallet = ResourceWalletScript.new()
	var overflow_service = _new_settlement_service(overflow_wallet)
	var overflow_state = _new_state()
	overflow_state.level = 99
	var overflow_exp := int(_progression_math.exp_to_next_level(99, 1)) + 10
	var overflow_result = overflow_service.settle_victory(
		overflow_state,
		_context(_stage(3, "normal", overflow_exp, 1, 0, 0), "warrior"),
	)
	assert_true(overflow_result.is_success(), "Character cap overflow settlement succeeds")
	assert_equal(overflow_state.level, 100, "Character reaches configured maximum")
	assert_equal(overflow_state.current_exp, 0, "Character cap stores zero EXP")
	assert_equal(overflow_state.cultivation, 8, "base plus 70 percent overflow cultivation commits")
	assert_equal(overflow_result.character_progression["overflow_exp"], 10, "result preserves overflow EXP")
	assert_equal(overflow_result.character_progression["overflow_cultivation"], 7, "result preserves overflow cultivation")


func _test_profession_growth_results() -> void:
	var wallet = ResourceWalletScript.new()
	var service = _new_settlement_service(wallet)
	var state = _new_state()
	state.set_profession_progress("warrior", 9, 0)
	var multi_profession_exp := _profession_requirements(9, 12)
	var multi_result = service.settle_victory(
		state,
		_context(
			_stage(4, "normal", 0, 0, 0, multi_profession_exp),
			"warrior",
			9,
		),
	)
	assert_true(multi_result.is_success(), "Profession multi-level settlement succeeds")
	assert_equal(state.profession_level, 21, "Profession settlement gains multiple levels")
	assert_equal(
		multi_result.profession_progression["milestones_reached"],
		[10, 20],
		"settlement preserves every crossed profession milestone"
	)

	var cap_wallet = ResourceWalletScript.new()
	var cap_service = _new_settlement_service(cap_wallet)
	var cap_state = _new_state()
	cap_state.set_profession_progress("warrior", 29, 0)
	var cap_exp := int(_progression_math.profession_exp_to_next(29)) + 17
	var cap_result = cap_service.settle_victory(
		cap_state,
		_context(_stage(5, "normal", 0, 0, 0, cap_exp), "warrior", 29),
	)
	assert_true(cap_result.is_success(), "Profession cap settlement succeeds")
	assert_equal(cap_state.profession_level, 30, "Profession reaches configured Alpha cap")
	assert_equal(cap_state.profession_exp, 0, "Profession cap banks no EXP")
	assert_equal(cap_result.profession_progression["discarded_profession_exp"], 17, "settlement preserves discarded Profession EXP")


func _test_snapshot_profession_ownership() -> void:
	var wallet = ResourceWalletScript.new()
	var service = _new_settlement_service(wallet)
	var state = _new_state()
	state.set_active_profession_progress(7, 44)
	state.switch_profession("mage")
	state.set_active_profession_progress(5, 22)
	var active_before := {
		"id": state.profession_id,
		"level": state.profession_level,
		"exp": state.profession_exp,
	}
	var result = service.settle_victory(
		state,
		_context(_stage(6, "normal", 0, 0, 0, 80), "warrior", 7),
	)
	assert_true(result.is_success(), "snapshot profession settlement succeeds")
	assert_equal(result.profession_id_snapshot, "warrior", "result records snapshot profession")
	assert_equal(
		state.get_profession_progress("warrior"),
		{"level": 7, "exp": 124},
		"Profession EXP is written to the encounter snapshot profession"
	)
	assert_equal(
		{
			"id": state.profession_id,
			"level": state.profession_level,
			"exp": state.profession_exp,
		},
		active_before,
		"settlement never reassigns Profession EXP to the current active profession"
	)


func _test_gold_and_core_settle_atomically() -> void:
	var wallet = FailingResourceWalletScript.new(_resources)
	assert_true(wallet.add_gold(7), "Boss settlement fixture seeds existing Gold")
	var service = _new_settlement_service(wallet)
	var state = _new_state()
	var stage_ten := _formal_stage(10)
	var result = service.settle_victory(
		state,
		_context(stage_ten, "warrior", 1, true),
	)
	assert_true(result.is_success(), "Boss first progression clear settlement succeeds")
	assert_equal(wallet.can_apply_delta_call_count, 1, "Settlement performs one Wallet delta preflight")
	assert_equal(wallet.apply_delta_call_count, 1, "Settlement performs one Wallet delta commit")
	assert_equal(wallet.get_gold(), 7 + int(stage_ten["gold_reward"]), "Gold commits in the Wallet delta")
	assert_equal(wallet.get_material("body_refinement_core"), 1, "Boss Core commits in the same Wallet delta")
	assert_equal(result.grant["materials"], {"body_refinement_core": 1}, "grant snapshot exposes Core")
	assert_equal(result.materials_before["body_refinement_core"], 0, "result snapshots material balance before")
	assert_equal(result.materials_after["body_refinement_core"], 1, "result snapshots material balance after")
	assert_equal(result.materials_gained, {"body_refinement_core": 1}, "result snapshots exact material gain")
	for fixture in [
		{"stage": 20, "resource_id": "qi_gathering_core"},
		{"stage": 30, "resource_id": "foundation_establishment_core"},
	]:
		var stage_number := int(fixture["stage"])
		var core_id := String(fixture["resource_id"])
		var stage := _formal_stage(stage_number)
		var stage_wallet = ResourceWalletScript.new(_resources)
		var stage_result = _new_settlement_service(stage_wallet).settle_victory(
			_new_state(),
			_context(stage, "warrior", 1, true),
		)
		assert_true(stage_result.is_success(), "Stage %d first-clear settlement succeeds" % stage_number)
		assert_equal(stage_wallet.get_material(core_id), 1, "Stage %d grants its data-defined Core" % stage_number)
		var expected_materials: Dictionary = {}
		expected_materials[core_id] = 1
		assert_equal(
			stage_result.materials_gained,
			expected_materials,
			"Stage %d Result exposes exact Core" % stage_number,
		)


func _test_preflight_failures_are_atomic() -> void:
	var resolver_wallet = ResourceWalletScript.new()
	var resolver_service = _new_settlement_service(resolver_wallet)
	var resolver_state = _new_state()
	var resolver_before := _full_state_snapshot(resolver_state)
	var invalid_stage := _stage(7, "normal", 40, 1, 8, 3)
	invalid_stage.erase("gold_reward")
	var resolver_result = resolver_service.settle_victory(
		resolver_state, _context(invalid_stage, "warrior")
	)
	_assert_atomic_failure(
		resolver_result,
		"resolver",
		resolver_state,
		resolver_before,
		resolver_wallet,
		0,
		"Resolver preflight failure",
	)

	var character_wallet = ResourceWalletScript.new()
	var character_service = _new_settlement_service(character_wallet)
	var character_state = _new_state()
	character_state.current_exp = -1
	var character_before := _full_state_snapshot(character_state)
	var character_result = character_service.settle_victory(
		character_state,
		_context(_stage(8, "normal", 40, 1, 8, 3), "warrior"),
	)
	_assert_atomic_failure(
		character_result,
		"character",
		character_state,
		character_before,
		character_wallet,
		0,
		"Character preflight failure",
	)

	var profession_wallet = ResourceWalletScript.new()
	var profession_service = _new_settlement_service(profession_wallet)
	var profession_state = _new_state()
	var profession_before := _full_state_snapshot(profession_state)
	var profession_result = profession_service.settle_victory(
		profession_state,
		_context(_stage(9, "normal", 40, 1, 8, 3), "unknown_profession"),
	)
	_assert_atomic_failure(
		profession_result,
		"profession",
		profession_state,
		profession_before,
		profession_wallet,
		0,
		"Profession preflight failure",
	)

	var wallet = ResourceWalletScript.new()
	wallet.add_gold(9223372036854775807)
	var wallet_service = _new_settlement_service(wallet)
	var wallet_state = _new_state()
	var wallet_before := _full_state_snapshot(wallet_state)
	var wallet_result = wallet_service.settle_victory(
		wallet_state,
		_context(_stage(10, "boss", 40, 1, 1, 3), "warrior"),
	)
	_assert_atomic_failure(
		wallet_result,
		"wallet",
		wallet_state,
		wallet_before,
		wallet,
		9223372036854775807,
		"Wallet preflight failure",
	)

	var unknown_wallet = ResourceWalletScript.new(_resources)
	unknown_wallet.add_gold(19)
	unknown_wallet.add_material("body_refinement_core", 2)
	var unknown_state = _new_state()
	var unknown_state_before := _full_state_snapshot(unknown_state)
	var unknown_wallet_before := unknown_wallet.to_dictionary()
	var unknown_stage := _formal_stage(10)
	unknown_stage["first_progression_clear_material_rewards"] = [
		{"resource_id": "missing_core", "amount": 1}
	]
	var unknown_result = _new_settlement_service(unknown_wallet).settle_victory(
		unknown_state,
		_context(unknown_stage, "warrior", 1, true),
	)
	assert_false(unknown_result.is_success(), "unknown material fails Wallet preflight")
	assert_equal(unknown_result.error, "wallet_preflight_failed", "unknown material uses stable Wallet preflight error")
	assert_equal(_full_state_snapshot(unknown_state), unknown_state_before, "unknown material preflight mutates no growth")
	assert_equal(unknown_wallet.to_dictionary(), unknown_wallet_before, "unknown material preflight preserves Gold and every Core")


func _test_commit_failures_are_atomic() -> void:
	var character_wallet = ResourceWalletScript.new()
	var character_service = _new_settlement_service(character_wallet)
	var character_state = _new_failing_character_state()
	character_state.successful_level_ups_before_failure = 0
	var character_before := _full_state_snapshot(character_state)
	var character_result = character_service.settle_victory(
		character_state,
		_context(_stage(11, "normal", 100, 1, 8, 3), "warrior"),
	)
	_assert_atomic_failure(
		character_result,
		"character",
		character_state,
		character_before,
		character_wallet,
		0,
		"Character commit failure",
	)

	var profession_wallet = ResourceWalletScript.new()
	var profession_service = _new_settlement_service(profession_wallet)
	var profession_state = _new_failing_profession_state()
	profession_state.fail_profession_set = true
	var profession_before := _full_state_snapshot(profession_state)
	var profession_result = profession_service.settle_victory(
		profession_state,
		_context(_stage(12, "normal", 100, 1, 8, 80), "warrior"),
	)
	_assert_atomic_failure(
		profession_result,
		"profession",
		profession_state,
		profession_before,
		profession_wallet,
		0,
		"Profession commit failure after Character commit",
	)

	var wallet = FailingResourceWalletScript.new(_resources)
	wallet.add_gold(11)
	wallet.add_material("body_refinement_core", 2)
	wallet.fail_apply_delta = true
	var wallet_service = _new_settlement_service(wallet)
	var wallet_state = _new_state()
	var wallet_before := _full_state_snapshot(wallet_state)
	var wallet_resources_before := wallet.to_dictionary()
	var wallet_stage := _stage(13, "boss", 100, 1, 8, 80)
	wallet_stage["first_progression_clear_material_rewards"] = [
		{"resource_id": "body_refinement_core", "amount": 1}
	]
	var wallet_result = wallet_service.settle_victory(
		wallet_state,
		_context(wallet_stage, "warrior", 1, true),
	)
	assert_false(wallet_result.is_success(), "Wallet commit failure returns failure")
	assert_equal(wallet_result.error, "wallet_commit_failed", "Wallet commit failure is stable")
	assert_equal(wallet_result.error_source, "wallet", "Wallet commit failure identifies source")
	assert_equal(_full_state_snapshot(wallet_state), wallet_before, "Wallet commit failure restores Character and Profession")
	assert_equal(wallet.to_dictionary(), wallet_resources_before, "Wallet commit failure preserves existing Gold and all Core")
	assert_equal(wallet.can_apply_delta_call_count, 1, "Wallet commit failure still has one preflight")
	assert_equal(wallet.apply_delta_call_count, 1, "Wallet commit failure uses one atomic commit attempt")


func _test_preview_commit_mismatch_is_atomic() -> void:
	var wallet = ResourceWalletScript.new()
	var resolver = BattleRewardResolverScript.new(_reward_policy)
	var progression_service = CharacterProgressionServiceScript.new(
		_core_stats, _progression, _professions
	)
	var service = BattleRewardSettlementServiceScript.new(
		resolver,
		PreviewMismatchProgressionService.new(progression_service),
		wallet,
	)
	var state = _new_state()
	var before := _full_state_snapshot(state)
	var result = service.settle_victory(
		state,
		_context(_stage(14, "normal", 100, 2, 9, 80), "warrior"),
	)
	_assert_atomic_failure(
		result,
		"profession",
		state,
		before,
		wallet,
		0,
		"Preview/commit mismatch after Character and Profession commits",
	)
	assert_equal(
		result.error,
		"preview_commit_mismatch",
		"preview/commit mismatch reports the stable settlement error",
	)


func _test_result_isolation_and_determinism() -> void:
	var stage := _stage(14, "normal", 100, 2, 9, 80)
	var context = _context(stage, "warrior")
	var wallet_a = ResourceWalletScript.new()
	var wallet_b = ResourceWalletScript.new()
	var state_a = _new_state()
	var state_b = _new_state()
	var result_a = _new_settlement_service(wallet_a).settle_victory(state_a, context)
	var result_b = _new_settlement_service(wallet_b).settle_victory(state_b, context)
	assert_true(result_a.is_success() and result_b.is_success(), "identical deterministic settlements succeed")
	assert_equal(result_a.to_dictionary(), result_b.to_dictionary(), "identical inputs produce identical settlement results")
	assert_equal(_full_state_snapshot(state_a), _full_state_snapshot(state_b), "identical inputs produce identical CharacterState")
	assert_equal(wallet_a.to_dictionary(), wallet_b.to_dictionary(), "identical inputs produce identical Wallet state")

	var grant_copy: Dictionary = result_a.grant
	grant_copy["character_exp"] = -1
	assert_equal(result_a.grant["character_exp"], 100, "grant getter returns a deep copy")
	var character_copy: Dictionary = result_a.character_progression
	(character_copy["foundation_after"] as Dictionary)["hp"] = -1.0
	assert_true(float(result_a.character_progression["foundation_after"]["hp"]) > 0.0, "Character result getter deep-copies nested dictionaries")
	var profession_copy: Dictionary = result_a.profession_progression
	(profession_copy["milestones_reached"] as Array).append(99)
	assert_false(result_a.profession_progression["milestones_reached"].has(99), "Profession result getter deep-copies nested arrays")
	var serialized: Dictionary = result_a.to_dictionary()
	(serialized["grant"] as Dictionary)["gold"] = -1
	assert_equal(result_a.to_dictionary()["grant"]["gold"], 9, "serialized settlement result is isolated")

	var material_wallet = ResourceWalletScript.new(_resources)
	var material_result = _new_settlement_service(material_wallet).settle_victory(
		_new_state(),
		_context(_formal_stage(10), "warrior", 1, true),
	)
	var grant_materials: Dictionary = material_result.grant["materials"]
	grant_materials["body_refinement_core"] = 99
	var materials_after: Dictionary = material_result.materials_after
	materials_after["body_refinement_core"] = 99
	var material_serialized: Dictionary = material_result.to_dictionary()
	(material_serialized["materials_gained"] as Dictionary)["body_refinement_core"] = 99
	assert_equal(material_result.grant["materials"], {"body_refinement_core": 1}, "Result grant materials are isolated")
	assert_equal(material_result.materials_after["body_refinement_core"], 1, "Result materials_after is isolated")
	assert_equal(material_result.materials_gained, {"body_refinement_core": 1}, "serialized Result material snapshots are isolated")


func _test_dependency_and_rng_boundaries() -> void:
	var invalid_service = BattleRewardSettlementServiceScript.new()
	var invalid_result = invalid_service.settle_victory(
		_new_state(),
		_context(_stage(15, "normal", 40, 1, 8, 3), "warrior"),
	)
	assert_false(invalid_result.is_success(), "missing settlement dependencies are rejected")
	assert_equal(invalid_result.error_source, "settlement", "dependency failure is sourced to settlement")

	for path in [
		"res://scripts/reward/battle_reward_resolver.gd",
		"res://scripts/reward/battle_reward_settlement_service.gd",
	]:
		var file := FileAccess.open(path, FileAccess.READ)
		assert_true(file != null, "%s is readable" % path)
		if file == null:
			continue
		var source := file.get_as_text()
		assert_false(source.contains("GameRNG"), "%s has no Reward RNG dependency" % path)
		assert_false(source.contains("randf("), "%s does not call random float APIs" % path)
		assert_false(source.contains("randi("), "%s does not call random integer APIs" % path)
		assert_false(source.contains("EquipmentManager"), "%s does not call Equipment runtime" % path)
		assert_false(source.contains("LootGenerator"), "%s does not call Loot runtime" % path)
		assert_false(source.contains("BattleSession"), "%s does not integrate Session" % path)


func _new_settlement_service(wallet):
	var resolver = BattleRewardResolverScript.new(_reward_policy)
	var progression_service = CharacterProgressionServiceScript.new(
		_core_stats, _progression, _professions
	)
	return BattleRewardSettlementServiceScript.new(
		resolver, progression_service, wallet
	)


func _new_state():
	return CharacterStateScript.create_default(
		_core_stats, _progression, _equipment_slots, "warrior"
	)


func _new_failing_character_state():
	var state = FailingCharacterStateScript.new()
	_configure_test_state(state)
	return state


func _new_failing_profession_state():
	var state = FailingProfessionStateScript.new()
	_configure_test_state(state)
	return state


func _configure_test_state(state) -> void:
	var initial_stats: Dictionary = _core_stats["initial_stats"]
	state.level = 1
	state.current_exp = 0
	state.global_layer = 1
	state.major_realm = "mortal_body"
	state.minor_layer = 1
	state.cultivation = 0
	state.foundation_hp = float(initial_stats["hp"])
	state.foundation_atk = float(initial_stats["atk"])
	state.foundation_def = float(initial_stats["def"])
	state.profession_id = "warrior"
	state.profession_level = 1
	state.profession_exp = 0
	state.profession_progress = {"warrior": {"level": 1, "exp": 0}}
	state.equipped_items = {"weapon": {"instance_id": "rollback_probe"}}
	state.slot_enhancement_levels = {"weapon": 6}


func _stage(
	number: int,
	enemy_type_id: String,
	character_exp: int,
	cultivation: int,
	gold: int,
	profession_exp: int
) -> Dictionary:
	return {
		"number": number,
		"enemy_type_id": enemy_type_id,
		"exp_reward": character_exp,
		"cultivation_reward": cultivation,
		"gold_reward": gold,
		"profession_exp_reward": profession_exp,
	}


func _formal_stage(stage_number: int) -> Dictionary:
	for stage_value in _stages.get("stages", []):
		if typeof(stage_value) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = stage_value
		if int(stage.get("number", 0)) == stage_number:
			return stage.duplicate(true)
	return {}


func _context(
	stage: Dictionary,
	profession_id_snapshot: String,
	profession_level_snapshot: int = 1,
	first_progression_clear: bool = false
):
	return VictoryRewardContextScript.new(
		23,
		int(stage.get("number", 1)),
		String(stage.get("enemy_type_id", "normal")),
		first_progression_clear,
		profession_id_snapshot,
		profession_level_snapshot,
		stage,
	)


func _character_requirements(starting_level: int, count: int) -> int:
	var total := 0
	for level in range(starting_level, starting_level + count):
		total += int(_progression_math.exp_to_next_level(level, 1))
	return total


func _profession_requirements(starting_level: int, count: int) -> int:
	var total := 0
	for level in range(starting_level, starting_level + count):
		total += int(_progression_math.profession_exp_to_next(level))
	return total


func _assert_atomic_failure(
	result,
	expected_source: String,
	state,
	state_before: Dictionary,
	wallet,
	gold_before: int,
	message: String
) -> void:
	assert_false(result.is_success(), "%s returns failure" % message)
	assert_true(not result.error.is_empty(), "%s reports explicit error" % message)
	assert_equal(result.error_source, expected_source, "%s identifies error source" % message)
	assert_equal(_full_state_snapshot(state), state_before, "%s restores all Character growth state" % message)
	assert_equal(wallet.get_gold(), gold_before, "%s preserves Gold" % message)


func _full_state_snapshot(state) -> Dictionary:
	return {
		"level": state.level,
		"current_exp": state.current_exp,
		"global_layer": state.global_layer,
		"major_realm": state.major_realm,
		"minor_layer": state.minor_layer,
		"cultivation": state.cultivation,
		"foundation_hp": state.foundation_hp,
		"foundation_atk": state.foundation_atk,
		"foundation_def": state.foundation_def,
		"profession_id": state.profession_id,
		"profession_level": state.profession_level,
		"profession_exp": state.profession_exp,
		"profession_progress": state.profession_progress.duplicate(true),
		"equipment": _equipment_snapshot(state),
	}


func _equipment_snapshot(state) -> Dictionary:
	return {
		"equipped_items": state.equipped_items.duplicate(true),
		"slot_enhancement_levels": state.slot_enhancement_levels.duplicate(true),
	}
