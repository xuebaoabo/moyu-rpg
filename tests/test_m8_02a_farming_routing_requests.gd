extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const MainControllerScript = preload("res://scripts/main/main_controller.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

var _configs: Dictionary = {}
var _created_combat_rngs: Array = []
var _combat_engine_create_count: int = 0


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
	_test_farming_selection_contract()
	_test_farming_selection_updates_pending_route_only_in_farming_mode()
	_test_go_farming_and_last_valid_route_wins()
	_test_continue_progression_accepts_all_stage_types()
	_test_continue_progression_rejections()
	_test_active_battle_identity_and_rng_are_unchanged()
	_test_long_term_events_drive_save_dirty_only_on_change()
	_test_pending_route_is_runtime_only()


func _test_farming_selection_contract() -> void:
	var fixture := _new_fixture(_progression(10, 8, false, 1, "progression"))
	var controller = fixture["controller"]
	var session_rng = fixture["session_rng"]
	var current_stage_before := int(controller.get_state()["current_stage_number"])

	var automatic: Dictionary = controller.request_farming_selection(0)
	assert_true(automatic["accepted"], "automatic selection is accepted")
	assert_true(automatic["long_term_changed"], "automatic selection changes long-term preference")
	assert_equal(automatic["selected_farming_stage_number"], 0, "automatic selection stores zero")
	assert_equal(automatic["online_activity_mode"], "progression", "selection does not switch activity mode")
	assert_equal(automatic["pending_route"], {}, "progression-mode selection creates no route")
	assert_equal(controller.get_state()["current_stage_number"], current_stage_before, "selection does not change runtime Stage")

	var cleared_normal: Dictionary = controller.request_farming_selection(8)
	assert_true(cleared_normal["accepted"], "cleared Normal selection is accepted")
	assert_equal(cleared_normal["selected_farming_stage_number"], 8, "cleared Normal becomes the preference")
	assert_equal(cleared_normal["online_activity_mode"], "progression", "cleared Normal selection preserves progression mode")
	var events_before_no_op: Array = controller.get_session_events()
	var pending_before_no_op: Dictionary = controller.get_state()["pending_route"]
	var no_op: Dictionary = controller.request_farming_selection(8)
	assert_true(no_op["accepted"], "same selection is idempotent success")
	assert_true(no_op["idempotent"], "same selection reports no-op")
	assert_false(no_op["long_term_changed"], "same selection changes no long-term fact")
	assert_false(no_op["pending_route_changed"], "same selection changes no pending route")
	assert_equal(controller.get_session_events(), events_before_no_op, "same selection emits no event")
	assert_equal(controller.get_state()["pending_route"], pending_before_no_op, "same selection preserves pending state")

	for rejected_request in [
		[11, "uncleared Normal"],
		[9, "Elite"],
		[10, "Boss"],
		[51, "nonexistent Stage"],
		[-1, "negative Stage"],
	]:
		var state_before: Dictionary = controller.get_state()
		var event_count_before: int = controller.get_session_events().size()
		var rejected: Dictionary = controller.request_farming_selection(
			int(rejected_request[0])
		)
		assert_false(rejected["accepted"], "%s selection is rejected" % rejected_request[1])
		assert_true(rejected["gameplay_rejection"], "%s is gameplay rejection" % rejected_request[1])
		assert_equal(controller.get_state()["selected_farming_stage_number"], 8, "%s does not change preference" % rejected_request[1])
		assert_equal(controller.get_state()["pending_route"], state_before["pending_route"], "%s does not change pending route" % rejected_request[1])
		assert_equal(controller.get_session_events().size(), event_count_before, "%s emits no long-term event" % rejected_request[1])
	assert_equal(session_rng.call_count, 0, "selection acceptance, rejection and no-op consume zero Session RNG")
	assert_equal(_combat_engine_create_count, 0, "selection requests create no CombatEngine")
	assert_equal(controller.get_state()["battle_serial"], 0, "selection requests change no battle serial")
	assert_true(controller.get_active_encounter_metadata().is_empty(), "selection requests create no encounter metadata")


func _test_farming_selection_updates_pending_route_only_in_farming_mode() -> void:
	var fixture := _new_fixture(_progression(10, 8, false, 1, "farming"))
	var controller = fixture["controller"]
	var current_stage_before := int(controller.get_state()["current_stage_number"])
	var response: Dictionary = controller.request_farming_selection(8)
	assert_true(response["accepted"], "farming-mode selection change is accepted")
	assert_true(response["long_term_changed"], "farming-mode selection changes preference")
	assert_true(response["pending_route_changed"], "farming-mode selection records a route")
	assert_equal(
		response["pending_route"],
		{
			"kind": "farming",
			"target_stage_number": 8,
			"return_farming_stage_number": 0,
		},
		"new farming selection becomes the next encounter target",
	)
	assert_equal(controller.get_state()["current_stage_number"], current_stage_before, "farming selection leaves current runtime Stage unchanged")
	assert_equal(fixture["session_rng"].call_count, 0, "farming-mode selection consumes zero RNG")


func _test_go_farming_and_last_valid_route_wins() -> void:
	var fixture := _new_fixture(_progression(10, 8, false, 0, "progression"))
	var controller = fixture["controller"]
	var current_stage_before := int(controller.get_state()["current_stage_number"])
	var go_farming: Dictionary = controller.request_go_farming()
	assert_true(go_farming["accepted"], "go farming is accepted with a resolved Normal")
	assert_true(go_farming["long_term_changed"], "go farming changes activity mode")
	assert_true(go_farming["pending_route_changed"], "go farming records a pending route")
	assert_equal(go_farming["online_activity_mode"], "farming", "go farming stores farming mode")
	assert_equal(go_farming["pending_route"], {"kind": "farming", "target_stage_number": 8, "return_farming_stage_number": 0}, "automatic stable Normal is the farming target")
	assert_equal(controller.get_state()["current_stage_number"], current_stage_before, "go farming does not apply the route immediately")

	var events_before_no_op: Array = controller.get_session_events()
	var duplicate: Dictionary = controller.request_go_farming()
	assert_true(duplicate["idempotent"], "duplicate go farming is idempotent")
	assert_equal(controller.get_session_events(), events_before_no_op, "duplicate go farming emits no event")

	var continue_progression: Dictionary = controller.request_continue_progression()
	assert_true(continue_progression["accepted"], "continue progression replaces farming route")
	assert_equal(continue_progression["online_activity_mode"], "progression", "continue progression stores progression mode")
	assert_equal(continue_progression["pending_route"], {"kind": "progression", "target_stage_number": 11, "return_farming_stage_number": 8}, "later progression request captures and replaces farming route")
	var duplicate_continue: Dictionary = controller.request_continue_progression()
	assert_true(duplicate_continue["idempotent"], "duplicate continue progression is idempotent")
	assert_equal(duplicate_continue["pending_route"], continue_progression["pending_route"], "duplicate continue preserves captured farming return context")
	var final_go_farming: Dictionary = controller.request_go_farming()
	assert_equal(final_go_farming["pending_route"], {"kind": "farming", "target_stage_number": 8, "return_farming_stage_number": 0}, "last legal farming request wins")
	var pending_before_rejection: Dictionary = controller.get_state()["pending_route"]
	controller.request_farming_selection(9)
	assert_equal(controller.get_state()["pending_route"], pending_before_rejection, "later rejected selection cannot replace a legal route")
	assert_equal(fixture["session_rng"].call_count, 0, "all idle route requests consume zero Session RNG")
	assert_equal(_combat_engine_create_count, 0, "idle route requests create no CombatEngine")
	assert_equal(controller.get_state()["start_attempt_serial"], 0, "idle route requests do not run pre-flight/start attempt")


func _test_continue_progression_accepts_all_stage_types() -> void:
	for case_value in [
		[0, 0, 0, 1, "normal"],
		[8, 8, 1, 9, "elite"],
		[9, 8, 1, 10, "boss"],
	]:
		var highest_cleared := int(case_value[0])
		var highest_stable := int(case_value[1])
		var selected := int(case_value[2])
		var expected_target := int(case_value[3])
		var expected_type := String(case_value[4])
		var mode := "progression" if highest_cleared == 0 else "farming"
		var fixture := _new_fixture(
			_progression(highest_cleared, highest_stable, false, selected, mode)
		)
		var controller = fixture["controller"]
		var response: Dictionary = controller.request_continue_progression()
		assert_true(response["accepted"], "%s progression target is accepted" % expected_type)
		var expected_return_stage := 0 if highest_cleared == 0 else 1
		assert_equal(response["pending_route"], {"kind": "progression", "target_stage_number": expected_target, "return_farming_stage_number": expected_return_stage}, "%s progression target and return context are derived" % expected_type)
		assert_equal(controller.get_state()["online_activity_mode"], "progression", "%s request stores progression mode" % expected_type)
		var stage: Dictionary = fixture["stage_repository"].get_stage(expected_target)
		assert_equal(stage.get("enemy_type_id"), expected_type, "%s fixture verifies target type" % expected_type)
		assert_equal(fixture["session_rng"].call_count, 0, "%s request allocates no seed" % expected_type)


func _test_continue_progression_rejections() -> void:
	var complete_fixture := _new_fixture(
		_progression(50, 48, true, 0, "progression")
	)
	var complete_controller = complete_fixture["controller"]
	var complete_before: Dictionary = complete_controller.get_state()
	var complete_response: Dictionary = complete_controller.request_continue_progression()
	assert_false(complete_response["accepted"], "completed progression rejects continue")
	assert_true(complete_response["gameplay_rejection"], "completed continue is gameplay rejection")
	assert_equal(complete_response["error"], "progression_complete", "completed continue reports stable error")
	assert_equal(complete_controller.get_state()["pending_route"], complete_before["pending_route"], "completed continue records no route")
	assert_equal(complete_fixture["session_rng"].call_count, 0, "completed continue consumes zero RNG")

	var new_game_fixture := _new_fixture(
		_progression(0, 0, false, 0, "progression")
	)
	var new_game_controller = new_game_fixture["controller"]
	var go_farming: Dictionary = new_game_controller.request_go_farming()
	assert_false(go_farming["accepted"], "new game without stable Normal rejects go farming")
	assert_true(go_farming["gameplay_rejection"], "no farming Stage is gameplay rejection")
	assert_equal(new_game_controller.get_state()["online_activity_mode"], "progression", "rejected go farming preserves mode")
	assert_equal(new_game_controller.get_state()["pending_route"], {}, "rejected go farming records no route")
	assert_equal(new_game_fixture["session_rng"].call_count, 0, "rejected go farming consumes zero RNG")


func _test_active_battle_identity_and_rng_are_unchanged() -> void:
	var fixture := _new_fixture(_progression(10, 8, false, 0, "progression"))
	var controller = fixture["controller"]
	var session_rng = fixture["session_rng"]
	assert_true(controller.start_auto_battle(), "active-battle fixture starts")
	assert_equal(session_rng.call_count, 1, "initial encounter consumes exactly one seed")
	assert_equal(_combat_engine_create_count, 1, "initial encounter creates one CombatEngine")
	var combat_before: Dictionary = controller.get_current_combat_state()
	var metadata_before: Dictionary = controller.get_active_encounter_metadata()
	var state_before: Dictionary = controller.get_state()
	var combat_rng = _created_combat_rngs[0]
	var combat_rng_calls_before := int(combat_rng.call_count)

	assert_true(controller.request_farming_selection(8)["accepted"], "active battle accepts a cleared Normal selection")
	assert_true(controller.request_go_farming()["accepted"], "active battle accepts go farming")
	assert_true(controller.request_continue_progression()["accepted"], "active battle accepts continue progression")
	assert_equal(controller.get_state()["pending_route"], {"kind": "progression", "target_stage_number": 11, "return_farming_stage_number": 8}, "last active-battle request is pending only")
	assert_equal(controller.get_current_combat_state(), combat_before, "active-battle requests do not change CombatState")
	assert_equal(controller.get_active_encounter_metadata(), metadata_before, "active-battle requests do not change encounter metadata")
	assert_equal(controller.get_state()["current_stage_number"], state_before["current_stage_number"], "active-battle requests do not change current Stage")
	assert_equal(controller.get_state()["battle_serial"], state_before["battle_serial"], "active-battle requests do not change battle serial")
	assert_equal(controller.get_state()["last_battle_seed"], state_before["last_battle_seed"], "active-battle requests do not change active seed")
	assert_equal(controller.get_state()["start_attempt_serial"], state_before["start_attempt_serial"], "active-battle requests do not run another pre-flight/start attempt")
	assert_equal(session_rng.call_count, 1, "valid active-battle requests allocate no premature seed")
	assert_equal(combat_rng.call_count, combat_rng_calls_before, "requests consume no current Combat RNG")
	assert_equal(_combat_engine_create_count, 1, "requests create no additional CombatEngine")


func _test_long_term_events_drive_save_dirty_only_on_change() -> void:
	var fixture := _new_fixture(_progression(10, 8, false, 0, "progression"))
	var controller = fixture["controller"]
	var main = MainControllerScript.new()
	main.set("_session_controller", controller)
	main.set("_persistence_enabled", true)
	main.set("_save_flush_scheduled", true)
	main.set("_save_event_cursor", 0)

	assert_true(controller.request_farming_selection(1)["long_term_changed"], "selection fixture changes long-term state")
	main.call("_observe_session_save_events")
	assert_true(main.is_save_dirty(), "selection change event marks persistence dirty")
	main.set("_save_dirty", false)
	main.set("_save_event_cursor", int(controller.get_state()["session_event_sequence"]))
	controller.request_farming_selection(1)
	controller.request_farming_selection(9)
	main.call("_observe_session_save_events")
	assert_false(main.is_save_dirty(), "selection no-op and rejection do not mark persistence dirty")

	assert_true(controller.request_go_farming()["long_term_changed"], "go farming changes activity mode")
	main.call("_observe_session_save_events")
	assert_true(main.is_save_dirty(), "activity mode event marks persistence dirty")
	main.set("_persistence_enabled", false)
	main.free()

	var route_only_fixture := _new_fixture(
		_progression(10, 8, false, 1, "farming")
	)
	var route_only_controller = route_only_fixture["controller"]
	var route_only_main = MainControllerScript.new()
	route_only_main.set("_session_controller", route_only_controller)
	route_only_main.set("_persistence_enabled", true)
	route_only_main.set("_save_flush_scheduled", true)
	assert_false(route_only_controller.request_go_farming()["long_term_changed"], "same mode can record a runtime-only route")
	route_only_main.call("_observe_session_save_events")
	assert_false(route_only_main.is_save_dirty(), "runtime-only route event does not mark Save dirty")
	route_only_main.set("_persistence_enabled", false)
	route_only_main.free()


func _test_pending_route_is_runtime_only() -> void:
	var fixture := _new_fixture(_progression(10, 8, false, 0, "progression"))
	var controller = fixture["controller"]
	controller.request_go_farming()
	assert_false(controller.progression_snapshot().has("pending_route"), "progression snapshot excludes pending route")
	assert_true(controller.get_state().has("pending_route"), "runtime state exposes pending route")

	var source: Dictionary = SaveRuntimeFactoryScript.new().create(false)
	assert_equal(source.get("error", "missing"), "", "Save v2 runtime-only fixture initializes")
	if not String(source.get("error", "")).is_empty():
		return
	source["runtime"]["session_state"].pending_route = {
		"kind": "farming",
		"target_stage_number": 8,
	}
	var build: Dictionary = source["service"].build_save_data(
		source["runtime"], 1700000000
	)
	assert_true(build.get("success", false), "Save v2 builds with runtime pending route")
	assert_false((build["data"]["progression"] as Dictionary).has("pending_route"), "Save v2 progression excludes pending route")

	var target: Dictionary = SaveRuntimeFactoryScript.new().create(false)
	assert_equal(target.get("error", "missing"), "", "Save v2 restore target initializes")
	if not String(target.get("error", "")).is_empty():
		return
	target["runtime"]["session_state"].pending_route = {
		"kind": "progression",
		"target_stage_number": 1,
	}
	var restore: Dictionary = target["service"].restore_data(
		build["data"], target["runtime"]
	)
	assert_true(restore.get("success", false), "Save v2 restore succeeds")
	assert_equal(target["runtime"]["session_state"].pending_route, {}, "Load starts with no pending route")


func _new_fixture(progression: Dictionary) -> Dictionary:
	_created_combat_rngs.clear()
	_combat_engine_create_count = 0
	var session_rng = CountingSeedRNGScript.new(8802)
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var boss_mechanic_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	var dependencies := {
		"character_state": CharacterStateScript.create_default(
			_configs["core_stats"],
			_configs["progression"],
			_configs["equipment_slots"],
			"warrior",
		),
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
		"combat_rng_factory": Callable(self, "_create_counting_combat_rng"),
		"combat_engine_factory": Callable(self, "_create_counting_combat_engine"),
		"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(
			_configs
		),
	}
	var controller = BattleSessionControllerScript.new(dependencies)
	assert_true(
		controller.restore_progression_snapshot(progression),
		"routing fixture restores legal progression",
	)
	return {
		"controller": controller,
		"session_rng": session_rng,
		"stage_repository": stage_repository,
	}


func _create_counting_combat_rng(seed_value: int):
	var rng = ScriptedRNGScript.new([], seed_value)
	_created_combat_rngs.append(rng)
	return rng


func _create_counting_combat_engine(
	core_stats: Dictionary,
	combat_runtime: Dictionary,
	combat_rng: RefCounted
):
	_combat_engine_create_count += 1
	return CombatEngineScript.new(core_stats, combat_runtime, combat_rng)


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
