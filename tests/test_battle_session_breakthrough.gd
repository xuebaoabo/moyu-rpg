extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const CountingBreakthroughServiceScript = preload(
	"res://tests/support/counting_breakthrough_service.gd"
)
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const FailingBreakthroughFinalValidationServiceScript = preload(
	"res://tests/support/failing_breakthrough_final_validation_service.gd"
)
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")

const PHASE_BATTLE := "battle"
const PHASE_INTERMISSION := "intermission"
const PHASE_REVIVE := "revive"
const PHASE_TECHNICAL_STOP := "technical_stop"

var _configs: Dictionary = {}
var _resolver
var _created_combat_rngs: Array = []


func run() -> void:
	var repository = BalanceRepositoryScript.new()
	assert_true(repository.load_from_directory(), repository.get_error_report())
	if not repository.errors.is_empty():
		return
	for config_id in [
		"core_stats",
		"progression",
		"equipment_slots",
		"professions",
		"stages",
		"boss_mechanics",
		"combat_runtime",
		"session_runtime",
		"skills",
		"reward_policy",
		"resources",
	]:
		_configs[config_id] = repository.get_config(config_id)
	_resolver = RealmLayerResolverScript.new(_configs["progression"])
	_test_idle_intermission_and_revive_immediate()
	_test_active_pending_idempotency_and_ineligible_rejection()
	_test_pending_re_evaluation_and_gameplay_rejection()
	_test_victory_large_delta_and_event_schema()
	_test_defeat_revive_pending_boundary()
	_test_boss_fallback_and_continue_challenge_ordering()
	_test_breakthrough_technical_stop_preserves_completed_progress()
	_test_fps_same_seed_and_rng_isolation()


func _test_idle_intermission_and_revive_immediate() -> void:
	var idle_character = _new_character()
	_make_minor_eligible(idle_character, 1)
	var idle_fixture := _new_fixture(idle_character)
	var idle_controller = idle_fixture["controller"]
	var idle_rng = idle_fixture["session_rng"]
	var idle_evaluation: Dictionary = idle_controller.evaluate_breakthrough()
	assert_true(idle_evaluation["is_eligible"], "idle Session query delegates to eligible domain Evaluation")
	var idle_response: Dictionary = idle_controller.request_breakthrough()
	assert_true(idle_response["accepted"], "idle eligible request succeeds")
	assert_true(idle_response["immediate"], "idle request commits immediately")
	assert_false(idle_response["pending"], "idle request creates no pending intent")
	assert_equal(idle_character.global_layer, 2, "idle immediate request advances one layer")
	assert_equal(idle_rng.call_count, 0, "idle breakthrough consumes no Session seed")
	var idle_state: Dictionary = idle_controller.get_state()
	assert_true((idle_state["pending_breakthrough"] as Dictionary).is_empty(), "idle success leaves no pending intent")
	assert_equal((idle_state["last_breakthrough_result"] as Dictionary)["status"], "success", "Session stores immediate Result")
	var idle_events: Array = idle_controller.get_session_events()
	assert_equal(_events_of_type(idle_events, "breakthrough_requested").size(), 1, "idle request emits requested event")
	assert_equal(_events_of_type(idle_events, "breakthrough_succeeded").size(), 1, "idle success emits succeeded event")
	var state_copy: Dictionary = idle_controller.get_state()
	(state_copy["last_breakthrough_result"] as Dictionary).clear()
	assert_false((idle_controller.get_state()["last_breakthrough_result"] as Dictionary).is_empty(), "last Result state snapshot is isolated")

	var intermission_character = _new_character()
	_set_instant_victory_profile(intermission_character)
	var intermission_fixture := _new_fixture(intermission_character)
	var intermission_controller = intermission_fixture["controller"]
	assert_true(intermission_controller.start_auto_battle(), "intermission fixture starts")
	intermission_controller.advance(0.0)
	assert_equal(intermission_controller.get_state()["phase"], PHASE_INTERMISSION, "fixture reaches intermission")
	_make_minor_eligible(intermission_character, 1)
	var intermission_response: Dictionary = intermission_controller.request_breakthrough()
	assert_true(intermission_response["immediate"], "intermission without active battle commits immediately")
	assert_equal(intermission_character.global_layer, 2, "intermission immediate request changes long-term state")
	assert_equal(intermission_controller.get_state()["phase"], PHASE_INTERMISSION, "immediate breakthrough preserves intermission phase")

	var revive_character = _new_character()
	_set_fragile_profile(revive_character)
	var revive_fixture := _new_fixture(revive_character)
	var revive_controller = revive_fixture["controller"]
	assert_true(revive_controller.start_auto_battle(), "revive fixture starts")
	revive_controller.advance(1.0)
	assert_equal(revive_controller.get_state()["phase"], PHASE_REVIVE, "fixture reaches revive")
	_make_minor_eligible(revive_character, 1)
	var revive_response: Dictionary = revive_controller.request_breakthrough()
	assert_true(revive_response["immediate"], "revive without active battle commits immediately")
	assert_equal(revive_character.global_layer, 2, "revive immediate request changes long-term state")
	assert_equal(revive_controller.get_state()["phase"], PHASE_REVIVE, "immediate breakthrough preserves revive phase")


func _test_active_pending_idempotency_and_ineligible_rejection() -> void:
	var character = _new_character()
	_make_minor_eligible(character, 1)
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(character)
	var controller = fixture["controller"]
	var wallet = fixture["wallet"]
	var session_rng = fixture["session_rng"]
	assert_true(controller.start_auto_battle(), "pending fixture starts active battle")
	var combat_rng = _created_combat_rngs.back()
	var character_before := _character_snapshot(character)
	var wallet_before: Dictionary = wallet.to_dictionary()
	var combat_before: Dictionary = controller.get_current_combat_state()
	var rng_before := int(session_rng.call_count)
	var combat_rng_before := int(combat_rng.call_count)
	var response: Dictionary = controller.request_breakthrough()
	assert_true(response["accepted"], "active eligible request is accepted")
	assert_true(response["pending"], "active eligible request becomes pending")
	assert_false(response["immediate"], "active eligible request does not commit")
	assert_equal(_character_snapshot(character), character_before, "pending request does not change Character")
	assert_equal(wallet.to_dictionary(), wallet_before, "pending request does not change Wallet")
	assert_equal(controller.get_current_combat_state(), combat_before, "pending request does not change current CombatState")
	assert_equal(session_rng.call_count, rng_before, "pending request consumes no Session RNG")
	assert_equal(combat_rng.call_count, combat_rng_before, "pending request consumes no Combat RNG")
	var pending_state: Dictionary = controller.get_state()
	var pending: Dictionary = pending_state["pending_breakthrough"]
	assert_true(bool(pending.get("requested", false)), "Session exposes pending intent")
	assert_false(pending.has("evaluation"), "pending intent stores no stale Evaluation")
	assert_false(pending.has("required_cultivation"), "pending intent stores no domain requirement")
	var event_count: int = controller.get_session_events().size()
	var duplicate_response: Dictionary = controller.request_breakthrough()
	assert_true(duplicate_response["idempotent"], "duplicate pending request is idempotent")
	assert_equal(controller.get_session_events().size(), event_count, "duplicate pending request emits no duplicate event")
	assert_equal(_character_snapshot(character), character_before, "duplicate request still does not mutate Character")
	var pending_copy: Dictionary = controller.get_state()
	(pending_copy["pending_breakthrough"] as Dictionary)["requested"] = false
	assert_true(bool((controller.get_state()["pending_breakthrough"] as Dictionary)["requested"]), "pending state snapshot is isolated")

	var blocked_character = _new_character()
	_set_instant_victory_profile(blocked_character)
	var blocked_fixture := _new_fixture(blocked_character)
	var blocked_controller = blocked_fixture["controller"]
	assert_true(blocked_controller.start_auto_battle(), "ineligible fixture starts active battle")
	var blocked_rng_before := int(blocked_fixture["session_rng"].call_count)
	var blocked_response: Dictionary = blocked_controller.request_breakthrough()
	assert_false(blocked_response["accepted"], "active ineligible request is rejected")
	assert_false(blocked_response["pending"], "active ineligible request creates no pending")
	assert_equal((blocked_controller.get_state()["pending_breakthrough"] as Dictionary), {}, "ineligible Session has no pending intent")
	assert_equal((blocked_controller.get_state()["last_breakthrough_result"] as Dictionary)["status"], "gameplay_rejection", "ineligible request stores gameplay rejection")
	assert_equal(blocked_fixture["session_rng"].call_count, blocked_rng_before, "ineligible request consumes no Session RNG")
	assert_true(blocked_controller.has_active_battle(), "gameplay rejection leaves current battle active")


func _test_pending_re_evaluation_and_gameplay_rejection() -> void:
	var character = _new_character()
	_make_minor_eligible(character, 1)
	_set_instant_victory_profile(character)
	var service = CountingBreakthroughServiceScript.new(_configs["progression"])
	var fixture := _new_fixture(character, service)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "re-evaluation fixture starts")
	assert_true(controller.request_breakthrough()["pending"], "eligible request records pending")
	assert_equal(service.evaluate_call_count, 1, "request performs one domain Evaluation")
	character.cultivation = 0
	controller.advance(0.0)
	var after_reward: Dictionary = controller.get_state()
	assert_equal(after_reward["phase"], PHASE_INTERMISSION, "completed victory reaches intermission before pending")
	assert_equal(after_reward["highest_cleared_stage"], 1, "Stage progression commits before pending boundary")
	assert_false((after_reward["last_reward_settlement"] as Dictionary).is_empty(), "Reward commits before pending boundary")
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 0.0
	character.foundation_def = 1000000000.0
	controller.advance(0.5)
	var state: Dictionary = controller.get_state()
	assert_equal(service.attempt_call_count, 1, "pending boundary invokes one formal attempt")
	assert_true(service.evaluate_call_count >= 3, "pending boundary explicitly re-evaluates and attempt validates again")
	assert_equal((state["last_breakthrough_result"] as Dictionary)["status"], "gameplay_rejection", "lost eligibility becomes gameplay rejection")
	assert_true((state["pending_breakthrough"] as Dictionary).is_empty(), "gameplay rejection clears pending")
	assert_equal(state["phase"], PHASE_BATTLE, "gameplay rejection continues next encounter")
	assert_equal(state["current_stage_number"], 2, "scheduled Stage boundary still applies after rejection")
	assert_equal(character.global_layer, 1, "rejected pending keeps original layer")
	assert_equal(state["technical_stop_reason"], "", "gameplay rejection does not technical-stop")
	var events: Array = controller.get_session_events()
	assert_true(_event_sequence(events, "reward_settled") < _event_sequence(events, "stage_cleared"), "Reward event precedes Stage clear")
	assert_true(_event_sequence(events, "stage_cleared") < _event_sequence(events, "breakthrough_rejected"), "Stage clear precedes pending rejection")
	assert_true(_event_sequence(events, "breakthrough_rejected") < _event_sequence(events, "encounter_started", 2), "pending rejection precedes next encounter")


func _test_victory_large_delta_and_event_schema() -> void:
	var character = _new_character()
	_make_minor_eligible(character, 1)
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(character)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "large-delta fixture starts")
	assert_true(controller.request_breakthrough()["pending"], "large-delta fixture records pending")
	controller.advance(0.0)
	assert_equal(controller.get_state()["phase"], PHASE_INTERMISSION, "victory completes before boundary")
	var event_count_before_repeat: int = controller.get_session_events().size()
	var intermission_repeat: Dictionary = controller.request_breakthrough()
	assert_true(intermission_repeat["idempotent"], "existing battle intent remains idempotent in intermission")
	assert_equal(character.global_layer, 1, "intermission repeat cannot bypass the pending boundary")
	assert_equal(controller.get_session_events().size(), event_count_before_repeat, "intermission repeat emits no duplicate request")
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 0.0
	character.foundation_def = 1000000000.0
	controller.advance(0.501)
	var state: Dictionary = controller.get_state()
	assert_equal(state["battle_serial"], 2, "large delta creates exactly the next encounter")
	assert_equal(state["phase"], PHASE_BATTLE, "large delta leaves next encounter active")
	assert_equal(character.global_layer, 2, "large delta processes pending before next encounter")
	assert_true((state["pending_breakthrough"] as Dictionary).is_empty(), "success clears pending")
	var events: Array = controller.get_session_events()
	var success_event := _events_of_type(events, "breakthrough_succeeded")[0]
	var payload: Dictionary = success_event["payload"]
	for field in [
		"kind",
		"source_global_layer",
		"target_global_layer",
		"source_major_realm",
		"source_minor_layer",
		"target_major_realm",
		"target_minor_layer",
		"cultivation_spent",
		"cultivation_after",
		"materials_spent",
		"readiness_before",
	]:
		assert_true(payload.has(field), "success event exposes %s" % field)
	assert_equal(payload["kind"], "minor", "success event exposes domain kind")
	assert_equal(payload["source_global_layer"], 1, "success event exposes source layer")
	assert_equal(payload["target_global_layer"], 2, "success event exposes target layer")
	assert_equal(payload["readiness_before"], 100, "success event exposes boundary readiness")
	assert_equal(payload["materials_spent"], {}, "minor Session success spends no material")
	(payload["result"] as Dictionary).clear()
	var fresh_success_payload: Dictionary = (
		_events_of_type(controller.get_session_events(), "breakthrough_succeeded")[0]["payload"]
	)
	assert_false(
		(fresh_success_payload["result"] as Dictionary).is_empty(),
		"breakthrough event Result snapshot is isolated",
	)
	assert_true(_event_sequence(events, "reward_settled") < int(success_event["sequence"]), "Reward settles before breakthrough success")
	assert_true(int(success_event["sequence"]) < _event_sequence(events, "stage_changed"), "breakthrough succeeds before scheduled Stage boundary")
	assert_true(int(success_event["sequence"]) < _event_sequence(events, "encounter_started", 2), "breakthrough succeeds before next encounter")


func _test_defeat_revive_pending_boundary() -> void:
	var character = _new_character()
	_make_minor_eligible(character, 1)
	_set_fragile_profile(character)
	var fixture := _new_fixture(character)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "revive pending fixture starts")
	assert_true(controller.request_breakthrough()["pending"], "defeat fixture records pending in battle")
	controller.advance(1.0)
	assert_equal(controller.get_state()["phase"], PHASE_REVIVE, "defeat enters revive with pending intact")
	assert_equal(character.global_layer, 1, "pending does not mutate during defeat handling")
	assert_false((controller.get_state()["pending_breakthrough"] as Dictionary).is_empty(), "revive retains pending intent")
	controller.advance(5.0)
	var state: Dictionary = controller.get_state()
	assert_equal(character.global_layer, 2, "revive completion commits pending breakthrough")
	assert_equal(state["phase"], PHASE_BATTLE, "revive boundary starts retry after breakthrough")
	assert_true(_event_sequence(controller.get_session_events(), "breakthrough_succeeded") < _event_sequence(controller.get_session_events(), "encounter_started", 2), "revive pending success precedes retry encounter")


func _test_boss_fallback_and_continue_challenge_ordering() -> void:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(character)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "fallback ordering fixture starts")
	controller.advance(4.0)
	assert_equal(controller.get_state()["phase"], PHASE_INTERMISSION, "fixture clears through Stage 9 before Boss boundary")
	assert_equal(controller.get_state()["highest_cleared_stage"], 9, "fixture first-clears through Stage 9")
	assert_equal(controller.get_state()["current_stage_number"], 9, "Boss Stage is not applied before timer")
	_set_fragile_profile(character)
	controller.advance(0.5)
	assert_equal(controller.get_state()["current_stage_number"], 10, "fixture reaches Stage 10 Boss")
	for failure_index in range(1, 3):
		controller.advance(1.0)
		assert_equal(controller.get_state()["phase"], PHASE_REVIVE, "Boss failure %d enters revive" % failure_index)
		controller.advance(5.0)
	_make_minor_eligible(character, 1)
	assert_true(controller.request_breakthrough()["pending"], "third Boss attempt records pending")
	controller.advance(1.0)
	assert_equal(controller.get_state()["phase"], PHASE_REVIVE, "third Boss failure waits in revive")
	var sequence_before_fallback := int(controller.get_state()["session_event_sequence"])
	controller.advance(5.0)
	var fallback_state: Dictionary = controller.get_state()
	assert_equal(fallback_state["current_stage_number"], 8, "Boss fallback applies after pending success")
	assert_true(fallback_state["progression_blocked_by_boss"], "fallback remains formally blocked")
	assert_equal(character.global_layer, 2, "pending commits before fallback Stage identity")
	var events: Array = controller.get_session_events()
	var fallback_success := _event_sequence(events, "breakthrough_succeeded", 1, sequence_before_fallback)
	var fallback_applied := _event_sequence(events, "boss_fallback_applied", 1, sequence_before_fallback)
	assert_true(fallback_success < fallback_applied, "pending success precedes boss fallback application")
	assert_true(fallback_applied < _event_sequence(events, "encounter_started", 1, sequence_before_fallback), "fallback applies before its encounter preflight")

	_make_minor_eligible(character, 2)
	_set_instant_victory_profile(character)
	var continue_sequence_start := int(controller.get_state()["session_event_sequence"])
	assert_true(controller.request_breakthrough()["pending"], "fallback battle records second pending breakthrough")
	assert_true(controller.continue_challenge(), "blocked fallback accepts continue challenge")
	assert_true(controller.continue_challenge(), "duplicate continue challenge remains idempotent")
	controller.advance(1.0)
	assert_equal(controller.get_state()["phase"], PHASE_REVIVE, "fallback defeat completes before continue boundary")
	controller.advance(5.0)
	var continued: Dictionary = controller.get_state()
	assert_equal(character.global_layer, 3, "second pending commits before continue challenge")
	assert_equal(continued["current_stage_number"], 10, "continue challenge applies Boss Stage after breakthrough")
	events = controller.get_session_events()
	var continue_success := _event_sequence(events, "breakthrough_succeeded", 1, continue_sequence_start)
	var challenge_applied := _event_sequence(events, "challenge_applied", 1, continue_sequence_start)
	assert_true(continue_success < challenge_applied, "pending success precedes continue challenge boundary")
	assert_true(challenge_applied < _event_sequence(events, "encounter_started", 1, continue_sequence_start), "continue challenge applies before Boss encounter")


func _test_breakthrough_technical_stop_preserves_completed_progress() -> void:
	var character = _new_character()
	_set_major_state(character, 9, 100, 1250000)
	_set_instant_victory_profile(character)
	var wallet = ResourceWalletScript.new(_configs["resources"])
	wallet.add_material("body_refinement_core", 1)
	var failing_service = FailingBreakthroughFinalValidationServiceScript.new(
		_configs["progression"]
	)
	var fixture := _new_fixture(character, failing_service, wallet)
	var controller = fixture["controller"]
	var session_rng = fixture["session_rng"]
	assert_true(controller.start_auto_battle(), "technical fixture starts")
	assert_true(controller.request_breakthrough()["pending"], "technical fixture records pending")
	controller.advance(0.0)
	var completed_state: Dictionary = controller.get_state()
	var completed_character := _character_snapshot(character)
	var completed_wallet: Dictionary = wallet.to_dictionary()
	assert_equal(completed_state["phase"], PHASE_INTERMISSION, "victory completes before technical boundary")
	assert_equal(completed_state["highest_cleared_stage"], 1, "legal Stage clear commits before failure")
	assert_false((completed_state["last_reward_settlement"] as Dictionary).is_empty(), "legal Reward commits before failure")
	var seed_calls_before := int(session_rng.call_count)
	controller.advance(0.5)
	var stopped: Dictionary = controller.get_state()
	assert_equal(stopped["phase"], PHASE_TECHNICAL_STOP, "breakthrough technical failure stops Session")
	assert_equal(stopped["technical_stop_reason"], BattleSessionControllerScript.REASON_BREAKTHROUGH_FAILED, "Session uses stable M5 technical reason")
	assert_equal(stopped["current_stage_number"], 1, "technical failure precedes scheduled Stage boundary")
	assert_equal(stopped["battle_serial"], 1, "technical failure creates no next encounter")
	assert_equal(stopped["start_attempt_serial"], 1, "technical failure performs no next preflight attempt")
	assert_equal(session_rng.call_count, seed_calls_before, "technical failure allocates no next battle seed")
	assert_false((stopped["pending_breakthrough"] as Dictionary).is_empty(), "technical failure retains pending intent")
	assert_equal((stopped["last_breakthrough_result"] as Dictionary)["status"], "technical_failure", "technical failure stores diagnostic Result")
	assert_equal(_character_snapshot(character), completed_character, "technical rollback preserves post-Reward Character")
	assert_equal(wallet.to_dictionary(), completed_wallet, "technical rollback preserves post-Reward Wallet")
	assert_equal(stopped["highest_cleared_stage"], 1, "technical failure never retracts Stage clear")
	assert_equal(stopped["last_reward_settlement"], completed_state["last_reward_settlement"], "technical failure never retracts Reward snapshot")
	var request_while_stopped: Dictionary = controller.request_breakthrough()
	assert_false(request_while_stopped["accepted"], "technical stop cannot be bypassed by breakthrough")
	assert_false((controller.get_state()["pending_breakthrough"] as Dictionary).is_empty(), "technical-stop request does not discard pending diagnostics")
	var events: Array = controller.get_session_events()
	assert_equal(_event_sequence(events, "stage_changed"), 0, "technical failure applies no scheduled Stage change")
	assert_equal(_events_of_type(events, "encounter_started").size(), 1, "technical failure starts no second encounter")
	assert_true(_event_sequence(events, "breakthrough_rejected") < _event_sequence(events, "technical_stop"), "diagnostic rejection event precedes technical stop")


func _test_fps_same_seed_and_rng_isolation() -> void:
	var fps_10 := _run_pending_fingerprint(0.1)
	var fps_30 := _run_pending_fingerprint(1.0 / 30.0)
	var fps_60 := _run_pending_fingerprint(1.0 / 60.0)
	var replay := _run_pending_fingerprint(1.0 / 30.0)
	assert_equal(fps_30, fps_10, "30 FPS pending fingerprint matches 10 FPS")
	assert_equal(fps_60, fps_10, "60 FPS pending fingerprint matches 10 FPS")
	assert_equal(replay, fps_30, "same-seed pending replay is identical")
	assert_equal(fps_10["session_rng_calls"], 2, "one seed per started encounter; breakthrough adds none")
	assert_equal(fps_10["battle_serial"], 2, "FPS fixture starts exactly two encounters")
	assert_equal(fps_10["global_layer"], 2, "FPS fixture commits one breakthrough")
	var controller_source := FileAccess.get_file_as_string(
		"res://scripts/session/battle_session_controller.gd"
	)
	assert_false(controller_source.contains("LootGenerator"), "Session breakthrough integration remains Loot-isolated")


func _run_pending_fingerprint(step_seconds: float) -> Dictionary:
	var character = _new_character()
	_make_minor_eligible(character, 1)
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(character)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "FPS fixture starts")
	var rng_calls_after_start := int(fixture["session_rng"].call_count)
	var combat_before: Dictionary = controller.get_current_combat_state()
	assert_true(controller.request_breakthrough()["pending"], "FPS fixture records pending")
	assert_equal(fixture["session_rng"].call_count, rng_calls_after_start, "request adds no Session RNG call")
	assert_equal(controller.get_current_combat_state(), combat_before, "request leaves FPS CombatState unchanged")
	controller.advance(0.0)
	while int(controller.get_state()["battle_serial"]) < 2:
		var remaining := float(controller.get_state()["phase_time_remaining"])
		controller.advance(minf(step_seconds, remaining))
	var state: Dictionary = controller.get_state()
	var relevant_events: Array[Dictionary] = []
	for event in controller.get_session_events():
		if String(event["type"]) in [
			"breakthrough_requested",
			"reward_settled",
			"stage_cleared",
			"breakthrough_succeeded",
			"stage_changed",
			"encounter_started",
		]:
			var event_copy: Dictionary = event.duplicate(true)
			event_copy.erase("session_time")
			relevant_events.append(event_copy)
	return {
		"phase": state["phase"],
		"current_stage_number": state["current_stage_number"],
		"highest_cleared_stage": state["highest_cleared_stage"],
		"battle_serial": state["battle_serial"],
		"last_battle_seed": state["last_battle_seed"],
		"pending_breakthrough": state["pending_breakthrough"],
		"last_breakthrough_result": state["last_breakthrough_result"],
		"global_layer": character.global_layer,
		"level": character.level,
		"cultivation": character.cultivation,
		"wallet": fixture["wallet"].to_dictionary(),
		"session_rng_calls": fixture["session_rng"].call_count,
		"events": relevant_events,
	}


func _new_fixture(
	character,
	breakthrough_service_override = null,
	wallet_override = null
) -> Dictionary:
	var wallet = (
		wallet_override
		if wallet_override != null
		else ResourceWalletScript.new(_configs["resources"])
	)
	var reward_runtime := RewardRuntimeFactoryScript.create(_configs, wallet)
	var breakthrough_service = (
		breakthrough_service_override
		if breakthrough_service_override != null
		else reward_runtime["breakthrough_service"]
	)
	var session_rng = CountingSeedRNGScript.new(1357911)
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
		"combat_rng_factory": Callable(self, "_create_scripted_combat_rng"),
		"reward_settlement_service": reward_runtime["settlement_service"],
		"breakthrough_service": breakthrough_service,
		"resource_wallet": wallet,
	}
	return {
		"controller": BattleSessionControllerScript.new(dependencies),
		"wallet": wallet,
		"session_rng": session_rng,
		"reward_runtime": reward_runtime,
		"breakthrough_service": breakthrough_service,
	}


func _create_scripted_combat_rng(seed_value: int):
	var rng = ScriptedRNGScript.new([], seed_value)
	_created_combat_rngs.append(rng)
	return rng


func _new_character():
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)


func _make_minor_eligible(character, source_global_layer: int) -> void:
	var mapping: Dictionary = _resolver.resolve(source_global_layer)
	character.global_layer = source_global_layer
	character.major_realm = String(mapping["major_realm_id"])
	character.minor_layer = int(mapping["minor_layer"])
	character.level = 100
	character.current_exp = 0
	var minor_layer := int(mapping["minor_layer"])
	var minor_rules: Dictionary = (
		(_configs["progression"] as Dictionary)["cultivation"]["minor_breakthrough"]
	)
	character.cultivation = roundi(
		float(minor_rules["base_required"])
		* pow(
			float(minor_rules["growth"]),
			float(minor_layer - int(minor_rules["minimum_source_layer"])),
		)
	)


func _set_major_state(
	character,
	global_layer: int,
	level: int,
	cultivation: int
) -> void:
	var mapping: Dictionary = _resolver.resolve(global_layer)
	character.global_layer = global_layer
	character.major_realm = String(mapping["major_realm_id"])
	character.minor_layer = int(mapping["minor_layer"])
	character.level = level
	character.current_exp = 0
	character.cultivation = cultivation


func _set_instant_victory_profile(character) -> void:
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 1000000000.0
	character.foundation_def = 1000000000.0


func _set_fragile_profile(character) -> void:
	character.foundation_hp = 1.0
	character.foundation_atk = 0.0
	character.foundation_def = 0.0


func _character_snapshot(character) -> Dictionary:
	return {
		"level": character.level,
		"current_exp": character.current_exp,
		"global_layer": character.global_layer,
		"major_realm": character.major_realm,
		"minor_layer": character.minor_layer,
		"cultivation": character.cultivation,
		"foundation_hp": character.foundation_hp,
		"foundation_atk": character.foundation_atk,
		"foundation_def": character.foundation_def,
		"profession_id": character.profession_id,
		"profession_level": character.profession_level,
		"profession_exp": character.profession_exp,
		"profession_progress": character.profession_progress.duplicate(true),
		"equipped_items": character.equipped_items.duplicate(true),
		"slot_enhancement_levels": character.slot_enhancement_levels.duplicate(true),
	}


func _events_of_type(events: Array, event_type: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		if (
			typeof(event_value) == TYPE_DICTIONARY
			and String((event_value as Dictionary).get("type", "")) == event_type
		):
			matches.append((event_value as Dictionary).duplicate(true))
	return matches


func _event_sequence(
	events: Array,
	event_type: String,
	occurrence: int = 1,
	sequence_exclusive: int = 0
) -> int:
	var matched := 0
	for event_value in events:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		if (
			int(event.get("sequence", 0)) <= sequence_exclusive
			or String(event.get("type", "")) != event_type
		):
			continue
		matched += 1
		if matched == occurrence:
			return int(event["sequence"])
	return 0
