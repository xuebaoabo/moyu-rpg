extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

const PHASE_BATTLE := "battle"
const PHASE_INTERMISSION := "intermission"
const PHASE_REVIVE := "revive"
const PHASE_TECHNICAL_STOP := "technical_stop"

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
	_test_idle_change_event_no_op_and_progress_restore()
	_test_normal_battle_snapshot_and_next_encounter()
	_test_elite_battle_snapshot_and_next_encounter()
	_test_boss_battle_rejection_is_side_effect_free()
	_test_intermission_change_applies_to_next_encounter()
	_test_revive_change_applies_to_retry()
	_test_technical_stop_rejects_change()


func _test_idle_change_event_no_op_and_progress_restore() -> void:
	var character = _new_character()
	character.set_active_profession_progress(8, 123)
	var foundation_before: Dictionary = character.foundation_snapshot()
	var session_rng = ScriptedSeedRNGScript.new([101])
	var controller = _new_controller(
		character, {"session_rng": session_rng}
	)
	assert_true(controller.can_request_profession_change(), "idle permits profession change")
	assert_false(
		controller.request_profession_change("warrior"),
		"selecting the active profession is a no-op",
	)
	assert_true(
		controller.get_session_events().is_empty(),
		"same-profession no-op emits no Session event",
	)
	assert_false(
		controller.request_profession_change("法师"),
		"Chinese display text is not accepted as a business ID",
	)
	assert_true(controller.request_profession_change("mage"), "idle warrior to mage succeeds")
	assert_equal(character.profession_id, "mage", "CharacterState owns the active profession")
	assert_equal(character.profession_level, 1, "new mage progress starts at configured minimum")
	assert_equal(character.profession_exp, 0, "new mage progress starts with zero exp")
	assert_equal(character.foundation_snapshot(), foundation_before, "profession change preserves foundation")
	assert_equal(session_rng.call_count, 0, "idle profession change consumes no Session RNG")

	var change_events := _events_of_type(
		controller.get_session_events(), "profession_changed"
	)
	assert_equal(change_events.size(), 1, "successful change emits one stable Session event")
	var payload: Dictionary = change_events[0]["payload"]
	assert_equal(payload["previous_profession_id"], "warrior", "event records previous ID")
	assert_equal(payload["new_profession_id"], "mage", "event records new ID")
	assert_true(payload["applies_next_encounter"], "event marks next-encounter application")
	assert_false(payload["current_battle_unchanged"], "idle event has no active snapshot")

	character.set_active_profession_progress(3, 45)
	assert_true(controller.request_profession_change("warrior"), "mage to warrior succeeds")
	assert_equal(character.profession_level, 8, "returning to warrior restores its level")
	assert_equal(character.profession_exp, 123, "returning to warrior restores its exp")
	assert_true(controller.request_profession_change("mage"), "warrior to mage succeeds again")
	assert_equal(character.profession_level, 3, "returning to mage restores its level")
	assert_equal(character.profession_exp, 45, "returning to mage restores its exp")


func _test_normal_battle_snapshot_and_next_encounter() -> void:
	_created_combat_rngs.clear()
	var character = _new_character()
	_set_instant_victory_profile(character)
	var session_rng = ScriptedSeedRNGScript.new([201, 202])
	var controller = _new_controller(character, {"session_rng": session_rng})
	assert_true(controller.start_auto_battle(), "normal snapshot fixture starts")
	var first_bridge: Array[Dictionary] = controller.drain_pending_combat_events()
	var combat_before: Dictionary = controller.get_current_combat_state()
	var session_before: Dictionary = controller.get_state()
	var current_rng_calls := int(_created_combat_rngs[0].call_count)
	assert_equal(combat_before["player"]["profession_id"], "warrior", "current battle starts warrior")
	assert_equal(combat_before["skill"]["id"], "warrior_heavy_slash", "current battle snapshots warrior skill")
	assert_true(controller.can_request_profession_change(), "normal battle permits profession change")
	assert_true(controller.request_profession_change("mage"), "normal battle accepts mage request")
	assert_equal(character.profession_id, "mage", "normal request changes CharacterState immediately")
	assert_equal(controller.get_current_combat_state(), combat_before, "normal request leaves CombatState unchanged")
	assert_equal(
		controller.get_state()["current_stage_number"],
		session_before["current_stage_number"],
		"profession request leaves active Stage unchanged",
	)
	assert_equal(session_rng.call_count, 1, "profession request allocates no next battle seed")
	assert_equal(_created_combat_rngs[0].call_count, current_rng_calls, "profession request consumes no combat RNG")
	assert_true(
		controller.drain_pending_combat_events().is_empty(),
		"profession request creates no fake CombatEvent",
	)
	var change_event: Dictionary = _events_of_type(
		controller.get_session_events(), "profession_changed"
	)[0]
	assert_true(
		(change_event["payload"] as Dictionary)["current_battle_unchanged"],
		"normal Session event declares active snapshot isolation",
	)

	character.foundation_atk = 1.0
	var expected_next_stats: Dictionary = StatCalculatorScript.calculate(
		character, _configs["core_stats"], _configs["professions"]
	)
	controller.advance(0.0)
	assert_equal(controller.get_state()["phase"], PHASE_INTERMISSION, "warrior snapshot wins current battle")
	controller.advance(0.5)
	var next_combat: Dictionary = controller.get_current_combat_state()
	assert_equal(controller.get_state()["phase"], PHASE_BATTLE, "next normal encounter starts")
	assert_equal(next_combat["player"]["profession_id"], "mage", "next encounter snapshots mage")
	assert_equal(next_combat["skill"]["id"], "mage_fireball", "next encounter snapshots mage first skill")
	assert_approx(next_combat["player"]["atk"], expected_next_stats["atk"], "next encounter recalculates mage ATK")
	assert_approx(next_combat["player"]["max_hp"], expected_next_stats["hp"], "next encounter recalculates mage HP")
	assert_equal(session_rng.call_count, 2, "next encounter consumes exactly its own seed")
	var all_bridge := first_bridge
	all_bridge.append_array(controller.drain_pending_combat_events())
	assert_equal(
		_battle_started_professions(all_bridge),
		["warrior", "mage"],
		"bridged battle_started events keep current and next profession identities",
	)


func _test_elite_battle_snapshot_and_next_encounter() -> void:
	_created_combat_rngs.clear()
	var character = _new_character()
	_set_instant_victory_profile(character)
	var elite_stage := _get_stage_config(1)
	elite_stage["enemy_type_id"] = "elite"
	var next_stage := _get_stage_config(2)
	var controller = _new_controller(
		character,
		{
			"stage_repository": StageRepositoryScript.new(
				{"stages": [elite_stage, next_stage]}
			),
			"session_rng": ScriptedSeedRNGScript.new([301, 302]),
		},
	)
	assert_true(controller.start_auto_battle(), "elite snapshot fixture starts")
	var combat_before: Dictionary = controller.get_current_combat_state()
	assert_equal(
		controller.get_active_encounter_metadata()["enemy_type_id"],
		"elite",
		"elite rule reads active Stage enemy type",
	)
	assert_true(controller.request_profession_change("ranger"), "elite battle accepts ranger request")
	assert_equal(character.profession_id, "ranger", "elite request updates CharacterState")
	assert_equal(controller.get_current_combat_state(), combat_before, "elite request preserves current snapshot")
	character.foundation_atk = 1.0
	controller.advance(0.0)
	assert_equal(controller.get_state()["phase"], PHASE_INTERMISSION, "elite current snapshot finishes normally")
	controller.advance(0.5)
	var next_combat: Dictionary = controller.get_current_combat_state()
	assert_equal(next_combat["player"]["profession_id"], "ranger", "post-elite encounter snapshots ranger")
	assert_equal(next_combat["skill"]["id"], "ranger_rapid_shot", "post-elite encounter uses ranger first skill")


func _test_boss_battle_rejection_is_side_effect_free() -> void:
	_created_combat_rngs.clear()
	var character = _new_character()
	_set_durable_low_damage_profile(character)
	var boss_stage := _get_stage_config(10)
	boss_stage["number"] = 1
	var session_rng = ScriptedSeedRNGScript.new([401])
	var controller = _new_controller(
		character,
		{
			"stage_repository": StageRepositoryScript.new({"stages": [boss_stage]}),
			"session_rng": session_rng,
		},
	)
	assert_true(controller.start_auto_battle(), "Boss rejection fixture starts")
	controller.drain_pending_combat_events()
	assert_equal(
		controller.get_active_encounter_metadata()["enemy_type_id"],
		"boss",
		"Boss restriction reads enemy_type_id rather than Stage number",
	)
	var character_before: Dictionary = character.to_dictionary()
	var combat_before: Dictionary = controller.get_current_combat_state()
	var session_before: Dictionary = controller.get_state()
	var events_before: Array[Dictionary] = controller.get_session_events()
	var session_rng_calls: int = session_rng.call_count
	var combat_rng_calls := int(_created_combat_rngs[0].call_count)
	assert_false(controller.can_request_profession_change(), "active Boss disables profession change")
	assert_false(controller.request_profession_change("mage"), "active Boss rejects profession change")
	assert_equal(character.to_dictionary(), character_before, "Boss rejection leaves CharacterState unchanged")
	assert_equal(controller.get_current_combat_state(), combat_before, "Boss rejection leaves CombatState unchanged")
	assert_equal(controller.get_state(), session_before, "Boss rejection leaves Session progress unchanged")
	assert_equal(controller.get_session_events(), events_before, "Boss rejection emits no success event")
	assert_equal(session_rng.call_count, session_rng_calls, "Boss rejection consumes no Session RNG")
	assert_equal(_created_combat_rngs[0].call_count, combat_rng_calls, "Boss rejection consumes no combat RNG")
	assert_true(controller.drain_pending_combat_events().is_empty(), "Boss rejection emits no CombatEvent")


func _test_intermission_change_applies_to_next_encounter() -> void:
	_created_combat_rngs.clear()
	var character = _new_character()
	_set_instant_victory_profile(character)
	var controller = _new_controller(character)
	assert_true(controller.start_auto_battle(), "intermission fixture starts")
	controller.advance(0.0)
	assert_equal(controller.get_state()["phase"], PHASE_INTERMISSION, "fixture enters intermission")
	assert_true(controller.can_request_profession_change(), "intermission permits profession change")
	assert_true(controller.request_profession_change("mage"), "intermission change succeeds")
	character.foundation_atk = 1.0
	controller.advance(0.5)
	var combat: Dictionary = controller.get_current_combat_state()
	assert_equal(combat["player"]["profession_id"], "mage", "intermission change applies at next encounter")
	assert_equal(combat["skill"]["id"], "mage_fireball", "intermission change selects mage skill")


func _test_revive_change_applies_to_retry() -> void:
	_created_combat_rngs.clear()
	var character = _new_character()
	_set_fragile_profile(character)
	var controller = _new_controller(character)
	assert_true(controller.start_auto_battle(), "revive fixture starts")
	controller.advance(1.0)
	assert_equal(controller.get_state()["phase"], PHASE_REVIVE, "fixture enters revive")
	assert_true(controller.can_request_profession_change(), "revive permits profession change")
	assert_true(controller.request_profession_change("mage"), "revive change succeeds")
	_set_durable_low_damage_profile(character)
	controller.advance(5.0)
	var combat: Dictionary = controller.get_current_combat_state()
	assert_equal(controller.get_state()["phase"], PHASE_BATTLE, "revive completes into retry")
	assert_equal(controller.get_state()["current_stage_number"], 1, "revive retries the same Stage")
	assert_equal(combat["player"]["profession_id"], "mage", "retry snapshots changed profession")
	assert_equal(combat["skill"]["id"], "mage_fireball", "retry snapshots changed first skill")


func _test_technical_stop_rejects_change() -> void:
	_created_combat_rngs.clear()
	var character = _new_character()
	_set_durable_low_damage_profile(character)
	var runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	runtime["max_battle_duration_seconds"] = 0.1
	var session_rng = ScriptedSeedRNGScript.new([501])
	var controller = _new_controller(
		character,
		{
			"combat_runtime": runtime,
			"session_rng": session_rng,
		},
	)
	assert_true(controller.start_auto_battle(), "technical-stop fixture starts")
	controller.advance(1.0)
	assert_equal(controller.get_state()["phase"], PHASE_TECHNICAL_STOP, "fixture reaches technical stop")
	var character_before: Dictionary = character.to_dictionary()
	var session_before: Dictionary = controller.get_state()
	var events_before: Array[Dictionary] = controller.get_session_events()
	assert_false(controller.can_request_profession_change(), "technical stop disables profession change")
	assert_false(controller.request_profession_change("mage"), "technical stop rejects profession change")
	assert_equal(character.to_dictionary(), character_before, "technical rejection leaves CharacterState unchanged")
	assert_equal(controller.get_state(), session_before, "technical rejection leaves Session unchanged")
	assert_equal(controller.get_session_events(), events_before, "technical rejection emits no event")
	assert_equal(session_rng.call_count, 1, "technical rejection consumes no additional seed")


func _new_controller(character, overrides: Dictionary = {}):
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
		"session_rng": ScriptedSeedRNGScript.new([]),
		"combat_rng_factory": Callable(self, "_create_scripted_combat_rng"),
		"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(
			_configs
		),
	}
	for dependency_id in overrides:
		dependencies[dependency_id] = overrides[dependency_id]
	return BattleSessionControllerScript.new(dependencies)


func _new_character(profession_id: String = "warrior"):
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		profession_id,
	)


func _create_scripted_combat_rng(seed_value: int):
	var rng = ScriptedRNGScript.new([], seed_value)
	_created_combat_rngs.append(rng)
	return rng


func _set_instant_victory_profile(character) -> void:
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 1000000000.0
	character.foundation_def = 1000000000.0


func _set_fragile_profile(character) -> void:
	character.foundation_hp = 1.0
	character.foundation_atk = 0.0
	character.foundation_def = 0.0


func _set_durable_low_damage_profile(character) -> void:
	character.foundation_hp = 1000.0
	character.foundation_atk = 1.0
	character.foundation_def = 1000.0


func _get_stage_config(stage_number: int) -> Dictionary:
	for stage_value in _configs["stages"].get("stages", []):
		if typeof(stage_value) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = stage_value
		if int(stage.get("number", 0)) == stage_number:
			return stage.duplicate(true)
	return {}


func _events_of_type(events: Array, event_type: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		if String(event.get("type", "")) == event_type:
			matches.append(event)
	return matches


func _battle_started_professions(envelopes: Array[Dictionary]) -> Array[String]:
	var profession_ids: Array[String] = []
	for envelope in envelopes:
		var event: Dictionary = envelope.get("event", {})
		if String(event.get("type", "")) != "battle_started":
			continue
		profession_ids.append(String((event.get("payload", {}) as Dictionary).get("profession_id", "")))
	return profession_ids
