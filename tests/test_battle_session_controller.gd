extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const BattleSessionStateScript = preload("res://scripts/session/battle_session_state.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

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
	_test_session_state_defaults_and_copy_isolation()
	_test_start_pause_resume_and_event_interfaces()
	_test_leftover_delta_crosses_battle_boundary()
	_test_zero_time_multi_battle_event_bridge()
	_test_transition_guard_is_bounded()
	_test_preflight_failures_consume_no_seed()
	_test_start_rejection_consumes_one_attempt_seed()
	_test_debug_session_seed_controls_only_future_encounters()
	_test_same_session_seed_replays_the_session_foundation()


func _test_session_state_defaults_and_copy_isolation() -> void:
	var state = BattleSessionStateScript.new()
	var snapshot: Dictionary = state.to_dictionary()
	assert_equal(snapshot["phase"], "idle", "new Session starts idle")
	assert_true(snapshot["is_paused"], "new Session starts paused")
	assert_equal(snapshot["current_stage_number"], 1, "new Session starts at Stage 1")
	assert_equal(snapshot["highest_cleared_stage"], 0, "new Session has no cleared Stage")
	assert_equal(
		snapshot["highest_stable_normal_stage"],
		0,
		"new Session has no stable normal Stage"
	)
	assert_equal(snapshot["boss_failure_stage"], 0, "new Session has no failed Boss")
	assert_equal(
		snapshot["consecutive_boss_failures"],
		0,
		"new Session has no Boss failure streak"
	)
	assert_false(
		snapshot["progression_blocked_by_boss"],
		"new Session is not progression-blocked"
	)
	assert_false(snapshot["progression_complete"], "new Session is not complete")
	assert_approx(snapshot["session_time"], 0.0, "new Session time starts at zero")
	assert_approx(snapshot["phase_time_remaining"], 0.0, "new Session has no timer")
	assert_equal(snapshot["battle_serial"], 0, "new Session has no accepted battle")
	assert_equal(snapshot["last_battle_seed"], 0, "new Session has no battle seed")
	assert_true(
		snapshot["last_reward_settlement"].is_empty(),
		"new Session has no successful reward settlement",
	)
	assert_equal(snapshot["start_attempt_serial"], 0, "new Session has no start attempt")
	assert_equal(
		snapshot["last_start_attempt_seed"],
		0,
		"new Session has no attempt seed"
	)
	assert_equal(snapshot["pending_challenge_stage"], 0, "new Session has no challenge request")
	assert_true(
		(snapshot["last_combat_result"] as Dictionary).is_empty(),
		"new Session has no combat result"
	)
	assert_equal(snapshot["technical_stop_reason"], "", "new Session has no stop reason")

	state.last_combat_result = {"nested": {"value": 1}}
	var result_copy: Dictionary = state.to_dictionary()["last_combat_result"]
	(result_copy["nested"] as Dictionary)["value"] = 99
	assert_equal(
		(state.to_dictionary()["last_combat_result"]["nested"] as Dictionary)["value"],
		1,
		"Session state snapshots deep-copy the last result"
	)
	state.append_event("fixture", {"nested": {"value": 1}})
	var event_copies: Array[Dictionary] = state.get_events_since(-1)
	assert_equal(event_copies.size(), 1, "non-positive Session cursor returns all events")
	(event_copies[0]["payload"]["nested"] as Dictionary)["value"] = 99
	assert_equal(
		(state.get_events()[0]["payload"]["nested"] as Dictionary)["value"],
		1,
		"Session event reads return deep copies"
	)
	assert_true(state.get_events_since(1).is_empty(), "latest Session cursor returns no events")


func _test_start_pause_resume_and_event_interfaces() -> void:
	_created_combat_rngs.clear()
	var session_rng = ScriptedSeedRNGScript.new([101, 202])
	var controller = _new_controller(
		session_rng,
		{"combat_rng_factory": Callable(self, "_create_scripted_combat_rng")}
	)
	controller.advance(10.0)
	assert_equal(session_rng.call_count, 0, "paused idle Session consumes no seed")
	assert_approx(controller.get_state()["session_time"], 0.0, "paused idle time is frozen")
	assert_true(controller.start_auto_battle(), "first Start creates an encounter")
	var started: Dictionary = controller.get_state()
	assert_equal(started["phase"], "battle", "accepted encounter enters battle phase")
	assert_false(started["is_paused"], "Start clears pause")
	assert_equal(started["start_attempt_serial"], 1, "Start records one attempt")
	assert_equal(started["battle_serial"], 1, "accepted Start records one battle")
	assert_equal(started["last_start_attempt_seed"], 101, "attempt owns its allocated seed")
	assert_equal(started["last_battle_seed"], 101, "accepted battle records its seed")
	assert_equal(session_rng.call_count, 1, "accepted encounter consumes one session seed")
	assert_equal(_created_combat_rngs.size(), 1, "encounter creates one combat RNG")
	assert_false(
		_created_combat_rngs[0] == session_rng,
		"session RNG and combat RNG are different instances"
	)
	assert_equal(_created_combat_rngs[0].get_seed(), 101, "combat RNG receives the battle seed")
	var combat_snapshot_copy: Dictionary = controller.get_current_combat_state()
	var live_player_hp := float(combat_snapshot_copy["player"]["current_hp"])
	combat_snapshot_copy["player"]["current_hp"] = -999.0
	combat_snapshot_copy["metrics"]["skill_cast_count"] = 999
	var isolated_combat_snapshot: Dictionary = controller.get_current_combat_state()
	assert_approx(
		isolated_combat_snapshot["player"]["current_hp"],
		live_player_hp,
		"UI combat snapshot mutation cannot change live player HP",
	)
	assert_equal(
		isolated_combat_snapshot["metrics"]["skill_cast_count"],
		0,
		"UI combat snapshot mutation cannot change live metrics",
	)

	var metadata: Dictionary = controller.get_active_encounter_metadata()
	assert_equal(metadata["battle_serial"], 1, "active metadata fixes the battle serial")
	assert_equal(metadata["stage_number"], 1, "active metadata fixes the Stage")
	assert_equal(metadata["battle_seed"], 101, "active metadata fixes the seed")
	var initial_bridge: Array[Dictionary] = controller.drain_pending_combat_events()
	assert_equal(initial_bridge.size(), 1, "accepted Start immediately bridges battle_started")
	_assert_bridge_envelope(initial_bridge[0], 1, 1, 101, 1, "battle_started")
	assert_true(
		controller.drain_pending_combat_events().is_empty(),
		"combat bridge drain clears the pending queue"
	)

	assert_true(controller.pause_auto_battle(), "running Session can pause")
	var paused_state: Dictionary = controller.get_state()
	var paused_combat: Dictionary = controller.get_current_combat_state()
	controller.advance(100.0)
	assert_equal(controller.get_state(), paused_state, "Pause freezes all Session state")
	assert_equal(
		controller.get_current_combat_state(),
		paused_combat,
		"Pause preserves the active CombatState snapshot"
	)
	assert_equal(session_rng.call_count, 1, "Pause consumes no additional seed")
	assert_true(controller.resume_auto_battle(), "paused battle can resume")
	assert_equal(session_rng.call_count, 1, "Resume consumes no seed")
	controller.advance(-1.0)
	assert_approx(controller.get_state()["session_time"], 0.0, "negative delta is ignored")
	controller.advance(0.1)
	assert_approx(controller.get_state()["session_time"], 0.1, "active battle consumes Session time")
	assert_approx(
		controller.get_current_combat_state()["simulation_time"],
		0.1,
		"Session advances the active CombatEngine"
	)

	var session_events: Array[Dictionary] = controller.get_session_events()
	_assert_session_event_sequence(session_events, "start/pause/resume")
	var last_sequence := int(session_events[-1]["sequence"])
	assert_true(
		controller.get_session_events_since(last_sequence).is_empty(),
		"Session incremental cursor returns no duplicate events"
	)
	var event_copy: Array[Dictionary] = controller.get_session_events_since(0)
	event_copy[0]["payload"]["mutated"] = true
	assert_false(
		controller.get_session_events()[0]["payload"].has("mutated"),
		"Controller returns isolated Session event copies"
	)


func _test_leftover_delta_crosses_battle_boundary() -> void:
	_created_combat_rngs.clear()
	var controller = _new_controller(
		ScriptedSeedRNGScript.new([301, 302]),
		{"combat_rng_factory": Callable(self, "_create_scripted_combat_rng")}
	)
	assert_true(controller.start_auto_battle(), "leftover fixture starts")
	controller.advance(7.25)
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], "intermission", "victory enters intermission")
	assert_approx(state["session_time"], 7.25, "leftover delta continues into intermission")
	assert_approx(
		state["phase_time_remaining"],
		0.25,
		"intermission keeps only its unconsumed remainder"
	)
	assert_equal(
		(state["last_combat_result"] as Dictionary)["outcome"],
		"victory",
		"leftover fixture records victory"
	)
	assert_approx(
		(state["last_combat_result"] as Dictionary)["duration_seconds"],
		7.0,
		"battle consumed only its actual seven-second duration"
	)
	assert_equal(state["battle_serial"], 1, "partial intermission does not start the next battle")


func _test_zero_time_multi_battle_event_bridge() -> void:
	_created_combat_rngs.clear()
	var character = _new_character()
	character.foundation_atk = 1000.0
	var session_rng = ScriptedSeedRNGScript.new([401, 402, 403, 404])
	var controller = _new_controller(
		session_rng,
		{
			"character_state": character,
			"combat_rng_factory": Callable(self, "_create_scripted_combat_rng"),
		}
	)
	assert_true(controller.start_auto_battle(), "instant multi-battle fixture starts")
	controller.advance(1.1)
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], "intermission", "instant victories end in intermission")
	assert_equal(state["battle_serial"], 3, "large advance starts three bounded battles")
	assert_equal(state["start_attempt_serial"], 3, "each accepted battle has one attempt")
	assert_equal(state["current_stage_number"], 3, "three first clears reach Stage 3")
	assert_equal(state["highest_cleared_stage"], 3, "three first clears record Stage 3")
	assert_equal(session_rng.call_count, 3, "each encounter consumes exactly one seed")
	assert_approx(state["session_time"], 1.1, "positive intermissions consume Session time")
	assert_approx(
		state["phase_time_remaining"],
		0.4,
		"third instant victory leaves a positive intermission"
	)

	var bridged: Array[Dictionary] = controller.drain_pending_combat_events()
	assert_equal(bridged.size(), 18, "three instant battles bridge all six events each")
	var seeds_by_battle := {1: 401, 2: 402, 3: 403}
	var stages_by_battle := {1: 1, 2: 2, 3: 3}
	var event_types_by_battle := {1: [], 2: [], 3: []}
	for event_index in range(bridged.size()):
		var envelope: Dictionary = bridged[event_index]
		assert_equal(
			envelope["stream_sequence"],
			event_index + 1,
			"bridge stream sequence %d is continuous" % (event_index + 1)
		)
		var battle_serial := int(envelope["battle_serial"])
		assert_equal(
			envelope["stage_number"],
			stages_by_battle[battle_serial],
			"bridge keeps each encounter's fixed Stage metadata",
		)
		assert_equal(
			envelope["battle_seed"],
			seeds_by_battle[battle_serial],
			"bridge keeps the fixed seed for battle %d" % battle_serial
		)
		assert_equal(
			envelope["combat_sequence"],
			(envelope["event"] as Dictionary)["sequence"],
			"bridge preserves the CombatEvent sequence"
		)
		(event_types_by_battle[battle_serial] as Array).append(
			String((envelope["event"] as Dictionary)["type"])
		)
	for battle_serial in [1, 2, 3]:
		var event_types: Array = event_types_by_battle[battle_serial]
		assert_equal(event_types[0], "battle_started", "battle %d keeps its start event" % battle_serial)
		assert_equal(event_types[-1], "battle_ended", "battle %d keeps its end event" % battle_serial)
	assert_true(
		controller.drain_pending_combat_events().is_empty(),
		"multi-battle bridge queue drains exactly once"
	)
	var battle_finished_events := _session_events_of_type(
		controller.get_session_events(), "battle_finished"
	)
	assert_equal(battle_finished_events.size(), 3, "Session records all three finished battles")
	_assert_session_event_sequence(controller.get_session_events(), "instant multi-battle")


func _test_transition_guard_is_bounded() -> void:
	var guarded_runtime: Dictionary = _configs["session_runtime"].duplicate(true)
	guarded_runtime["max_session_transitions_per_advance"] = 1
	var character = _new_character()
	character.foundation_atk = 1000.0
	var session_rng = ScriptedSeedRNGScript.new([501, 502])
	var controller = _new_controller(
		session_rng,
		{
			"character_state": character,
			"session_runtime": guarded_runtime,
			"combat_rng_factory": Callable(self, "_create_scripted_combat_rng"),
		}
	)
	assert_true(controller.start_auto_battle(), "transition guard fixture starts")
	controller.advance(1.0)
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], "technical_stop", "transition guard stops the Session")
	assert_true(state["is_paused"], "technical stop pauses automatic battle")
	assert_equal(
		state["technical_stop_reason"],
		"max_session_transitions_per_advance",
		"transition guard reports its stable reason"
	)
	assert_equal(state["battle_serial"], 1, "guard does not start an over-budget battle")
	assert_equal(session_rng.call_count, 1, "guard consumes no seed for blocked transition")
	assert_approx(state["session_time"], 0.5, "guard stops after one positive intermission")


func _test_preflight_failures_consume_no_seed() -> void:
	_assert_preflight_failure(
		{"reward_settlement_service": null},
		"invalid_reward_settlement_dependency",
		"missing reward settlement dependency",
	)
	_assert_preflight_failure(
		{"stage_repository": null},
		"missing_dependencies",
		"missing dependency"
	)
	_assert_preflight_failure(
		{"stage_repository": StageRepositoryScript.new({})},
		"invalid_stage",
		"missing Stage"
	)
	_assert_preflight_failure(
		{"enemy_factory": self},
		"invalid_enemy",
		"invalid Enemy"
	)
	_assert_preflight_failure(
		{"skill_repository": SkillRepositoryScript.new({})},
		"invalid_skill",
		"invalid Skill"
	)
	var invalid_runtime: Dictionary = _configs["session_runtime"].duplicate(true)
	invalid_runtime["encounter_transition_seconds"] = 0.0
	_assert_preflight_failure(
		{"session_runtime": invalid_runtime},
		"invalid_runtime_config",
		"invalid runtime"
	)
	var invalid_character = _new_character()
	invalid_character.foundation_hp = 0.0
	_assert_preflight_failure(
		{"character_state": invalid_character},
		"invalid_player_stats",
		"invalid player stats"
	)
	var invalid_profession = _new_character()
	invalid_profession.switch_profession("unknown_profession")
	_assert_preflight_failure(
		{"character_state": invalid_profession},
		"invalid_profession",
		"invalid profession"
	)


func _test_start_rejection_consumes_one_attempt_seed() -> void:
	var session_rng = ScriptedSeedRNGScript.new([601, 602])
	var controller = _new_controller(
		session_rng,
		{
			"combat_rng_factory": Callable(self, "_create_scripted_combat_rng"),
			"combat_engine_factory": Callable(self, "_create_rejecting_combat_engine"),
		}
	)
	assert_false(controller.start_auto_battle(), "post-preflight start rejection fails Start")
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], "technical_stop", "start rejection is a technical stop")
	assert_equal(state["technical_stop_reason"], "combat_start_rejected", "rejection reason is stable")
	assert_equal(session_rng.call_count, 1, "rejected start consumes exactly one seed")
	assert_equal(state["start_attempt_serial"], 1, "rejected start records the attempt")
	assert_equal(state["last_start_attempt_seed"], 601, "rejected attempt retains its seed")
	assert_equal(state["battle_serial"], 0, "rejected start is not an accepted battle")
	assert_equal(state["last_battle_seed"], 0, "rejected start does not update last battle seed")
	assert_true(
		_session_events_of_type(controller.get_session_events(), "encounter_started").is_empty(),
		"rejected start emits no encounter_started"
	)
	assert_true(controller.drain_pending_combat_events().is_empty(), "rejected start bridges no events")
	assert_false(controller.start_auto_battle(), "ordinary Start cannot bypass technical stop")
	assert_equal(session_rng.call_count, 1, "rejected seed is not rolled back or reused")


func _test_debug_session_seed_controls_only_future_encounters() -> void:
	var character = _new_character()
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 20.0
	character.foundation_def = 1000000000.0
	var original_session_rng = ScriptedSeedRNGScript.new([909090])
	var controller = _new_controller(
		original_session_rng, {"character_state": character}
	)
	var idle_seed := 24681357
	var idle_expected_rng = GameRNGScript.new(idle_seed)
	var expected_first_seed := int(idle_expected_rng.next_seed())
	var idle_state_before: Dictionary = controller.get_state()
	assert_true(
		controller.debug_set_session_seed(idle_seed),
		"idle Debug seed replaces the future Session stream",
	)
	assert_equal(
		controller.get_state(),
		idle_state_before,
		"setting a Session seed does not mutate SessionState",
	)
	assert_equal(
		original_session_rng.call_count,
		0,
		"setting a Session seed does not consume the previous stream",
	)
	assert_true(controller.start_auto_battle(), "Debug-seeded Session starts")
	assert_equal(
		controller.get_state()["last_battle_seed"],
		expected_first_seed,
		"idle Debug seed predicts the first battle seed",
	)

	var current_state_before: Dictionary = controller.get_state()
	var current_combat_before: Dictionary = controller.get_current_combat_state()
	var current_metadata_before: Dictionary = controller.get_active_encounter_metadata()
	assert_equal(
		current_combat_before["battle_status"],
		"running",
		"active seed fixture changes a genuinely running battle",
	)
	var active_seed := 975318642
	var active_expected_rng = GameRNGScript.new(active_seed)
	var expected_next_seed := int(active_expected_rng.next_seed())
	assert_true(
		controller.debug_set_session_seed(active_seed),
		"active battle accepts a future Session seed",
	)
	assert_equal(
		controller.get_state(),
		current_state_before,
		"active seed change preserves all current SessionState fields",
	)
	assert_equal(
		controller.get_current_combat_state(),
		current_combat_before,
		"active seed change preserves current CombatState",
	)
	assert_equal(
		controller.get_active_encounter_metadata(),
		current_metadata_before,
		"active seed change preserves current battle identity and seed",
	)

	assert_true(controller.pause_auto_battle(), "seed fixture pauses active battle")
	assert_true(controller.resume_auto_battle(), "seed fixture resumes active battle")
	var advance_guard := 0
	while controller.get_state()["phase"] == "battle" and advance_guard < 100:
		controller.advance(0.1)
		advance_guard += 1
	assert_equal(
		controller.get_state()["phase"],
		"intermission",
		"current battle finishes before the next seed is consumed",
	)
	character.foundation_atk = 0.0
	assert_true(controller.pause_auto_battle(), "seed fixture pauses intermission")
	assert_true(controller.resume_auto_battle(), "seed fixture resumes intermission")
	controller.advance(0.5)
	assert_equal(
		controller.get_state()["last_battle_seed"],
		expected_next_seed,
		"pause and resume consume no seed before the next encounter",
	)
	assert_equal(
		controller.get_active_encounter_metadata()["battle_seed"],
		expected_next_seed,
		"the next encounter owns the replacement stream's first seed",
	)
	assert_equal(
		original_session_rng.call_count,
		0,
		"replaced injected Session RNG is never consumed later",
	)


func _test_same_session_seed_replays_the_session_foundation() -> void:
	var first_character = _new_character()
	first_character.foundation_atk = 1000.0
	var second_character = _new_character()
	second_character.foundation_atk = 1000.0
	var first = _new_controller(
		GameRNGScript.new(777777), {"character_state": first_character}
	)
	var second = _new_controller(
		GameRNGScript.new(777777), {"character_state": second_character}
	)
	assert_true(first.start_auto_battle(), "first deterministic Session starts")
	assert_true(second.start_auto_battle(), "second deterministic Session starts")
	first.advance(1.1)
	second.advance(1.1)
	assert_equal(first.get_state(), second.get_state(), "same seed reproduces Session state")
	assert_equal(
		first.get_session_events(),
		second.get_session_events(),
		"same seed reproduces Session events"
	)
	assert_equal(
		first.drain_pending_combat_events(),
		second.drain_pending_combat_events(),
		"same seed reproduces bridged CombatEvents"
	)


func _new_controller(session_rng, overrides: Dictionary = {}):
	var boss_mechanic_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	var dependencies := {
		"character_state": _new_character(),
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


func _new_character():
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior"
	)


func _create_scripted_combat_rng(seed_value: int):
	var rng = ScriptedRNGScript.new([], seed_value)
	_created_combat_rngs.append(rng)
	return rng


func _create_rejecting_combat_engine(
	core_stats: Dictionary, _combat_runtime: Dictionary, combat_rng: RefCounted
):
	return CombatEngineScript.new(core_stats, {}, combat_rng)


func create_from_stage(_stage: Dictionary):
	return null


func _assert_preflight_failure(
	overrides: Dictionary, expected_reason: String, label: String
) -> void:
	var session_rng = ScriptedSeedRNGScript.new([701])
	var controller = _new_controller(session_rng, overrides)
	assert_false(controller.start_auto_battle(), "%s preflight rejects Start" % label)
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], "technical_stop", "%s enters technical stop" % label)
	assert_equal(state["technical_stop_reason"], expected_reason, "%s reports its reason" % label)
	assert_equal(session_rng.call_count, 0, "%s consumes no session seed" % label)
	assert_equal(state["start_attempt_serial"], 0, "%s records no start attempt" % label)
	assert_equal(state["battle_serial"], 0, "%s records no battle" % label)
	assert_true(
		_session_events_of_type(controller.get_session_events(), "encounter_started").is_empty(),
		"%s emits no encounter_started" % label
	)
	assert_true(controller.drain_pending_combat_events().is_empty(), "%s bridges no events" % label)


func _assert_bridge_envelope(
	envelope: Dictionary,
	battle_serial: int,
	stage_number: int,
	battle_seed: int,
	combat_sequence: int,
	event_type: String
) -> void:
	assert_equal(envelope["battle_serial"], battle_serial, "bridge battle serial")
	assert_equal(envelope["stage_number"], stage_number, "bridge Stage number")
	assert_equal(envelope["battle_seed"], battle_seed, "bridge battle seed")
	assert_equal(envelope["combat_sequence"], combat_sequence, "bridge combat sequence")
	assert_equal((envelope["event"] as Dictionary)["type"], event_type, "bridge event type")


func _assert_session_event_sequence(events: Array, label: String) -> void:
	var previous_time := -1.0
	for event_index in range(events.size()):
		var event: Dictionary = events[event_index]
		assert_equal(
			event["sequence"],
			event_index + 1,
			"%s Session event sequence %d" % [label, event_index + 1]
		)
		assert_true(
			float(event["session_time"]) >= previous_time,
			"%s Session event time is non-decreasing" % label
		)
		previous_time = float(event["session_time"])


func _session_events_of_type(events: Array, event_type: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		if String(event.get("type", "")) == event_type:
			matches.append(event)
	return matches
