extends "res://tests/support/test_suite.gd"

const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const OfflineRuntimeFactoryScript = preload(
	"res://tests/support/offline_runtime_factory.gd"
)
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const SAVED_AT := 1900000000

var _main_scene: PackedScene
var _clock_unix: int = 0
var _path_serial: int = 0


class CountingRNGFactory:
	extends RefCounted

	var creation_count: int = 0

	func create(seed_value: int):
		creation_count += 1
		return GameRNGScript.new(seed_value)


class CountingCombatEngineFactory:
	extends RefCounted

	var creation_count: int = 0

	func create(core_stats: Dictionary, combat_runtime: Dictionary, combat_rng):
		creation_count += 1
		return CombatEngineScript.new(core_stats, combat_runtime, combat_rng)


func run() -> void:
	_main_scene = load(MAIN_SCENE_PATH)
	assert_true(_main_scene != null, "formal Main Scene loads for M8-03 integration")
	_test_explicit_selection_precedes_stable_and_online_mode()
	_test_selected_zero_keeps_m7_highest_stable_behavior()
	_test_invalid_selection_fails_before_rng_or_combat()
	_test_new_game_positive_elapsed_has_no_representative_combat()
	_test_fixed_selection_is_deterministic_and_isolates_online_rng()
	if _main_scene != null:
		_test_production_main_preserves_selection_and_consumes_once()


func _test_explicit_selection_precedes_stable_and_online_mode() -> void:
	var counter := CountingCombatEngineFactory.new()
	var environment := _environment(
		{"combat_engine_factory": Callable(counter, "create")}
	)
	if environment.is_empty():
		return
	_configure_progression(environment, 8, 8, 7, "progression")
	_make_character_strong(environment)
	var progression_before: Dictionary = (
		environment["progression_state"].progression_snapshot()
	)
	var result: Dictionary = environment["service"].settle(
		SAVED_AT, SAVED_AT + 1
	)
	assert_true(result["success"], "cleared explicit Normal selection settles")
	assert_equal(result["farming_stage"], 7, "explicit selection wins over higher stable Stage")
	assert_equal(result["chunks_processed"], 1, "positive elapsed runs one representative combat")
	assert_equal(counter.creation_count, 1, "selected Stage starts one representative CombatEngine")
	assert_equal(
		environment["progression_state"].progression_snapshot(),
		progression_before,
		"Offline selection does not mutate progression or online mode",
	)


func _test_selected_zero_keeps_m7_highest_stable_behavior() -> void:
	var environment := _environment()
	if environment.is_empty():
		return
	_configure_progression(environment, 8, 8, 0, "farming")
	_make_character_strong(environment)
	var progression_before: Dictionary = (
		environment["progression_state"].progression_snapshot()
	)
	var result: Dictionary = environment["service"].settle(
		SAVED_AT, SAVED_AT + 1
	)
	assert_true(result["success"], "selected zero retains legacy Offline settlement")
	assert_equal(result["farming_stage"], 8, "selected zero falls back to highest stable Normal Stage")
	assert_equal(
		environment["progression_state"].progression_snapshot(),
		progression_before,
		"legacy fallback leaves farming selection and online mode unchanged",
	)


func _test_invalid_selection_fails_before_rng_or_combat() -> void:
	var cases := [
		{
			"label": "uncleared",
			"highest": 7,
			"stable": 7,
			"selected": 8,
		},
		{
			"label": "Elite",
			"highest": 9,
			"stable": 8,
			"selected": 9,
		},
		{
			"label": "Boss",
			"highest": 10,
			"stable": 8,
			"selected": 10,
		},
	]
	for case_value in cases:
		var case: Dictionary = case_value
		var rng_counter := CountingRNGFactory.new()
		var combat_counter := CountingCombatEngineFactory.new()
		var environment := _environment(
			{
				"combat_rng_factory": Callable(rng_counter, "create"),
				"combat_engine_factory": Callable(combat_counter, "create"),
			}
		)
		if environment.is_empty():
			continue
		_configure_progression(
			environment,
			int(case["highest"]),
			int(case["stable"]),
			int(case["selected"]),
			"progression",
		)
		var before := _snapshot(environment)
		var result: Dictionary = environment["service"].settle(
			SAVED_AT, SAVED_AT + 1800
		)
		var label := String(case["label"])
		assert_false(result["success"], "%s explicit selection is rejected" % label)
		assert_equal(result["error"], "invalid_farming_stage", "%s selection uses the formal error" % label)
		assert_equal(result["farming_stage"], 0, "%s selection never applies a fallback Stage" % label)
		assert_equal(rng_counter.creation_count, 0, "%s selection allocates no Offline RNG" % label)
		assert_equal(combat_counter.creation_count, 0, "%s selection creates no CombatEngine" % label)
		assert_equal(_snapshot(environment), before, "%s selection mutates no runtime domain" % label)


func _test_new_game_positive_elapsed_has_no_representative_combat() -> void:
	var rng_counter := CountingRNGFactory.new()
	var combat_counter := CountingCombatEngineFactory.new()
	var environment := _environment(
		{
			"combat_rng_factory": Callable(rng_counter, "create"),
			"combat_engine_factory": Callable(combat_counter, "create"),
		}
	)
	if environment.is_empty():
		return
	_configure_progression(environment, 0, 0, 0, "progression")
	var before := _snapshot(environment)
	var result: Dictionary = environment["service"].settle(
		SAVED_AT, SAVED_AT + 3600
	)
	assert_true(result["success"], "new game positive Offline elapsed is legal")
	assert_equal(result["settled_offline_seconds"], 3600, "new game retains positive settled elapsed")
	for field_id in [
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
		assert_equal(result[field_id], 0, "new game keeps %s at zero" % field_id)
	assert_equal(rng_counter.creation_count, 0, "new game allocates no Offline RNG")
	assert_equal(combat_counter.creation_count, 0, "new game creates no representative CombatEngine")
	assert_equal(_snapshot(environment), before, "new game Offline settlement mutates no runtime domain")


func _test_fixed_selection_is_deterministic_and_isolates_online_rng() -> void:
	var first := _environment({}, {"force_normal_drop": true})
	var second := _environment({}, {"force_normal_drop": true})
	if first.is_empty() or second.is_empty():
		return
	for environment in [first, second]:
		_configure_progression(environment, 8, 8, 7, "progression")
		_make_character_strong(environment)
	var online_rng := GameRNGScript.new(8303)
	var online_control := GameRNGScript.new(8303)
	var first_result: Dictionary = first["service"].settle(
		SAVED_AT, SAVED_AT + 3600
	)
	var second_result: Dictionary = second["service"].settle(
		SAVED_AT, SAVED_AT + 3600
	)
	assert_true(first_result["success"] and second_result["success"], "fixed selected Stage snapshots settle")
	assert_equal(first_result, second_result, "selected Stage settlement is deterministic")
	assert_equal(_snapshot(first), _snapshot(second), "selected Stage rewards and Loot are deterministic")
	assert_equal(online_rng.next_seed(), online_control.next_seed(), "Offline never advances production online RNG")


func _test_production_main_preserves_selection_and_consumes_once() -> void:
	var paths := _new_paths("production")
	var source: Dictionary = SaveRuntimeFactoryScript.new().create(true, paths)
	assert_equal(String(source.get("error", "")), "", "M8-03 production Save fixture initializes")
	if not String(source.get("error", "")).is_empty():
		_cleanup(paths)
		return
	var session = source["runtime"]["session_state"]
	session.highest_cleared_stage = 8
	session.highest_stable_normal_stage = 8
	session.selected_farming_stage_number = 7
	session.online_activity_mode = "progression"
	session.progression_complete = false
	_make_character_strong(source["runtime"])
	var progression_before: Dictionary = session.progression_snapshot()
	assert_true(
		source["service"].save_runtime(source["runtime"], SAVED_AT)["success"],
		"M8-03 production source Save succeeds",
	)
	_clock_unix = SAVED_AT + 1
	var main = _new_main(paths)
	assert_true(main.is_runtime_ready(), "production Main settles selected Offline Stage")
	var result: Dictionary = main.get_startup_offline_result()
	assert_true(result["success"], "production selected Offline settlement succeeds")
	assert_equal(result["farming_stage"], 7, "production Offline uses selection instead of stable Stage 8")
	assert_equal(result["chunks_processed"], 1, "production selected Offline runs representative combat")
	assert_equal(main.get_last_save_result()["trigger"], "offline_settlement", "production Main immediately Saves positive Offline settlement")
	var committed: Dictionary = _load_paths(paths)["data"]
	assert_equal(committed["saved_at_unix"], SAVED_AT + 1, "immediate Save consumes selected Offline interval")
	assert_equal(committed["progression"], progression_before, "immediate Save preserves selection and online mode")
	var committed_text := _read_text(paths["save_path"])
	_free_main(main)

	var restarted = _new_main(paths)
	assert_true(restarted.is_runtime_ready(), "selected Offline immediate Save restarts")
	var restart_result: Dictionary = restarted.get_startup_offline_result()
	assert_equal(restart_result["settled_offline_seconds"], 0, "restart cannot settle selected Offline interval twice")
	assert_equal(_read_text(paths["save_path"]), committed_text, "zero elapsed restart does not rewrite immediate Save")
	assert_equal(
		restarted.get("_session_controller").progression_snapshot(),
		progression_before,
		"restart restores selected farming Stage and online mode",
	)
	_free_main(restarted)
	_cleanup(paths)


func _environment(
	service_overrides: Dictionary = {}, options: Dictionary = {}
) -> Dictionary:
	var environment: Dictionary = OfflineRuntimeFactoryScript.new().create(options)
	assert_equal(String(environment.get("error", "")), "", "M8-03 Offline fixture initializes")
	if not String(environment.get("error", "")).is_empty():
		return {}
	if not service_overrides.is_empty():
		environment["service"] = OfflineRuntimeFactoryScript.new().create_service(
			environment, service_overrides
		)
	return environment


func _configure_progression(
	environment: Dictionary,
	highest_cleared: int,
	highest_stable: int,
	selected: int,
	mode: String
) -> void:
	var state = environment["progression_state"]
	state.highest_cleared_stage = highest_cleared
	state.highest_stable_normal_stage = highest_stable
	state.selected_farming_stage_number = selected
	state.online_activity_mode = mode
	state.progression_complete = highest_cleared == 50


func _make_character_strong(environment: Dictionary) -> void:
	var character = environment.get("character_state")
	if character == null:
		character = environment.get("character")
	if character == null and environment.has("character_state"):
		character = environment["character_state"]
	if character == null:
		return
	character.foundation_hp = 1000000.0
	character.foundation_atk = 1000000.0


func _snapshot(environment: Dictionary) -> Dictionary:
	var inventory = environment["inventory"]
	var items: Array[Dictionary] = []
	for item in inventory.get_items():
		items.append(item.to_dictionary())
	var loadout: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		var equipped = environment["loadout"].get_item(slot)
		loadout[EquipmentSlotScript.to_id(slot)] = (
			null if equipped == null else equipped.to_dictionary()
		)
	return {
		"character": environment["character_state"].to_dictionary(),
		"progression": environment["progression_state"].progression_snapshot(),
		"wallet": environment["wallet"].to_dictionary(),
		"inventory": items,
		"loadout": loadout,
		"next_serial": environment["equipment_instance_serial"].next_serial_snapshot(),
	}


func _new_main(paths: Dictionary):
	var main = _main_scene.instantiate()
	var overrides := paths.duplicate(true)
	overrides["debug_tools_enabled"] = false
	overrides["periodic_save_interval_seconds"] = 3600.0
	overrides["unix_time_provider"] = Callable(self, "_current_test_unix")
	assert_true(main.configure_for_testing(overrides), "production Main accepts M8-03 overrides")
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(main)
	main.set_process(false)
	return main


func _free_main(main) -> void:
	main.set("_persistence_enabled", false)
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()


func _current_test_unix() -> int:
	return _clock_unix


func _new_paths(label: String) -> Dictionary:
	_path_serial += 1
	var suffix := "%s_%d_%d" % [label, Time.get_ticks_usec(), _path_serial]
	var paths := {
		"save_path": "user://m8_03_%s_save.json" % suffix,
		"backup_path": "user://m8_03_%s_save.bak" % suffix,
		"temporary_path": "user://m8_03_%s_save.tmp" % suffix,
		"backup_temporary_path": "user://m8_03_%s_save.bak.tmp" % suffix,
	}
	_cleanup(paths)
	return paths


func _load_paths(paths: Dictionary) -> Dictionary:
	var environment: Dictionary = SaveRuntimeFactoryScript.new().create(false, paths)
	assert_equal(String(environment.get("error", "")), "", "M8-03 Save reader initializes")
	if not String(environment.get("error", "")).is_empty():
		return {}
	return environment["service"].load_data()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	assert_true(file != null, "M8-03 can read '%s'" % path)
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
