extends "res://tests/support/test_suite.gd"

const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveServiceScript = preload("res://scripts/save/save_service.gd")

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const SAVED_AT := 1800000000

var _main_scene: PackedScene
var _clock_unix: int = 0
var _path_serial: int = 0


class CountingOfflineService:
	extends RefCounted

	var call_count: int = 0

	func settle(_saved_at_unix: int, _now_unix: int) -> Dictionary:
		call_count += 1
		return {
			"success": false,
			"error": "unexpected_offline_call",
			"message": "new game must not execute Offline",
		}


class CountingSuccessfulOfflineService:
	extends RefCounted

	var call_count: int = 0

	func settle(saved_at_unix: int, now_unix: int) -> Dictionary:
		call_count += 1
		return {
			"success": true,
			"error": "",
			"message": "",
			"raw_offline_seconds": maxi(0, now_unix - saved_at_unix),
			"settled_offline_seconds": maxi(0, now_unix - saved_at_unix),
			"capped_to_7_days": false,
			"clock_rollback": false,
			"farming_stage": 8,
			"chunks_processed": 0,
			"estimated_victories": 0,
			"character_exp_gained": 0,
			"cultivation_gained": 0,
			"gold_gained": 0,
			"profession_exp_gained": 0,
			"loot_opportunities": 0,
			"equipment_generated": 0,
			"equipment_retained": 0,
			"equipment_auto_salvaged": 0,
			"equipment_essence_gained": 0,
		}


class FailingOfflineService:
	extends RefCounted

	var main

	func bind_main(p_main) -> void:
		main = p_main

	func settle(saved_at_unix: int, now_unix: int) -> Dictionary:
		main.get("_character_state").current_exp += 123
		main.get("_resource_wallet").add_gold(456)
		main.get("_equipment_instance_serial").next_id()
		return {
			"raw_offline_seconds": maxi(0, now_unix - saved_at_unix),
			"settled_offline_seconds": maxi(0, now_unix - saved_at_unix),
			"success": false,
			"error": "injected_offline_failure",
			"message": "injected aggregate failure",
		}


class FailingPostOfflineSaveService:
	extends RefCounted

	var delegate

	func _init(p_delegate) -> void:
		delegate = p_delegate

	func load_data() -> Dictionary:
		return delegate.load_data()

	func build_save_data(runtime: Dictionary, saved_at_unix: int) -> Dictionary:
		return delegate.build_save_data(runtime, saved_at_unix)

	func restore_data(document: Variant, runtime: Dictionary) -> Dictionary:
		return delegate.restore_data(document, runtime)

	func save_runtime(_runtime: Dictionary, _saved_at_unix: int = -1) -> Dictionary:
		return {
			"success": false,
			"status": SaveServiceScript.STATUS_FAILED,
			"error": SaveServiceScript.ERROR_FILE_WRITE_FAILED,
			"message": "injected post-Offline Save failure",
		}


class MutatingSuccessfulOfflineService:
	extends CountingSuccessfulOfflineService

	var main

	func bind_main(p_main) -> void:
		main = p_main

	func settle(saved_at_unix: int, now_unix: int) -> Dictionary:
		main.get("_character_state").current_exp += 17
		main.get("_resource_wallet").add_gold(23)
		return super.settle(saved_at_unix, now_unix)


class FailingCultivationSettlementService:
	extends RefCounted

	var main

	func bind_main(p_main) -> void:
		main = p_main

	func is_valid() -> bool:
		return true

	func runtime_remainder_snapshot() -> Dictionary:
		return {"cultivation": 0.0, "insight_by_technique": {}}

	func restore_runtime_remainders(_snapshot: Dictionary) -> bool:
		return true

	func settle_elapsed(_elapsed_seconds: float) -> Dictionary:
		main.get("_character_state").cultivation += 99
		main.get("_resource_wallet").add_material("spirit_gathering_herb", 1)
		var state = main.get("_cultivation_state")
		var snapshot: Dictionary = state.to_dictionary()
		snapshot["garden_plots"][0]["progress_seconds"] = 100.0
		state.restore_snapshot(snapshot)
		return {"success": false, "changed": true, "error": "injected_cave_failure"}


func run() -> void:
	_main_scene = load(MAIN_SCENE_PATH)
	assert_true(_main_scene != null, "formal Main Scene loads for M7-03 integration")
	if _main_scene == null:
		return
	_test_new_game_never_executes_offline()
	_test_no_clear_exit_save_consumes_offline_without_rewards()
	_test_zero_elapsed_and_successful_interval_are_consumed_once()
	_test_summary_display_is_read_only_and_does_not_resettle()
	_test_backup_recovery_runs_offline_before_runtime()
	_test_clock_rollback_anchor_never_moves_backward()
	_test_offline_failure_and_immediate_save_failure_are_safe()
	_test_cave_failure_rolls_back_prior_offline_rewards()


func _test_new_game_never_executes_offline() -> void:
	var paths := _new_paths("new_game")
	var counting := CountingOfflineService.new()
	_clock_unix = SAVED_AT
	var main = _new_main(paths, {"offline_service": counting})
	assert_true(main.is_runtime_ready(), "no-save Main starts a new game")
	assert_equal(main.get_startup_save_status(), SaveServiceScript.STATUS_NEW_GAME, "new game keeps explicit startup status")
	assert_equal(counting.call_count, 0, "new game does not invoke OfflineService")
	assert_equal(main.get_startup_offline_result()["settled_offline_seconds"], 0, "new game exposes a zero startup summary")
	assert_equal(main.get_startup_persistence_feedback(), "新游戏", "new game has explicit player feedback")
	assert_true(_offline_dialog(main) == null, "new game does not create Offline Summary")
	assert_false(FileAccess.file_exists(paths["save_path"]), "new game startup does not force a Save")
	_free_main(main)
	_cleanup(paths)


func _test_no_clear_exit_save_consumes_offline_without_rewards() -> void:
	var paths := _new_paths("no_clear_exit_restart")
	_clock_unix = SAVED_AT
	var new_game = _new_main(paths)
	assert_true(new_game.is_runtime_ready(), "no-clear player starts as a valid new game")
	var initial_progression: Dictionary = new_game.get(
		"_session_controller"
	).progression_snapshot()
	assert_false(initial_progression.has("current_stage_number"), "Save v2 progression excludes runtime Stage")
	assert_equal(
		new_game.get("_session_controller").get_state()["current_stage_number"],
		1,
		"new game starts at Stage 1",
	)
	assert_equal(initial_progression["highest_cleared_stage"], 0, "new game has no cleared Stage")
	assert_equal(initial_progression["highest_stable_normal_stage"], 0, "new game has no stable farming Stage")
	_free_main(new_game, true)
	assert_true(FileAccess.file_exists(paths["save_path"]), "normal exit writes the first no-clear Save")
	var original_document: Dictionary = _load_paths(paths)["data"]
	assert_equal(original_document["saved_at_unix"], SAVED_AT, "first no-clear Save uses the exit anchor")

	_clock_unix = SAVED_AT + 3600
	var resumed = _new_main(paths)
	assert_true(resumed.is_runtime_ready(), "positive Offline with no cleared Stage starts normally")
	var result: Dictionary = resumed.get_startup_offline_result()
	assert_true(result["success"], "no-farming-stage Offline succeeds through production Main")
	assert_equal(result["settled_offline_seconds"], 3600, "no-farming-stage consumes the positive interval")
	assert_equal(result["cave_cultivation_gained"], 600, "no-farming-stage still settles cave cultivation")
	assert_equal(result["insight_generated"], 375, "no-farming-stage settles cave insight from the same elapsed")
	assert_equal(result["harvested_materials"], {"spirit_gathering_herb": 2}, "no-farming-stage settles garden harvest from the same elapsed")
	for result_field in [
		"farming_stage",
		"chunks_processed",
		"estimated_victories",
		"character_exp_gained",
		"cultivation_gained",
		"gold_gained",
		"profession_exp_gained",
		"loot_opportunities",
		"equipment_generated",
		"equipment_retained",
		"equipment_auto_salvaged",
		"equipment_essence_gained",
	]:
		assert_equal(result[result_field], 0, "production no-farming-stage keeps %s at zero" % result_field)
	assert_equal(resumed.get_last_save_result()["trigger"], "offline_settlement", "positive no-farming-stage performs immediate Save")
	assert_equal(resumed.get_last_successful_save_anchor(), SAVED_AT + 3600, "immediate Save advances the no-farming-stage anchor")
	var no_farming_dialog = _offline_dialog(resumed)
	assert_true(no_farming_dialog != null and no_farming_dialog.visible, "positive no-farming elapsed displays Offline Summary")
	if no_farming_dialog != null:
		assert_true(no_farming_dialog.get_node("%OfflineNoFarmingNotice").visible, "no-farming Main displays the zero-reward explanation")
	var committed_document: Dictionary = _load_paths(paths)["data"]
	assert_equal(committed_document["saved_at_unix"], SAVED_AT + 3600, "immediate Save consumes no-farming-stage elapsed")
	var expected_document: Dictionary = original_document.duplicate(true)
	expected_document["saved_at_unix"] = SAVED_AT + 3600
	expected_document["character"]["cultivation"] = int(
		expected_document["character"]["cultivation"]
	) + 600
	expected_document["cultivation"]["techniques"]["body_tempering_art"]["insight"] = 375
	expected_document["cultivation"]["garden_plots"][0]["progress_seconds"] = 72.0
	expected_document["wallet"]["materials"]["spirit_gathering_herb"] = 2
	assert_equal(
		JSON.stringify(committed_document),
		JSON.stringify(expected_document),
		"no-farming-stage changes only formal cave growth and the consumed Save anchor",
	)
	var committed_text := _read_text(paths["save_path"])
	_free_main(resumed)

	var restarted = _new_main(paths)
	assert_true(restarted.is_runtime_ready(), "consumed no-farming-stage interval restarts normally")
	var restart_result: Dictionary = restarted.get_startup_offline_result()
	assert_true(restart_result["success"], "no-farming-stage restart result succeeds")
	assert_equal(restart_result["settled_offline_seconds"], 0, "no-farming-stage elapsed is not processed twice")
	assert_true(_offline_dialog(restarted) == null, "zero elapsed restart does not repeat Offline Summary")
	assert_equal(_read_text(paths["save_path"]), committed_text, "zero elapsed restart does not rewrite the immediate Save")
	_assert_safe_session(restarted, "no-farming-stage restart")
	_free_main(restarted)
	_cleanup(paths)


func _test_zero_elapsed_and_successful_interval_are_consumed_once() -> void:
	var zero_paths := _new_paths("zero_elapsed")
	var zero_source := _populated_source(zero_paths)
	if zero_source.is_empty():
		return
	var zero_save: Dictionary = zero_source["service"].save_runtime(
		zero_source["runtime"], SAVED_AT
	)
	assert_true(zero_save["success"], "zero elapsed fixture writes source Save")
	var zero_primary_before := _read_text(zero_paths["save_path"])
	_clock_unix = SAVED_AT
	var zero_main = _new_main(zero_paths)
	assert_true(zero_main.is_runtime_ready(), "zero elapsed Save starts production Main")
	var zero_result: Dictionary = zero_main.get_startup_offline_result()
	assert_true(zero_result["success"], "zero elapsed Offline result succeeds")
	assert_equal(zero_result["settled_offline_seconds"], 0, "zero elapsed settles no time")
	assert_equal(zero_result["chunks_processed"], 0, "zero elapsed runs no representative combat")
	assert_equal(_read_text(zero_paths["save_path"]), zero_primary_before, "zero elapsed startup does not rewrite Save")
	assert_equal(zero_main.get_last_successful_save_anchor(), SAVED_AT, "loaded anchor is retained")
	assert_equal(zero_main.get_startup_persistence_feedback(), "本地存档已加载", "normal primary Load has player feedback")
	assert_true(_offline_dialog(zero_main) == null, "zero elapsed primary Load has no Offline Summary")
	_free_main(zero_main)
	_cleanup(zero_paths)

	var interval_paths := _new_paths("consume_once")
	var interval_source := _populated_source(interval_paths)
	if interval_source.is_empty():
		return
	var original_progression: Dictionary = interval_source["runtime"]["session_state"].progression_snapshot()
	assert_true(interval_source["service"].save_runtime(interval_source["runtime"], SAVED_AT)["success"], "positive elapsed fixture writes source Save")
	_clock_unix = SAVED_AT + 1
	var first = _new_main(interval_paths)
	assert_true(first.is_runtime_ready(), "positive elapsed Offline settles before runtime")
	var first_result: Dictionary = first.get_startup_offline_result()
	assert_true(first_result["success"], "positive elapsed Offline succeeds")
	assert_equal(first_result["raw_offline_seconds"], 1, "startup uses the original saved_at anchor")
	assert_equal(first_result["settled_offline_seconds"], 1, "one second is a legal partial chunk")
	assert_equal(first_result["chunks_processed"], 1, "positive partial interval runs one representative combat")
	assert_equal(first_result["loot_opportunities"], 0, "partial startup interval has no Loot opportunity")
	assert_equal(first.get_last_save_result()["trigger"], "offline_settlement", "positive Offline immediately performs the formal Save")
	assert_equal(first.get_last_successful_save_anchor(), SAVED_AT + 1, "immediate Save advances the successful anchor")
	var committed: Dictionary = _load_paths(interval_paths)["data"]
	assert_equal(committed["saved_at_unix"], SAVED_AT + 1, "immediate Save consumes the old Offline interval")
	assert_equal(committed["progression"], original_progression, "Offline never advances Stage progression")
	var committed_text := _read_text(interval_paths["save_path"])
	_free_main(first)

	var restarted = _new_main(interval_paths)
	assert_true(restarted.is_runtime_ready(), "immediate Offline Save restarts safely")
	var restart_result: Dictionary = restarted.get_startup_offline_result()
	assert_equal(restart_result["settled_offline_seconds"], 0, "restart cannot claim the consumed interval twice")
	assert_equal(_read_text(interval_paths["save_path"]), committed_text, "zero second restart does not rewrite the immediate Save")
	_assert_safe_session(restarted, "Offline restart")
	_free_main(restarted)
	_cleanup(interval_paths)


func _test_summary_display_is_read_only_and_does_not_resettle() -> void:
	var paths := _new_paths("summary_read_only")
	var source := _populated_source(paths)
	if source.is_empty():
		return
	assert_true(
		source["service"].save_runtime(source["runtime"], SAVED_AT)["success"],
		"summary read-only fixture writes source Save",
	)
	var counting := CountingSuccessfulOfflineService.new()
	_clock_unix = SAVED_AT + 60
	var main = _new_main(paths, {"offline_service": counting})
	assert_true(main.is_runtime_ready(), "summary read-only fixture starts")
	assert_equal(counting.call_count, 1, "startup invokes Offline settlement exactly once")
	var dialog = _offline_dialog(main)
	assert_true(dialog != null and dialog.visible, "positive startup result displays one summary")
	var state_before: Dictionary = main.get("_save_service").build_save_data(
		main.get("_save_runtime"), main.get_last_successful_save_anchor()
	)
	var session_before: Dictionary = main.get("_session_controller").get_state()
	var saved_before := _read_text(paths["save_path"])
	if dialog != null:
		(dialog.get_node("%OfflineContinueButton") as Button).emit_signal("pressed")
		assert_false(dialog.visible, "continue button closes the startup summary")
	assert_false(
		bool(main.call("_show_startup_offline_summary")),
		"same Main refuses a second startup summary",
	)
	assert_equal(counting.call_count, 1, "close and repeat request never call Offline settlement again")
	var state_after: Dictionary = main.get("_save_service").build_save_data(
		main.get("_save_runtime"), main.get_last_successful_save_anchor()
	)
	assert_equal(JSON.stringify(state_after), JSON.stringify(state_before), "summary close changes no long-term state")
	assert_equal(main.get("_session_controller").get_state(), session_before, "summary close changes no Session state")
	assert_equal(_read_text(paths["save_path"]), saved_before, "summary close does not Save")
	_free_main(main)
	_cleanup(paths)


func _test_backup_recovery_runs_offline_before_runtime() -> void:
	var paths := _new_paths("backup")
	var source := _populated_source(paths)
	if source.is_empty():
		return
	assert_true(source["service"].save_runtime(source["runtime"], SAVED_AT)["success"], "backup fixture first Save succeeds")
	assert_true(source["runtime"]["wallet"].add_gold(1), "backup fixture changes current primary")
	assert_true(source["service"].save_runtime(source["runtime"], SAVED_AT + 1)["success"], "backup fixture second Save creates save.bak")
	_write_text(paths["save_path"], "{corrupt-primary")
	_clock_unix = SAVED_AT + 2
	var main = _new_main(paths)
	assert_true(main.is_runtime_ready(), "valid backup restores and settles Offline")
	assert_equal(main.get_startup_save_status(), SaveServiceScript.STATUS_RECOVERED_FROM_BACKUP, "Main retains backup recovery status")
	assert_true(main.was_startup_recovered_from_backup(), "backup recovery remains explicit")
	assert_contains(main.get_startup_persistence_feedback(), "主存档异常，已从备份存档恢复", "backup recovery is explicit to the player")
	assert_equal(main.get_startup_saved_at_unix(), SAVED_AT, "Offline uses the recovered backup anchor")
	assert_equal(main.get_startup_offline_result()["settled_offline_seconds"], 2, "backup recovery settles from the backup timestamp")
	var loaded: Dictionary = _load_paths(paths)
	assert_equal(loaded["status"], SaveServiceScript.STATUS_LOADED, "immediate Save replaces corrupt primary with a valid file")
	assert_equal(loaded["data"]["saved_at_unix"], SAVED_AT + 2, "backup Offline interval is consumed immediately")
	_assert_safe_session(main, "backup Offline")
	_free_main(main)
	_cleanup(paths)


func _test_clock_rollback_anchor_never_moves_backward() -> void:
	var paths := _new_paths("clock_rollback")
	var source := _populated_source(paths)
	if source.is_empty():
		return
	assert_true(source["service"].save_runtime(source["runtime"], SAVED_AT)["success"], "clock rollback fixture writes source Save")
	var primary_before := _read_text(paths["save_path"])
	_clock_unix = SAVED_AT - 100
	var main = _new_main(paths)
	assert_true(main.is_runtime_ready(), "clock rollback starts from valid Save")
	var result: Dictionary = main.get_startup_offline_result()
	assert_true(result["clock_rollback"], "startup result reports clock rollback")
	assert_equal(result["settled_offline_seconds"], 0, "clock rollback grants no Offline time")
	assert_contains(main.get_startup_persistence_feedback(), "系统时间早于上次存档，本次未结算离线收益", "clock rollback uses neutral player feedback")
	assert_true(_offline_dialog(main) == null, "clock rollback with zero elapsed has no Offline Summary")
	assert_equal(_read_text(paths["save_path"]), primary_before, "clock rollback startup does not force Save")
	assert_true(main.call("_save_runtime_now", "clock_rollback_regression"), "later formal Save remains possible during clock rollback")
	var saved: Dictionary = _load_paths(paths)["data"]
	assert_equal(saved["saved_at_unix"], SAVED_AT, "deferred/periodic/exit anchor cannot move below the loaded timestamp")
	assert_equal(main.get_last_successful_save_anchor(), SAVED_AT, "successful anchor remains monotonic")
	_free_main(main)
	_cleanup(paths)


func _test_offline_failure_and_immediate_save_failure_are_safe() -> void:
	var offline_failure_paths := _new_paths("offline_failure")
	var offline_source := _populated_source(offline_failure_paths)
	if offline_source.is_empty():
		return
	var offline_save: Dictionary = offline_source["service"].save_runtime(
		offline_source["runtime"], SAVED_AT
	)
	assert_true(offline_save["success"], "Offline failure fixture writes source Save")
	var offline_primary_before := _read_text(offline_failure_paths["save_path"])
	_clock_unix = SAVED_AT + 1800
	var failed_offline = _new_main(
		offline_failure_paths, {"offline_service": FailingOfflineService.new()}
	)
	assert_false(failed_offline.is_runtime_ready(), "Offline technical failure blocks normal gameplay startup")
	assert_contains(failed_offline.get_initialization_error(), "injected_offline_failure", "Offline failure is explicit")
	assert_true(_offline_dialog(failed_offline) == null, "Offline startup failure is not hidden by an ordinary summary")
	assert_equal(_read_text(offline_failure_paths["save_path"]), offline_primary_before, "Offline technical failure preserves the original Save")
	assert_false(bool(failed_offline.get("_persistence_enabled")), "Offline technical failure disables persistence")
	var offline_rollback_build: Dictionary = offline_source["service"].build_save_data(
		failed_offline.get("_save_runtime"), SAVED_AT
	)
	assert_true(offline_rollback_build["success"], "Offline technical failure rollback leaves a valid runtime")
	assert_equal(JSON.stringify(offline_rollback_build["data"]), JSON.stringify(offline_save["data"]), "Offline aggregate failure restores Character, Wallet, Equipment serial and all other long-term domains")
	_free_main(failed_offline)
	_cleanup(offline_failure_paths)

	var save_failure_paths := _new_paths("post_save_failure")
	var save_source := _populated_source(save_failure_paths)
	if save_source.is_empty():
		return
	var original_save: Dictionary = save_source["service"].save_runtime(
		save_source["runtime"], SAVED_AT
	)
	assert_true(original_save["success"], "post-Offline Save failure fixture writes source Save")
	var original_primary := _read_text(save_failure_paths["save_path"])
	var failing_save = FailingPostOfflineSaveService.new(save_source["service"])
	_clock_unix = SAVED_AT + 1800
	var failed_save = _new_main(
		save_failure_paths, {"save_service": failing_save}
	)
	assert_false(failed_save.is_runtime_ready(), "immediate post-Offline Save failure blocks gameplay startup")
	assert_equal(failed_save.get_startup_offline_result()["error"], "post_offline_save_failed", "immediate Save failure has an explicit startup result")
	assert_contains(failed_save.get_initialization_error(), "长期状态已恢复", "immediate Save failure reports successful rollback")
	assert_true(_offline_dialog(failed_save) == null, "post-Offline Save failure creates no ordinary summary")
	var restored_build: Dictionary = failing_save.build_save_data(
		failed_save.get("_save_runtime"), SAVED_AT
	)
	assert_true(restored_build["success"], "rolled-back Main runtime remains a valid Save snapshot")
	assert_equal(JSON.stringify(restored_build["data"]), JSON.stringify(original_save["data"]), "post-Offline Save failure restores all long-term domains")
	assert_equal(_read_text(save_failure_paths["save_path"]), original_primary, "failed immediate Save does not consume the old Offline interval")
	assert_false(bool(failed_save.get("_persistence_enabled")), "failed immediate Save disables later autosave/exit overwrite")
	_free_main(failed_save)
	_cleanup(save_failure_paths)


func _test_cave_failure_rolls_back_prior_offline_rewards() -> void:
	var paths := _new_paths("cave_failure")
	var source := _populated_source(paths)
	if source.is_empty():
		return
	var original_save: Dictionary = source["service"].save_runtime(
		source["runtime"], SAVED_AT
	)
	assert_true(original_save["success"], "cave failure fixture writes source Save")
	var original_primary := _read_text(paths["save_path"])
	var mutating_offline := MutatingSuccessfulOfflineService.new()
	var failing_cave := FailingCultivationSettlementService.new()
	_clock_unix = SAVED_AT + 1800
	var main = _new_main(
		paths,
		{
			"offline_service": mutating_offline,
			"cultivation_time_settlement_service": failing_cave,
		},
	)
	assert_false(main.is_runtime_ready(), "cave failure after Offline rewards blocks startup")
	assert_equal(
		main.get_startup_offline_result()["error"],
		"injected_cave_failure",
		"cave settlement failure remains explicit",
	)
	assert_false(bool(main.get("_persistence_enabled")), "cave failure disables persistence")
	assert_equal(_read_text(paths["save_path"]), original_primary, "cave failure preserves the original primary Save")
	var restored: Dictionary = source["service"].build_save_data(
		main.get("_save_runtime"), SAVED_AT
	)
	assert_true(restored["success"], "cave failure rollback leaves a valid Save v3 runtime")
	assert_equal(
		JSON.stringify(restored["data"]),
		JSON.stringify(original_save["data"]),
		"cave failure rolls back prior Offline Character/Wallet rewards and partial cave domains",
	)
	_free_main(main)
	_cleanup(paths)


func _populated_source(paths: Dictionary) -> Dictionary:
	var source: Dictionary = SaveRuntimeFactoryScript.new().create(true, paths)
	assert_equal(String(source.get("error", "")), "", "Main Offline source fixture initializes")
	if not String(source.get("error", "")).is_empty():
		return {}
	var character = source["runtime"]["character_state"]
	character.foundation_atk = 1000000.0
	character.foundation_hp = 1000000.0
	return source


func _new_main(paths: Dictionary, extra_overrides: Dictionary = {}):
	var main = _main_scene.instantiate()
	var overrides := paths.duplicate(true)
	overrides["debug_tools_enabled"] = false
	overrides["periodic_save_interval_seconds"] = 3600.0
	overrides["unix_time_provider"] = Callable(self, "_current_test_unix")
	for override_id in extra_overrides:
		overrides[override_id] = extra_overrides[override_id]
	var offline_override: Variant = overrides.get("offline_service")
	if (
		typeof(offline_override) == TYPE_OBJECT
		and offline_override != null
		and offline_override.has_method("bind_main")
	):
		offline_override.call("bind_main", main)
	var cave_override: Variant = overrides.get(
		"cultivation_time_settlement_service"
	)
	if (
		typeof(cave_override) == TYPE_OBJECT
		and cave_override != null
		and cave_override.has_method("bind_main")
	):
		cave_override.call("bind_main", main)
	assert_true(main.configure_for_testing(overrides), "production Main accepts M7-03 test overrides")
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(main)
	main.set_process(false)
	return main


func _free_main(main, save_on_exit: bool = false) -> void:
	if not save_on_exit:
		main.set("_persistence_enabled", false)
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()


func _assert_safe_session(main, label: String) -> void:
	var controller = main.get("_session_controller")
	var state: Dictionary = controller.get_state()
	assert_equal(String(state["phase"]), "idle", "%s starts idle" % label)
	assert_true(bool(state["is_paused"]), "%s starts paused" % label)
	assert_false(controller.has_active_battle(), "%s has no active CombatEngine" % label)
	assert_equal(controller.get_current_combat_state(), {}, "%s restores no CombatState" % label)
	assert_equal(int(state["battle_serial"]), 0, "%s restores no battle serial" % label)
	assert_equal(int(state["session_event_sequence"]), 0, "%s restores no Session event stream" % label)


func _current_test_unix() -> int:
	return _clock_unix


func _offline_dialog(main):
	return main.find_child("OfflineSummaryDialog", true, false)


func _new_paths(label: String) -> Dictionary:
	_path_serial += 1
	var suffix := "%s_%d_%d" % [label, Time.get_ticks_usec(), _path_serial]
	var paths := {
		"save_path": "user://m7_03_%s_save.json" % suffix,
		"backup_path": "user://m7_03_%s_save.bak" % suffix,
		"temporary_path": "user://m7_03_%s_save.tmp" % suffix,
		"backup_temporary_path": "user://m7_03_%s_save.bak.tmp" % suffix,
	}
	_cleanup(paths)
	return paths


func _load_paths(paths: Dictionary) -> Dictionary:
	var environment := SaveRuntimeFactoryScript.new().create(false, paths)
	assert_equal(String(environment.get("error", "")), "", "M7-03 Save reader initializes")
	if not String(environment.get("error", "")).is_empty():
		return {}
	return environment["service"].load_data()


func _write_text(path: String, value: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_true(file != null, "test can write '%s'" % path)
	if file != null:
		file.store_string(value)
		file.close()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	assert_true(file != null, "test can read '%s'" % path)
	if file == null:
		return ""
	var value := file.get_as_text()
	file.close()
	return value


func _cleanup(paths: Dictionary) -> void:
	for path_value in paths.values():
		_remove(String(path_value))
		_remove(String(path_value) + ".replace_old")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
