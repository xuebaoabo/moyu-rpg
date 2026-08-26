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
const FailingBreakthroughFinalValidationServiceScript = preload(
	"res://tests/support/failing_breakthrough_final_validation_service.gd"
)
const MainControllerScript = preload("res://scripts/main/main_controller.gd")
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const PHASE_BATTLE := "battle"
const PHASE_INTERMISSION := "intermission"
const PHASE_REVIVE := "revive"
const PHASE_TECHNICAL_STOP := "technical_stop"

var _configs: Dictionary = {}
var _realm_resolver
var _boundary_engine_create_count: int = 0


class BoundaryCombatResult:
	extends RefCounted

	func to_dictionary() -> Dictionary:
		return {
			"outcome": "victory",
			"winner": "player",
			"termination_reason": "unit_died",
			"duration_seconds": 0.0,
			"average_dps": 0.0,
			"final_player_hp": 1.0,
			"final_enemy_hp": 0.0,
			"metrics": {},
		}


class BoundaryCombatEngine:
	extends RefCounted

	var finish_on_advance: bool = false
	var finished: bool = false
	var simulation_time: float = 0.0

	func _init(should_finish: bool) -> void:
		finish_on_advance = should_finish

	func start_battle(
		_player_stats: Dictionary,
		_profession_id: String,
		_profession_level: int,
		_enemy,
		_skill: Variant,
		_active_legendary_rule_ids: Variant = [],
		_active_legendary_rules: Variant = []
	) -> bool:
		return true

	func advance(delta_seconds: float) -> void:
		if finish_on_advance:
			finished = true
			return
		simulation_time += maxf(0.0, delta_seconds)

	func is_finished() -> bool:
		return finished

	func get_result():
		return BoundaryCombatResult.new()

	func get_state() -> Dictionary:
		return {"simulation_time": simulation_time}

	func get_events_since(_sequence_exclusive: int) -> Array[Dictionary]:
		return []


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
	_realm_resolver = RealmLayerResolverScript.new(_configs["progression"])
	_test_idle_and_active_explicit_farming_routes()
	_test_explicit_route_precedence()
	_test_progression_challenge_defeat_returns_for_all_stage_types()
	_test_progression_challenge_victory_and_replacement_cleanup()
	_test_natural_boss_fallback_resolver_and_dirty_event()
	_test_runtime_context_save_and_rollback_contract()
	_test_breakthrough_ordering_and_technical_failure()
	_test_large_delta_determinism_rng_and_preflight()
	_test_final_stage_stale_progression_route()
	_test_legacy_continue_challenge_bridge()


func _test_idle_and_active_explicit_farming_routes() -> void:
	var idle := _new_fixture(_progression(10, 8, false, 1, "progression"))
	var idle_controller = idle["controller"]
	assert_true(idle_controller.request_go_farming()["accepted"], "idle farming route is accepted")
	assert_equal(idle_controller.get_state()["current_stage_number"], 11, "idle request does not apply before start boundary")
	assert_true(idle_controller.start_auto_battle(), "idle explicit route starts")
	_assert_active_stage(idle_controller, 1, "idle explicit farming")
	assert_equal(idle_controller.get_state()["pending_route"], {}, "idle explicit route is consumed")
	assert_equal(idle["session_rng"].call_count, 1, "idle routing allocates only the final encounter seed")

	for case_value in [
		[10, 8, 11, "normal"],
		[8, 8, 9, "elite"],
		[9, 8, 10, "boss"],
	]:
		var highest_cleared := int(case_value[0])
		var highest_stable := int(case_value[1])
		var current_stage := int(case_value[2])
		var enemy_type := String(case_value[3])
		var character = _new_character()
		_set_instant_victory_profile(character)
		var fixture := _new_fixture(
			_progression(highest_cleared, highest_stable, false, 1, "progression"),
			character,
		)
		var controller = fixture["controller"]
		assert_true(controller.start_auto_battle(), "%s active fixture starts" % enemy_type)
		assert_equal(controller.get_active_encounter_metadata()["enemy_type_id"], enemy_type, "%s fixture uses expected encounter type" % enemy_type)
		assert_true(controller.request_go_farming()["accepted"], "%s accepts active farming route" % enemy_type)
		assert_equal(controller.get_state()["current_stage_number"], current_stage, "%s request preserves current encounter" % enemy_type)
		controller.advance(0.0)
		assert_equal(controller.get_state()["phase"], PHASE_INTERMISSION, "%s current encounter finishes normally" % enemy_type)
		assert_equal(controller.get_state()["current_stage_number"], current_stage, "%s timer preserves finished encounter identity" % enemy_type)
		_set_persistent_battle_profile(character)
		controller.advance(0.5)
		_assert_active_stage(controller, 1, "%s explicit farming boundary" % enemy_type)
		assert_equal(controller.get_state()["pending_route"], {}, "%s route is consumed once" % enemy_type)
		assert_equal(fixture["session_rng"].call_count, 2, "%s starts exactly one routed encounter" % enemy_type)


func _test_explicit_route_precedence() -> void:
	for case_value in [
		[10, 8, 11, "normal"],
		[8, 8, 9, "elite"],
		[9, 8, 10, "boss"],
	]:
		var character = _new_character()
		_set_fragile_profile(character)
		var fixture := _new_fixture(
			_progression(int(case_value[0]), int(case_value[1]), false, 1, "progression"),
			character,
		)
		var controller = fixture["controller"]
		assert_true(controller.start_auto_battle(), "%s retry fixture starts" % case_value[3])
		assert_true(controller.request_go_farming()["accepted"], "%s retry accepts farming override" % case_value[3])
		controller.advance(1.0)
		assert_equal(controller.get_state()["phase"], PHASE_REVIVE, "%s defeat still enters revive" % case_value[3])
		assert_equal(controller.get_state()["current_stage_number"], int(case_value[2]), "%s defeat keeps current identity through timer" % case_value[3])
		controller.advance(5.0)
		_assert_active_stage(controller, 1, "%s retry overridden by explicit farming" % case_value[3])

	var threshold_character = _new_character()
	_set_fragile_profile(threshold_character)
	var threshold := _new_fixture(
		_progression(9, 8, false, 1, "progression"), threshold_character
	)
	var threshold_controller = threshold["controller"]
	assert_true(threshold_controller.start_auto_battle(), "Boss threshold fixture starts")
	for _failure_index in range(2):
		threshold_controller.advance(1.0)
		threshold_controller.advance(5.0)
	assert_true(threshold_controller.request_go_farming()["accepted"], "third Boss attempt accepts explicit farming")
	threshold_controller.advance(1.0)
	assert_equal(threshold_controller.get_state()["consecutive_boss_failures"], 3, "third Boss defeat still records the completed encounter fact")
	threshold_controller.advance(5.0)
	_assert_active_stage(threshold_controller, 1, "explicit farming overrides Boss threshold fallback")
	assert_equal(_events_of_type(threshold_controller.get_session_events(), "boss_fallback_applied").size(), 0, "overridden threshold fallback is never applied")

	var progression_character = _new_character()
	_set_instant_victory_profile(progression_character)
	var progression := _new_fixture(
		_progression(9, 8, false, 1, "farming"), progression_character
	)
	var progression_controller = progression["controller"]
	assert_true(progression_controller.start_auto_battle(), "scheduled farming fixture starts")
	assert_true(progression_controller.request_continue_progression()["accepted"], "explicit progression is accepted")
	var pending_before_rejection: Dictionary = progression_controller.get_state()["pending_route"]
	progression_controller.request_farming_selection(9)
	assert_equal(progression_controller.get_state()["pending_route"], pending_before_rejection, "rejected selection does not replace last valid progression route")
	progression_controller.advance(0.0)
	_set_persistent_battle_profile(progression_character)
	progression_controller.advance(0.5)
	_assert_active_stage(progression_controller, 10, "explicit progression overrides scheduled farming repeat")

	var stale_character = _new_character()
	_set_instant_victory_profile(stale_character)
	var stale := _new_fixture(
		_progression(10, 8, false, 1, "progression"), stale_character
	)
	var stale_controller = stale["controller"]
	assert_true(stale_controller.start_auto_battle(), "request-time target fixture starts")
	assert_true(stale_controller.request_go_farming()["accepted"], "request-time target fixture captures farming route")
	var continue_response: Dictionary = stale_controller.request_continue_progression()
	assert_true(continue_response["accepted"], "last valid progression route replaces farming route")
	assert_equal(continue_response["pending_route"]["target_stage_number"], 11, "request-time target records current next uncleared Stage")
	stale_controller.advance(0.0)
	assert_equal(stale_controller.get_state()["highest_cleared_stage"], 11, "current encounter advances progression before route boundary")
	_set_persistent_battle_profile(stale_character)
	stale_controller.advance(0.5)
	_assert_active_stage(stale_controller, 12, "boundary re-derives progression target instead of rejecting stale request target")
	assert_equal(stale_controller.get_state()["active_progression_challenge_return"], {"challenge_stage_number": 12, "return_farming_stage_number": 1}, "re-derived challenge owns the captured farming return")


func _test_progression_challenge_defeat_returns_for_all_stage_types() -> void:
	for case_value in [
		[10, 8, 11, "normal"],
		[8, 8, 9, "elite"],
		[9, 8, 10, "boss"],
	]:
		var character = _new_character()
		_set_instant_victory_profile(character)
		var fixture := _new_fixture(
			_progression(int(case_value[0]), int(case_value[1]), false, 1, "farming"),
			character,
		)
		var controller = fixture["controller"]
		assert_true(controller.start_auto_battle(), "%s challenge farming battle starts" % case_value[3])
		assert_true(controller.request_continue_progression()["accepted"], "%s challenge request is accepted" % case_value[3])
		controller.advance(0.0)
		_set_fragile_profile(character)
		controller.advance(0.5)
		_assert_active_stage(controller, int(case_value[2]), "%s progression challenge" % case_value[3])
		assert_equal(
			controller.get_state()["active_progression_challenge_return"],
			{
				"challenge_stage_number": int(case_value[2]),
				"return_farming_stage_number": 1,
			},
			"%s challenge owns precise runtime return context" % case_value[3],
		)
		controller.advance(1.0)
		assert_equal(controller.get_state()["phase"], PHASE_REVIVE, "%s defeat keeps full revive boundary" % case_value[3])
		assert_equal(controller.get_state()["current_stage_number"], int(case_value[2]), "%s defeat does not return before revive" % case_value[3])
		if String(case_value[3]) == "boss":
			assert_equal(controller.get_state()["consecutive_boss_failures"], 0, "farming-origin Boss challenge does not enter natural threshold counting")
		controller.advance(5.0)
		_assert_active_stage(controller, 1, "%s challenge defeat returns to captured farming" % case_value[3])
		assert_equal(controller.get_state()["online_activity_mode"], "farming", "%s challenge defeat restores farming mode" % case_value[3])
		assert_equal(controller.get_state()["active_progression_challenge_return"], {}, "%s return context clears after defeat return" % case_value[3])
		assert_equal(controller.get_state()["pending_route"], {}, "%s return leaves no pending explicit route" % case_value[3])
		assert_equal(fixture["session_rng"].call_count, 3, "%s flow starts farming, challenge, and one return encounter" % case_value[3])


func _test_progression_challenge_victory_and_replacement_cleanup() -> void:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(
		_progression(10, 8, false, 1, "farming"), character
	)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "victory challenge farming battle starts")
	assert_true(controller.request_continue_progression()["accepted"], "victory challenge request is accepted")
	controller.advance(0.0)
	controller.advance(0.5)
	assert_equal(controller.get_state()["phase"], PHASE_INTERMISSION, "challenge victory uses normal progression intermission")
	assert_equal(controller.get_state()["current_stage_number"], 11, "challenge victory resolves the boundary-derived target")
	assert_equal(controller.get_state()["highest_cleared_stage"], 11, "challenge victory commits first clear")
	assert_equal(controller.get_state()["active_progression_challenge_return"], {}, "challenge victory clears return context")
	_set_persistent_battle_profile(character)
	controller.advance(0.5)
	_assert_active_stage(controller, 12, "challenge victory continues progression")
	assert_equal(controller.get_state()["online_activity_mode"], "progression", "challenge victory does not return to farming")

	var replacement_character = _new_character()
	_set_instant_victory_profile(replacement_character)
	var replacement := _new_fixture(
		_progression(9, 8, false, 1, "farming"), replacement_character
	)
	var replacement_controller = replacement["controller"]
	assert_true(replacement_controller.start_auto_battle(), "replacement farming battle starts")
	replacement_controller.request_continue_progression()
	replacement_controller.advance(0.0)
	_set_fragile_profile(replacement_character)
	replacement_controller.advance(0.5)
	assert_false(replacement_controller.get_state()["active_progression_challenge_return"].is_empty(), "replacement fixture starts with active context")
	assert_true(replacement_controller.request_go_farming()["accepted"], "new explicit farming route replaces challenge outcome route")
	replacement_controller.advance(1.0)
	replacement_controller.advance(5.0)
	_assert_active_stage(replacement_controller, 1, "new explicit farming wins after challenge defeat")
	assert_equal(replacement_controller.get_state()["active_progression_challenge_return"], {}, "explicit replacement cannot leak old challenge context")


func _test_natural_boss_fallback_resolver_and_dirty_event() -> void:
	for case_value in [
		[1, 1, "selected"],
		[0, 8, "highest_stable_normal"],
	]:
		var character = _new_character()
		_set_fragile_profile(character)
		var fixture := _new_fixture(
			_progression(9, 8, false, int(case_value[0]), "progression"),
			character,
		)
		var controller = fixture["controller"]
		assert_true(controller.start_auto_battle(), "%s Boss fallback fixture starts" % case_value[2])
		for _failure_index in range(3):
			controller.advance(1.0)
			if _failure_index < 2:
				controller.advance(5.0)
		var main = MainControllerScript.new()
		main.set("_session_controller", controller)
		main.set("_persistence_enabled", true)
		main.set("_save_flush_scheduled", true)
		main.set("_save_event_cursor", int(controller.get_state()["session_event_sequence"]))
		controller.advance(5.0)
		_assert_active_stage(controller, int(case_value[1]), "%s Boss fallback resolver" % case_value[2])
		assert_equal(controller.get_state()["online_activity_mode"], "farming", "%s Boss fallback enters farming mode" % case_value[2])
		assert_equal(controller.get_state()["highest_cleared_stage"], 9, "%s Boss fallback preserves highest clear" % case_value[2])
		assert_equal(controller.get_state()["selected_farming_stage_number"], int(case_value[0]), "%s Boss fallback preserves player selection" % case_value[2])
		var fallback_events := _events_of_type(controller.get_session_events(), "boss_fallback_applied")
		assert_equal(fallback_events.size(), 1, "%s Boss fallback applies once" % case_value[2])
		assert_equal(fallback_events[0]["payload"]["source"], case_value[2], "%s Boss fallback reports resolver source" % case_value[2])
		main.call("_observe_session_save_events")
		assert_true(main.is_save_dirty(), "%s Boss fallback mode-change event marks Main persistence dirty" % case_value[2])
		main.set("_persistence_enabled", false)
		main.free()


func _test_runtime_context_save_and_rollback_contract() -> void:
	var source: Dictionary = SaveRuntimeFactoryScript.new().create(false)
	assert_equal(source.get("error", "missing"), "", "runtime context Save fixture initializes")
	if not String(source.get("error", "")).is_empty():
		return
	source["runtime"]["session_state"].active_progression_challenge_return = {
		"challenge_stage_number": 10,
		"return_farming_stage_number": 8,
	}
	var build: Dictionary = source["service"].build_save_data(
		source["runtime"], 1700000200
	)
	assert_true(build.get("success", false), "Save v2 builds with runtime challenge context")
	assert_false(build["data"]["progression"].has("active_progression_challenge_return"), "Save v2 progression excludes challenge return context")

	var target: Dictionary = SaveRuntimeFactoryScript.new().create(false)
	assert_equal(target.get("error", "missing"), "", "runtime context restore fixture initializes")
	if not String(target.get("error", "")).is_empty():
		return
	target["runtime"]["session_state"].active_progression_challenge_return = {
		"challenge_stage_number": 1,
		"return_farming_stage_number": 1,
	}
	var restore: Dictionary = target["service"].restore_data(
		build["data"], target["runtime"]
	)
	assert_true(restore.get("success", false), "Save v2 restore succeeds with runtime context present before Load")
	assert_equal(target["runtime"]["session_state"].active_progression_challenge_return, {}, "Load clears runtime challenge context")

	var fixture := _new_fixture(_progression(9, 8, false, 1, "farming"))
	var controller = fixture["controller"]
	var state = controller.get("_state")
	state.active_progression_challenge_return = {
		"challenge_stage_number": 10,
		"return_farming_stage_number": 1,
	}
	var rollback_snapshot: Dictionary = controller.save_restore_snapshot()
	state.active_progression_challenge_return = {
		"challenge_stage_number": 9,
		"return_farming_stage_number": 8,
	}
	assert_true(controller.restore_save_rollback_snapshot(rollback_snapshot), "Save restore rollback accepts context snapshot")
	assert_equal(controller.get_state()["active_progression_challenge_return"], {"challenge_stage_number": 10, "return_farming_stage_number": 1}, "Save restore rollback restores exact runtime context")


func _test_breakthrough_ordering_and_technical_failure() -> void:
	var character = _new_character()
	_make_minor_eligible(character, 1)
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(
		_progression(10, 8, false, 1, "progression"), character
	)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "breakthrough routing fixture starts")
	assert_true(controller.request_breakthrough()["pending"], "eligible breakthrough is pending")
	assert_true(controller.request_go_farming()["accepted"], "explicit route coexists with pending breakthrough")
	controller.advance(0.0)
	_set_persistent_battle_profile(character)
	controller.advance(0.5)
	var state: Dictionary = controller.get_state()
	assert_equal(state["battle_serial"], 2, "large delta starts exactly one routed encounter")
	assert_equal(state["current_stage_number"], 1, "large delta applies explicit farming target")
	assert_equal(character.global_layer, 2, "pending breakthrough commits before routed encounter")
	var events: Array = controller.get_session_events()
	assert_true(_event_sequence(events, "breakthrough_succeeded") < _event_sequence(events, "route_applied"), "pending breakthrough precedes explicit route")
	assert_true(_event_sequence(events, "route_applied") < _event_sequence(events, "encounter_started", 2), "explicit route precedes routed encounter start")

	var failing_character = _new_character()
	_set_major_state(failing_character, 9, 100, 1250000)
	_set_instant_victory_profile(failing_character)
	var failing_wallet = ResourceWalletScript.new(_configs["resources"])
	failing_wallet.add_material("body_refinement_core", 1)
	var failing_service = FailingBreakthroughFinalValidationServiceScript.new(
		_configs["progression"]
	)
	var failing := _new_fixture(
		_progression(10, 8, false, 1, "progression"),
		failing_character,
		{
			"resource_wallet": failing_wallet,
			"breakthrough_service": failing_service,
		},
	)
	var failing_controller = failing["controller"]
	assert_true(failing_controller.start_auto_battle(), "failing breakthrough routing fixture starts")
	assert_true(failing_controller.request_breakthrough()["pending"], "failing breakthrough request is pending")
	failing_controller.request_go_farming()
	failing_controller.advance(0.0)
	var seed_calls_before := int(failing["session_rng"].call_count)
	failing_controller.advance(0.5)
	var stopped: Dictionary = failing_controller.get_state()
	assert_equal(stopped["phase"], PHASE_TECHNICAL_STOP, "breakthrough technical failure stops before routing")
	assert_false(stopped["pending_route"].is_empty(), "technical failure leaves explicit route unapplied")
	assert_equal(_events_of_type(failing_controller.get_session_events(), "route_applied").size(), 0, "technical failure emits no route application")
	assert_equal(failing["session_rng"].call_count, seed_calls_before, "breakthrough technical failure allocates no routed seed")


func _test_large_delta_determinism_rng_and_preflight() -> void:
	var large := _run_large_delta_route(true)
	var segmented := _run_large_delta_route(false)
	var replay := _run_large_delta_route(true)
	assert_equal(large, segmented, "single large delta matches segmented next-encounter routing")
	assert_equal(replay, large, "same routing actions and seed replay deterministically")
	assert_equal(large["session_rng_calls"], 2, "large delta consumes one seed per actually started encounter")
	assert_equal(large["route_applied_count"], 1, "large delta applies explicit route exactly once")
	assert_equal(large["routed_stage"], 1, "large delta never starts the stale scheduled target")

	var invalid_skills := SkillRepositoryScript.new({"skills": []})
	var preflight := _new_fixture(
		_progression(10, 8, false, 1, "progression"),
		null,
		{"skill_repository": invalid_skills},
	)
	var preflight_controller = preflight["controller"]
	preflight_controller.request_go_farming()
	assert_false(preflight_controller.start_auto_battle(), "final routed target preflight failure rejects start")
	assert_equal(preflight_controller.get_state()["current_stage_number"], 1, "route resolves before final target preflight")
	assert_equal(preflight["session_rng"].call_count, 0, "route resolve and failed preflight consume zero seed")
	assert_equal(preflight_controller.get_state()["start_attempt_serial"], 0, "failed routed preflight creates no start attempt")

	var inconsistent := _new_fixture(
		_progression(10, 8, false, 1, "progression")
	)
	var inconsistent_controller = inconsistent["controller"]
	inconsistent_controller.request_go_farming()
	inconsistent_controller.get("_state").selected_farming_stage_number = 9
	assert_false(inconsistent_controller.start_auto_battle(), "runtime farming inconsistency technical-stops at route resolve")
	assert_equal(inconsistent_controller.get_state()["technical_stop_reason"], BattleSessionControllerScript.REASON_INVALID_ROUTING_STATE, "runtime inconsistency uses stable routing technical reason")
	assert_equal(inconsistent["session_rng"].call_count, 0, "invalid route resolution consumes zero seed")


func _test_legacy_continue_challenge_bridge() -> void:
	var override_character = _new_character()
	_set_instant_victory_profile(override_character)
	var override := _new_fixture(
		_progression(9, 8, false, 1, "farming"), override_character
	)
	var override_controller = override["controller"]
	assert_true(override_controller.start_auto_battle(), "legacy override farming encounter starts")
	assert_true(override_controller.continue_challenge(), "legacy override first challenge is accepted")
	assert_true(override_controller.request_go_farming()["accepted"], "explicit farming replaces legacy progression route")
	assert_equal(override_controller.get_state()["pending_challenge_stage"], 0, "farming replacement clears legacy mirror immediately")
	override_controller.advance(0.0)
	_set_persistent_battle_profile(override_character)
	override_controller.advance(0.5)
	_assert_active_stage(override_controller, 1, "farming override after legacy challenge")
	assert_equal(override_controller.get_state()["pending_route"], {}, "farming override consumes the single route truth")
	assert_equal(_events_of_type(override_controller.get_session_events(), "challenge_applied").size(), 0, "farming override emits no false challenge_applied event")

	var final_intent_character = _new_character()
	_set_instant_victory_profile(final_intent_character)
	var final_intent := _new_fixture(
		_progression(9, 8, false, 1, "farming"), final_intent_character
	)
	var final_intent_controller = final_intent["controller"]
	assert_true(final_intent_controller.start_auto_battle(), "legacy last-intent farming encounter starts")
	assert_true(final_intent_controller.continue_challenge(), "legacy last-intent first challenge is accepted")
	assert_true(final_intent_controller.request_go_farming()["accepted"], "legacy last-intent farming override is accepted")
	assert_true(final_intent_controller.continue_challenge(), "legacy continue can replace the farming override again")
	assert_equal(final_intent_controller.get_state()["pending_challenge_stage"], 10, "last legacy progression intent owns a fresh mirror")
	assert_equal(final_intent_controller.get_state()["pending_route"]["kind"], "progression", "last legacy progression intent is the formal route truth")
	final_intent_controller.advance(0.0)
	_set_persistent_battle_profile(final_intent_character)
	final_intent_controller.advance(0.5)
	_assert_active_stage(final_intent_controller, 10, "last legacy progression intent")
	var final_intent_events := _events_of_type(
		final_intent_controller.get_session_events(), "challenge_applied"
	)
	assert_equal(final_intent_events.size(), 1, "last legacy progression intent emits one compatibility event")
	assert_equal(final_intent_events[0]["payload"]["stage_number"], 10, "last legacy compatibility event names the Boss target")
	assert_equal(final_intent_controller.get_state()["pending_challenge_stage"], 0, "last legacy mirror is consumed once")

	var character = _new_character()
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(
		_progression(9, 8, false, 1, "farming"), character
	)
	var controller = fixture["controller"]
	assert_true(controller.get_state()["progression_blocked_by_boss"], "restored farming at Boss target exposes legacy blocked state")
	assert_true(controller.start_auto_battle(), "legacy farming encounter starts")
	assert_true(controller.continue_challenge(), "legacy continue_challenge bridges to progression routing")
	assert_true(controller.continue_challenge(), "legacy duplicate remains idempotent")
	var requested: Dictionary = controller.get_state()
	assert_equal(requested["pending_challenge_stage"], 10, "legacy mirror retains expected Boss target")
	assert_equal(requested["pending_route"], {"kind": "progression", "target_stage_number": 10, "return_farming_stage_number": 1}, "legacy entry uses the single M8 progression route truth")
	assert_equal(requested["online_activity_mode"], "progression", "legacy bridge uses formal mode change")
	controller.advance(0.0)
	_set_persistent_battle_profile(character)
	controller.advance(0.5)
	_assert_active_stage(controller, 10, "legacy bridged challenge")
	assert_equal(controller.get_state()["pending_challenge_stage"], 0, "legacy mirror clears when route is consumed")
	assert_equal(controller.get_state()["active_progression_challenge_return"], {"challenge_stage_number": 10, "return_farming_stage_number": 1}, "legacy bridge activates formal challenge return context")
	var compatibility_events := _events_of_type(
		controller.get_session_events(), "challenge_applied"
	)
	assert_equal(compatibility_events.size(), 1, "normal legacy challenge emits one compatibility event")
	assert_equal(compatibility_events[0]["payload"]["stage_number"], 10, "normal legacy compatibility event names the true Boss target")


func _test_final_stage_stale_progression_route() -> void:
	var character = _new_character()
	_set_instant_victory_profile(character)
	var fixture := _new_fixture(
		_progression(49, 48, false, 0, "progression"), character
	)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "active final Stage fixture starts")
	var response: Dictionary = controller.request_continue_progression()
	assert_true(response["accepted"], "active final Stage accepts the still-valid progression request")
	assert_equal(response["pending_route"]["target_stage_number"], 50, "final Stage request captures Stage 50")
	assert_equal(fixture["session_rng"].call_count, 1, "final Stage request consumes zero RNG")
	controller.advance(0.0)
	var completed: Dictionary = controller.get_state()
	assert_true(completed["progression_complete"], "Stage 50 victory completes progression before route boundary")
	assert_equal(completed["highest_cleared_stage"], 50, "Stage 50 victory commits final clear")
	assert_false(completed["pending_route"].is_empty(), "stale final route remains pending through intermission")
	assert_equal(fixture["session_rng"].call_count, 1, "completed encounter and pending route apply no new seed before boundary")
	_set_persistent_battle_profile(character)
	controller.advance(0.5)
	_assert_active_stage(controller, 50, "stale final progression route terminal repeat")
	var repeated: Dictionary = controller.get_state()
	assert_equal(repeated["technical_stop_reason"], "", "legal final stale route does not technical-stop")
	assert_equal(repeated["battle_serial"], 2, "terminal repeat increments serial only after Engine accepts")
	assert_equal(repeated["start_attempt_serial"], 2, "terminal repeat creates one accepted start attempt")
	assert_equal(fixture["session_rng"].call_count, 2, "terminal repeat allocates exactly its final target seed")
	assert_equal(repeated["pending_route"], {}, "terminal repeat consumes pending route once")
	assert_equal(repeated["pending_challenge_stage"], 0, "terminal repeat leaves no legacy mirror")
	assert_equal(repeated["active_progression_challenge_return"], {}, "terminal repeat creates no challenge return context")
	var route_events := _events_of_type(controller.get_session_events(), "route_applied")
	assert_equal(route_events.size(), 1, "terminal stale route applies once")
	assert_equal(route_events[0]["payload"]["target_stage_number"], 50, "terminal stale route resolves to Stage 50")
	for event in _events_of_type(controller.get_session_events(), "stage_changed"):
		assert_true(int(event["payload"].get("to_stage_number", 0)) <= 50, "terminal stale route never creates Stage 51")

	var invalid := _new_fixture(
		_progression(50, 48, true, 0, "progression")
	)
	var invalid_controller = invalid["controller"]
	invalid_controller.get("_state").pending_route = {
		"kind": "progression",
		"target_stage_number": 50,
		"return_farming_stage_number": 0,
	}
	assert_false(invalid_controller.start_auto_battle(), "pre-existing complete progression route remains invalid")
	assert_equal(invalid_controller.get_state()["technical_stop_reason"], BattleSessionControllerScript.REASON_INVALID_ROUTING_STATE, "illegal complete route keeps strict technical failure")
	assert_equal(invalid["session_rng"].call_count, 0, "illegal complete route fails before seed allocation")
	assert_equal(invalid_controller.get_state()["battle_serial"], 0, "illegal complete route starts no Engine")


func _run_large_delta_route(single_advance: bool) -> Dictionary:
	_boundary_engine_create_count = 0
	var fixture := _new_fixture(
		_progression(10, 8, false, 1, "progression"),
		null,
		{"combat_engine_factory": Callable(self, "_create_boundary_engine")},
	)
	var controller = fixture["controller"]
	controller.start_auto_battle()
	controller.request_go_farming()
	if single_advance:
		controller.advance(1.0)
	else:
		controller.advance(0.0)
		controller.advance(0.5)
		controller.advance(0.5)
	var state: Dictionary = controller.get_state()
	return {
		"phase": state["phase"],
		"current_stage_number": state["current_stage_number"],
		"battle_serial": state["battle_serial"],
		"session_time": state["session_time"],
		"pending_route": state["pending_route"],
		"online_activity_mode": state["online_activity_mode"],
		"session_rng_calls": fixture["session_rng"].call_count,
		"route_applied_count": _events_of_type(controller.get_session_events(), "route_applied").size(),
		"routed_stage": controller.get_active_encounter_metadata().get("stage_number", 0),
	}


func _new_fixture(
	progression: Dictionary,
	character_override = null,
	overrides: Dictionary = {}
) -> Dictionary:
	var character = (
		character_override
		if character_override != null
		else _new_character()
	)
	var wallet = overrides.get(
		"resource_wallet", ResourceWalletScript.new(_configs["resources"])
	)
	var reward_runtime := RewardRuntimeFactoryScript.create(_configs, wallet)
	var session_rng = CountingSeedRNGScript.new(8802)
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var boss_mechanic_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	var dependencies := {
		"character_state": character,
		"core_stats": _configs["core_stats"],
		"professions": _configs["professions"],
		"combat_runtime": _configs["combat_runtime"],
		"session_runtime": _configs["session_runtime"],
		"stage_repository": stage_repository,
		"boss_mechanic_repository": boss_mechanic_repository,
		"enemy_factory": EnemyFactoryScript.new(
			_configs["combat_runtime"], boss_mechanic_repository
		),
		"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
		"session_rng": session_rng,
		"combat_rng_factory": Callable(self, "_create_scripted_combat_rng"),
		"reward_settlement_service": reward_runtime["settlement_service"],
		"breakthrough_service": reward_runtime["breakthrough_service"],
		"resource_wallet": wallet,
	}
	for dependency_id in overrides:
		dependencies[dependency_id] = overrides[dependency_id]
	var controller = BattleSessionControllerScript.new(dependencies)
	assert_true(controller.restore_progression_snapshot(progression), "M8-02B fixture restores legal progression")
	return {
		"controller": controller,
		"character": character,
		"wallet": wallet,
		"session_rng": session_rng,
		"stage_repository": stage_repository,
	}


func _create_scripted_combat_rng(seed_value: int):
	return ScriptedRNGScript.new([], seed_value)


func _create_boundary_engine(
	_core_stats: Dictionary,
	_combat_runtime: Dictionary,
	_combat_rng: RefCounted
):
	_boundary_engine_create_count += 1
	return BoundaryCombatEngine.new(_boundary_engine_create_count == 1)


func _new_character():
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)


func _make_minor_eligible(character, source_global_layer: int) -> void:
	var mapping: Dictionary = _realm_resolver.resolve(source_global_layer)
	character.global_layer = source_global_layer
	character.major_realm = String(mapping["major_realm_id"])
	character.minor_layer = int(mapping["minor_layer"])
	character.level = 100
	character.current_exp = 0
	var minor_rules: Dictionary = _configs["progression"]["cultivation"]["minor_breakthrough"]
	character.cultivation = roundi(
		float(minor_rules["base_required"])
		* pow(
			float(minor_rules["growth"]),
			float(int(mapping["minor_layer"]) - int(minor_rules["minimum_source_layer"])),
		)
	)


func _set_major_state(
	character,
	global_layer: int,
	level: int,
	cultivation: int
) -> void:
	var mapping: Dictionary = _realm_resolver.resolve(global_layer)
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


func _set_persistent_battle_profile(character) -> void:
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 0.0
	character.foundation_def = 1000000000.0


func _assert_active_stage(controller, expected_stage_number: int, label: String) -> void:
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], PHASE_BATTLE, "%s is an active battle" % label)
	assert_equal(state["current_stage_number"], expected_stage_number, "%s Session Stage" % label)
	var metadata: Dictionary = controller.get_active_encounter_metadata()
	assert_equal(metadata.get("stage_number", 0), expected_stage_number, "%s encounter metadata Stage" % label)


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
	occurrence: int = 1
) -> int:
	var seen := 0
	for event_value in events:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		if String(event.get("type", "")) != event_type:
			continue
		seen += 1
		if seen == occurrence:
			return int(event.get("sequence", 0))
	return 0


static func _progression(
	highest_cleared_stage: int,
	highest_stable_normal_stage: int,
	progression_complete: bool,
	selected_farming_stage_number: int,
	online_activity_mode: String
) -> Dictionary:
	return {
		"highest_cleared_stage": highest_cleared_stage,
		"highest_stable_normal_stage": highest_stable_normal_stage,
		"progression_complete": progression_complete,
		"selected_farming_stage_number": selected_farming_stage_number,
		"online_activity_mode": online_activity_mode,
	}
