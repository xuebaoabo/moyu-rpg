extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BatchSimulationServiceScript = preload(
	"res://scripts/debug/batch_simulation_service.gd"
)
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

var _configs: Dictionary = {}
var _service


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
		"equipment_slots",
		"professions",
		"stages",
		"boss_mechanics",
		"combat_runtime",
		"session_runtime",
		"skills",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_service = BatchSimulationServiceScript.new(
		_configs["core_stats"],
		_configs["professions"],
		_configs["stages"],
		_configs["combat_runtime"],
		_configs["skills"],
		_configs["boss_mechanics"],
	)
	_test_single_battle_matches_direct_formal_pipeline()
	_test_hundred_and_thousand_paths_complete()
	_test_fixed_seed_replays_exactly_without_fps_input()
	_test_batch_isolated_from_live_character_session_combat_and_rng()
	_test_invalid_request_is_explicit()


func _test_single_battle_matches_direct_formal_pipeline() -> void:
	var character = _new_character("ranger")
	character.set_active_profession_progress(12, 345)
	var session_seed := 24681357
	var batch: Dictionary = _service.run(character, 1, session_seed, 1)
	assert_true(batch["ok"], "single batch simulation succeeds")
	assert_equal(batch["completed_battles"], 1, "single path runs exactly one battle")

	var seed_stream = GameRNGScript.new(session_seed)
	var expected_battle_seed := int(seed_stream.next_seed())
	var stats: Dictionary = StatCalculatorScript.calculate(
		character, _configs["core_stats"], _configs["professions"]
	)
	var stage: Dictionary = StageRepositoryScript.new(
		_configs["stages"]
	).get_stage(1)
	var enemy = EnemyFactoryScript.new(
		_configs["combat_runtime"]
	).create_from_stage(stage)
	var skill: Dictionary = SkillRepositoryScript.new(
		_configs["skills"]
	).get_primary_skill("ranger")
	var engine = CombatEngineScript.new(
		_configs["core_stats"],
		_configs["combat_runtime"],
		GameRNGScript.new(expected_battle_seed),
	)
	assert_true(
		engine.start_battle(stats, "ranger", 12, enemy, skill),
		"direct formal comparison Engine starts",
	)
	var direct_result: Dictionary = engine.run_to_completion().to_dictionary()
	assert_equal(batch["battle_seeds"], [expected_battle_seed], "batch uses formal session seed stream")
	assert_equal(batch["outcomes"], [direct_result["outcome"]], "batch outcome matches formal Engine")
	assert_approx(
		batch["average_duration_seconds"],
		direct_result["duration_seconds"],
		"batch duration comes from CombatResult",
	)
	assert_approx(batch["average_dps"], direct_result["average_dps"], "batch DPS comes from CombatResult")
	assert_equal(
		int(batch["wins"]) + int(batch["losses"]) + int(batch["timeouts"]),
		1,
		"single formal outcome is counted once",
	)


func _test_hundred_and_thousand_paths_complete() -> void:
	var character = _new_character("warrior")
	var hundred: Dictionary = _service.run(character, 1, 112233, 100)
	var thousand: Dictionary = _service.run(character, 1, 112233, 1000)
	_assert_completed_batch(hundred, 100, "100 battle")
	_assert_completed_batch(thousand, 1000, "1000 battle")
	assert_equal(
		(thousand["battle_seeds"] as Array).slice(0, 100),
		hundred["battle_seeds"],
		"100-path seed sequence is the prefix of the same 1000-path stream",
	)
	assert_equal(
		(thousand["outcomes"] as Array).slice(0, 100),
		hundred["outcomes"],
		"100-path outcomes are the deterministic prefix of 1000 battles",
	)


func _test_fixed_seed_replays_exactly_without_fps_input() -> void:
	var character = _new_character("mage")
	character.set_active_profession_progress(20, 0)
	var first: Dictionary = _service.run(character, 7, 99887766, 100)
	var second: Dictionary = _service.run(character, 7, 99887766, 100)
	assert_equal(second, first, "same canonical inputs and fixed seed replay exact batch output")
	var displayed_copy := first.duplicate(true)
	displayed_copy["average_dps"] = -999.0
	(displayed_copy["battle_seeds"] as Array).clear()
	var after_display: Dictionary = _service.run(character, 7, 99887766, 100)
	assert_equal(after_display, first, "reading or mutating display copies consumes no RNG")
	assert_equal(
		(first["battle_seeds"] as Array).size(),
		100,
		"run_to_completion path has no FPS/frame-delta-dependent seed calls",
	)


func _test_batch_isolated_from_live_character_session_combat_and_rng() -> void:
	var live_character = _new_character("warrior")
	live_character.set_active_profession_progress(8, 123)
	var live_session_rng = ScriptedSeedRNGScript.new([7001, 7002])
	var live_controller = BattleSessionControllerScript.new(
		{
			"character_state": live_character,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_runtime": _configs["combat_runtime"],
			"session_runtime": _configs["session_runtime"],
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"enemy_factory": EnemyFactoryScript.new(_configs["combat_runtime"]),
			"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
			"session_rng": live_session_rng,
			"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(
				_configs
			),
		}
	)
	assert_true(live_controller.start_auto_battle(), "live isolation Session starts")
	var character_before: Dictionary = live_character.to_dictionary()
	var session_before: Dictionary = live_controller.get_state()
	var events_before: Array[Dictionary] = live_controller.get_session_events()
	var combat_before: Dictionary = live_controller.get_current_combat_state()
	var metadata_before: Dictionary = live_controller.get_active_encounter_metadata()
	var live_rng_calls: int = live_session_rng.call_count
	var batch: Dictionary = _service.run(live_character, 1, 445566, 1000)
	_assert_completed_batch(batch, 1000, "live-isolated 1000 battle")
	assert_equal(live_character.to_dictionary(), character_before, "batch leaves live CharacterState exact")
	assert_equal(live_controller.get_state(), session_before, "batch leaves live SessionState exact")
	assert_equal(live_controller.get_session_events(), events_before, "batch emits no live Session events")
	assert_equal(live_controller.get_current_combat_state(), combat_before, "batch leaves live CombatState exact")
	assert_equal(live_controller.get_active_encounter_metadata(), metadata_before, "batch leaves encounter identity exact")
	assert_equal(live_session_rng.call_count, live_rng_calls, "batch consumes no live Session RNG")


func _test_invalid_request_is_explicit() -> void:
	var character = _new_character("warrior")
	var zero: Dictionary = _service.run(character, 1, 1, 0)
	assert_false(zero["ok"], "zero battles reject")
	assert_equal(zero["error"], "invalid_battle_count", "invalid count reason is stable")
	var missing_stage: Dictionary = _service.run(character, 999, 1, 1)
	assert_false(missing_stage["ok"], "unknown Stage rejects")
	assert_equal(missing_stage["error"], "invalid_stage", "unknown Stage reason is stable")


func _assert_completed_batch(result: Dictionary, expected_count: int, label: String) -> void:
	assert_true(result["ok"], "%s succeeds" % label)
	assert_equal(result["requested_battles"], expected_count, "%s records requested count" % label)
	assert_equal(result["completed_battles"], expected_count, "%s completes every formal Engine" % label)
	assert_equal((result["battle_seeds"] as Array).size(), expected_count, "%s allocates one seed per battle" % label)
	assert_equal((result["outcomes"] as Array).size(), expected_count, "%s records every outcome" % label)
	assert_equal(
		int(result["wins"]) + int(result["losses"]) + int(result["timeouts"]),
		expected_count,
		"%s classifies every outcome exactly once" % label,
	)
	assert_true(float(result["average_duration_seconds"]) >= 0.0, "%s duration is non-negative" % label)
	assert_true(float(result["average_dps"]) >= 0.0, "%s DPS is non-negative" % label)


func _new_character(profession_id: String):
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		profession_id,
	)
