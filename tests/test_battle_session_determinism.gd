extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const PHASE_BATTLE := "battle"
const PHASE_INTERMISSION := "intermission"
const PHASE_REVIVE := "revive"
const PHASE_TECHNICAL_STOP := "technical_stop"
const PRIMARY_SESSION_SEED := 24681357
const PRIMARY_SESSION_DURATION_SECONDS := 24.0
const T_ZERO_SESSION_DURATION_SECONDS := 1.1
const REVIVE_LEFTOVER_DURATION_SECONDS := 1.25
const NORMALIZATION_EPSILON := 0.00000001
const MAX_DRIVER_STEPS := 100000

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
	_test_session_fps_independence_and_same_seed_replay()
	_test_pause_resume_freezes_battle_intermission_and_revive()
	_test_leftover_delta_and_t_zero_bridge_across_fps()
	_test_revive_leftover_delta_across_fps()
	_test_technical_stops_are_fps_independent()


func _test_session_fps_independence_and_same_seed_replay() -> void:
	var fps_10 := _run_primary_session_fixture(0.1, "10 FPS")
	var fps_30 := _run_primary_session_fixture(1.0 / 30.0, "30 FPS")
	var fps_60 := _run_primary_session_fixture(1.0 / 60.0, "60 FPS")
	_assert_fingerprints_equal(fps_30, fps_10, "30 FPS versus 10 FPS")
	_assert_fingerprints_equal(fps_60, fps_10, "60 FPS versus 10 FPS")

	var replay := _run_primary_session_fixture(1.0 / 30.0, "30 FPS replay")
	_assert_fingerprints_equal(replay, fps_30, "same-seed 30 FPS replay")

	var battle_results: Array = fps_10["battle_results"]
	assert_true(battle_results.size() >= 3, "FPS fixture finishes multiple battles")
	for result_value in battle_results:
		var result: Dictionary = result_value
		assert_equal(result["outcome"], "victory", "FPS fixture battle outcome is stable")
		assert_true(
			float(result["duration_seconds"]) >= 0.0,
			"FPS fixture battle duration is non-negative",
		)
	assert_equal(
		fps_10["observed_session_rng_calls"],
		(fps_10["battle_seeds"] as Array).size(),
		"each accepted encounter consumes exactly one Session seed",
	)
	assert_equal(
		fps_10["battle_count"],
		(fps_10["battle_seeds"] as Array).size(),
		"battle serial count matches the complete battle seed sequence",
	)
	_assert_session_and_bridge_integrity(fps_10, "primary FPS fixture")
	_assert_finished_battle_bridge_complete(fps_10, "primary FPS fixture")


func _test_pause_resume_freezes_battle_intermission_and_revive() -> void:
	for phase in [PHASE_BATTLE, PHASE_INTERMISSION, PHASE_REVIVE]:
		var control := _run_pause_case(String(phase), false)
		var paused := _run_pause_case(String(phase), true)
		assert_equal(
			paused,
			control,
			"%s Pause/Resume preserves the gameplay replay" % String(phase),
		)


func _test_leftover_delta_and_t_zero_bridge_across_fps() -> void:
	var single_advance := _run_t_zero_fixture(1.1, true, "single large delta")
	var fps_10 := _run_t_zero_fixture(0.1, false, "t=0 10 FPS")
	var fps_30 := _run_t_zero_fixture(1.0 / 30.0, false, "t=0 30 FPS")
	var fps_60 := _run_t_zero_fixture(1.0 / 60.0, false, "t=0 60 FPS")
	_assert_fingerprints_equal(fps_10, single_advance, "t=0 10 FPS versus large delta")
	_assert_fingerprints_equal(fps_30, single_advance, "t=0 30 FPS versus large delta")
	_assert_fingerprints_equal(fps_60, single_advance, "t=0 60 FPS versus large delta")

	var state: Dictionary = single_advance["final_state"]
	assert_equal(state["phase"], PHASE_INTERMISSION, "t=0 fixture remains safely bounded")
	assert_equal(state["battle_serial"], 3, "t=0 fixture starts exactly three battles")
	assert_equal(state["highest_cleared_stage"], 3, "t=0 fixture clears exactly three Stages")
	assert_approx(
		float(state["session_time"]),
		T_ZERO_SESSION_DURATION_SECONDS,
		"t=0 fixture consumes the complete supplied delta",
	)
	assert_approx(
		float(state["phase_time_remaining"]),
		0.4,
		"positive encounter transitions retain the expected remainder",
	)
	assert_equal(
		single_advance["observed_session_rng_calls"],
		3,
		"t=0 multi-battle flow consumes one seed per encounter",
	)
	for result_value in single_advance["battle_results"]:
		assert_approx(
			float((result_value as Dictionary)["duration_seconds"]),
			0.0,
			"instant battle duration remains t=0",
		)
	assert_false(
		(PHASE_TECHNICAL_STOP in (single_advance["phase_sequence"] as Array)),
		"normal t=0 flow does not trigger the transition guard",
	)
	_assert_session_and_bridge_integrity(single_advance, "t=0 large delta fixture")
	_assert_finished_battle_bridge_complete(single_advance, "t=0 large delta fixture")


func _test_revive_leftover_delta_across_fps() -> void:
	var single_advance := _run_revive_leftover_fixture(
		REVIVE_LEFTOVER_DURATION_SECONDS, true, "revive single large delta"
	)
	for fixture in [
		_run_revive_leftover_fixture(0.1, false, "revive 10 FPS"),
		_run_revive_leftover_fixture(1.0 / 30.0, false, "revive 30 FPS"),
		_run_revive_leftover_fixture(1.0 / 60.0, false, "revive 60 FPS"),
	]:
		_assert_fingerprints_equal(fixture, single_advance, "revive leftover FPS comparison")
	var state: Dictionary = single_advance["final_state"]
	assert_equal(state["phase"], PHASE_REVIVE, "defeat enters revive")
	assert_approx(
		float(state["session_time"]),
		REVIVE_LEFTOVER_DURATION_SECONDS,
		"battle and revive consume the complete supplied delta",
	)
	assert_approx(
		float(state["phase_time_remaining"]),
		4.75,
		"leftover delta advances the revive timer immediately",
	)
	assert_equal(
		(single_advance["battle_results"] as Array)[0]["outcome"],
		"defeat",
		"revive leftover fixture records gameplay defeat",
	)


func _test_technical_stops_are_fps_independent() -> void:
	for reason in ["max_battle_duration", "max_processed_events"]:
		var fps_10 := _run_technical_stop_fixture(String(reason), 0.1, "10 FPS")
		var fps_30 := _run_technical_stop_fixture(
			String(reason), 1.0 / 30.0, "30 FPS"
		)
		var fps_60 := _run_technical_stop_fixture(
			String(reason), 1.0 / 60.0, "60 FPS"
		)
		_assert_fingerprints_equal(
			fps_30, fps_10, "%s 30 FPS versus 10 FPS" % String(reason)
		)
		_assert_fingerprints_equal(
			fps_60, fps_10, "%s 60 FPS versus 10 FPS" % String(reason)
		)
		_assert_technical_stop_semantics(fps_10, String(reason))
		_assert_session_and_bridge_integrity(fps_10, "%s fixture" % String(reason))


func _run_primary_session_fixture(delta_seconds: float, label: String) -> Dictionary:
	var character = _new_character("ranger")
	character.foundation_hp = 1000000.0
	character.foundation_atk = 30.0
	character.foundation_def = 1000000.0
	character.set_active_profession_progress(20, 0)
	var session_rng = CountingSeedRNGScript.new(PRIMARY_SESSION_SEED)
	var controller = _new_controller(character, session_rng)
	assert_true(controller.start_auto_battle(), "%s Session starts" % label)
	var bridge: Array[Dictionary] = controller.drain_pending_combat_events()
	_advance_fixed_duration(
		controller,
		delta_seconds,
		PRIMARY_SESSION_DURATION_SECONDS,
		bridge,
		label,
	)
	assert_approx(
		float(controller.get_state()["session_time"]),
		PRIMARY_SESSION_DURATION_SECONDS,
		"%s consumes the fixed Session duration" % label,
		NORMALIZATION_EPSILON,
	)
	return _collect_fingerprint(controller, bridge, session_rng.call_count)


func _run_pause_case(target_phase: String, include_pause: bool) -> Dictionary:
	var character = _new_character()
	match target_phase:
		PHASE_BATTLE:
			_set_slow_victory_profile(character)
		PHASE_INTERMISSION:
			_set_instant_victory_profile(character)
		PHASE_REVIVE:
			_set_fragile_profile(character)
		_:
			assert_true(false, "Pause fixture uses a supported phase")
	var session_rng = ScriptedSeedRNGScript.new([1101, 1102, 1103])
	var controller = _new_controller(
		character,
		session_rng,
		{"combat_rng_factory": Callable(self, "_create_scripted_combat_rng")},
	)
	assert_true(controller.start_auto_battle(), "%s Pause fixture starts" % target_phase)
	var bridge: Array[Dictionary] = controller.drain_pending_combat_events()
	match target_phase:
		PHASE_BATTLE:
			controller.advance(0.25)
		PHASE_INTERMISSION:
			controller.advance(0.0)
		PHASE_REVIVE:
			controller.advance(1.0)
	bridge.append_array(controller.drain_pending_combat_events())
	assert_equal(
		controller.get_state()["phase"],
		target_phase,
		"%s Pause fixture reaches its target phase" % target_phase,
	)

	if include_pause:
		assert_true(controller.pause_auto_battle(), "%s phase pauses" % target_phase)
		var frozen_state: Dictionary = controller.get_state()
		var frozen_combat: Dictionary = controller.get_current_combat_state()
		var frozen_events: Array[Dictionary] = controller.get_session_events()
		var frozen_rng_calls := int(session_rng.call_count)
		assert_true(
			controller.drain_pending_combat_events().is_empty(),
			"%s fixture drains before its pause window" % target_phase,
		)
		controller.get_state()
		controller.get_current_combat_state()
		controller.get_active_encounter_metadata()
		controller.get_session_events_since(0)
		controller.advance(123.0)
		assert_equal(
			controller.get_state(),
			frozen_state,
			"%s Pause freezes Session time, progress, and phase timer" % target_phase,
		)
		assert_equal(
			controller.get_current_combat_state(),
			frozen_combat,
			"%s Pause freezes CombatEngine simulation" % target_phase,
		)
		assert_equal(
			controller.get_session_events(),
			frozen_events,
			"%s Pause produces no simulation events" % target_phase,
		)
		assert_equal(
			session_rng.call_count,
			frozen_rng_calls,
			"%s Pause and UI reads consume no Session RNG" % target_phase,
		)
		assert_true(
			controller.drain_pending_combat_events().is_empty(),
			"%s Pause produces no bridged CombatEvent" % target_phase,
		)
		assert_true(controller.resume_auto_battle(), "%s phase resumes" % target_phase)
		assert_equal(
			session_rng.call_count,
			frozen_rng_calls,
			"%s Resume consumes no Session RNG" % target_phase,
		)

	match target_phase:
		PHASE_BATTLE:
			controller.advance(5.0)
		PHASE_INTERMISSION:
			controller.advance(0.5)
		PHASE_REVIVE:
			controller.advance(5.0)
	bridge.append_array(controller.drain_pending_combat_events())
	var state: Dictionary = controller.get_state()
	assert_false(bool(state["is_paused"]), "%s fixture continues after Resume" % target_phase)
	return {
		"gameplay_state": _gameplay_state_without_event_cursor(state),
		"combat_state": _normalize_variant(controller.get_current_combat_state()),
		"session_events": _normalized_gameplay_session_events(
			controller.get_session_events()
		),
		"bridge": _normalize_variant(bridge),
		"observed_session_rng_calls": session_rng.call_count,
	}


func _run_t_zero_fixture(
	delta_seconds: float, single_advance: bool, label: String
) -> Dictionary:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var session_rng = ScriptedSeedRNGScript.new([2101, 2102, 2103, 2104])
	var controller = _new_controller(
		character,
		session_rng,
		{"combat_rng_factory": Callable(self, "_create_scripted_combat_rng")},
	)
	assert_true(controller.start_auto_battle(), "%s fixture starts" % label)
	var bridge: Array[Dictionary] = controller.drain_pending_combat_events()
	if single_advance:
		controller.advance(T_ZERO_SESSION_DURATION_SECONDS)
		bridge.append_array(controller.drain_pending_combat_events())
	else:
		_advance_fixed_duration(
			controller,
			delta_seconds,
			T_ZERO_SESSION_DURATION_SECONDS,
			bridge,
			label,
		)
	return _collect_fingerprint(controller, bridge, session_rng.call_count)


func _run_revive_leftover_fixture(
	delta_seconds: float, single_advance: bool, label: String
) -> Dictionary:
	var character = _new_character()
	_set_fragile_profile(character)
	var session_rng = ScriptedSeedRNGScript.new([3101, 3102])
	var controller = _new_controller(
		character,
		session_rng,
		{"combat_rng_factory": Callable(self, "_create_scripted_combat_rng")},
	)
	assert_true(controller.start_auto_battle(), "%s fixture starts" % label)
	var bridge: Array[Dictionary] = controller.drain_pending_combat_events()
	if single_advance:
		controller.advance(REVIVE_LEFTOVER_DURATION_SECONDS)
		bridge.append_array(controller.drain_pending_combat_events())
	else:
		_advance_fixed_duration(
			controller,
			delta_seconds,
			REVIVE_LEFTOVER_DURATION_SECONDS,
			bridge,
			label,
		)
	return _collect_fingerprint(controller, bridge, session_rng.call_count)


func _run_technical_stop_fixture(
	reason: String, delta_seconds: float, label: String
) -> Dictionary:
	var character = _new_character("ranger" if reason == "max_processed_events" else "warrior")
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 0.0
	character.foundation_def = 1000000000.0
	var runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	var skills_config: Dictionary = _configs["skills"].duplicate(true)
	if reason == "max_battle_duration":
		runtime["max_battle_duration_seconds"] = 0.35
	elif reason == "max_processed_events":
		runtime["max_processed_events"] = 5
		for skill_value in skills_config.get("skills", []):
			if typeof(skill_value) != TYPE_DICTIONARY:
				continue
			var skill: Dictionary = skill_value
			if String(skill.get("profession_id", "")) == "ranger":
				skill["hit_count"] = 1000000
	else:
		assert_true(false, "technical-stop fixture uses a supported reason")

	var boss_stage := _get_stage_config(10)
	boss_stage["number"] = 1
	var session_rng = ScriptedSeedRNGScript.new([4101])
	var controller = _new_controller(
		character,
		session_rng,
		{
			"combat_runtime": runtime,
			"skill_repository": SkillRepositoryScript.new(skills_config),
			"stage_repository": StageRepositoryScript.new({"stages": [boss_stage]}),
			"combat_rng_factory": Callable(self, "_create_scripted_combat_rng"),
		},
	)
	assert_true(
		controller.start_auto_battle(),
		"%s %s technical-stop fixture starts" % [reason, label],
	)
	assert_equal(
		controller.get_active_encounter_metadata()["enemy_type_id"],
		"boss",
		"%s fixture exercises Boss timeout semantics" % reason,
	)
	var bridge: Array[Dictionary] = controller.drain_pending_combat_events()
	var driver_steps := 0
	while controller.get_state()["phase"] != PHASE_TECHNICAL_STOP:
		controller.advance(delta_seconds)
		bridge.append_array(controller.drain_pending_combat_events())
		driver_steps += 1
		if driver_steps >= MAX_DRIVER_STEPS:
			break
	assert_true(
		driver_steps < MAX_DRIVER_STEPS,
		"%s %s technical-stop fixture terminates" % [reason, label],
	)
	return _collect_fingerprint(controller, bridge, session_rng.call_count)


func _advance_fixed_duration(
	controller,
	delta_seconds: float,
	duration_seconds: float,
	bridge: Array[Dictionary],
	label: String
) -> void:
	var driver_time := 0.0
	var driver_steps := 0
	while driver_time < duration_seconds:
		var step_seconds := minf(delta_seconds, duration_seconds - driver_time)
		if step_seconds <= 0.0:
			break
		controller.advance(step_seconds)
		bridge.append_array(controller.drain_pending_combat_events())
		driver_time += step_seconds
		driver_steps += 1
		if driver_steps >= MAX_DRIVER_STEPS:
			break
	assert_true(driver_steps < MAX_DRIVER_STEPS, "%s driver remains bounded" % label)
	assert_approx(
		driver_time,
		duration_seconds,
		"%s driver supplies the exact requested duration" % label,
		NORMALIZATION_EPSILON,
	)


func _collect_fingerprint(
	controller, bridge: Array[Dictionary], observed_session_rng_calls: int
) -> Dictionary:
	var session_events: Array[Dictionary] = controller.get_session_events()
	var battle_results: Array[Dictionary] = []
	var battle_seeds: Array[int] = []
	var battle_serials: Array[int] = []
	var phase_sequence: Array[String] = []
	for event in session_events:
		var event_type := String(event.get("type", ""))
		var payload: Dictionary = event.get("payload", {})
		if event_type == "battle_finished":
			battle_results.append(
				{
					"battle_serial": int(payload.get("battle_serial", 0)),
					"stage_number": int(payload.get("stage_number", 0)),
					"battle_seed": int(payload.get("battle_seed", 0)),
					"outcome": String(payload.get("outcome", "")),
					"termination_reason": String(
						payload.get("termination_reason", "")
					),
					"duration_seconds": float(payload.get("duration_seconds", 0.0)),
				}
			)
		elif event_type == "encounter_started":
			battle_seeds.append(int(payload.get("battle_seed", 0)))
			battle_serials.append(int(payload.get("battle_serial", 0)))
		elif event_type == "phase_changed":
			phase_sequence.append(String(payload.get("to_phase", "")))
	var state: Dictionary = controller.get_state()
	return {
		"battle_results": _normalize_variant(battle_results),
		"battle_seeds": battle_seeds,
		"battle_serials": battle_serials,
		"battle_count": int(state.get("battle_serial", 0)),
		"final_state": _normalize_variant(state),
		"phase_sequence": phase_sequence,
		"session_events": _normalize_variant(session_events),
		"bridge": _normalize_variant(bridge),
		"observed_session_rng_calls": observed_session_rng_calls,
	}


func _assert_fingerprints_equal(
	actual: Dictionary, expected: Dictionary, label: String
) -> void:
	for field_id in [
		"battle_results",
		"battle_seeds",
		"battle_serials",
		"battle_count",
		"final_state",
		"phase_sequence",
		"session_events",
		"bridge",
		"observed_session_rng_calls",
	]:
		assert_equal(
			actual[field_id],
			expected[field_id],
			"%s has identical %s" % [label, field_id],
		)


func _assert_session_and_bridge_integrity(fingerprint: Dictionary, label: String) -> void:
	var session_events: Array = fingerprint["session_events"]
	var previous_session_time := -1.0
	for event_index in range(session_events.size()):
		var event: Dictionary = session_events[event_index]
		assert_equal(
			event["sequence"],
			event_index + 1,
			"%s Session event sequence is continuous" % label,
		)
		assert_true(
			float(event["session_time"]) + NORMALIZATION_EPSILON
			>= previous_session_time,
			"%s Session event time is non-decreasing" % label,
		)
		previous_session_time = float(event["session_time"])

	var bridge: Array = fingerprint["bridge"]
	var combat_counts_by_battle := {}
	var previous_battle_serial := 0
	for envelope_index in range(bridge.size()):
		var envelope: Dictionary = bridge[envelope_index]
		assert_equal(
			envelope["stream_sequence"],
			envelope_index + 1,
			"%s bridge stream sequence is continuous" % label,
		)
		var battle_serial := int(envelope["battle_serial"])
		assert_true(
			battle_serial >= previous_battle_serial,
			"%s bridge preserves battle order" % label,
		)
		previous_battle_serial = battle_serial
		var combat_count := int(combat_counts_by_battle.get(battle_serial, 0)) + 1
		combat_counts_by_battle[battle_serial] = combat_count
		assert_equal(
			envelope["combat_sequence"],
			combat_count,
			"%s bridge preserves per-battle CombatEvent sequence" % label,
		)
		assert_equal(
			envelope["combat_sequence"],
			(envelope["event"] as Dictionary)["sequence"],
			"%s envelope sequence matches its CombatEvent" % label,
		)


func _assert_finished_battle_bridge_complete(
	fingerprint: Dictionary, label: String
) -> void:
	var types_by_battle := {}
	for envelope_value in fingerprint["bridge"]:
		var envelope: Dictionary = envelope_value
		var battle_serial := int(envelope["battle_serial"])
		if not types_by_battle.has(battle_serial):
			types_by_battle[battle_serial] = []
		(types_by_battle[battle_serial] as Array).append(
			String((envelope["event"] as Dictionary).get("type", ""))
		)
	for result_value in fingerprint["battle_results"]:
		var result: Dictionary = result_value
		var battle_serial := int(result["battle_serial"])
		var event_types: Array = types_by_battle.get(battle_serial, [])
		for required_type in [
			"battle_started", "damage_dealt", "unit_died", "battle_ended"
		]:
			assert_true(
				event_types.has(required_type),
				"%s battle %d retains %s" % [label, battle_serial, required_type],
			)


func _assert_technical_stop_semantics(
	fingerprint: Dictionary, expected_reason: String
) -> void:
	var state: Dictionary = fingerprint["final_state"]
	assert_equal(state["phase"], PHASE_TECHNICAL_STOP, "%s enters technical stop" % expected_reason)
	assert_true(bool(state["is_paused"]), "%s stops automatic battle" % expected_reason)
	assert_equal(
		state["technical_stop_reason"],
		expected_reason,
		"%s exposes the technical reason" % expected_reason,
	)
	assert_equal(
		(fingerprint["battle_results"] as Array).size(),
		1,
		"%s records one completed attempt" % expected_reason,
	)
	var result: Dictionary = (fingerprint["battle_results"] as Array)[0]
	assert_equal(result["outcome"], "timeout", "%s is not gameplay defeat" % expected_reason)
	assert_equal(
		result["termination_reason"],
		expected_reason,
		"%s result preserves its termination reason" % expected_reason,
	)
	assert_equal(state["highest_cleared_stage"], 0, "%s changes no clear progress" % expected_reason)
	assert_equal(
		state["highest_stable_normal_stage"],
		0,
		"%s changes no stable normal progress" % expected_reason,
	)
	assert_equal(state["boss_failure_stage"], 0, "%s records no Boss failure" % expected_reason)
	assert_equal(
		state["consecutive_boss_failures"],
		0,
		"%s increments no Boss failure streak" % expected_reason,
	)
	assert_false(
		bool(state["progression_blocked_by_boss"]),
		"%s performs no Boss fallback" % expected_reason,
	)
	assert_equal(state["pending_challenge_stage"], 0, "%s creates no pending challenge" % expected_reason)
	assert_approx(
		float(state["phase_time_remaining"]),
		0.0,
		"%s starts neither revive nor intermission" % expected_reason,
	)
	assert_false(
		(PHASE_REVIVE in (fingerprint["phase_sequence"] as Array)),
		"%s never enters revive" % expected_reason,
	)
	assert_equal(
		fingerprint["observed_session_rng_calls"],
		1,
		"%s consumes exactly one accepted encounter seed" % expected_reason,
	)


func _gameplay_state_without_event_cursor(state: Dictionary) -> Dictionary:
	var gameplay_state := state.duplicate(true)
	gameplay_state.erase("session_event_sequence")
	return _normalize_variant(gameplay_state)


func _normalized_gameplay_session_events(events: Array[Dictionary]) -> Array:
	var gameplay_events: Array = []
	for event_value in events:
		var event: Dictionary = event_value.duplicate(true)
		if String(event.get("type", "")) in [
			"auto_battle_paused", "auto_battle_resumed"
		]:
			continue
		event["sequence"] = gameplay_events.size() + 1
		gameplay_events.append(event)
	return _normalize_variant(gameplay_events)


func _new_controller(character, session_rng, overrides: Dictionary = {}):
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
		"session_rng": session_rng,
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


func _set_slow_victory_profile(character) -> void:
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 20.0
	character.foundation_def = 1000000000.0


func _get_stage_config(stage_number: int) -> Dictionary:
	for stage_value in _configs["stages"].get("stages", []):
		if typeof(stage_value) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = stage_value
		if int(stage.get("number", 0)) == stage_number:
			return stage.duplicate(true)
	return {}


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
