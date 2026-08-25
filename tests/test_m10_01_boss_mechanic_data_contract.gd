extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BalanceValidatorScript = preload("res://scripts/core/balance_validator.gd")
const BatchSimulationServiceScript = preload(
	"res://scripts/debug/batch_simulation_service.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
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

const EXPECTED_MAPPINGS := {
	10: ["黑风头目", "black_wind_chieftain_fury"],
	20: ["腐化树王", "corrupted_tree_king_regeneration"],
	30: ["遗迹守卫", "ruins_guardian_overload"],
	40: ["深渊猎手", "abyss_hunter_critical_guard"],
	50: ["深渊看守", "abyss_warden_shield_cycle"],
}

var _configs: Dictionary = {}


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_test_repository_contract()
	_test_frozen_mechanic_values()
	_test_validator_mechanic_contract()
	_test_validator_stage_cross_config()
	_test_stage_mapping()
	_test_enemy_and_combat_snapshot_plumbing()
	_test_session_pre_seed_contract()
	_test_debug_batch_data_plumbing()
	_test_m10_01_runtime_boundary()


func _test_repository_contract() -> void:
	var config: Dictionary = _configs["boss_mechanics"]
	assert_equal(config.get("schema_version"), 1.0, "Boss mechanics schema version")
	assert_equal(
		config.get("balance_version"),
		"0.1.1",
		"Boss mechanics uses the shared balance version",
	)
	assert_equal(
		(config.get("mechanics", []) as Array).size(),
		5,
		"BalanceRepository loads five formal Boss mechanics",
	)
	var repository = BossMechanicRepositoryScript.new(config)
	assert_true(
		repository.has_mechanic("black_wind_chieftain_fury"),
		"BossMechanicRepository indexes mechanics by id",
	)
	assert_true(
		repository.get_mechanic("missing_mechanic").is_empty(),
		"unknown Boss mechanic resolves to an empty dictionary",
	)
	var copied := repository.get_mechanic("black_wind_chieftain_fury")
	copied["display_name_zh"] = "changed"
	assert_equal(
		repository.get_mechanic("black_wind_chieftain_fury").get(
			"display_name_zh"
		),
		"狂暴",
		"BossMechanicRepository returns detached copies",
	)


func _test_frozen_mechanic_values() -> void:
	var repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	_assert_mechanic(
		repository,
		"black_wind_chieftain_fury",
		"periodic_atk_stack",
		"狂暴",
		"每10秒攻击提高5%，持续叠加。",
		{"interval_seconds": 10.0, "attack_per_stack_ratio": 0.05},
	)
	_assert_mechanic(
		repository,
		"corrupted_tree_king_regeneration",
		"periodic_max_hp_regeneration",
		"腐化再生",
		"每秒恢复最大生命的0.8%。",
		{"interval_seconds": 1.0, "max_hp_heal_ratio": 0.008},
	)
	_assert_mechanic(
		repository,
		"ruins_guardian_overload",
		"timed_defense_overload",
		"坚甲过载",
		"前15秒防御提高50%，之后进入过载并受到额外30%伤害。",
		{
			"fortified_duration_seconds": 15.0,
			"fortified_defense_multiplier": 1.5,
			"overload_incoming_damage_multiplier": 1.3,
		},
	)
	_assert_mechanic(
		repository,
		"abyss_hunter_critical_guard",
		"post_critical_defense_stack",
		"猎杀反制",
		"受到玩家暴击后防御提高10%，持续2秒，最多5层，新的暴击刷新持续时间。",
		{
			"defense_per_stack_ratio": 0.1,
			"max_stacks": 5,
			"duration_seconds": 2.0,
		},
	)
	_assert_mechanic(
		repository,
		"abyss_warden_shield_cycle",
		"periodic_damage_reduction_window",
		"深渊护盾",
		"每20秒获得持续5秒的护盾，护盾期间受到的伤害降低70%。",
		{
			"cycle_seconds": 20.0,
			"active_duration_seconds": 5.0,
			"incoming_damage_multiplier": 0.3,
		},
	)


func _test_validator_mechanic_contract() -> void:
	var duplicate := _copy_configs()
	_mechanic(duplicate, 1)["id"] = "black_wind_chieftain_fury"
	_assert_invalid(
		duplicate,
		"boss_mechanics.mechanics[1].id: duplicate id",
		"duplicate Boss mechanic ids are rejected",
	)

	var unknown_type := _copy_configs()
	_mechanic(unknown_type, 0)["type"] = "future_mechanic"
	_assert_invalid(
		unknown_type,
		"unsupported Boss mechanic type 'future_mechanic'",
		"unknown Boss mechanic types are rejected",
	)

	for missing_case in [
		[0, "interval_seconds"],
		[1, "max_hp_heal_ratio"],
		[2, "overload_incoming_damage_multiplier"],
		[3, "max_stacks"],
		[4, "active_duration_seconds"],
	]:
		var missing := _copy_configs()
		_mechanic(missing, int(missing_case[0])).erase(String(missing_case[1]))
		_assert_invalid(
			missing,
			String(missing_case[1]) + ":",
			"%s is required" % String(missing_case[1]),
		)

	var invalid_cases := [
		[0, "interval_seconds", 0.0, "must be greater than zero"],
		[0, "attack_per_stack_ratio", -0.01, "must not be negative"],
		[1, "max_hp_heal_ratio", 1.01, "expected a value in [0, 1]"],
		[2, "fortified_duration_seconds", INF, "must be finite"],
		[2, "fortified_defense_multiplier", 0.0, "must be greater than zero"],
		[2, "overload_incoming_damage_multiplier", -1.0, "must not be negative"],
		[3, "defense_per_stack_ratio", -0.1, "must not be negative"],
		[3, "max_stacks", 1.5, "expected an integer"],
		[3, "duration_seconds", NAN, "must be finite"],
		[4, "active_duration_seconds", 20.0, "must be less than cycle_seconds"],
		[4, "incoming_damage_multiplier", 1.01, "expected a value in [0, 1]"],
	]
	for invalid_case in invalid_cases:
		var invalid := _copy_configs()
		_mechanic(invalid, int(invalid_case[0]))[String(invalid_case[1])] = (
			invalid_case[2]
		)
		_assert_invalid(
			invalid,
			String(invalid_case[3]),
			"invalid %s is rejected" % String(invalid_case[1]),
		)


func _test_validator_stage_cross_config() -> void:
	var missing_id := _copy_configs()
	_stage(missing_id, 10).erase("boss_mechanic_id")
	_assert_invalid(
		missing_id,
		"boss_mechanic_id: expected a string",
		"Boss Stage without mechanic id is rejected",
	)

	var unknown_id := _copy_configs()
	_stage(unknown_id, 10)["boss_mechanic_id"] = "missing_mechanic"
	_assert_invalid(
		unknown_id,
		"unknown Boss mechanic 'missing_mechanic'",
		"Boss Stage unknown mechanic references are rejected",
	)

	var non_boss_reference := _copy_configs()
	_stage(non_boss_reference, 1)["boss_mechanic_id"] = (
		"black_wind_chieftain_fury"
	)
	_assert_invalid(
		non_boss_reference,
		"only Boss stages may define a Boss mechanic",
		"Normal and Elite stages cannot carry Boss mechanic ids",
	)

	var duplicate_mapping := _copy_configs()
	_stage(duplicate_mapping, 20)["boss_mechanic_id"] = (
		"black_wind_chieftain_fury"
	)
	_assert_invalid(
		duplicate_mapping,
		"already assigned to another Boss stage",
		"the five current Boss stages receive unique mechanics",
	)


func _test_stage_mapping() -> void:
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	for stage_number in EXPECTED_MAPPINGS:
		var stage: Dictionary = stage_repository.get_stage(stage_number)
		var expected: Array = EXPECTED_MAPPINGS[stage_number]
		assert_equal(
			stage.get("enemy_display_name_zh"),
			expected[0],
			"Stage %d Boss display name mapping" % stage_number,
		)
		assert_equal(
			stage.get("boss_mechanic_id"),
			expected[1],
			"Stage %d Boss mechanic mapping" % stage_number,
		)
	for stage_number in [1, 9, 11, 19]:
		assert_false(
			stage_repository.get_stage(stage_number).has("boss_mechanic_id"),
			"Normal/Elite Stage %d has no mechanic field" % stage_number,
		)


func _test_enemy_and_combat_snapshot_plumbing() -> void:
	var mechanic_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	var factory = EnemyFactoryScript.new(
		_configs["combat_runtime"], mechanic_repository
	)
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var boss_stage := stage_repository.get_stage(40)
	var boss = factory.create_from_stage(boss_stage)
	assert_true(boss != null, "Boss Enemy resolves its mechanic config")
	if boss == null:
		return
	var enemy_snapshot: Dictionary = boss.to_dictionary()
	assert_equal(
		enemy_snapshot.get("enemy_display_name_zh"),
		"深渊猎手",
		"EnemyState carries the Stage display name",
	)
	assert_equal(
		enemy_snapshot.get("boss_mechanic_id"),
		"abyss_hunter_critical_guard",
		"EnemyState carries the Stage mechanic id",
	)
	assert_equal(
		(enemy_snapshot.get("boss_mechanic", {}) as Dictionary).get("type"),
		"post_critical_defense_stack",
		"EnemyState carries the resolved mechanic config",
	)
	(enemy_snapshot["boss_mechanic"] as Dictionary)["type"] = "changed"
	assert_equal(
		(boss.to_dictionary()["boss_mechanic"] as Dictionary).get("type"),
		"post_critical_defense_stack",
		"EnemyState mechanic snapshots are detached",
	)

	var normal = factory.create_from_stage(stage_repository.get_stage(1))
	var normal_snapshot: Dictionary = normal.to_dictionary()
	assert_equal(
		normal_snapshot.get("boss_mechanic_id"),
		"",
		"Normal enemy uses the stable empty mechanic id",
	)
	assert_true(
		(normal_snapshot.get("boss_mechanic", {}) as Dictionary).is_empty(),
		"Normal enemy carries no active mechanic config",
	)

	var engine = CombatEngineScript.new(
		_configs["core_stats"], _configs["combat_runtime"], GameRNGScript.new(101)
	)
	assert_true(
		engine.start_battle(_durable_player(), "warrior", 1, boss, {}),
		"CombatEngine accepts a Boss data-contract snapshot",
	)
	var combat_enemy: Dictionary = engine.get_state()["enemy"]
	assert_equal(
		combat_enemy.get("boss_mechanic_id"),
		"abyss_hunter_critical_guard",
		"CombatState preserves the mechanic id",
	)
	assert_equal(
		combat_enemy.get("boss_mechanic"),
		boss.to_dictionary().get("boss_mechanic"),
		"CombatState preserves the detached resolved config",
	)
	(combat_enemy["boss_mechanic"] as Dictionary)["type"] = "changed"
	assert_equal(
		(engine.get_state()["enemy"]["boss_mechanic"] as Dictionary).get("type"),
		"post_critical_defense_stack",
		"CombatEngine get_state returns detached mechanic truth",
	)


func _test_session_pre_seed_contract() -> void:
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var boss_stage := stage_repository.get_stage(10)
	boss_stage["number"] = 1
	var valid_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	var valid_rng = ScriptedSeedRNGScript.new([7001])
	var valid_session = _new_session(
		boss_stage, valid_repository, valid_rng, valid_repository
	)
	assert_true(valid_session.start_auto_battle(), "valid Boss encounter starts")
	assert_equal(valid_rng.call_count, 1, "valid Boss encounter allocates one seed")
	assert_equal(
		valid_session.get_current_combat_state()["enemy"].get(
			"boss_mechanic_id"
		),
		"black_wind_chieftain_fury",
		"valid Boss encounter passes the resolved config into CombatEngine",
	)

	var missing_rng = ScriptedSeedRNGScript.new([7002])
	var missing_session = _new_session(boss_stage, null, missing_rng, null)
	_assert_pre_seed_failure(
		missing_session, missing_rng, "missing Boss mechanic repository"
	)
	var factory_missing_rng = ScriptedSeedRNGScript.new([7006])
	var factory_missing_session = _new_session(
		boss_stage, valid_repository, factory_missing_rng, null
	)
	_assert_pre_seed_failure(
		factory_missing_session,
		factory_missing_rng,
		"missing EnemyFactory Boss mechanic dependency",
	)

	var invalid_config := {
		"mechanics": [
			{
				"id": "black_wind_chieftain_fury",
				"type": "unsupported_type",
			}
		]
	}
	var invalid_repository = BossMechanicRepositoryScript.new(invalid_config)
	var invalid_rng = ScriptedSeedRNGScript.new([7003])
	var invalid_session = _new_session(
		boss_stage, invalid_repository, invalid_rng, invalid_repository
	)
	_assert_pre_seed_failure(
		invalid_session, invalid_rng, "invalid resolved Boss mechanic"
	)

	var incomplete_config := {
		"mechanics": [
			{
				"id": "black_wind_chieftain_fury",
				"type": "periodic_atk_stack",
				"display_name_zh": "狂暴",
				"description_zh": "fixture",
				"interval_seconds": 10.0,
			}
		]
	}
	var incomplete_repository = BossMechanicRepositoryScript.new(
		incomplete_config
	)
	var incomplete_rng = ScriptedSeedRNGScript.new([7005])
	var incomplete_session = _new_session(
		boss_stage, incomplete_repository, incomplete_rng, incomplete_repository
	)
	_assert_pre_seed_failure(
		incomplete_session,
		incomplete_rng,
		"incomplete resolved Boss mechanic",
	)

	var normal_rng = ScriptedSeedRNGScript.new([7004])
	var normal_session = _new_session(
		stage_repository.get_stage(1), null, normal_rng, null
	)
	assert_true(normal_session.start_auto_battle(), "Normal encounter path still starts")
	assert_equal(normal_rng.call_count, 1, "Normal encounter still allocates one seed")
	assert_true(
		(
			normal_session.get_current_combat_state()["enemy"].get(
				"boss_mechanic", {}
			) as Dictionary
		).is_empty(),
		"Normal encounter has no mechanic config",
	)


func _test_m10_01_runtime_boundary() -> void:
	var priorities: Array = _configs["combat_runtime"].get(
		"same_timestamp_priorities", []
	)
	var priority_ids: Array[String] = []
	for priority_value in priorities:
		priority_ids.append(String((priority_value as Dictionary).get("id", "")))
	assert_equal(
		priority_ids,
		[
			"boss_mechanic",
			"status_tick",
			"player_skill",
			"player_basic_attack",
			"enemy_basic_attack",
			"status_expire",
		],
		"M10-02 enables the frozen boss_mechanic runtime priority",
	)
	var repository = BossMechanicRepositoryScript.new(_configs["boss_mechanics"])
	var factory = EnemyFactoryScript.new(_configs["combat_runtime"], repository)
	var stage := StageRepositoryScript.new(_configs["stages"]).get_stage(10)
	var enemy = factory.create_from_stage(stage)
	var engine = CombatEngineScript.new(
		_configs["core_stats"], _configs["combat_runtime"], GameRNGScript.new(202)
	)
	assert_true(
		engine.start_battle(_durable_player(), "warrior", 1, enemy, {}),
		"Boss battle starts with detached mechanic runtime state",
	)
	engine.advance(30.0)
	var state_enemy: Dictionary = engine.get_state()["enemy"]
	assert_approx(
		float(state_enemy.get("atk", 0.0)),
		float(stage["atk"]),
		"M10-02 keeps battle-start Base ATK in the enemy snapshot",
	)
	assert_approx(
		float(state_enemy.get("def", 0.0)),
		float(stage["def"]),
		"M10-02 keeps battle-start Base DEF in the enemy snapshot",
	)


func _test_debug_batch_data_plumbing() -> void:
	var service = BatchSimulationServiceScript.new(
		_configs["core_stats"],
		_configs["professions"],
		_configs["stages"],
		_configs["combat_runtime"],
		_configs["skills"],
		_configs["boss_mechanics"],
	)
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	var result: Dictionary = service.run(character, 10, 8080, 1)
	assert_true(result.get("ok", false), "Debug batch resolves a Boss Stage enemy")
	assert_equal(
		result.get("completed_battles"),
		1,
		"Debug batch completes one Boss data-contract battle",
	)


func _assert_mechanic(
	repository,
	mechanic_id: String,
	mechanic_type: String,
	display_name_zh: String,
	description_zh: String,
	expected_parameters: Dictionary
) -> void:
	var mechanic: Dictionary = repository.get_mechanic(mechanic_id)
	assert_equal(mechanic.get("id"), mechanic_id, "%s id" % mechanic_id)
	assert_equal(mechanic.get("type"), mechanic_type, "%s type" % mechanic_id)
	assert_equal(
		mechanic.get("display_name_zh"),
		display_name_zh,
		"%s display name" % mechanic_id,
	)
	assert_equal(
		mechanic.get("description_zh"),
		description_zh,
		"%s description" % mechanic_id,
	)
	for parameter_id in expected_parameters:
		assert_approx(
			float(mechanic.get(parameter_id, -1.0)),
			float(expected_parameters[parameter_id]),
			"%s %s" % [mechanic_id, parameter_id],
		)


func _new_session(
	stage: Dictionary,
	boss_mechanic_repository,
	session_rng,
	factory_boss_mechanic_repository
):
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	return BattleSessionControllerScript.new(
		{
			"character_state": character,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_runtime": _configs["combat_runtime"],
			"session_runtime": _configs["session_runtime"],
			"stage_repository": StageRepositoryScript.new({"stages": [stage]}),
			"boss_mechanic_repository": boss_mechanic_repository,
			"enemy_factory": EnemyFactoryScript.new(
				_configs["combat_runtime"], factory_boss_mechanic_repository
			),
			"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
			"session_rng": session_rng,
			"reward_settlement_service": (
				RewardRuntimeFactoryScript.create_settlement_service(_configs)
			),
		}
	)


func _assert_pre_seed_failure(session, session_rng, label: String) -> void:
	assert_false(session.start_auto_battle(), "%s rejects Start" % label)
	var state: Dictionary = session.get_state()
	assert_equal(
		state.get("technical_stop_reason"),
		"invalid_boss_mechanic",
		"%s reports the stable technical reason" % label,
	)
	assert_equal(session_rng.call_count, 0, "%s consumes no session seed" % label)
	assert_equal(
		state.get("start_attempt_serial"),
		0,
		"%s records no start attempt" % label,
	)


func _durable_player() -> Dictionary:
	return {
		"hp": 1000000000.0,
		"atk": 0.0,
		"def": 1000000000.0,
		"aps": 0.0,
		"crit_rate": 0.0,
		"crit_damage_multiplier": 1.5,
		"penetration": 0.0,
		"haste": 0.0,
		"skill_damage_multiplier": 1.0,
		"burn_damage_multiplier": 1.0,
	}


func _copy_configs() -> Dictionary:
	return _configs.duplicate(true)


func _mechanic(configs: Dictionary, index: int) -> Dictionary:
	return (
		((configs["boss_mechanics"] as Dictionary)["mechanics"] as Array)[index]
		as Dictionary
	)


func _stage(configs: Dictionary, stage_number: int) -> Dictionary:
	return (
		((configs["stages"] as Dictionary)["stages"] as Array)[stage_number - 1]
		as Dictionary
	)


func _assert_invalid(configs: Dictionary, needle: String, message: String) -> void:
	var errors: Array[String] = BalanceValidatorScript.validate_all(configs)
	assert_contains("\n".join(errors), needle, message)
