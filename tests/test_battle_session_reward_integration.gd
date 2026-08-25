extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const FailingResourceWalletScript = preload(
	"res://tests/support/failing_resource_wallet.gd"
)
const ProgressionMathScript = preload("res://scripts/core/progression_math.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

const PHASE_BATTLE := "battle"
const PHASE_INTERMISSION := "intermission"
const PHASE_REVIVE := "revive"
const PHASE_TECHNICAL_STOP := "technical_stop"
const NORMALIZATION_EPSILON := 0.00000001

var _configs: Dictionary = {}
var _created_combat_rngs: Array = []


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
	_test_normal_victory_settles_four_rewards_and_events()
	_test_elite_and_boss_materialized_rewards_and_repeat_bonus()
	_test_defeat_and_timeout_settle_nothing()
	_test_character_profession_multilevel_cap_and_milestone_events()
	_test_large_delta_next_encounter_uses_growth_snapshot()
	_test_mid_battle_profession_switch_preserves_reward_ownership()
	_test_settlement_failure_is_atomic_technical_stop()
	_test_boss_settlement_failure_preserves_failure_cycle()
	_test_fps_same_seed_growth_and_rng_fingerprint()


func _test_normal_victory_settles_four_rewards_and_events() -> void:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(character)
	var controller = fixture["controller"]
	var wallet = fixture["wallet"]
	var stage_one := _get_stage_config(1)
	assert_true(controller.start_auto_battle(), "normal reward Session starts")
	var metadata: Dictionary = controller.get_active_encounter_metadata()
	assert_equal(metadata["profession_id_snapshot"], "warrior", "encounter freezes profession id")
	assert_equal(metadata["profession_level_snapshot"], 1, "encounter freezes profession level")
	assert_equal(metadata["stage_snapshot"], stage_one, "encounter freezes materialized Stage")
	var encounter_events := _events_of_type(
		controller.get_session_events(), "encounter_started"
	)
	assert_equal(encounter_events.size(), 1, "encounter_started is emitted once")
	if not encounter_events.is_empty():
		var payload: Dictionary = encounter_events[0]["payload"]
		assert_equal(payload["profession_id_snapshot"], "warrior", "start event exposes profession id")
		assert_equal(payload["profession_level_snapshot"], 1, "start event exposes profession level")

	var battle_a_snapshot: Dictionary = controller.get_current_combat_state()
	controller.advance(0.0)
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], PHASE_INTERMISSION, "normal victory enters intermission")
	assert_equal(character.current_exp, int(stage_one["exp_reward"]), "Character EXP settles")
	assert_equal(character.cultivation, int(stage_one["cultivation_reward"]), "Cultivation settles")
	assert_equal(wallet.get_gold(), int(stage_one["gold_reward"]), "Gold settles to ResourceWallet")
	assert_equal(character.profession_exp, int(stage_one["profession_exp_reward"]), "Profession EXP settles")
	var settlement: Dictionary = state["last_reward_settlement"]
	assert_true(bool(settlement["success"]), "last settlement is successful")
	assert_equal(settlement["battle_serial"], 1, "settlement records battle serial")
	assert_equal(settlement["stage_number"], 1, "settlement records Stage")
	assert_equal(settlement["enemy_type_id"], "normal", "settlement records enemy type")
	assert_true(bool(settlement["first_progression_clear"]), "Stage 1 is first progression clear")
	assert_equal(settlement["profession_id_snapshot"], "warrior", "settlement records profession id snapshot")
	assert_equal(settlement["profession_level_snapshot"], 1, "settlement records profession level snapshot")
	assert_equal(settlement["grant"]["character_exp"], stage_one["exp_reward"], "grant uses materialized EXP")
	assert_equal(settlement["grant"]["cultivation"], stage_one["cultivation_reward"], "grant uses materialized Cultivation")
	assert_equal(settlement["grant"]["gold"], stage_one["gold_reward"], "grant uses materialized Gold")
	assert_equal(settlement["grant"]["profession_exp"], stage_one["profession_exp_reward"], "grant uses materialized Profession EXP")
	assert_equal(settlement["gold_before"], 0, "settlement records Gold before")
	assert_equal(settlement["gold_after"], stage_one["gold_reward"], "settlement records Gold after")
	assert_equal(settlement["gold_gained"], stage_one["gold_reward"], "settlement records Gold gained")
	assert_equal(
		_event_types_from(controller.get_session_events(), "battle_finished"),
		["battle_finished", "reward_settled", "stage_cleared", "phase_changed"],
		"normal success event order has no fake level events",
	)
	assert_false(
		battle_a_snapshot.is_empty(),
		"ended CombatState snapshot remains available to the test as detached data",
	)

	var exposed_state: Dictionary = controller.get_state()
	(exposed_state["last_reward_settlement"]["grant"] as Dictionary)["gold"] = -1
	assert_equal(
		controller.get_state()["last_reward_settlement"]["grant"]["gold"],
		stage_one["gold_reward"],
		"last_reward_settlement is deep-copied",
	)
	var exposed_events: Array = controller.get_session_events()
	var reward_event_index := _first_event_index(exposed_events, "reward_settled")
	if reward_event_index >= 0:
		(exposed_events[reward_event_index]["payload"]["grant"] as Dictionary)["gold"] = -1
	assert_equal(
		_events_of_type(controller.get_session_events(), "reward_settled")[0]["payload"]["grant"]["gold"],
		stage_one["gold_reward"],
		"reward_settled event payload is deep-copied",
	)


func _test_elite_and_boss_materialized_rewards_and_repeat_bonus() -> void:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var stage_config := {"stages": _stage_subset(10)}
	var fixture := _new_fixture(
		character,
		{"stage_repository": StageRepositoryScript.new(stage_config)},
	)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "elite/Boss reward Session starts")
	controller.advance(5.0)
	var reward_events := _events_of_type(controller.get_session_events(), "reward_settled")
	var elite_rewards := _reward_payloads_for_stage(reward_events, 9)
	var boss_rewards := _reward_payloads_for_stage(reward_events, 10)
	assert_equal(elite_rewards.size(), 1, "Stage 9 Elite settles once")
	assert_equal(boss_rewards.size(), 2, "Stage 10 Boss first clear and repeat both settle")
	var stage_nine := _get_stage_config(9)
	var stage_ten := _get_stage_config(10)
	if not elite_rewards.is_empty():
		assert_equal(elite_rewards[0]["grant"]["character_exp"], stage_nine["exp_reward"], "Elite EXP is already materialized")
		assert_equal(elite_rewards[0]["grant"]["gold"], stage_nine["gold_reward"], "Elite Gold is already materialized")
		assert_equal(elite_rewards[0]["grant"]["boss_first_clear_exp_bonus"], 0, "non-Boss first clear has no Boss bonus")
	if boss_rewards.size() == 2:
		var first_boss: Dictionary = boss_rewards[0]
		var repeat_boss: Dictionary = boss_rewards[1]
		assert_true(first_boss["first_progression_clear"], "first Boss is progression clear")
		assert_false(repeat_boss["first_progression_clear"], "repeat Boss is not progression clear")
		assert_equal(first_boss["grant"]["character_exp"], int(stage_ten["exp_reward"]) * 2, "first Boss doubles Character EXP")
		assert_equal(first_boss["grant"]["boss_first_clear_exp_bonus"], stage_ten["exp_reward"], "first Boss bonus equals base EXP")
		assert_equal(first_boss["grant"]["materials"], {"body_refinement_core": 1}, "first Boss reward event exposes configured Core")
		assert_equal(repeat_boss["grant"]["character_exp"], stage_ten["exp_reward"], "repeat Boss retains base EXP")
		assert_equal(repeat_boss["grant"]["boss_first_clear_exp_bonus"], 0, "repeat Boss has no first-clear bonus")
		assert_equal(repeat_boss["grant"]["materials"], {}, "repeat Boss reward event exposes no Core")
		for reward_id in ["cultivation", "gold", "profession_exp"]:
			var stage_reward_id: String = {
				"cultivation": "cultivation_reward",
				"gold": "gold_reward",
				"profession_exp": "profession_exp_reward",
			}[reward_id]
			assert_equal(first_boss["grant"][reward_id], stage_ten[stage_reward_id], "first Boss leaves %s unchanged" % reward_id)
			assert_equal(repeat_boss["grant"][reward_id], stage_ten[stage_reward_id], "repeat Boss grants base %s" % reward_id)
	assert_equal(fixture["wallet"].get_material("body_refinement_core"), 1, "Session first-clear history grants exactly one Core across repeat Boss")


func _test_defeat_and_timeout_settle_nothing() -> void:
	var defeated_character = _new_character()
	_set_fragile_profile(defeated_character)
	var defeated_before: Dictionary = defeated_character.to_dictionary()
	var defeat_fixture := _new_fixture(defeated_character)
	var defeat_controller = defeat_fixture["controller"]
	assert_true(defeat_controller.start_auto_battle(), "defeat reward fixture starts")
	defeat_controller.advance(1.0)
	assert_equal(defeat_controller.get_state()["phase"], PHASE_REVIVE, "defeat keeps revive flow")
	assert_equal(defeated_character.to_dictionary(), defeated_before, "defeat mutates no growth")
	assert_equal(defeat_fixture["wallet"].get_gold(), 0, "defeat grants no Gold")
	assert_true(defeat_controller.get_state()["last_reward_settlement"].is_empty(), "defeat records no settlement")
	assert_true(_events_of_type(defeat_controller.get_session_events(), "reward_settled").is_empty(), "defeat emits no reward event")

	var timeout_character = _new_character()
	timeout_character.foundation_hp = 1000000000.0
	timeout_character.foundation_atk = 0.0
	timeout_character.foundation_def = 1000000000.0
	var timeout_before: Dictionary = timeout_character.to_dictionary()
	var timeout_runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	timeout_runtime["max_battle_duration_seconds"] = 0.1
	var timeout_fixture := _new_fixture(
		timeout_character, {"combat_runtime": timeout_runtime}
	)
	var timeout_controller = timeout_fixture["controller"]
	assert_true(timeout_controller.start_auto_battle(), "timeout reward fixture starts")
	timeout_controller.advance(1.0)
	var timeout_state: Dictionary = timeout_controller.get_state()
	assert_equal(timeout_state["phase"], PHASE_TECHNICAL_STOP, "timeout remains technical stop")
	assert_equal(timeout_state["technical_stop_reason"], "max_battle_duration", "timeout keeps combat reason")
	assert_equal(timeout_character.to_dictionary(), timeout_before, "timeout mutates no growth")
	assert_equal(timeout_fixture["wallet"].get_gold(), 0, "timeout grants no Gold")
	assert_true(timeout_state["last_reward_settlement"].is_empty(), "timeout records no settlement")
	assert_true(_events_of_type(timeout_controller.get_session_events(), "reward_settled").is_empty(), "timeout emits no reward event")


func _test_character_profession_multilevel_cap_and_milestone_events() -> void:
	var progression_math = ProgressionMathScript.new(_configs["progression"])
	var character_exp := 1000
	for level in range(1, 100):
		character_exp += int(progression_math.exp_to_next_level(level, 1))
	var profession_exp := 500
	for level in range(1, 30):
		profession_exp += int(progression_math.profession_exp_to_next(level))
	var stage_one := _get_stage_config(1)
	stage_one["exp_reward"] = character_exp
	stage_one["profession_exp_reward"] = profession_exp
	var character = _new_character()
	_set_instant_victory_profile(character)
	var foundation_before: Dictionary = character.foundation_snapshot()
	var fixture := _new_fixture(
		character,
		{"stage_repository": StageRepositoryScript.new({"stages": [stage_one]})},
	)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "multi-level Session fixture starts")
	controller.advance(0.0)
	var settlement: Dictionary = controller.get_state()["last_reward_settlement"]
	assert_equal(character.level, 100, "one Session settlement reaches Character Lv.100")
	assert_equal(character.current_exp, 0, "Lv.100 stores zero Character EXP")
	assert_equal(character.cultivation, int(stage_one["cultivation_reward"]) + 700, "Character overflow converts at 70% floor")
	assert_approx(character.foundation_hp, float(foundation_before["hp"]) + 99.0 * 6.0, "all Character HP growth commits")
	assert_approx(character.foundation_atk, float(foundation_before["atk"]) + 99.0 * 1.5, "all Character ATK growth commits")
	assert_approx(
		character.foundation_def,
		float(foundation_before["def"]) + 99.0 * 0.45,
		"all Character DEF growth commits",
		0.0001,
	)
	assert_equal(character.profession_level, 30, "one Session settlement reaches Profession cap")
	assert_equal(character.profession_exp, 0, "Profession cap stores zero EXP")
	assert_equal(settlement["profession_progression"]["discarded_profession_exp"], 500, "Profession overflow is discarded at cap")
	assert_equal(settlement["profession_progression"]["milestones_reached"], [10, 20, 30], "all crossed milestones are retained")
	assert_equal(
		_event_types_from(controller.get_session_events(), "battle_finished"),
		[
			"battle_finished",
			"reward_settled",
			"character_level_changed",
			"profession_level_changed",
			"profession_milestone_reached",
			"profession_milestone_reached",
			"profession_milestone_reached",
			"stage_cleared",
			"progression_completed",
			"phase_changed",
		],
		"multi-level success events follow the frozen order",
	)
	var character_events := _events_of_type(controller.get_session_events(), "character_level_changed")
	assert_equal(character_events[0]["payload"]["levels_gained"], 99, "Character level event aggregates all levels")
	var profession_events := _events_of_type(controller.get_session_events(), "profession_level_changed")
	assert_equal(profession_events[0]["payload"]["levels_gained"], 29, "Profession level event aggregates all levels")
	var milestone_events := _events_of_type(controller.get_session_events(), "profession_milestone_reached")
	assert_equal(
		[
			milestone_events[0]["payload"]["milestone_level"],
			milestone_events[1]["payload"]["milestone_level"],
			milestone_events[2]["payload"]["milestone_level"],
		],
		[10, 20, 30],
		"milestone events are emitted in ascending order",
	)


func _test_large_delta_next_encounter_uses_growth_snapshot() -> void:
	var character = _new_character()
	var progression_math = ProgressionMathScript.new(_configs["progression"])
	character.current_exp = int(progression_math.exp_to_next_level(1, 1)) - int(
		_get_stage_config(1)["exp_reward"]
	)
	character.set_active_profession_progress(
		9,
		int(progression_math.profession_exp_to_next(9))
		- int(_get_stage_config(1)["profession_exp_reward"]),
	)
	character.foundation_hp = 1000.0
	character.foundation_atk = 1000000000.0
	character.foundation_def = 1000.0
	var stages := _stage_subset(2)
	stages[1]["hp"] = 1000000000000000.0
	stages[1]["atk"] = 0
	var fixture := _new_fixture(
		character,
		{"stage_repository": StageRepositoryScript.new({"stages": stages})},
	)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "large-delta growth fixture starts")
	var battle_a: Dictionary = controller.get_current_combat_state()
	var battle_a_player: Dictionary = battle_a["player"].duplicate(true)
	controller.advance(0.5)
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], PHASE_BATTLE, "one large delta reaches active Battle B")
	assert_equal(state["battle_serial"], 2, "one large delta starts Battle B")
	assert_equal(character.level, 2, "Battle A Character level settles before Battle B")
	assert_equal(character.profession_level, 10, "Battle A Profession milestone settles before Battle B")
	var battle_b: Dictionary = controller.get_current_combat_state()
	var battle_b_player: Dictionary = battle_b["player"]
	assert_true(float(battle_b_player["max_hp"]) > float(battle_a_player["max_hp"]), "Battle B HP reflects Battle A growth")
	var expected_stats: Dictionary = StatCalculatorScript.calculate(
		character, _configs["core_stats"], _configs["professions"]
	)
	assert_approx(battle_b_player["max_hp"], expected_stats["hp"], "Battle B uses natural StatCalculator re-snapshot")
	assert_equal(battle_a["player"], battle_a_player, "Battle A detached CombatState is not reverse-mutated")
	var metadata: Dictionary = controller.get_active_encounter_metadata()
	assert_equal(metadata["stage_number"], 2, "Battle B metadata is Stage 2")
	assert_equal(metadata["profession_level_snapshot"], 10, "Battle B snapshots upgraded Profession level")


func _test_mid_battle_profession_switch_preserves_reward_ownership() -> void:
	var character = _new_character("warrior")
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(character)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "profession ownership fixture starts")
	var metadata_before: Dictionary = controller.get_active_encounter_metadata()
	assert_equal(metadata_before["profession_id_snapshot"], "warrior", "Battle A snapshots Warrior")
	assert_true(controller.request_profession_change("mage"), "normal battle permits active profession switch")
	assert_equal(character.profession_id, "mage", "active profession becomes Mage")
	assert_equal(controller.get_active_encounter_metadata(), metadata_before, "Battle A metadata remains frozen")
	controller.advance(0.0)
	assert_equal(character.get_profession_progress("warrior")["exp"], _get_stage_config(1)["profession_exp_reward"], "Battle A EXP belongs to Warrior")
	assert_equal(character.get_profession_progress("mage")["exp"], 0, "Mage receives no Battle A EXP")
	assert_equal(character.profession_id, "mage", "settlement does not switch active profession back")
	character.foundation_atk = 0.0
	controller.advance(0.5)
	assert_equal(controller.get_state()["phase"], PHASE_BATTLE, "next encounter starts as Mage")
	assert_equal(controller.get_active_encounter_metadata()["profession_id_snapshot"], "mage", "Battle B snapshots Mage")
	assert_equal(controller.get_current_combat_state()["player"]["profession_id"], "mage", "Battle B fights as Mage")


func _test_settlement_failure_is_atomic_technical_stop() -> void:
	var wallet = FailingResourceWalletScript.new(_configs["resources"])
	wallet.fail_add_gold = true
	var character = _new_character()
	_set_instant_victory_profile(character)
	var before: Dictionary = character.to_dictionary()
	var fixture := _new_fixture(character, {}, wallet)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "settlement failure fixture starts")
	controller.advance(0.0)
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], PHASE_TECHNICAL_STOP, "settlement failure enters technical stop")
	assert_equal(state["technical_stop_reason"], "reward_settlement_failed", "settlement failure uses stable reason")
	assert_true(state["is_paused"], "settlement failure stops automatic battle")
	assert_equal(state["highest_cleared_stage"], 0, "settlement failure does not clear Stage")
	assert_equal(state["highest_stable_normal_stage"], 0, "settlement failure does not set stable Stage")
	assert_false(state["progression_complete"], "settlement failure does not complete progression")
	assert_approx(state["phase_time_remaining"], 0.0, "settlement failure schedules no intermission")
	assert_equal(character.to_dictionary(), before, "failed settlement rolls back all Character and Profession growth")
	assert_equal(wallet.get_gold(), 0, "failed settlement leaves Wallet unchanged")
	assert_true(state["last_reward_settlement"].is_empty(), "failed result is not stored as last success")
	assert_equal(_events_of_type(controller.get_session_events(), "battle_finished").size(), 1, "battle_finished fact is retained")
	for event_type in [
		"reward_settled",
		"character_level_changed",
		"profession_level_changed",
		"profession_milestone_reached",
		"stage_cleared",
		"progression_completed",
	]:
		assert_true(_events_of_type(controller.get_session_events(), event_type).is_empty(), "failure emits no successful %s event" % event_type)


func _test_boss_settlement_failure_preserves_failure_cycle() -> void:
	var wallet = FailingResourceWalletScript.new(_configs["resources"])
	var character = _new_character()
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(character, {}, wallet)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "Boss failure-cycle fixture starts")
	controller.advance(4.0)
	assert_equal(controller.get_state()["highest_cleared_stage"], 9, "fixture clears through Elite Stage 9")
	_set_fragile_profile(character)
	controller.advance(0.5)
	assert_equal(controller.get_active_encounter_metadata()["enemy_type_id"], "boss", "fixture starts Boss")
	controller.advance(1.0)
	var failed_boss_state: Dictionary = controller.get_state()
	assert_equal(failed_boss_state["phase"], PHASE_REVIVE, "Boss defeat enters revive")
	assert_equal(failed_boss_state["boss_failure_stage"], 10, "Boss failure Stage is recorded")
	assert_equal(failed_boss_state["consecutive_boss_failures"], 1, "Boss failure streak is one")
	var last_success_before: Dictionary = failed_boss_state["last_reward_settlement"].duplicate(true)
	_set_instant_victory_profile(character)
	wallet.fail_add_gold = true
	var growth_before_failure: Dictionary = character.to_dictionary()
	var gold_before_failure: int = wallet.get_gold()
	var reward_events_before := _events_of_type(controller.get_session_events(), "reward_settled").size()
	controller.advance(5.0)
	var stopped: Dictionary = controller.get_state()
	assert_equal(stopped["phase"], PHASE_TECHNICAL_STOP, "Boss settlement failure stops Session")
	assert_equal(stopped["technical_stop_reason"], "reward_settlement_failed", "Boss settlement failure uses stable reason")
	assert_equal(stopped["highest_cleared_stage"], 9, "Boss settlement failure does not advance progression")
	assert_equal(stopped["highest_stable_normal_stage"], 8, "Boss settlement failure preserves stable normal")
	assert_equal(stopped["boss_failure_stage"], 10, "Boss settlement failure preserves failed Boss identity")
	assert_equal(stopped["consecutive_boss_failures"], 1, "Boss settlement failure does not reset streak")
	assert_equal(stopped["last_reward_settlement"], last_success_before, "failed Boss result does not replace last success")
	assert_equal(character.to_dictionary(), growth_before_failure, "failed Boss settlement is atomic")
	assert_equal(wallet.get_gold(), gold_before_failure, "failed Boss settlement preserves existing Gold")
	assert_equal(_events_of_type(controller.get_session_events(), "reward_settled").size(), reward_events_before, "failed Boss settlement emits no reward event")


func _test_fps_same_seed_growth_and_rng_fingerprint() -> void:
	var fps_10 := _run_growth_fingerprint(0.1)
	var fps_30 := _run_growth_fingerprint(1.0 / 30.0)
	var fps_60 := _run_growth_fingerprint(1.0 / 60.0)
	var replay := _run_growth_fingerprint(1.0 / 30.0)
	assert_equal(fps_30, fps_10, "30 FPS growth/reward fingerprint matches 10 FPS")
	assert_equal(fps_60, fps_10, "60 FPS growth/reward fingerprint matches 10 FPS")
	assert_equal(replay, fps_30, "same-seed growth/reward replay is identical")
	assert_equal(fps_10["session_rng_calls"], fps_10["battle_serial"], "Reward consumes no extra Session seeds")
	assert_equal((fps_10["reward_events"] as Array).size(), 3, "fixed fixture settles exactly three victories")
	var expected_gold := 0
	for stage_number in [1, 2, 3]:
		expected_gold += int(_get_stage_config(stage_number)["gold_reward"])
	assert_equal(fps_10["wallet"]["gold"], expected_gold, "FPS fixture retains exact long-term Gold")


func _run_growth_fingerprint(delta_seconds: float) -> Dictionary:
	_created_combat_rngs.clear()
	var character = _new_character()
	_set_instant_victory_profile(character)
	var session_rng = CountingSeedRNGScript.new(24681357)
	var fixture := _new_fixture(character, {"session_rng": session_rng})
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "FPS growth fixture starts")
	var supplied := 0.0
	while supplied < 1.1:
		var step := minf(delta_seconds, 1.1 - supplied)
		controller.advance(step)
		supplied += step
	var combat_rng_calls: Array[int] = []
	for combat_rng in _created_combat_rngs:
		combat_rng_calls.append(int(combat_rng.call_count))
	var state: Dictionary = controller.get_state()
	return _normalize_variant(
		{
			"character": character.to_dictionary(),
			"wallet": fixture["wallet"].to_dictionary(),
			"session_state": state,
			"session_events": controller.get_session_events(),
			"reward_events": _events_of_type(
				controller.get_session_events(), "reward_settled"
			),
			"session_rng_calls": session_rng.call_count,
			"combat_rng_calls": combat_rng_calls,
			"battle_serial": int(state["battle_serial"]),
		}
	)


func _new_fixture(
	character,
	overrides: Dictionary = {},
	wallet_override = null
) -> Dictionary:
	var reward_runtime := RewardRuntimeFactoryScript.create(
		_configs, wallet_override
	)
	var boss_mechanic_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	var dependencies := {
		"character_state": character,
		"core_stats": _configs["core_stats"],
		"professions": _configs["professions"],
		"combat_runtime": _configs["combat_runtime"],
		"session_runtime": _configs["session_runtime"],
		"stage_repository": StageRepositoryScript.new(_configs["stages"]),
		"boss_mechanic_repository": boss_mechanic_repository,
		"enemy_factory": EnemyFactoryScript.new(
			_configs["combat_runtime"], boss_mechanic_repository
		),
		"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
		"session_rng": CountingSeedRNGScript.new(1357911),
		"combat_rng_factory": Callable(self, "_create_scripted_combat_rng"),
		"reward_settlement_service": reward_runtime["settlement_service"],
	}
	for dependency_id in overrides:
		dependencies[dependency_id] = overrides[dependency_id]
	return {
		"controller": BattleSessionControllerScript.new(dependencies),
		"wallet": reward_runtime["wallet"],
		"reward_runtime": reward_runtime,
	}


func _create_scripted_combat_rng(seed_value: int):
	var rng = ScriptedRNGScript.new([], seed_value)
	_created_combat_rngs.append(rng)
	return rng


func _new_character(profession_id: String = "warrior"):
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		profession_id,
	)


func _set_instant_victory_profile(character) -> void:
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 1000000000.0
	character.foundation_def = 1000000000.0


func _set_fragile_profile(character) -> void:
	character.foundation_hp = 1.0
	character.foundation_atk = 0.0
	character.foundation_def = 0.0


func _get_stage_config(stage_number: int) -> Dictionary:
	for stage_value in _configs["stages"].get("stages", []):
		if typeof(stage_value) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = stage_value
		if int(stage.get("number", 0)) == stage_number:
			return stage.duplicate(true)
	return {}


func _stage_subset(maximum_stage_number: int) -> Array:
	var stages: Array = []
	for stage_number in range(1, maximum_stage_number + 1):
		stages.append(_get_stage_config(stage_number))
	return stages


func _events_of_type(events: Array, event_type: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		if String(event.get("type", "")) == event_type:
			matches.append(event.duplicate(true))
	return matches


func _first_event_index(events: Array, event_type: String) -> int:
	for event_index in range(events.size()):
		if String((events[event_index] as Dictionary).get("type", "")) == event_type:
			return event_index
	return -1


func _event_types_from(events: Array, first_event_type: String) -> Array[String]:
	var event_types: Array[String] = []
	var started := false
	for event_value in events:
		var event_type := String((event_value as Dictionary).get("type", ""))
		if event_type == first_event_type:
			started = true
		if started:
			event_types.append(event_type)
	return event_types


func _reward_payloads_for_stage(
	reward_events: Array[Dictionary], stage_number: int
) -> Array[Dictionary]:
	var payloads: Array[Dictionary] = []
	for event in reward_events:
		var payload: Dictionary = event.get("payload", {})
		if int(payload.get("stage_number", 0)) == stage_number:
			payloads.append(payload.duplicate(true))
	return payloads


func _normalize_variant(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			return snappedf(float(value), NORMALIZATION_EPSILON)
		TYPE_ARRAY:
			var normalized_array: Array = []
			for item in value:
				normalized_array.append(_normalize_variant(item))
			return normalized_array
		TYPE_DICTIONARY:
			var normalized_dictionary: Dictionary = {}
			var keys: Array = (value as Dictionary).keys()
			keys.sort()
			for key in keys:
				normalized_dictionary[key] = _normalize_variant(value[key])
			return normalized_dictionary
		_:
			return value
