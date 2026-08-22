extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const EquipmentGeneratorScript = preload("res://scripts/equipment/equipment_generator.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SessionEventSourceScript = preload("res://tests/support/session_event_source.gd")
const SessionLootBridgeScript = preload("res://scripts/loot/session_loot_bridge.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const FIXTURE_DURATION_SECONDS := 1.1
const NORMALIZATION_EPSILON := 0.00000001
const MAX_DRIVER_STEPS := 100000

var _configs: Dictionary = {}
var _stage_repository
var _equipment_repository
var _affix_repository
var _equipment_generator
var _loot_repository
var _instance_id_call_count: int = 0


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
		"equipment",
		"affixes",
		"loot",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_stage_repository = StageRepositoryScript.new(_configs["stages"])
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	_equipment_generator = EquipmentGeneratorScript.new(
		_equipment_repository, _affix_repository
	)
	_loot_repository = LootRepositoryScript.new(_configs["loot"])
	assert_true(_equipment_repository.is_valid(), _equipment_repository.get_error_report())
	assert_true(_affix_repository.is_valid(), _affix_repository.get_error_report())
	assert_true(_loot_repository.is_valid(), _loot_repository.get_error_report())
	if (
		not _equipment_repository.is_valid()
		or not _affix_repository.is_valid()
		or not _loot_repository.is_valid()
	):
		return

	_test_incremental_outcome_filter_and_idempotence()
	_test_large_delta_processes_every_victory()
	_test_fps_normalized_loot_is_identical()
	_test_bridge_cannot_change_session_simulation()
	_test_preflight_and_post_seed_errors_are_one_shot()


func _test_incremental_outcome_filter_and_idempotence() -> void:
	_instance_id_call_count = 0
	var event_source = SessionEventSourceScript.new()
	event_source.append_event("unrelated_event")
	event_source.append_event("battle_finished", _battle_payload(1, 1, "defeat"))
	event_source.append_event("battle_finished", _battle_payload(2, 1, "timeout"))
	var root_loot_rng = ScriptedSeedRNGScript.new([7001, 7002])
	var bridge = _new_bridge(event_source, root_loot_rng)
	assert_true(bridge.process(), "defeat and timeout stream processes without Loot errors")
	assert_equal(root_loot_rng.call_count, 0, "defeat and timeout allocate no root Loot seed")
	assert_equal(bridge.get_pending_result_count(), 0, "defeat and timeout queue no LootResult")
	assert_equal(bridge.get_session_event_cursor(), 3, "bridge advances through all non-victory events")

	event_source.append_event("battle_finished", _battle_payload(3, 1, "victory"))
	assert_true(bridge.process(), "new victory is processed incrementally")
	assert_equal(root_loot_rng.call_count, 1, "one new victory allocates one root Loot seed")
	assert_equal(bridge.get_pending_result_count(), 1, "one victory queues one LootResult")
	assert_true(bridge.process(), "repeated process with no new event is a no-op")
	assert_equal(root_loot_rng.call_count, 1, "repeated process cannot allocate a duplicate seed")
	assert_equal(bridge.get_pending_result_count(), 1, "repeated process cannot duplicate pending Loot")
	var drained: Array = bridge.drain_pending_results()
	assert_equal(drained.size(), 1, "pending LootResult drains once")
	assert_equal(bridge.get_pending_result_count(), 0, "drain clears the pending result queue")
	assert_true(bridge.drain_pending_results().is_empty(), "second drain is empty")
	if not drained.is_empty():
		assert_equal(
			drained[0].source_session_event_sequence,
			4,
			"LootResult records its source Session event sequence"
		)
		assert_equal(drained[0].battle_serial, 3, "LootResult records battle serial")
		assert_equal(drained[0].enemy_type_id, "normal", "enemy type comes from StageRepository")


func _test_large_delta_processes_every_victory() -> void:
	_instance_id_call_count = 0
	var character = _new_character()
	_set_instant_victory_profile(character)
	var session_rng = CountingSeedRNGScript.new(808080)
	var controller = _new_session_controller(character, session_rng)
	var root_loot_rng = CountingSeedRNGScript.new(909090)
	var bridge = _new_bridge(controller, root_loot_rng)
	assert_true(controller.start_auto_battle(), "large-delta Session starts")
	controller.advance(FIXTURE_DURATION_SECONDS)
	assert_true(bridge.process(), "bridge processes one large-delta event batch")
	var results: Array = bridge.drain_pending_results()
	assert_equal(results.size(), 3, "one large delta retains all three victory LootResults")
	assert_equal(root_loot_rng.call_count, 3, "three victories allocate exactly three Loot seeds")
	var battle_serials: Array[int] = []
	var source_sequences: Dictionary = {}
	for result in results:
		battle_serials.append(int(result.battle_serial))
		assert_false(
			source_sequences.has(result.source_session_event_sequence),
			"each result has a unique source Session event"
		)
		source_sequences[result.source_session_event_sequence] = true
	assert_equal(battle_serials, [1, 2, 3], "large-delta Loot preserves battle order")
	assert_equal(session_rng.call_count, 3, "large-delta Session still allocates its own battle seeds")


func _test_fps_normalized_loot_is_identical() -> void:
	var fps_10 := _run_loot_session_fixture(0.1, "10 FPS")
	var fps_30 := _run_loot_session_fixture(1.0 / 30.0, "30 FPS")
	var fps_60 := _run_loot_session_fixture(1.0 / 60.0, "60 FPS")
	assert_equal(fps_30, fps_10, "30 FPS normalized Loot matches 10 FPS")
	assert_equal(fps_60, fps_10, "60 FPS normalized Loot matches 10 FPS")
	assert_equal((fps_10["loot_results"] as Array).size(), 3, "FPS fixture captures three victories")
	assert_equal(fps_10["root_loot_seed_calls"], 3, "FPS fixture allocates one Loot seed per victory")


func _test_bridge_cannot_change_session_simulation() -> void:
	var without_bridge := _run_session_comparison_fixture(false)
	var with_bridge := _run_session_comparison_fixture(true)
	for field_id in [
		"battle_seeds",
		"battle_results",
		"session_state",
		"session_events",
		"session_rng_calls",
	]:
		assert_equal(
			with_bridge[field_id],
			without_bridge[field_id],
			"enabling Loot bridge cannot change %s" % field_id
		)
	assert_equal(
		with_bridge["root_loot_seed_calls"],
		(with_bridge["battle_results"] as Array).size(),
		"enabled bridge has one independent Loot seed per victory"
	)


func _test_preflight_and_post_seed_errors_are_one_shot() -> void:
	var invalid_source = SessionEventSourceScript.new()
	invalid_source.append_event("battle_finished", _battle_payload(1, 999, "victory"))
	var preflight_root = ScriptedSeedRNGScript.new([8101])
	var preflight_bridge = _new_bridge(invalid_source, preflight_root)
	assert_false(preflight_bridge.process(), "invalid Stage reports a bridge error")
	assert_equal(preflight_root.call_count, 0, "preflight bridge error consumes no root seed")
	assert_true(preflight_bridge.drain_pending_results().is_empty(), "preflight error queues no result")
	var preflight_errors: Array[Dictionary] = preflight_bridge.drain_pending_errors()
	assert_equal(preflight_errors.size(), 1, "preflight error is observable")
	assert_true(preflight_bridge.process(), "processed invalid event is not retried")
	assert_equal(preflight_root.call_count, 0, "invalid event remains seed-free after repeat process")
	assert_true(preflight_bridge.drain_pending_errors().is_empty(), "invalid event error is not duplicated")

	var failing_source = SessionEventSourceScript.new()
	failing_source.append_event("battle_finished", _battle_payload(1, 10, "victory"))
	var failing_root = ScriptedSeedRNGScript.new([8201])
	var failing_generator = _new_loot_generator(
		failing_root,
		{"instance_id_factory": Callable(self, "_create_empty_instance_id")}
	)
	var failing_bridge = SessionLootBridgeScript.new(
		{"session_controller": failing_source, "loot_generator": failing_generator}
	)
	assert_false(failing_bridge.process(), "post-seed generation failure reaches bridge error state")
	assert_equal(failing_root.call_count, 1, "post-seed failure preserves the consumed root seed")
	var failed_results: Array = failing_bridge.drain_pending_results()
	assert_equal(failed_results.size(), 1, "post-seed failure queues one failed LootResult")
	if not failed_results.is_empty():
		assert_false(failed_results[0].is_success(), "queued post-seed result is explicitly failed")
		assert_true(failed_results[0].drops.is_empty(), "failed result contains no partial equipment")
	assert_equal(failing_bridge.drain_pending_errors().size(), 1, "post-seed error is observable")
	assert_true(failing_bridge.process(), "failed source event is not retried on repeat process")
	assert_equal(failing_root.call_count, 1, "repeat process cannot reuse the failed Loot seed")


func _run_loot_session_fixture(delta_seconds: float, label: String) -> Dictionary:
	_instance_id_call_count = 0
	var character = _new_character()
	_set_instant_victory_profile(character)
	var session_rng = CountingSeedRNGScript.new(1357911)
	var controller = _new_session_controller(character, session_rng)
	var root_loot_rng = CountingSeedRNGScript.new(2468022)
	var bridge = _new_bridge(controller, root_loot_rng)
	assert_true(controller.start_auto_battle(), "%s Loot Session starts" % label)
	assert_true(bridge.process(), "%s initial Session events process" % label)
	var driver_time := 0.0
	var driver_steps := 0
	while driver_time < FIXTURE_DURATION_SECONDS:
		var step_seconds := minf(
			delta_seconds, FIXTURE_DURATION_SECONDS - driver_time
		)
		if step_seconds <= 0.0:
			break
		controller.advance(step_seconds)
		assert_true(bridge.process(), "%s incremental Loot process succeeds" % label)
		driver_time += step_seconds
		driver_steps += 1
		if driver_steps >= MAX_DRIVER_STEPS:
			break
	assert_true(driver_steps < MAX_DRIVER_STEPS, "%s Loot driver remains bounded" % label)
	return {
		"loot_results": _normalized_results(bridge.drain_pending_results()),
		"root_loot_seed_calls": root_loot_rng.call_count,
	}


func _run_session_comparison_fixture(enable_bridge: bool) -> Dictionary:
	_instance_id_call_count = 0
	var character = _new_character()
	_set_instant_victory_profile(character)
	var session_rng = CountingSeedRNGScript.new(97531)
	var controller = _new_session_controller(character, session_rng)
	var root_loot_rng = CountingSeedRNGScript.new(86420)
	var bridge
	if enable_bridge:
		bridge = _new_bridge(controller, root_loot_rng)
	assert_true(controller.start_auto_battle(), "Session comparison fixture starts")
	if enable_bridge:
		assert_true(bridge.process(), "enabled bridge processes initial events")
	var supplied_time := 0.0
	while supplied_time < FIXTURE_DURATION_SECONDS:
		var step := minf(1.0 / 30.0, FIXTURE_DURATION_SECONDS - supplied_time)
		controller.advance(step)
		if enable_bridge:
			assert_true(bridge.process(), "enabled bridge processes incremental events")
		supplied_time += step
	var session_events: Array[Dictionary] = controller.get_session_events()
	var battle_seeds: Array[int] = []
	var battle_results: Array[Dictionary] = []
	for session_event in session_events:
		var payload: Dictionary = session_event.get("payload", {})
		if String(session_event.get("type", "")) == "encounter_started":
			battle_seeds.append(int(payload.get("battle_seed", 0)))
		elif String(session_event.get("type", "")) == "battle_finished":
			battle_results.append(payload.duplicate(true))
	return {
		"battle_seeds": battle_seeds,
		"battle_results": _normalize_variant(battle_results),
		"session_state": _normalize_variant(controller.get_state()),
		"session_events": _normalize_variant(session_events),
		"session_rng_calls": session_rng.call_count,
		"root_loot_seed_calls": root_loot_rng.call_count,
	}


func _new_bridge(session_controller, root_loot_rng):
	return SessionLootBridgeScript.new(
		{
			"session_controller": session_controller,
			"loot_generator": _new_loot_generator(root_loot_rng),
		}
	)


func _new_loot_generator(root_loot_rng, overrides: Dictionary = {}):
	var dependencies := {
		"loot_repository": _loot_repository,
		"equipment_repository": _equipment_repository,
		"equipment_generator": _equipment_generator,
		"stage_repository": _stage_repository,
		"root_loot_seed_stream": root_loot_rng,
		"instance_id_factory": Callable(self, "_create_instance_id"),
	}
	for dependency_id in overrides:
		dependencies[dependency_id] = overrides[dependency_id]
	return LootGeneratorScript.new(dependencies)


func _new_session_controller(character, session_rng):
	return BattleSessionControllerScript.new(
		{
			"character_state": character,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_runtime": _configs["combat_runtime"],
			"session_runtime": _configs["session_runtime"],
			"stage_repository": _stage_repository,
			"enemy_factory": EnemyFactoryScript.new(_configs["combat_runtime"]),
			"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
			"session_rng": session_rng,
			"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(
				_configs
			),
		}
	)


func _new_character():
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior"
	)


func _set_instant_victory_profile(character) -> void:
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 1000000000.0
	character.foundation_def = 1000000000.0


func _create_instance_id(
	source_sequence: int, battle_serial: int, stage_number: int, drop_index: int
) -> String:
	_instance_id_call_count += 1
	return "bridge-%d-%d-%d-%d" % [
		source_sequence,
		battle_serial,
		stage_number,
		drop_index,
	]


func _create_empty_instance_id(
	_source_sequence: int, _battle_serial: int, _stage_number: int, _drop_index: int
) -> String:
	return ""


func _battle_payload(
	battle_serial: int, stage_number: int, outcome: String
) -> Dictionary:
	return {
		"stage_number": stage_number,
		"battle_serial": battle_serial,
		"battle_seed": 1000 + battle_serial,
		"outcome": outcome,
		"termination_reason": "unit_died" if outcome != "timeout" else "max_battle_duration",
		"duration_seconds": 1.0,
	}


func _normalized_results(results: Array) -> Array:
	var normalized: Array = []
	for result in results:
		normalized.append(_normalize_variant(result.to_dictionary()))
	return normalized


func _normalize_variant(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			return snappedf(float(value), NORMALIZATION_EPSILON)
		TYPE_DICTIONARY:
			var normalized_dictionary := {}
			for key in value:
				normalized_dictionary[key] = _normalize_variant(value[key])
			return normalized_dictionary
		TYPE_ARRAY:
			var normalized_array: Array = []
			for item in value:
				normalized_array.append(_normalize_variant(item))
			return normalized_array
		_:
			return value
