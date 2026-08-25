extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const PHASE_BATTLE := "battle"
const PHASE_INTERMISSION := "intermission"
const PHASE_REVIVE := "revive"
const PHASE_TECHNICAL_STOP := "technical_stop"

var _configs: Dictionary = {}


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
	_test_debug_set_stage_idle_and_active_boundaries()
	_test_debug_set_stage_preserves_intermission_and_revive_rules()
	_test_debug_set_stage_clears_pending_challenge_safely()
	_test_stage_one_first_clear_and_intermission_pause()
	_test_cleared_normal_stage_repeats()
	_test_elite_first_clear_does_not_replace_stable_normal()
	_test_normal_defeat_revive_and_full_hp_retry()
	_test_elite_defeat_revive_and_retry()
	_test_boss_victory_clears_failure_cycle_and_advances()
	_test_boss_three_failures_fallback_after_full_revive()
	_test_fallback_stage_victory_repeats_fallback_stage()
	_test_continue_challenge_after_fallback_victory()
	_test_continue_challenge_after_fallback_defeat()
	_test_continue_challenge_requires_blocked_progression()
	_test_final_stage_completion_and_repeat()
	_test_max_duration_timeout_is_technical_stop()
	_test_max_events_boss_timeout_does_not_record_failure()


func _test_debug_set_stage_idle_and_active_boundaries() -> void:
	var character = _new_character()
	var session_rng = ScriptedSeedRNGScript.new([10101])
	var controller = _new_controller(
		character, {"session_rng": session_rng}
	)
	assert_true(controller.debug_set_stage(1), "idle Debug Set Stage accepts legal Stage 1")
	assert_equal(
		controller.get_state()["current_stage_number"],
		1,
		"idle Debug Set Stage keeps the legal current Stage",
	)
	assert_equal(session_rng.call_count, 0, "idle Debug Set Stage consumes no RNG")
	var idle_before_rejection: Dictionary = controller.get_state()
	assert_false(
		controller.debug_set_stage(2),
		"idle Debug Set Stage rejects skipping uncleared progression",
	)
	assert_equal(
		controller.get_state(),
		idle_before_rejection,
		"rejected idle override changes no SessionState",
	)
	assert_equal(session_rng.call_count, 0, "rejected idle override consumes no RNG")

	assert_true(controller.start_auto_battle(), "active-boundary fixture starts")
	var active_state_before: Dictionary = controller.get_state()
	var active_combat_before: Dictionary = controller.get_current_combat_state()
	var active_metadata_before: Dictionary = controller.get_active_encounter_metadata()
	var active_rng_calls_before: int = session_rng.call_count
	assert_false(controller.debug_set_stage(1), "active battle rejects Debug Set Stage")
	assert_equal(
		controller.get_state(),
		active_state_before,
		"active rejection preserves current Stage and all SessionState",
	)
	assert_equal(
		controller.get_current_combat_state(),
		active_combat_before,
		"active rejection preserves CombatState",
	)
	assert_equal(
		controller.get_active_encounter_metadata(),
		active_metadata_before,
		"active rejection preserves encounter identity and battle seed",
	)
	assert_equal(
		session_rng.call_count,
		active_rng_calls_before,
		"active rejection consumes no Session RNG",
	)


func _test_debug_set_stage_preserves_intermission_and_revive_rules() -> void:
	var intermission_character = _new_character()
	_set_instant_victory_profile(intermission_character)
	var intermission_controller = _new_controller(intermission_character)
	assert_true(
		intermission_controller.start_auto_battle(),
		"Debug intermission fixture starts",
	)
	intermission_controller.advance(0.0)
	var intermission_before: Dictionary = intermission_controller.get_state()
	assert_equal(
		intermission_before["phase"],
		PHASE_INTERMISSION,
		"Debug intermission fixture reaches timer phase",
	)
	assert_false(
		intermission_controller.debug_set_stage(3),
		"intermission override rejects skipping highest cleared plus one",
	)
	assert_equal(
		intermission_controller.get_state(),
		intermission_before,
		"rejected intermission override changes no progression or timer",
	)
	assert_true(
		intermission_controller.debug_set_stage(1),
		"intermission override can select a cleared Stage",
	)
	var intermission_overridden: Dictionary = intermission_controller.get_state()
	assert_equal(
		intermission_overridden["highest_cleared_stage"],
		1,
		"intermission override does not infer cleared progress",
	)
	assert_approx(
		intermission_overridden["phase_time_remaining"],
		intermission_before["phase_time_remaining"],
		"intermission override preserves the formal timer",
	)
	_set_fragile_profile(intermission_character)
	intermission_controller.advance(
		float(intermission_overridden["phase_time_remaining"])
	)
	_assert_active_stage_identity(
		intermission_controller, 1, "Debug-overridden intermission boundary"
	)

	var revive_character = _new_character()
	_set_instant_victory_profile(revive_character)
	var revive_controller = _new_controller(revive_character)
	assert_true(revive_controller.start_auto_battle(), "Debug revive fixture starts")
	revive_controller.advance(0.0)
	revive_controller.advance(0.5)
	revive_controller.advance(0.0)
	_set_fragile_profile(revive_character)
	revive_controller.advance(0.5)
	revive_controller.advance(1.0)
	var revive_before: Dictionary = revive_controller.get_state()
	assert_equal(revive_before["phase"], PHASE_REVIVE, "Debug fixture reaches revive")
	assert_equal(revive_before["current_stage_number"], 3, "fixture fails Stage 3")
	assert_equal(revive_before["highest_cleared_stage"], 2, "fixture cleared through Stage 2")
	assert_true(
		revive_controller.debug_set_stage(1),
		"revive override can select an already-cleared Stage",
	)
	var revive_overridden: Dictionary = revive_controller.get_state()
	assert_equal(revive_overridden["current_stage_number"], 1, "revive override updates current Stage")
	assert_equal(
		revive_overridden["highest_cleared_stage"],
		2,
		"revive override preserves highest cleared",
	)
	assert_equal(
		revive_overridden["highest_stable_normal_stage"],
		2,
		"revive override preserves highest stable normal",
	)
	assert_approx(
		revive_overridden["phase_time_remaining"],
		revive_before["phase_time_remaining"],
		"revive override preserves the formal revive timer",
	)
	revive_controller.advance(float(revive_overridden["phase_time_remaining"]))
	_assert_active_stage_identity(
		revive_controller, 1, "Debug-overridden revive boundary"
	)


func _test_debug_set_stage_clears_pending_challenge_safely() -> void:
	var character = _new_character()
	var controller = _prepare_blocked_fallback(character, false)
	assert_true(controller.continue_challenge(), "blocked fixture records a pending challenge")
	controller.advance(3.0)
	var pending_state: Dictionary = controller.get_state()
	assert_equal(pending_state["phase"], PHASE_INTERMISSION, "pending fixture reaches intermission")
	assert_equal(pending_state["pending_challenge_stage"], 10, "pending Boss target is recorded")
	var pending_before_rejection := pending_state.duplicate(true)
	assert_false(
		controller.debug_set_stage(10),
		"blocked progression rejects direct Boss override without explicit reset",
	)
	assert_equal(
		controller.get_state(),
		pending_before_rejection,
		"blocked conflict rejection preserves pending challenge and progress",
	)
	assert_true(
		controller.debug_set_stage(8),
		"blocked progression accepts its stable normal fallback Stage",
	)
	var overridden: Dictionary = controller.get_state()
	assert_equal(overridden["pending_challenge_stage"], 0, "valid override clears pending challenge")
	assert_true(overridden["progression_blocked_by_boss"], "valid override preserves blocked status")
	assert_equal(overridden["highest_cleared_stage"], 9, "valid override preserves highest cleared")
	assert_equal(
		overridden["highest_stable_normal_stage"],
		8,
		"valid override preserves highest stable normal",
	)
	assert_equal(overridden["boss_failure_stage"], 10, "valid override preserves failed Boss identity")
	assert_equal(overridden["consecutive_boss_failures"], 3, "valid override preserves failure streak")
	controller.advance(float(overridden["phase_time_remaining"]))
	_assert_active_stage_identity(
		controller, 8, "cleared pending challenge stays on fallback Stage"
	)


func _test_stage_one_first_clear_and_intermission_pause() -> void:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var controller = _new_controller(character)
	assert_true(controller.start_auto_battle(), "Stage 1 first-clear fixture starts")
	controller.advance(0.0)
	var cleared: Dictionary = controller.get_state()
	assert_equal(cleared["phase"], PHASE_INTERMISSION, "Stage 1 victory enters intermission")
	assert_equal(cleared["current_stage_number"], 1, "Stage remains 1 during intermission")
	assert_equal(cleared["highest_cleared_stage"], 1, "Stage 1 becomes highest cleared")
	assert_equal(
		cleared["highest_stable_normal_stage"],
		1,
		"normal Stage 1 becomes the stable normal Stage",
	)
	assert_approx(cleared["phase_time_remaining"], 0.5, "first clear uses 0.5s intermission")
	assert_true(controller.pause_auto_battle(), "intermission can pause")
	controller.advance(10.0)
	var paused: Dictionary = controller.get_state()
	assert_equal(paused["current_stage_number"], 1, "Pause prevents Stage boundary application")
	assert_approx(paused["phase_time_remaining"], 0.5, "Pause freezes intermission timer")
	assert_true(controller.resume_auto_battle(), "intermission can resume")
	_set_fragile_profile(character)
	controller.advance(0.5)
	var next_battle: Dictionary = controller.get_state()
	assert_equal(next_battle["phase"], PHASE_BATTLE, "intermission starts the next encounter")
	assert_equal(next_battle["current_stage_number"], 2, "Stage changes only at encounter boundary")
	assert_equal(next_battle["highest_cleared_stage"], 1, "starting Stage 2 does not clear it")
	assert_equal(
		controller.get_active_encounter_metadata()["stage_number"],
		2,
		"active encounter metadata agrees with current Stage",
	)


func _test_cleared_normal_stage_repeats() -> void:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var stage_one_config := {"stages": [_get_stage_config(1)]}
	var controller = _new_controller(
		character,
		{"stage_repository": StageRepositoryScript.new(stage_one_config)},
	)
	assert_true(controller.start_auto_battle(), "single-Stage repeat fixture starts")
	controller.advance(0.0)
	var first: Dictionary = controller.get_state()
	assert_true(first["progression_complete"], "configured final Stage completes progression")
	assert_equal(first["highest_cleared_stage"], 1, "single Stage is first-cleared once")
	controller.advance(0.5)
	var repeated: Dictionary = controller.get_state()
	assert_equal(repeated["phase"], PHASE_INTERMISSION, "repeat victory enters intermission")
	assert_equal(repeated["battle_serial"], 2, "cleared Stage starts a second battle")
	assert_equal(repeated["current_stage_number"], 1, "cleared normal Stage repeats itself")
	assert_equal(repeated["highest_cleared_stage"], 1, "repeat victory does not raise clear progress")
	assert_equal(
		repeated["highest_stable_normal_stage"],
		1,
		"repeat victory does not rewrite stable normal progress",
	)


func _test_elite_first_clear_does_not_replace_stable_normal() -> void:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var controller = _new_controller(character)
	assert_true(controller.start_auto_battle(), "Elite first-clear fixture starts")
	controller.advance(4.0)
	var elite_clear: Dictionary = controller.get_state()
	assert_equal(elite_clear["phase"], PHASE_INTERMISSION, "Elite victory enters intermission")
	assert_equal(elite_clear["current_stage_number"], 9, "Stage 9 remains current during timer")
	assert_equal(elite_clear["highest_cleared_stage"], 9, "Elite Stage 9 advances clear progress")
	assert_equal(
		elite_clear["highest_stable_normal_stage"],
		8,
		"Elite first clear preserves Stage 8 as stable normal",
	)
	_set_fragile_profile(character)
	controller.advance(0.5)
	assert_equal(controller.get_state()["current_stage_number"], 10, "Elite clear advances to Stage 10")
	assert_equal(controller.get_state()["phase"], PHASE_BATTLE, "Stage 10 starts after full timer")


func _test_normal_defeat_revive_and_full_hp_retry() -> void:
	var character = _new_character()
	_set_fragile_profile(character)
	var controller = _new_controller(character)
	assert_true(controller.start_auto_battle(), "normal defeat fixture starts")
	controller.advance(1.0)
	var defeated: Dictionary = controller.get_state()
	assert_equal(defeated["phase"], PHASE_REVIVE, "normal defeat enters revive")
	assert_equal(defeated["current_stage_number"], 1, "normal defeat keeps the same Stage")
	assert_equal(defeated["highest_cleared_stage"], 0, "normal defeat does not clear progress")
	assert_equal(defeated["highest_stable_normal_stage"], 0, "normal defeat does not set stable Stage")
	assert_approx(defeated["phase_time_remaining"], 5.0, "normal defeat starts full revive")
	assert_true(controller.pause_auto_battle(), "revive can pause")
	controller.advance(100.0)
	assert_approx(controller.get_state()["phase_time_remaining"], 5.0, "Pause freezes revive timer")
	assert_true(controller.resume_auto_battle(), "revive can resume")
	controller.advance(5.0)
	var retried: Dictionary = controller.get_state()
	assert_equal(retried["phase"], PHASE_BATTLE, "revive starts the retry")
	assert_equal(retried["current_stage_number"], 1, "normal retry uses the same Stage")
	assert_equal(retried["battle_serial"], 2, "normal retry creates a new encounter")
	var player: Dictionary = controller.get_current_combat_state()["player"]
	assert_approx(player["current_hp"], player["max_hp"], "normal retry starts at maximum HP")


func _test_elite_defeat_revive_and_retry() -> void:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var controller = _new_controller(character)
	assert_true(controller.start_auto_battle(), "Elite defeat fixture starts")
	controller.advance(3.5)
	var before_elite: Dictionary = controller.get_state()
	assert_equal(before_elite["highest_cleared_stage"], 8, "fixture clears through Stage 8")
	assert_equal(before_elite["highest_stable_normal_stage"], 8, "Stage 8 is stable normal")
	_set_fragile_profile(character)
	controller.advance(0.5)
	assert_equal(controller.get_state()["current_stage_number"], 9, "fixture starts Elite Stage 9")
	controller.advance(1.0)
	var defeated: Dictionary = controller.get_state()
	assert_equal(defeated["phase"], PHASE_REVIVE, "Elite defeat enters revive")
	assert_equal(defeated["current_stage_number"], 9, "Elite defeat keeps Stage 9")
	assert_equal(defeated["highest_cleared_stage"], 8, "Elite defeat does not change clear progress")
	assert_equal(defeated["highest_stable_normal_stage"], 8, "Elite defeat preserves stable normal")
	controller.advance(5.0)
	assert_equal(controller.get_state()["phase"], PHASE_BATTLE, "Elite revive starts retry")
	assert_equal(controller.get_state()["current_stage_number"], 9, "Elite retry uses Stage 9")
	var player: Dictionary = controller.get_current_combat_state()["player"]
	assert_approx(player["current_hp"], player["max_hp"], "Elite retry starts at maximum HP")


func _test_boss_three_failures_fallback_after_full_revive() -> void:
	var character = _new_character()
	var controller = _start_fragile_stage_ten_boss(character)
	_assert_boss_defeat(controller, 1)
	controller.advance(5.0)
	assert_equal(controller.get_state()["current_stage_number"], 10, "Boss fail 1 retries Stage 10")
	_assert_boss_defeat(controller, 2)
	controller.advance(5.0)
	assert_equal(controller.get_state()["current_stage_number"], 10, "Boss fail 2 retries Stage 10")
	_assert_boss_defeat(controller, 3)
	var third_failure: Dictionary = controller.get_state()
	assert_false(third_failure["progression_blocked_by_boss"], "fallback is not applied before revive")
	controller.advance(4.999)
	var almost_revived: Dictionary = controller.get_state()
	assert_equal(almost_revived["current_stage_number"], 10, "third failure keeps Boss identity during revive")
	assert_false(almost_revived["progression_blocked_by_boss"], "third revive must finish before block")
	assert_approx(almost_revived["phase_time_remaining"], 0.001, "third Boss revive remains complete")
	_set_medium_victory_profile(character)
	controller.advance(0.001)
	var fallback: Dictionary = controller.get_state()
	assert_equal(fallback["phase"], PHASE_BATTLE, "fallback starts a new battle")
	assert_equal(fallback["current_stage_number"], 8, "Stage 10 falls back to stable normal Stage 8")
	assert_equal(fallback["highest_cleared_stage"], 9, "fallback does not lower highest clear")
	assert_equal(fallback["highest_stable_normal_stage"], 8, "fallback uses recorded stable normal")
	assert_true(fallback["progression_blocked_by_boss"], "fallback blocks automatic progression")
	assert_equal(fallback["boss_failure_stage"], 10, "blocked state retains failed Boss Stage")
	assert_equal(fallback["consecutive_boss_failures"], 3, "blocked state retains third failure")
	_assert_active_stage_identity(controller, 8, "Boss fallback")


func _test_boss_victory_clears_failure_cycle_and_advances() -> void:
	var character = _new_character()
	var controller = _start_fragile_stage_ten_boss(character)
	_assert_boss_defeat(controller, 1)
	_set_instant_victory_profile(character)
	controller.advance(5.0)
	var victory: Dictionary = controller.get_state()
	assert_equal(victory["phase"], PHASE_INTERMISSION, "Boss victory enters intermission")
	assert_equal(victory["current_stage_number"], 10, "Boss Stage stays fixed during intermission")
	assert_equal(victory["highest_cleared_stage"], 10, "Boss first victory advances clear progress")
	assert_equal(victory["highest_stable_normal_stage"], 8, "Boss victory preserves stable normal")
	assert_equal(victory["boss_failure_stage"], 0, "Boss victory clears failed Boss Stage")
	assert_equal(victory["consecutive_boss_failures"], 0, "Boss victory clears failure streak")
	_set_fragile_profile(character)
	controller.advance(0.5)
	assert_equal(controller.get_state()["current_stage_number"], 11, "Boss first clear advances after timer")
	assert_equal(controller.get_state()["phase"], PHASE_BATTLE, "Stage 11 starts after Boss intermission")


func _test_fallback_stage_victory_repeats_fallback_stage() -> void:
	var character = _new_character()
	var controller = _prepare_blocked_fallback(character, false)
	controller.advance(3.0)
	var victory: Dictionary = controller.get_state()
	assert_equal(victory["phase"], PHASE_INTERMISSION, "fallback Stage victory enters intermission")
	assert_equal(victory["current_stage_number"], 8, "fallback victory retains Stage 8 during timer")
	assert_equal(victory["highest_cleared_stage"], 9, "fallback victory does not raise highest clear")
	assert_equal(victory["highest_stable_normal_stage"], 8, "fallback victory preserves stable normal")
	assert_true(victory["progression_blocked_by_boss"], "fallback victory remains blocked")
	var finished_serial := int(victory["battle_serial"])
	controller.advance(0.5)
	var repeated: Dictionary = controller.get_state()
	assert_equal(repeated["phase"], PHASE_BATTLE, "fallback repeat starts after intermission")
	assert_equal(repeated["current_stage_number"], 8, "fallback Stage repeats instead of climbing")
	assert_equal(repeated["battle_serial"], finished_serial + 1, "fallback repeat is a new battle")
	_assert_active_stage_identity(controller, 8, "fallback repeat")


func _test_continue_challenge_after_fallback_victory() -> void:
	var character = _new_character()
	var controller = _prepare_blocked_fallback(character, false)
	controller.drain_pending_combat_events()
	var fallback_serial := int(controller.get_state()["battle_serial"])
	assert_true(controller.continue_challenge(), "blocked fallback accepts continue challenge")
	assert_true(controller.continue_challenge(), "duplicate continue challenge is idempotent")
	var requested: Dictionary = controller.get_state()
	assert_equal(requested["current_stage_number"], 8, "request does not change active Stage")
	assert_equal(requested["pending_challenge_stage"], 10, "request targets highest cleared plus one")
	assert_true(requested["progression_blocked_by_boss"], "request does not unblock immediately")
	assert_equal(requested["consecutive_boss_failures"], 3, "request does not reset streak immediately")
	_assert_active_stage_identity(controller, 8, "pending challenge victory path")
	assert_equal(
		_events_of_type(controller.get_session_events(), "challenge_requested").size(),
		1,
		"duplicate continue challenge emits one request",
	)
	controller.advance(3.0)
	var intermission: Dictionary = controller.get_state()
	assert_equal(intermission["phase"], PHASE_INTERMISSION, "fallback victory still uses intermission")
	assert_equal(intermission["current_stage_number"], 8, "pending target waits through intermission")
	assert_equal(intermission["pending_challenge_stage"], 10, "pending target survives current victory")
	controller.advance(0.5)
	var challenge: Dictionary = controller.get_state()
	_assert_applied_challenge_state(challenge, fallback_serial + 1, "victory path")
	_assert_active_stage_identity(controller, 10, "applied victory-path challenge")
	_assert_bridged_stage_order(controller.drain_pending_combat_events(), 8, 10)


func _test_continue_challenge_after_fallback_defeat() -> void:
	var character = _new_character()
	var controller = _prepare_blocked_fallback(character, true)
	controller.drain_pending_combat_events()
	var fallback_serial := int(controller.get_state()["battle_serial"])
	assert_true(controller.continue_challenge(), "fragile fallback accepts continue challenge")
	assert_true(controller.continue_challenge(), "fragile duplicate request is idempotent")
	controller.advance(1.0)
	var revive: Dictionary = controller.get_state()
	assert_equal(revive["phase"], PHASE_REVIVE, "fallback defeat still uses revive")
	assert_equal(revive["current_stage_number"], 8, "fallback defeat is interpreted as Stage 8")
	assert_equal(revive["pending_challenge_stage"], 10, "pending target survives fallback defeat")
	assert_equal(revive["boss_failure_stage"], 10, "non-Boss fallback defeat preserves Boss record")
	assert_equal(revive["consecutive_boss_failures"], 3, "non-Boss defeat adds no Boss failure")
	assert_approx(revive["phase_time_remaining"], 5.0, "fallback defeat keeps full revive")
	controller.advance(4.999)
	assert_equal(controller.get_state()["current_stage_number"], 8, "challenge waits for full revive")
	controller.advance(0.001)
	var challenge: Dictionary = controller.get_state()
	_assert_applied_challenge_state(challenge, fallback_serial + 1, "defeat path")
	_assert_active_stage_identity(controller, 10, "applied defeat-path challenge")
	_assert_bridged_stage_order(controller.drain_pending_combat_events(), 8, 10)


func _test_continue_challenge_requires_blocked_progression() -> void:
	var controller = _new_controller(_new_character())
	assert_false(controller.continue_challenge(), "non-blocked Session rejects continue challenge")
	assert_equal(controller.get_state()["pending_challenge_stage"], 0, "rejected request changes no target")
	assert_true(
		_events_of_type(controller.get_session_events(), "challenge_requested").is_empty(),
		"rejected request emits no event",
	)


func _test_final_stage_completion_and_repeat() -> void:
	var stage_numbers: Array[int] = StageRepositoryScript.new(
		_configs["stages"]
	).get_stage_numbers()
	assert_equal(stage_numbers[-1], 50, "Alpha repository final Stage baseline is 50")
	var character = _new_character()
	_set_instant_victory_profile(character)
	var controller = _new_controller(character)
	assert_true(controller.start_auto_battle(), "final Stage fixture starts")
	controller.advance(24.5)
	var completed: Dictionary = controller.get_state()
	assert_equal(completed["phase"], PHASE_INTERMISSION, "Stage 50 victory enters intermission")
	assert_equal(completed["current_stage_number"], 50, "Stage 50 remains current after first clear")
	assert_equal(completed["highest_cleared_stage"], 50, "Stage 50 becomes highest cleared")
	assert_true(completed["progression_complete"], "Stage 50 first clear completes progression")
	assert_equal(completed["battle_serial"], 50, "no Stage beyond 50 is created")
	controller.advance(0.5)
	var repeated: Dictionary = controller.get_state()
	assert_equal(repeated["current_stage_number"], 50, "completed progression repeats Stage 50")
	assert_equal(repeated["highest_cleared_stage"], 50, "Stage 50 repeat does not raise progress")
	assert_true(repeated["progression_complete"], "completion remains set while repeating")
	assert_equal(repeated["battle_serial"], 51, "Stage 50 repeat creates another Stage 50 battle")
	var stage_changed_events := _events_of_type(controller.get_session_events(), "stage_changed")
	for event in stage_changed_events:
		assert_true(
			int((event["payload"] as Dictionary).get("to_stage_number", 0)) <= 50,
			"Session never transitions to Stage 51",
		)


func _test_max_duration_timeout_is_technical_stop() -> void:
	var character = _new_character()
	_set_fragile_profile(character)
	var runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	runtime["max_battle_duration_seconds"] = 0.1
	var controller = _new_controller(character, {"combat_runtime": runtime})
	assert_true(controller.start_auto_battle(), "max duration Session fixture starts")
	controller.advance(1.0)
	_assert_timeout_technical_stop(controller, "max_battle_duration", "max duration")


func _test_max_events_boss_timeout_does_not_record_failure() -> void:
	var character = _new_character("ranger")
	_set_fragile_profile(character)
	var runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	runtime["max_processed_events"] = 5
	var skills_config: Dictionary = _configs["skills"].duplicate(true)
	for skill_value in skills_config["skills"]:
		var skill: Dictionary = skill_value
		if String(skill.get("profession_id", "")) == "ranger":
			skill["hit_count"] = 1000000
	var boss_stage: Dictionary = _get_stage_config(10)
	boss_stage["number"] = 1
	var stage_repository = StageRepositoryScript.new({"stages": [boss_stage]})
	var controller = _new_controller(
		character,
		{
			"combat_runtime": runtime,
			"skill_repository": SkillRepositoryScript.new(skills_config),
			"stage_repository": stage_repository,
		},
	)
	assert_true(controller.start_auto_battle(), "max events Boss Session fixture starts")
	assert_equal(
		controller.get_active_encounter_metadata()["enemy_type_id"],
		"boss",
		"timeout fixture reads Boss type from Stage data",
	)
	controller.advance(0.0)
	_assert_timeout_technical_stop(controller, "max_processed_events", "max events")
	var state: Dictionary = controller.get_state()
	assert_equal(state["boss_failure_stage"], 0, "Boss timeout records no failed Boss Stage")
	assert_equal(state["consecutive_boss_failures"], 0, "Boss timeout adds no failure streak")
	assert_false(state["progression_blocked_by_boss"], "Boss timeout performs no fallback")


func _start_fragile_stage_ten_boss(character):
	_set_instant_victory_profile(character)
	var controller = _new_controller(character)
	assert_true(controller.start_auto_battle(), "Boss progression fixture starts")
	controller.advance(4.0)
	var through_elite: Dictionary = controller.get_state()
	assert_equal(through_elite["highest_cleared_stage"], 9, "fixture first-clears through Elite 9")
	assert_equal(through_elite["highest_stable_normal_stage"], 8, "fixture records normal Stage 8")
	assert_equal(through_elite["current_stage_number"], 9, "Boss is not applied before intermission")
	_set_fragile_profile(character)
	controller.advance(0.5)
	_assert_active_stage_identity(controller, 10, "fragile Boss fixture")
	return controller


func _prepare_blocked_fallback(character, fragile_fallback: bool):
	var controller = _start_fragile_stage_ten_boss(character)
	controller.advance(1.0)
	controller.advance(5.0)
	controller.advance(1.0)
	controller.advance(5.0)
	controller.advance(1.0)
	if fragile_fallback:
		_set_fragile_profile(character)
	else:
		_set_medium_victory_profile(character)
	controller.advance(5.0)
	var state: Dictionary = controller.get_state()
	assert_true(state["progression_blocked_by_boss"], "helper reaches blocked fallback")
	assert_equal(state["current_stage_number"], 8, "helper falls back to Stage 8")
	assert_equal(state["consecutive_boss_failures"], 3, "helper retains three Boss failures")
	_assert_active_stage_identity(controller, 8, "blocked fallback helper")
	return controller


func _assert_boss_defeat(controller, expected_streak: int) -> void:
	controller.advance(1.0)
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], PHASE_REVIVE, "Boss fail %d enters revive" % expected_streak)
	assert_equal(state["current_stage_number"], 10, "Boss fail %d retains Stage 10" % expected_streak)
	assert_equal(state["boss_failure_stage"], 10, "Boss fail %d records Stage 10" % expected_streak)
	assert_equal(
		state["consecutive_boss_failures"],
		expected_streak,
		"Boss fail %d increments the same-stage streak" % expected_streak,
	)
	assert_approx(state["phase_time_remaining"], 5.0, "Boss fail %d starts full revive" % expected_streak)
	assert_equal(state["highest_cleared_stage"], 9, "Boss defeat does not change highest clear")
	assert_equal(state["highest_stable_normal_stage"], 8, "Boss defeat does not change stable normal")


func _assert_applied_challenge_state(
	state: Dictionary, expected_battle_serial: int, label: String
) -> void:
	assert_equal(state["phase"], PHASE_BATTLE, "%s starts Boss battle" % label)
	assert_equal(state["current_stage_number"], 10, "%s applies Stage 10 at boundary" % label)
	assert_equal(state["battle_serial"], expected_battle_serial, "%s starts one next battle" % label)
	assert_false(state["progression_blocked_by_boss"], "%s clears blocked state" % label)
	assert_equal(state["boss_failure_stage"], 0, "%s resets failed Boss Stage" % label)
	assert_equal(state["consecutive_boss_failures"], 0, "%s resets Boss streak" % label)
	assert_equal(state["pending_challenge_stage"], 0, "%s consumes pending target" % label)


func _assert_active_stage_identity(controller, expected_stage_number: int, label: String) -> void:
	assert_equal(
		controller.get_state()["current_stage_number"],
		expected_stage_number,
		"%s Session Stage identity" % label,
	)
	assert_equal(
		controller.get_active_encounter_metadata()["stage_number"],
		expected_stage_number,
		"%s encounter metadata identity" % label,
	)
	assert_equal(
		controller.get_current_combat_state()["enemy"]["stage_number"],
		expected_stage_number,
		"%s CombatState identity" % label,
	)


func _assert_bridged_stage_order(
	envelopes: Array[Dictionary], first_stage: int, second_stage: int
) -> void:
	var saw_first := false
	var saw_second := false
	for envelope in envelopes:
		var stage_number := int(envelope["stage_number"])
		if stage_number == first_stage:
			assert_false(saw_second, "older encounter events precede the next encounter")
			saw_first = true
		elif stage_number == second_stage:
			saw_second = true
		else:
			assert_true(false, "bridge contains only the two expected encounter identities")
	assert_true(saw_first, "bridge retains the completed fallback encounter events")
	assert_true(saw_second, "bridge exposes the new Boss encounter events")


func _assert_timeout_technical_stop(
	controller, expected_reason: String, label: String
) -> void:
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], PHASE_TECHNICAL_STOP, "%s enters technical stop" % label)
	assert_true(state["is_paused"], "%s stops automatic battle" % label)
	assert_equal(state["technical_stop_reason"], expected_reason, "%s preserves reason" % label)
	assert_equal((state["last_combat_result"] as Dictionary)["outcome"], "timeout", "%s keeps timeout outcome" % label)
	assert_equal(state["highest_cleared_stage"], 0, "%s does not change clear progress" % label)
	assert_equal(state["highest_stable_normal_stage"], 0, "%s does not change stable normal" % label)
	assert_approx(state["phase_time_remaining"], 0.0, "%s starts no timer" % label)
	assert_false(controller.has_active_battle(), "%s releases the finished Engine" % label)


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
	return ScriptedRNGScript.new([], seed_value)


func _set_instant_victory_profile(character) -> void:
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 1000000000.0
	character.foundation_def = 1000000000.0


func _set_fragile_profile(character) -> void:
	character.foundation_hp = 1.0
	character.foundation_atk = 0.0
	character.foundation_def = 0.0


func _set_medium_victory_profile(character) -> void:
	character.foundation_hp = 1000.0
	character.foundation_atk = 80.0
	character.foundation_def = 100.0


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
