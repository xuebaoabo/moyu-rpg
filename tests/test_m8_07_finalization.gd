extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const ClientSettingsServiceScript = preload(
	"res://scripts/presentation/client_settings_service.gd"
)
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const FarmingStageResolverScript = preload(
	"res://scripts/session/farming_stage_resolver.gd"
)
const MainUISuiteScript = preload("res://tests/test_main_ui.gd")
const OfflineRuntimeFactoryScript = preload(
	"res://tests/support/offline_runtime_factory.gd"
)
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const PRIMARY_SESSION_SEED := 24681357
const PRIMARY_DURATION_SECONDS := 24.0
const LARGE_DELTA_DURATION_SECONDS := 1.1
const NORMALIZATION_EPSILON := 0.00000001
const MAX_DRIVER_STEPS := 100000

var _configs: Dictionary = {}
var _artifact_serial: int = 0


func run() -> void:
	if not _load_configs():
		return
	_test_actual_gameplay_fingerprint_is_fps_and_replay_invariant()
	_test_actual_large_delta_matches_incremental_gameplay()
	_test_twelve_cell_presentation_boundary_matrix()
	_test_online_offline_farming_resolution_consistency()
	_test_client_settings_are_excluded_from_gameplay_save()


func _load_configs() -> bool:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return false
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
	return true


func _test_actual_gameplay_fingerprint_is_fps_and_replay_invariant() -> void:
	var fps_10 := _run_actual_session(0.1, PRIMARY_DURATION_SECONDS)
	var fps_30 := _run_actual_session(1.0 / 30.0, PRIMARY_DURATION_SECONDS)
	var fps_60 := _run_actual_session(1.0 / 60.0, PRIMARY_DURATION_SECONDS)
	var replay := _run_actual_session(1.0 / 30.0, PRIMARY_DURATION_SECONDS)
	for comparison in [
		["30 FPS", fps_30, fps_10],
		["60 FPS", fps_60, fps_10],
		["same-seed replay", replay, fps_30],
	]:
		assert_equal(
			comparison[1],
			comparison[2],
			"actual BattleSession %s keeps the complete gameplay fingerprint"
			% String(comparison[0]),
		)
	assert_true(
		(fps_10["battle_seeds"] as Array).size() >= 3,
		"actual FPS acceptance spans multiple encounters",
	)
	assert_equal(
		fps_10["session_rng_calls"],
		(fps_10["battle_seeds"] as Array).size(),
		"actual FPS acceptance consumes one Session seed per accepted encounter",
	)
	assert_false(
		(fps_10["last_reward_settlement"] as Dictionary).is_empty(),
		"actual FPS acceptance includes production reward settlement",
	)
	assert_true(
		int((fps_10["wallet"] as Dictionary).get("gold", 0)) > 0,
		"actual FPS acceptance includes production wallet results",
	)


func _test_actual_large_delta_matches_incremental_gameplay() -> void:
	var single := _run_actual_session(
		LARGE_DELTA_DURATION_SECONDS,
		LARGE_DELTA_DURATION_SECONDS,
		true,
	)
	var incremental := _run_actual_session(
		0.1,
		LARGE_DELTA_DURATION_SECONDS,
		true,
	)
	assert_equal(
		single,
		incremental,
		"actual BattleSession large delta preserves boundaries, seeds, routes, and leftover delta",
	)
	assert_true(
		int((single["state"] as Dictionary).get("battle_serial", 0)) >= 2,
		"actual large-delta acceptance crosses bounded encounter transitions",
	)


func _test_twelve_cell_presentation_boundary_matrix() -> void:
	var harness = MainUISuiteScript.new()
	var prepared: bool = bool(harness.prepare_m8_presentation_scheduler_tests())
	assert_true(prepared, "Main presentation matrix fixture initializes")
	if not prepared:
		_assert_harness_clean(harness)
		return

	var profiles := [
		{"label": "Normal non-static", "office": false, "static": false, "interval": 0.0},
		{"label": "Office non-static", "office": true, "static": false, "interval": 0.5},
		{"label": "Normal Static", "office": false, "static": true, "interval": 2.0},
		{"label": "Office Static", "office": true, "static": true, "interval": 2.0},
	]
	for target_fps in [60, 30, 10]:
		for profile_value in profiles:
			var profile: Dictionary = profile_value
			var fixture: Dictionary = harness.call("_new_fake_main")
			var main = fixture["main"]
			var fake = fixture["fake"]
			var character = fixture["character"]
			main.set_target_presentation_fps(target_fps)
			main.set_office_mode_enabled(bool(profile["office"]))
			main.set_static_presentation_enabled(bool(profile["static"]))
			var label := "%s / %d FPS" % [String(profile["label"]), target_fps]
			var expected_interval := float(profile["interval"])
			assert_approx(
				float(main.call("_automatic_presentation_refresh_interval_seconds")),
				expected_interval,
				"%s uses the frozen automatic presentation cadence" % label,
			)
			assert_equal(
				main.get_client_settings_snapshot()["target_presentation_fps"],
				target_fps,
				"%s applies only the requested presentation FPS" % label,
			)
			var state_before: Dictionary = fake.state.duplicate(true)
			var character_before: Dictionary = character.to_dictionary()
			var refreshes_before: int = fake.evaluate_breakthrough_calls
			var deltas: Array[float] = []
			if expected_interval <= 0.0:
				deltas = [0.1, 0.1]
				main._process(deltas[0])
				main._process(deltas[1])
				assert_equal(
					fake.evaluate_breakthrough_calls,
					refreshes_before + 2,
					"%s refreshes every frame" % label,
				)
			else:
				deltas = [expected_interval - 0.01, 0.01]
				main._process(deltas[0])
				assert_equal(
					fake.evaluate_breakthrough_calls,
					refreshes_before,
					"%s does not refresh before its interval" % label,
				)
				main._process(deltas[1])
				assert_equal(
					fake.evaluate_breakthrough_calls,
					refreshes_before + 1,
					"%s refreshes once when its interval is due" % label,
				)
			assert_equal(
				fake.advance_deltas,
				deltas,
				"%s forwards every raw delta exactly once" % label,
			)
			assert_equal(fake.state, state_before, "%s changes no fake gameplay state" % label)
			assert_equal(
				character.to_dictionary(),
				character_before,
				"%s changes no Character state" % label,
			)
			assert_equal(
				main.get_node("%OfficePanel").visible,
				bool(profile["office"]),
				"%s projects the requested Office layout" % label,
			)
			harness.call("_free_main", main)

	var large_fixture: Dictionary = harness.call("_new_fake_main")
	var large_main = large_fixture["main"]
	var large_fake = large_fixture["fake"]
	large_main.set_office_mode_enabled(true)
	large_main.set_static_presentation_enabled(true)
	var advances_before: int = large_fake.advance_calls
	var refreshes_before: int = large_fake.evaluate_breakthrough_calls
	large_main._process(5.0)
	assert_equal(
		large_fake.advance_calls,
		advances_before + 1,
		"presentation large delta advances the fake Session exactly once",
	)
	assert_approx(
		large_fake.last_advance_delta,
		5.0,
		"presentation large delta reaches the Session unchanged",
	)
	assert_equal(
		large_fake.evaluate_breakthrough_calls,
		refreshes_before + 1,
		"one process performs at most one full visual refresh",
	)
	harness.call("_free_main", large_main)
	_assert_harness_clean(harness)


func _test_online_offline_farming_resolution_consistency() -> void:
	for selection in [7, 0]:
		var environment: Dictionary = OfflineRuntimeFactoryScript.new().create()
		assert_equal(
			String(environment.get("error", "")),
			"",
			"Online/Offline farming fixture initializes",
		)
		if not String(environment.get("error", "")).is_empty():
			continue
		var progression = environment["progression_state"]
		progression.highest_cleared_stage = 10
		progression.highest_stable_normal_stage = 8
		progression.selected_farming_stage_number = selection
		progression.online_activity_mode = "farming"
		var online: Dictionary = FarmingStageResolverScript.new().resolve(
			progression.progression_snapshot(),
			environment["stage_repository"],
		)
		var offline: Dictionary = environment["service"].settle(1900000000, 1900000001)
		var expected_stage := 7 if selection > 0 else 8
		assert_true(bool(online.get("success", false)), "Online farming resolver accepts the case")
		assert_true(bool(offline.get("success", false)), "Offline farming resolver accepts the case")
		assert_equal(online.get("stage_number", 0), expected_stage, "Online uses the formal farming Stage")
		assert_equal(offline.get("farming_stage", 0), expected_stage, "Offline uses the same farming Stage")

	var invalid_environment: Dictionary = OfflineRuntimeFactoryScript.new().create()
	assert_equal(String(invalid_environment.get("error", "")), "", "invalid persisted fixture initializes")
	if String(invalid_environment.get("error", "")).is_empty():
		var invalid_state = invalid_environment["progression_state"]
		invalid_state.highest_cleared_stage = 10
		invalid_state.highest_stable_normal_stage = 8
		invalid_state.selected_farming_stage_number = 9
		invalid_state.online_activity_mode = "farming"
		var online_invalid: Dictionary = FarmingStageResolverScript.new().resolve(
			invalid_state.progression_snapshot(),
			invalid_environment["stage_repository"],
		)
		var offline_invalid: Dictionary = invalid_environment["service"].settle(
			1900000000, 1900000001
		)
		assert_false(bool(online_invalid.get("success", true)), "Online rejects persisted Elite selection")
		assert_false(bool(offline_invalid.get("success", true)), "Offline rejects persisted Elite selection")
		assert_equal(offline_invalid.get("farming_stage", -1), 0, "Offline does not silently fall back")


func _test_client_settings_are_excluded_from_gameplay_save() -> void:
	var environment: Dictionary = SaveRuntimeFactoryScript.new().create(true)
	assert_equal(String(environment.get("error", "")), "", "Save isolation fixture initializes")
	if not String(environment.get("error", "")).is_empty():
		return
	var build_before: Dictionary = environment["service"].build_save_data(
		environment["runtime"], 1900000000
	)
	assert_true(bool(build_before.get("success", false)), "gameplay Save document builds")
	if not bool(build_before.get("success", false)):
		return
	var document_before: Dictionary = build_before["data"]
	var serialized := JSON.stringify(document_before)
	for key in [
		"office_mode_enabled",
		"target_presentation_fps",
		"static_presentation_enabled",
	]:
		assert_false(serialized.contains(key), "Save v2 excludes Client Settings field %s" % key)
	assert_false(
		(document_before["progression"] as Dictionary).has("current_stage_number"),
		"Save v2 excludes runtime current_stage_number",
	)

	var settings_path := _new_artifact_path("corrupt_settings", ".cfg")
	_remove(settings_path)
	var file := FileAccess.open(settings_path, FileAccess.WRITE)
	assert_true(file != null, "isolated corrupt Client Settings artifact opens")
	if file != null:
		file.store_string("[presentation\noffice_mode_enabled=true")
		file.close()
	var settings = ClientSettingsServiceScript.new(settings_path)
	var load_result: Dictionary = settings.load()
	assert_false(bool(load_result.get("success", true)), "corrupt settings use strict fallback")
	assert_equal(
		settings.snapshot(),
		ClientSettingsServiceScript.default_snapshot(),
		"corrupt settings fall back as one complete group",
	)
	var build_after: Dictionary = environment["service"].build_save_data(
		environment["runtime"], 1900000000
	)
	assert_true(bool(build_after.get("success", false)), "gameplay Save still builds after settings fallback")
	if bool(build_after.get("success", false)):
		assert_equal(
			build_after["data"],
			document_before,
			"Client Settings fallback leaves the gameplay Save document unchanged",
		)
	_remove(settings_path)


func _run_actual_session(
	delta_seconds: float,
	duration_seconds: float,
	instant_victory: bool = false,
) -> Dictionary:
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"ranger",
	)
	character.foundation_hp = 1000000000.0 if instant_victory else 1000000.0
	character.foundation_atk = 1000000000.0 if instant_victory else 30.0
	character.foundation_def = 1000000000.0
	character.set_active_profession_progress(20, 0)
	var reward_runtime: Dictionary = RewardRuntimeFactoryScript.create(_configs)
	var session_rng = CountingSeedRNGScript.new(PRIMARY_SESSION_SEED)
	var boss_mechanic_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	var controller = BattleSessionControllerScript.new(
		{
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
			"reward_settlement_service": reward_runtime["settlement_service"],
			"resource_wallet": reward_runtime["wallet"],
			"breakthrough_service": reward_runtime["breakthrough_service"],
		}
	)
	assert_true(controller.start_auto_battle(), "actual finalization Session starts")
	var bridge: Array[Dictionary] = controller.drain_pending_combat_events()
	var elapsed := 0.0
	var steps := 0
	while elapsed < duration_seconds:
		var step := minf(delta_seconds, duration_seconds - elapsed)
		if step <= 0.0:
			break
		controller.advance(step)
		bridge.append_array(controller.drain_pending_combat_events())
		elapsed += step
		steps += 1
		if steps >= MAX_DRIVER_STEPS:
			break
	assert_true(steps < MAX_DRIVER_STEPS, "actual finalization Session driver remains bounded")
	assert_approx(
		float(controller.get_state().get("session_time", 0.0)),
		duration_seconds,
		"actual finalization Session consumes the fixed duration",
		NORMALIZATION_EPSILON,
	)
	var battle_seeds: Array[int] = []
	var battle_serials: Array[int] = []
	for event_value in controller.get_session_events():
		var event: Dictionary = event_value
		if String(event.get("type", "")) != "encounter_started":
			continue
		var payload: Dictionary = event.get("payload", {})
		battle_seeds.append(int(payload.get("battle_seed", 0)))
		battle_serials.append(int(payload.get("battle_serial", 0)))
	var state: Dictionary = controller.get_state()
	return _normalize_variant(
		{
			"state": state,
			"combat": controller.get_current_combat_state(),
			"character": character.to_dictionary(),
			"wallet": reward_runtime["wallet"].to_dictionary(),
			"last_reward_settlement": state.get("last_reward_settlement", {}),
			"battle_seeds": battle_seeds,
			"battle_serials": battle_serials,
			"session_events": controller.get_session_events(),
			"combat_bridge": bridge,
			"session_rng_calls": session_rng.call_count,
		}
	)


func _assert_harness_clean(harness) -> void:
	for failure_value in harness.failures:
		assert_true(false, "Main presentation matrix harness: %s" % String(failure_value))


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


func _new_artifact_path(label: String, extension: String) -> String:
	_artifact_serial += 1
	return "user://m8_07_%s_%d_%d%s" % [
		label,
		Time.get_ticks_usec(),
		_artifact_serial,
		extension,
	]


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
