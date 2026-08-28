extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatLogFormatterScript = preload(
	"res://scripts/ui/combat_log_formatter.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const ClientSettingsServiceScript = preload(
	"res://scripts/presentation/client_settings_service.gd"
)

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"

var _configs: Dictionary = {}
var _main_scene: PackedScene


class FakeClientSettingsService:
	extends RefCounted

	var values: Dictionary
	var load_calls: int = 0
	var change_calls: int = 0

	func _init(initial_values: Dictionary = {}) -> void:
		values = ClientSettingsServiceScript.default_snapshot()
		for key in initial_values:
			values[key] = initial_values[key]

	func load() -> Dictionary:
		load_calls += 1
		return {
			"success": true,
			"status": "loaded",
			"fallback": false,
			"error": "",
			"snapshot": snapshot(),
		}

	func snapshot() -> Dictionary:
		return values.duplicate(true)

	func set_office_mode_enabled(enabled: bool) -> Dictionary:
		return _change("office_mode_enabled", enabled)

	func toggle_office_mode() -> Dictionary:
		return set_office_mode_enabled(
			not bool(values["office_mode_enabled"])
		)

	func set_target_presentation_fps(target_fps: int) -> Dictionary:
		if target_fps not in [60, 30, 10]:
			return _result(false, false, false, "invalid_fps")
		return _change("target_presentation_fps", target_fps)

	func set_static_presentation_enabled(enabled: bool) -> Dictionary:
		return _change("static_presentation_enabled", enabled)

	func _change(key: String, value: Variant) -> Dictionary:
		change_calls += 1
		if values[key] == value:
			return _result(true, false, false)
		values[key] = value
		return _result(true, true, true)

	func _result(
		accepted: bool,
		changed: bool,
		persisted: bool,
		error: String = "",
	) -> Dictionary:
		return {
			"accepted": accepted,
			"changed": changed,
			"persisted": persisted,
			"status": "saved" if persisted else "no_op",
			"error": error,
			"snapshot": snapshot(),
		}


class FakePresentationRuntime:
	extends RefCounted

	var applied_fps: Array[int] = []
	var apply_succeeds: bool = true

	func set_target_presentation_fps(target_fps: int) -> bool:
		applied_fps.append(target_fps)
		return apply_succeeds


class FakeFinalEquipmentInventory:
	extends RefCounted

	var owned_instance_ids: Dictionary = {}

	func _init(instance_ids: Array[String] = []) -> void:
		for instance_id in instance_ids:
			owned_instance_ids[instance_id] = true

	func has_item(instance_id: String) -> bool:
		return owned_instance_ids.has(instance_id)

	func snapshot() -> Dictionary:
		return owned_instance_ids.duplicate(true)


class FakeSessionController:
	extends RefCounted

	var state: Dictionary = {
		"phase": "idle",
		"is_paused": true,
		"current_stage_number": 1,
		"highest_cleared_stage": 0,
		"highest_stable_normal_stage": 0,
		"boss_failure_stage": 0,
		"consecutive_boss_failures": 0,
		"progression_blocked_by_boss": false,
		"progression_complete": false,
		"selected_farming_stage_number": 0,
		"online_activity_mode": "progression",
		"pending_route": {},
		"phase_time_remaining": 0.0,
		"pending_challenge_stage": 0,
		"pending_breakthrough": {},
		"last_combat_result": {},
		"last_reward_settlement": {},
		"last_breakthrough_result": {},
		"technical_stop_reason": "",
		"session_event_sequence": 0,
	}
	var combat_state: Dictionary = {}
	var pending_envelopes: Array[Dictionary] = []
	var character_state
	var advance_calls: int = 0
	var last_advance_delta: float = 0.0
	var advance_deltas: Array[float] = []
	var combat_event_drain_calls: int = 0
	var start_calls: int = 0
	var pause_calls: int = 0
	var resume_calls: int = 0
	var continue_calls: int = 0
	var continue_progression_calls: int = 0
	var go_farming_calls: int = 0
	var farming_selection_calls: int = 0
	var last_farming_selection: int = -1
	var profession_change_calls: int = 0
	var last_profession_change_id: String = ""
	var evaluation: Dictionary = {}
	var request_response: Dictionary = {}
	var last_routing_response: Dictionary = {}
	var request_breakthrough_calls: int = 0
	var evaluate_breakthrough_calls: int = 0
	var session_events: Array[Dictionary] = []

	func advance(delta_seconds: float) -> void:
		advance_calls += 1
		last_advance_delta = delta_seconds
		advance_deltas.append(delta_seconds)

	func start_auto_battle() -> bool:
		start_calls += 1
		if String(state.get("phase", "")) != "idle":
			return false
		state["phase"] = "battle"
		state["is_paused"] = false
		combat_state = _sample_combat_state()
		pending_envelopes.append(
			_envelope(1, 1, "battle_started", {"stage_number": 1})
		)
		return true

	func pause_auto_battle() -> bool:
		pause_calls += 1
		if bool(state.get("is_paused", false)):
			return false
		state["is_paused"] = true
		return true

	func resume_auto_battle() -> bool:
		resume_calls += 1
		if not bool(state.get("is_paused", false)):
			return false
		state["is_paused"] = false
		return true

	func continue_challenge() -> bool:
		continue_calls += 1
		if not bool(state.get("progression_blocked_by_boss", false)):
			return false
		if int(state.get("pending_challenge_stage", 0)) == 0:
			state["pending_challenge_stage"] = int(
				state.get("highest_cleared_stage", 0)
			) + 1
		return true

	func request_farming_selection(stage_number: int) -> Dictionary:
		farming_selection_calls += 1
		last_farming_selection = stage_number
		if int(state.get("selected_farming_stage_number", 0)) == stage_number:
			return _routing_response("no_op")
		state["selected_farming_stage_number"] = stage_number
		_advance_session_event_sequence()
		var pending_route_changed := false
		if String(state.get("online_activity_mode", "")) == "farming":
			var target_stage_number := (
				stage_number
				if stage_number > 0
				else int(state.get("highest_stable_normal_stage", 0))
			)
			var desired_route := _farming_route(target_stage_number)
			pending_route_changed = state.get("pending_route", {}) != desired_route
			if pending_route_changed:
				state["pending_route"] = desired_route
				_advance_session_event_sequence()
		return _routing_response("accepted", pending_route_changed)

	func request_go_farming() -> Dictionary:
		go_farming_calls += 1
		var mode_changed := String(state.get("online_activity_mode", "")) != "farming"
		if mode_changed:
			state["online_activity_mode"] = "farming"
			_advance_session_event_sequence()
		var target_stage_number := int(
			state.get("selected_farming_stage_number", 0)
			if int(state.get("selected_farming_stage_number", 0)) > 0
			else state.get("highest_stable_normal_stage", 0)
		)
		var desired_route := _farming_route(target_stage_number)
		var pending_route_changed: bool = state.get("pending_route", {}) != desired_route
		if pending_route_changed:
			state["pending_route"] = desired_route
			_advance_session_event_sequence()
		if not mode_changed and not pending_route_changed:
			return _routing_response("no_op")
		return _routing_response("accepted", pending_route_changed)

	func request_continue_progression() -> Dictionary:
		continue_progression_calls += 1
		var mode_changed := String(state.get("online_activity_mode", "")) != "progression"
		if mode_changed:
			state["online_activity_mode"] = "progression"
			_advance_session_event_sequence()
		var desired_route := {
			"kind": "progression",
			"target_stage_number": int(state.get("highest_cleared_stage", 0)) + 1,
			"return_farming_stage_number": int(
				state.get("highest_stable_normal_stage", 0)
			),
		}
		var pending_route_changed: bool = state.get("pending_route", {}) != desired_route
		if pending_route_changed:
			state["pending_route"] = desired_route
			_advance_session_event_sequence()
		if not mode_changed and not pending_route_changed:
			return _routing_response("no_op")
		return _routing_response("accepted", pending_route_changed)

	func _routing_response(
		status: String,
		pending_route_changed: bool = false,
	) -> Dictionary:
		var response := {
			"status": status,
			"accepted": status in ["accepted", "no_op"],
			"gameplay_rejection": false,
			"technical_failure": false,
			"idempotent": status == "no_op",
			"error": "",
			"pending_route_changed": pending_route_changed,
			"pending_route": (state.get("pending_route", {}) as Dictionary).duplicate(true),
		}
		last_routing_response = response.duplicate(true)
		return response

	func _farming_route(target_stage_number: int) -> Dictionary:
		return {
			"kind": "farming",
			"target_stage_number": target_stage_number,
			"return_farming_stage_number": 0,
		}

	func _advance_session_event_sequence() -> void:
		state["session_event_sequence"] = int(
			state.get("session_event_sequence", 0)
		) + 1

	func evaluate_breakthrough() -> Dictionary:
		evaluate_breakthrough_calls += 1
		return evaluation.duplicate(true)

	func request_breakthrough() -> Dictionary:
		request_breakthrough_calls += 1
		if not request_response.is_empty():
			if bool(request_response.get("pending", false)):
				state["pending_breakthrough"] = {"requested": true}
			var result_value: Variant = request_response.get("result", {})
			if typeof(result_value) == TYPE_DICTIONARY and not (
				result_value as Dictionary
			).is_empty():
				state["last_breakthrough_result"] = (
					result_value as Dictionary
				).duplicate(true)
			return request_response.duplicate(true)
		return {
			"accepted": false,
			"pending": false,
			"immediate": false,
			"idempotent": false,
			"evaluation": {},
			"result": {},
		}

	func can_request_profession_change() -> bool:
		var phase_id := String(state.get("phase", ""))
		if phase_id == "technical_stop":
			return false
		if phase_id == "battle":
			var enemy: Dictionary = combat_state.get("enemy", {})
			return String(enemy.get("enemy_type_id", "")) in ["normal", "elite"]
		return phase_id in ["idle", "intermission", "revive"]

	func request_profession_change(profession_id: String) -> bool:
		profession_change_calls += 1
		last_profession_change_id = profession_id
		if not can_request_profession_change() or character_state == null:
			return false
		if String(character_state.get("profession_id")) == profession_id:
			return false
		return bool(character_state.call("switch_profession", profession_id))

	func get_state() -> Dictionary:
		return state.duplicate(true)

	func get_current_combat_state() -> Dictionary:
		return combat_state.duplicate(true)

	func drain_pending_combat_events() -> Array[Dictionary]:
		combat_event_drain_calls += 1
		var drained: Array[Dictionary] = []
		for envelope in pending_envelopes:
			drained.append(envelope.duplicate(true))
		pending_envelopes.clear()
		return drained

	func get_session_events_since(sequence_exclusive: int) -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for event in session_events:
			if int(event.get("sequence", 0)) > sequence_exclusive:
				result.append(event.duplicate(true))
		return result

	static func _sample_combat_state() -> Dictionary:
		return {
			"simulation_time": 1.5,
			"player": {
				"max_hp": 120.0,
				"current_hp": 92.0,
				"profession_id": "warrior",
				"profession_level": 1,
			},
			"enemy": {
				"stage_number": 1,
				"enemy_type_id": "normal",
				"max_hp": 100.0,
				"current_hp": 25.0,
			},
			"metrics": {
				"player_basic_attack_count": 3,
				"skill_cast_count": 1,
				"critical_hit_count": 2,
			},
			"skill": {
				"id": "warrior_heavy_slash",
				"profession_id": "warrior",
			},
			"battle_status": "running",
		}

	static func _envelope(
		battle_serial: int,
		stage_number: int,
		event_type: String,
		payload: Dictionary = {}
	) -> Dictionary:
		return {
			"stream_sequence": battle_serial,
			"battle_serial": battle_serial,
			"stage_number": stage_number,
			"battle_seed": battle_serial * 100,
			"combat_sequence": 1,
			"event": {
				"sequence": 1,
				"sim_time": 0.0,
				"type": event_type,
				"source_id": "",
				"target_id": "",
				"payload": payload.duplicate(true),
			},
		}


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in [
		"core_stats",
		"progression",
		"reward_policy",
		"resources",
		"equipment_slots",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
		"boss_mechanics",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_main_scene = load(MAIN_SCENE_PATH)
	_test_project_main_scene_and_scene_structure()
	_test_real_main_controller_initialization_smoke()
	_test_real_main_profession_switch_integration()
	_test_reward_growth_and_max_feedback()
	_test_breakthrough_ui_states_are_data_driven_and_localized()
	_test_breakthrough_actions_and_event_feedback()
	_test_phase_hp_statistics_and_boss_hint_refresh()
	_test_boss_mechanic_projection_and_stale_cleanup()
	_test_buttons_only_forward_to_session_api()
	_test_profession_options_use_config_ids_and_forward_to_session()
	_test_profession_controls_follow_session_rules_and_preserve_snapshot()
	_test_process_drains_cross_battle_bridge()
	_test_visible_combat_log_is_bounded()
	_test_instant_kill_dps_sentinel()


func prepare_m8_farming_ui_tests() -> bool:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return false
	for config_id in [
		"core_stats",
		"progression",
		"reward_policy",
		"resources",
		"equipment_slots",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_main_scene = load(MAIN_SCENE_PATH)
	return _main_scene != null


func test_m8_farming_scene_and_new_game() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	assert_true(main.find_child("FarmingPanel", true, false) is PanelContainer, "M8-04 has a separate Farming panel")
	assert_true(_label(main, "ProgressionTargetValue") != null, "M8-04 has progression target")
	assert_true(_label(main, "CurrentFarmingValue") != null, "M8-04 has current farming target")
	assert_true(_option(main, "FarmingStageOption") != null, "M8-04 has farming selector")
	assert_true(_button(main, "GoFarmingButton") != null, "M8-04 has go farming action")
	assert_true(_button(main, "ContinueChallengeButton") != null, "M8-04 has continue progression action")
	assert_true(_label(main, "FarmingHint") != null, "M8-04 has farming feedback")
	assert_equal(_label(main, "ProgressionTargetValue").text, "推进目标：第 1 关 · 普通敌人", "new game derives Stage 1 progression target")
	assert_equal(_label(main, "CurrentFarmingValue").text, "当前挂机：自动（暂无已通关普通关）", "new game reports no cleared Normal")
	assert_equal(_option(main, "FarmingStageOption").item_count, 1, "new game selector has no illegal Stage")
	assert_equal(int(_option(main, "FarmingStageOption").get_item_metadata(0)), 0, "automatic option stores zero metadata")
	assert_true(_button(main, "GoFarmingButton").disabled, "new game cannot go farming")
	assert_equal(_button(main, "ContinueChallengeButton").text, "继续推进", "product UI says continue progression")
	_free_main(main)


func test_m8_farming_targets_and_filtered_options() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake = fixture["fake"]
	_set_fake_farming_state(fake, 10, 8, 0, "progression", false, 11)
	main.refresh_from_session()
	assert_equal(_label(main, "ProgressionTargetValue").text, "推进目标：第 11 关 · 普通敌人", "progression target uses highest cleared plus one")
	assert_equal(_label(main, "CurrentFarmingValue").text, "当前挂机：自动最高稳定普通关（第 8 关）", "automatic farming displays stable Normal")
	var option := _option(main, "FarmingStageOption")
	var listed := _option_stage_numbers(option)
	assert_equal(listed[0], 0, "filtered list starts with automatic")
	var stage_repository = main.get("_stage_repository")
	for stage_number in listed:
		if stage_number == 0:
			continue
		var stage: Dictionary = stage_repository.get_stage(stage_number)
		assert_true(stage_number <= 10, "selector excludes uncleared Stage %d" % stage_number)
		assert_equal(String(stage.get("enemy_type_id", "")), "normal", "selector includes only Normal Stage %d" % stage_number)
	for excluded in [9, 10, 11]:
		assert_false(listed.has(excluded), "selector excludes Elite, Boss, or uncleared Stage %d" % excluded)
	var cached_options: Array = main.get("_farming_option_stage_numbers").duplicate()
	main.refresh_from_session()
	assert_equal(main.get("_farming_option_stage_numbers"), cached_options, "unchanged refresh keeps the same option signature")
	fake.state["selected_farming_stage_number"] = 7
	main.refresh_from_session()
	assert_contains(_label(main, "CurrentFarmingValue").text, "第 7 关", "explicit selection displays Stage 7")
	assert_false(_label(main, "CurrentFarmingValue").text.contains("第 8 关"), "explicit selection wins over stable Stage 8")
	assert_equal(int(option.get_item_metadata(option.selected)), 7, "selector tracks explicit metadata")
	_free_main(main)


func test_m8_farming_requests_use_session_api_and_preserve_combat() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake = fixture["fake"]
	_set_fake_farming_state(fake, 10, 8, 0, "progression", false, 11)
	main.refresh_from_session()
	var option := _option(main, "FarmingStageOption")
	var stage_seven_index := _option_index_for_stage(option, 7)
	assert_true(stage_seven_index >= 0, "cleared Normal Stage 7 is selectable")
	option.select(stage_seven_index)
	option.emit_signal("item_selected", stage_seven_index)
	assert_equal(fake.farming_selection_calls, 1, "selection calls formal Session API once")
	assert_equal(fake.last_farming_selection, 7, "selection forwards Stage metadata")
	assert_equal(fake.state["current_stage_number"], 11, "selection does not rewrite runtime Stage")
	assert_contains(_label(main, "FarmingHint").text, "挂机目标已更新", "accepted selection has light feedback")

	fake.state["phase"] = "battle"
	fake.combat_state = FakeSessionController._sample_combat_state()
	var combat_before: Dictionary = fake.combat_state.duplicate(true)
	main.refresh_from_session()
	_button(main, "GoFarmingButton").emit_signal("pressed")
	assert_equal(fake.go_farming_calls, 1, "go farming calls formal Session API once")
	assert_equal(fake.combat_state, combat_before, "go farming does not modify active combat snapshot")
	assert_contains(_label(main, "FarmingHint").text, "本场结束后生效", "active go farming reports next-encounter timing")

	_button(main, "ContinueChallengeButton").emit_signal("pressed")
	assert_equal(fake.continue_progression_calls, 1, "continue calls formal progression API once")
	assert_equal(fake.continue_calls, 0, "formal UI never calls legacy continue_challenge")
	assert_equal(fake.combat_state, combat_before, "continue progression does not modify active combat snapshot")
	assert_contains(_label(main, "FarmingHint").text, "本场结束后生效", "active continue reports next-encounter timing")
	_free_main(main)


func test_m8_farming_feedback_lifecycle() -> void:
	var farming_fixture := _new_fake_main()
	var farming_main = farming_fixture["main"]
	var farming_fake = farming_fixture["fake"]
	_set_fake_farming_state(
		farming_fake, 10, 8, 7, "farming", false, 7
	)
	farming_fake.state["phase"] = "battle"
	farming_fake.combat_state = FakeSessionController._sample_combat_state()
	var farming_combat_before: Dictionary = farming_fake.combat_state.duplicate(true)
	farming_main.refresh_from_session()
	var farming_option := _option(farming_main, "FarmingStageOption")
	var stage_eight_index := _option_index_for_stage(farming_option, 8)
	assert_true(stage_eight_index >= 0, "farming mode can select another cleared Normal")
	farming_option.select(stage_eight_index)
	farming_option.emit_signal("item_selected", stage_eight_index)
	assert_equal(farming_fake.farming_selection_calls, 1, "farming selection uses formal request")
	assert_true(bool(farming_fake.last_routing_response["accepted"]), "farming selection is accepted")
	assert_true(bool(farming_fake.last_routing_response["pending_route_changed"]), "farming selection reports changed pending route")
	assert_equal(farming_fake.state["pending_route"]["target_stage_number"], 8, "farming selection replaces pending farming route")
	assert_contains(_label(farming_main, "FarmingHint").text, "挂机目标已更新，本场结束后生效", "changed pending route reports next-encounter timing")
	assert_equal(farming_fake.combat_state, farming_combat_before, "selection leaves active combat unchanged")
	farming_main.refresh_from_session()
	assert_contains(_label(farming_main, "FarmingHint").text, "本场结束后生效", "request feedback survives its immediate refresh")
	_free_main(farming_main)

	var progression_fixture := _new_fake_main()
	var progression_main = progression_fixture["main"]
	var progression_fake = progression_fixture["fake"]
	_set_fake_farming_state(
		progression_fake, 10, 8, 0, "progression", false, 8
	)
	progression_fake.state["phase"] = "battle"
	progression_fake.combat_state = FakeSessionController._sample_combat_state()
	var progression_combat_before: Dictionary = (
		progression_fake.combat_state.duplicate(true)
	)
	progression_main.refresh_from_session()
	var progression_option := _option(progression_main, "FarmingStageOption")
	var stage_seven_index := _option_index_for_stage(progression_option, 7)
	progression_option.select(stage_seven_index)
	progression_option.emit_signal("item_selected", stage_seven_index)
	assert_true(bool(progression_fake.last_routing_response["accepted"]), "preference-only selection is accepted")
	assert_false(bool(progression_fake.last_routing_response["pending_route_changed"]), "preference-only selection reports no pending route change")
	assert_true(progression_fake.state["pending_route"].is_empty(), "progression selection changes preference without pending route")
	assert_contains(_label(progression_main, "FarmingHint").text, "挂机目标已更新", "preference-only selection reports normal feedback")
	assert_false(_label(progression_main, "FarmingHint").text.contains("本场结束后生效"), "preference-only selection does not claim a route")
	assert_equal(progression_fake.combat_state, progression_combat_before, "preference-only selection preserves combat")

	_button(progression_main, "GoFarmingButton").emit_signal("pressed")
	assert_contains(_label(progression_main, "FarmingHint").text, "本场结束后生效", "active go farming reports pending route")
	progression_fake.state["pending_route"] = {}
	progression_fake._advance_session_event_sequence()
	progression_main.refresh_from_session()
	assert_false(_label(progression_main, "FarmingHint").text.contains("本场结束后生效"), "consumed go farming route clears stale feedback")

	_button(progression_main, "ContinueChallengeButton").emit_signal("pressed")
	assert_contains(_label(progression_main, "FarmingHint").text, "本场结束后生效", "active continue progression reports pending route")
	progression_fake.state["pending_route"] = {}
	progression_fake._advance_session_event_sequence()
	progression_main.refresh_from_session()
	assert_false(_label(progression_main, "FarmingHint").text.contains("本场结束后生效"), "consumed progression route clears stale feedback")
	assert_equal(progression_fake.combat_state, progression_combat_before, "routing feedback lifecycle never mutates combat")
	_free_main(progression_main)

	var defeat_fixture := _new_fake_main()
	var defeat_main = defeat_fixture["main"]
	var defeat_fake = defeat_fixture["fake"]
	_set_fake_farming_state(defeat_fake, 10, 8, 0, "progression", false, 8)
	defeat_main.refresh_from_session()
	var defeat_option := _option(defeat_main, "FarmingStageOption")
	var defeat_stage_index := _option_index_for_stage(defeat_option, 7)
	defeat_option.select(defeat_stage_index)
	defeat_option.emit_signal("item_selected", defeat_stage_index)
	assert_contains(_label(defeat_main, "FarmingHint").text, "挂机目标已更新", "action feedback is initially visible")
	defeat_fake.state["phase"] = "revive"
	defeat_fake.state["last_combat_result"] = {"outcome": "defeat"}
	defeat_fake._advance_session_event_sequence()
	defeat_main.refresh_from_session()
	assert_contains(_label(defeat_main, "FarmingHint").text, "推进受阻，可选择已通关普通关挂机获得成长", "new progression defeat replaces stale action feedback")
	assert_false(_label(defeat_main, "FarmingHint").text.contains("挂机目标已更新"), "old action feedback does not mask defeat advice")
	assert_equal(defeat_fake.go_farming_calls, 0, "defeat advice does not auto-route")
	_free_main(defeat_main)


func test_m8_farming_defeat_hint_and_progression_complete() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake = fixture["fake"]
	for stage_number in [8, 9]:
		_set_fake_farming_state(fake, 10, 8, 0, "progression", false, stage_number)
		fake.state["phase"] = "revive"
		fake.state["last_combat_result"] = {"outcome": "defeat"}
		main.set("_farming_feedback_text", "")
		main.refresh_from_session()
		assert_contains(_label(main, "FarmingHint").text, "可选择已通关普通关挂机", "Normal or Elite defeat suggests farming")
	assert_equal(fake.go_farming_calls, 0, "defeat hint never auto-routes to farming")

	_set_fake_farming_state(fake, 50, 48, 0, "progression", true, 50)
	fake.state["phase"] = "battle"
	fake.state["last_combat_result"] = {}
	main.set("_farming_feedback_text", "")
	main.refresh_from_session()
	assert_equal(_label(main, "ProgressionTargetValue").text, "推进目标：已完成（第 50 关）", "completed progression names final Stage")
	assert_false(_label(main, "ProgressionTargetValue").text.contains("51"), "completed progression never creates Stage 51")
	assert_true(_button(main, "ContinueChallengeButton").disabled, "completed progression disables continue")
	assert_equal(_button(main, "ContinueChallengeButton").text, "继续推进", "completed state keeps formal product wording")
	_free_main(main)


func prepare_m8_client_settings_tests() -> bool:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return false
	for config_id in [
		"core_stats",
		"progression",
		"reward_policy",
		"resources",
		"equipment_slots",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_main_scene = load(MAIN_SCENE_PATH)
	return _main_scene != null


func test_m8_client_settings_startup_and_fps_runtime() -> void:
	var default_fixture := _new_fake_main()
	var default_main = default_fixture["main"]
	var default_runtime = default_fixture["presentation_runtime"]
	assert_equal(
		default_main.get_client_settings_snapshot(),
		ClientSettingsServiceScript.default_snapshot(),
		"Main startup uses the single complete Client Settings defaults",
	)
	assert_equal(default_runtime.applied_fps, [60], "Main startup applies default 60 FPS")
	_free_main(default_main)

	var valid_path := _m8_client_settings_path("valid_startup")
	var valid_config := ConfigFile.new()
	valid_config.set_value("presentation", "office_mode_enabled", true)
	valid_config.set_value("presentation", "target_presentation_fps", 10)
	valid_config.set_value("presentation", "static_presentation_enabled", true)
	assert_equal(valid_config.save(valid_path), OK, "valid Main settings fixture saves")
	var valid_runtime := FakePresentationRuntime.new()
	var valid_fixture := _new_fake_main(
		{
			"client_settings_service": ClientSettingsServiceScript.new(valid_path),
			"presentation_runtime": valid_runtime,
		}
	)
	var valid_main = valid_fixture["main"]
	assert_true(valid_main.is_runtime_ready(), "valid Client Settings keep gameplay runtime ready")
	assert_equal(valid_runtime.applied_fps, [10], "Main startup applies loaded 10 FPS")
	assert_equal(
		valid_main.get_client_settings_snapshot(),
		{
			"office_mode_enabled": true,
			"target_presentation_fps": 10,
			"static_presentation_enabled": true,
		},
		"Main exposes the loaded formal settings snapshot",
	)
	_free_main(valid_main)
	_remove_m8_client_settings_file(valid_path)

	var corrupt_path := _m8_client_settings_path("corrupt_startup")
	_write_m8_client_settings_raw(corrupt_path, "[presentation\noffice=true")
	var fallback_runtime := FakePresentationRuntime.new()
	var fallback_fixture := _new_fake_main(
		{
			"client_settings_service": ClientSettingsServiceScript.new(corrupt_path),
			"presentation_runtime": fallback_runtime,
		}
	)
	var fallback_main = fallback_fixture["main"]
	assert_true(fallback_main.is_runtime_ready(), "corrupt Client Settings never fail gameplay startup")
	assert_equal(fallback_runtime.applied_fps, [60], "corrupt settings apply safe default FPS")
	assert_equal(fallback_main.get_client_settings_snapshot(), ClientSettingsServiceScript.default_snapshot(), "corrupt settings fall back as a complete group")
	assert_false(fallback_main.get_client_settings_error().is_empty(), "corrupt settings expose a non-fatal Client Settings error")
	_free_main(fallback_main)
	_remove_m8_client_settings_file(corrupt_path)


func test_m8_client_settings_f10_and_gameplay_isolation() -> void:
	var settings_path := _m8_client_settings_path("f10")
	var runtime := FakePresentationRuntime.new()
	var fixture := _new_fake_main(
		{
			"client_settings_service": ClientSettingsServiceScript.new(settings_path),
			"presentation_runtime": runtime,
		}
	)
	var main = fixture["main"]
	var fake = fixture["fake"]
	var state_before: Dictionary = fake.get_state()
	var dirty_before: bool = main.is_save_dirty()
	main._unhandled_key_input(_f10_event(true, false))
	var snapshot: Dictionary = main.get_client_settings_snapshot()
	assert_true(bool(snapshot["office_mode_enabled"]), "F10 press toggles office mode once")
	assert_equal(snapshot["target_presentation_fps"], 60, "F10 preserves target FPS")
	assert_false(bool(snapshot["static_presentation_enabled"]), "F10 preserves static presentation")
	assert_true(FileAccess.file_exists(settings_path), "F10 writes the independent settings file")
	main._unhandled_key_input(_f10_event(true, true))
	assert_true(bool(main.get_client_settings_snapshot()["office_mode_enabled"]), "F10 echo does not toggle")
	main._unhandled_key_input(_f10_event(false, false))
	assert_true(bool(main.get_client_settings_snapshot()["office_mode_enabled"]), "F10 release does not toggle")
	var reloaded = ClientSettingsServiceScript.new(settings_path)
	assert_true(bool(reloaded.load().get("success", false)), "F10 settings file reloads")
	assert_true(reloaded.get_office_mode_enabled(), "F10 persisted office mode independently")
	assert_equal(fake.get_state(), state_before, "F10 changes no gameplay Session state")
	assert_equal(fake.pause_calls, 0, "F10 does not pause Session")
	assert_equal(fake.go_farming_calls, 0, "F10 does not call farming routing")
	assert_equal(fake.continue_progression_calls, 0, "F10 does not call progression routing")
	assert_equal(fake.farming_selection_calls, 0, "F10 does not change farming selection")
	assert_equal(main.is_save_dirty(), dirty_before, "F10 does not mark gameplay Save dirty")
	assert_equal(runtime.applied_fps, [60], "F10 does not reapply or overwrite FPS")
	_free_main(main)
	_remove_m8_client_settings_file(settings_path)


func test_m8_client_settings_runtime_controls_and_save_failure() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake = fixture["fake"]
	var runtime = fixture["presentation_runtime"]
	var gameplay_state_before: Dictionary = fake.get_state()
	var dirty_before: bool = main.is_save_dirty()
	assert_true(bool(main.set_target_presentation_fps(30).get("accepted", false)), "30 FPS request is accepted")
	assert_true(bool(main.set_target_presentation_fps(10).get("accepted", false)), "10 FPS request is accepted")
	var invalid_result: Dictionary = main.set_target_presentation_fps(20)
	assert_false(bool(invalid_result.get("accepted", true)), "invalid Main FPS request is rejected")
	assert_equal(runtime.applied_fps, [60, 30, 10], "FPS adapter receives only 60 / 30 / 10")
	assert_equal(main.get_client_settings_snapshot()["target_presentation_fps"], 10, "invalid FPS preserves the effective frame cap")

	assert_true(bool(main.set_static_presentation_enabled(true).get("accepted", false)), "static presentation request is accepted")
	main._process(0.125)
	assert_equal(fake.advance_calls, 1, "static presentation does not skip Session.advance")
	assert_approx(fake.last_advance_delta, 0.125, "static presentation forwards exact frame delta")
	assert_true(bool(main.toggle_office_mode().get("accepted", false)), "office mode toggle is accepted")
	main._process(0.2)
	assert_equal(fake.advance_calls, 2, "office mode does not skip Session.advance")
	assert_approx(fake.last_advance_delta, 0.2, "office mode forwards exact frame delta")
	assert_equal(fake.get_state(), gameplay_state_before, "presentation setters change no gameplay state")
	assert_equal(main.is_save_dirty(), dirty_before, "presentation setters do not mark gameplay Save dirty")
	_free_main(main)

	var failing_path := "%s/missing_parent/settings.cfg" % _m8_client_settings_path("failure_dir")
	var failing_runtime := FakePresentationRuntime.new()
	var failing_fixture := _new_fake_main(
		{
			"client_settings_service": ClientSettingsServiceScript.new(failing_path),
			"presentation_runtime": failing_runtime,
		}
	)
	var failing_main = failing_fixture["main"]
	var failing_fake = failing_fixture["fake"]
	var persistence_before: bool = bool(failing_main.get("_persistence_enabled"))
	var failure_dirty_before: bool = failing_main.is_save_dirty()
	var failure_result: Dictionary = failing_main.toggle_office_mode()
	assert_true(bool(failure_result.get("accepted", false)), "save failure keeps presentation change accepted")
	assert_false(bool(failure_result.get("persisted", true)), "Main reports Client Settings persistence failure")
	assert_true(bool(failing_main.get_client_settings_snapshot()["office_mode_enabled"]), "save failure keeps runtime office mode active")
	assert_false(failing_main.get_client_settings_error().is_empty(), "save failure remains a non-fatal Client Settings error")
	assert_true(failing_main.is_runtime_ready(), "Client Settings save failure keeps gameplay runtime ready")
	assert_equal(bool(failing_main.get("_persistence_enabled")), persistence_before, "Client Settings failure does not disable gameplay persistence")
	assert_equal(failing_main.is_save_dirty(), failure_dirty_before, "Client Settings failure does not dirty gameplay Save")
	failing_main._process(0.15)
	assert_equal(failing_fake.advance_calls, 1, "gameplay simulation continues after settings save failure")
	assert_approx(failing_fake.last_advance_delta, 0.15, "save failure preserves exact Session delta")
	assert_false(FileAccess.file_exists(failing_path), "failed Client Settings save creates no file")
	_free_main(failing_main)
	_remove_m8_client_settings_file(failing_path)


func prepare_m8_office_ui_tests() -> bool:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return false
	for config_id in [
		"core_stats",
		"progression",
		"reward_policy",
		"resources",
		"equipment_slots",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_main_scene = load(MAIN_SCENE_PATH)
	return _main_scene != null


func prepare_m8_presentation_scheduler_tests() -> bool:
	return prepare_m8_office_ui_tests()


func prepare_post_m8_layout_hotfix_tests() -> bool:
	return prepare_m8_office_ui_tests()


func test_post_m8_layout_scene_contract_is_compact_and_expandable() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	assert_true(
		main.get_node_or_null("MainMargin/RootVBox/Title") == null,
		"Post-M8 layout removes the redundant Main page title",
	)
	var main_margin := main.get_node("MainMargin") as MarginContainer
	var root_vbox := main.get_node("MainMargin/RootVBox") as VBoxContainer
	assert_equal(
		main_margin.get_theme_constant("margin_top"),
		8,
		"formal Main top margin is compact",
	)
	assert_equal(
		main_margin.get_theme_constant("margin_bottom"),
		8,
		"formal Main bottom margin is compact",
	)
	assert_equal(
		root_vbox.get_theme_constant("separation"),
		6,
		"formal RootVBox separation is compact",
	)

	var combat_log := main.get_node("%CombatLog") as RichTextLabel
	assert_approx(
		combat_log.custom_minimum_size.y,
		120.0,
		"CombatLog freezes the 720p minimum at 120 pixels",
	)
	assert_true(
		combat_log.get_combined_minimum_size().y < 250.0,
		"CombatLog minimum is materially below the historical 250 pixels",
	)
	assert_true(
		(combat_log.size_flags_vertical & Control.SIZE_FILL) != 0,
		"CombatLog retains vertical fill",
	)
	assert_true(
		(combat_log.size_flags_vertical & Control.SIZE_EXPAND) != 0,
		"CombatLog retains vertical expand",
	)
	var player_scroll := main.get_node("%PlayerScroll") as ScrollContainer
	var stats_scroll := main.get_node("%StatsScroll") as ScrollContainer
	for scroll in [player_scroll, stats_scroll]:
		assert_true(scroll != null, "side panel owns an internal ScrollContainer")
		assert_equal(
			scroll.horizontal_scroll_mode,
			ScrollContainer.SCROLL_MODE_DISABLED,
			"side panel disables horizontal scrolling",
		)
		assert_equal(
			scroll.vertical_scroll_mode,
			ScrollContainer.SCROLL_MODE_AUTO,
			"side panel enables automatic vertical scrolling",
		)
		assert_true(
			(scroll.size_flags_vertical & Control.SIZE_EXPAND) != 0,
			"side panel scroll expands vertically",
		)
	assert_equal(
		main.get_node("%LastRewardValue").get_parent().get_parent().get_parent(),
		player_scroll,
		"Player content is contained by PlayerScroll",
	)
	assert_equal(
		main.get_node("%BreakthroughBlockersValue").get_parent().get_parent().get_parent(),
		stats_scroll,
		"Stats content is contained by StatsScroll",
	)

	var farming_summary := main.get_node(
		"MainMargin/RootVBox/FarmingPanel/FarmingMargin/FarmingHBox/FarmingVBox/FarmingSummary"
	) as HBoxContainer
	assert_true(
		farming_summary is HBoxContainer,
		"farming targets share one compact summary row",
	)
	for node_name in [
		"ProgressionTargetValue",
		"CurrentFarmingValue",
		"FarmingStageOption",
		"GoFarmingButton",
		"ContinueChallengeButton",
	]:
		assert_true(
			main.find_child(node_name, true, false) != null,
			"Post-M8 layout retains %s" % node_name,
		)
	assert_equal(
		_label(main, "ProgressionTargetValue").get_parent(),
		farming_summary,
		"progression target remains unique truth in FarmingSummary",
	)
	assert_equal(
		_label(main, "CurrentFarmingValue").get_parent(),
		farming_summary,
		"current farming target remains unique truth in FarmingSummary",
	)
	_free_main(main)


func test_post_m8_project_stretch_contract_uses_expand() -> void:
	assert_equal(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		1600,
		"formal default logical viewport width remains 1600",
	)
	assert_equal(
		ProjectSettings.get_setting("display/window/size/viewport_height"),
		900,
		"formal default logical viewport height remains 900",
	)
	assert_equal(
		ProjectSettings.get_setting("display/window/stretch/mode"),
		"canvas_items",
		"responsive layout retains canvas_items stretch mode",
	)
	assert_equal(
		ProjectSettings.get_setting("display/window/stretch/aspect"),
		"expand",
		"responsive layout expands logical space with the window aspect",
	)


func test_post_m8_long_player_text_scrolls_inside_1280x720() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"] as Control
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	var content := main.find_child("Content", true, false) as Control
	var player_panel := main.find_child("PlayerPanel", true, false) as Control
	var player_scroll := main.get_node("%PlayerScroll") as ScrollContainer
	var player_vbox := main.find_child("PlayerVBox", true, false) as VBoxContainer
	var baseline_content_height := content.size.y
	var baseline_panel_height := player_panel.size.y
	_label(main, "LastRewardValue").text = _post_m8_long_lines("奖励结算", 8)
	_label(main, "GrowthFeedbackValue").text = _post_m8_long_lines("成长反馈", 8)
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	assert_true(
		player_vbox.get_combined_minimum_size().y > player_scroll.size.y,
		"long reward and growth text exceeds the PlayerScroll viewport",
	)
	var player_scrollbar := player_scroll.get_v_scroll_bar()
	assert_true(
		player_scrollbar.max_value > player_scrollbar.page,
		"PlayerScroll exposes a usable vertical scroll range",
	)
	print(
		"Post-M8 responsive Player 720: Content=%.1f Scroll=%.1f ChildMin=%.1f Range=%.1f/%.1f"
		% [
			content.size.y,
			player_scroll.size.y,
			player_vbox.get_combined_minimum_size().y,
			player_scrollbar.max_value,
			player_scrollbar.page,
		]
	)
	assert_approx(
		content.size.y,
		baseline_content_height,
		"long Player text does not increase Content height",
	)
	assert_approx(
		player_panel.size.y,
		baseline_panel_height,
		"long Player text remains bounded by PlayerPanel",
	)
	_assert_post_m8_core_layout_inside(main)
	_free_main(main)


func test_post_m8_long_stats_text_scrolls_inside_1280x720() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"] as Control
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	var content := main.find_child("Content", true, false) as Control
	var stats_panel := main.find_child("StatsPanel", true, false) as Control
	var stats_scroll := main.get_node("%StatsScroll") as ScrollContainer
	var stats_vbox := main.find_child("StatsVBox", true, false) as VBoxContainer
	var baseline_content_height := content.size.y
	var baseline_panel_height := stats_panel.size.y
	_label(main, "BreakthroughMaterialsValue").text = _post_m8_long_lines(
		"突破材料", 6
	)
	_label(main, "BreakthroughBlockersValue").text = _post_m8_long_lines(
		"突破条件", 6
	)
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	assert_true(
		stats_vbox.get_combined_minimum_size().y > stats_scroll.size.y,
		"long breakthrough text exceeds the StatsScroll viewport",
	)
	var stats_scrollbar := stats_scroll.get_v_scroll_bar()
	assert_true(
		stats_scrollbar.max_value > stats_scrollbar.page,
		"StatsScroll exposes a usable vertical scroll range",
	)
	print(
		"Post-M8 responsive Stats 720: Content=%.1f Scroll=%.1f ChildMin=%.1f Range=%.1f/%.1f"
		% [
			content.size.y,
			stats_scroll.size.y,
			stats_vbox.get_combined_minimum_size().y,
			stats_scrollbar.max_value,
			stats_scrollbar.page,
		]
	)
	assert_approx(
		content.size.y,
		baseline_content_height,
		"long Stats text does not increase Content height",
	)
	assert_approx(
		stats_panel.size.y,
		baseline_panel_height,
		"long Stats text remains bounded by StatsPanel",
	)
	_assert_post_m8_core_layout_inside(main)
	_free_main(main)


func test_post_m8_normal_layout_fits_formal_1280x720() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"] as Control
	var fake = fixture["fake"]
	_set_fake_farming_state(fake, 10, 8, 7, "progression", false, 11)
	fake.state["phase"] = "battle"
	fake.state["is_paused"] = false
	fake.combat_state = FakeSessionController._sample_combat_state()
	fake.combat_state["enemy"]["stage_number"] = 11
	main.refresh_from_session()
	await _settle_post_m8_layout(main, Vector2(1280, 720))

	assert_contains(
		_label(main, "ProgressionTargetValue").text,
		"第 11 关",
		"representative layout has a non-empty progression target",
	)
	assert_contains(
		_label(main, "CurrentFarmingValue").text,
		"第 7 关",
		"representative layout has a non-empty explicit farming target",
	)
	assert_false(
		_label(main, "BreakthroughBlockersValue").text.is_empty(),
		"representative layout includes breakthrough blocker text",
	)

	var main_margin := main.get_node("MainMargin") as MarginContainer
	var root_vbox := main.get_node("MainMargin/RootVBox") as VBoxContainer
	var root_minimum := root_vbox.get_combined_minimum_size()
	var vertical_margins := (
		main_margin.get_theme_constant("margin_top")
		+ main_margin.get_theme_constant("margin_bottom")
	)
	var horizontal_margins := (
		main_margin.get_theme_constant("margin_left")
		+ main_margin.get_theme_constant("margin_right")
	)
	assert_true(
		root_minimum.y + vertical_margins <= 720.0,
		"Normal RootVBox combined minimum plus formal margins fits 720p",
	)
	assert_true(
		root_minimum.x + horizontal_margins <= 1280.0,
		"Normal RootVBox combined minimum plus formal margins fits 1280 width",
	)
	assert_true(
		main_margin.get_combined_minimum_size().y <= 720.0,
		"Normal MainMargin combined minimum fits formal viewport height",
	)
	assert_true(
		main_margin.get_combined_minimum_size().x <= 1280.0,
		"Normal MainMargin combined minimum fits formal viewport width",
	)

	for node_name in [
		"PresentationPanel",
		"Content",
		"FarmingPanel",
		"FarmingStageOption",
		"GoFarmingButton",
		"ContinueChallengeButton",
		"ControlsPanel",
		"StartButton",
		"PauseButton",
		"EquipmentButton",
		"ProfessionOption",
	]:
		_assert_post_m8_control_inside(main, node_name)
	_free_main(main)


func test_post_m8_office_layout_fits_formal_1280x720() -> void:
	var fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{"office_mode_enabled": true}
			),
		}
	)
	var main = fixture["main"] as Control
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	assert_true(
		(main.find_child("OfficePanel", true, false) as Control).visible,
		"Office layout keeps OfficePanel visible",
	)
	for node_name in ["Content", "FarmingPanel", "ControlsPanel"]:
		assert_false(
			(main.find_child(node_name, true, false) as Control).visible,
			"Office layout keeps %s hidden" % node_name,
		)
	var main_margin := main.get_node("MainMargin") as MarginContainer
	assert_true(
		main_margin.get_combined_minimum_size().y <= 720.0,
		"Office MainMargin combined minimum fits formal viewport height",
	)
	assert_true(
		main_margin.get_combined_minimum_size().x <= 1280.0,
		"Office MainMargin combined minimum fits formal viewport width",
	)
	_assert_post_m8_control_inside(main, "PresentationPanel")
	_assert_post_m8_control_inside(main, "OfficePanel")
	_free_main(main)


func test_post_m8_taller_viewports_expand_content_and_combat_log() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"] as Control
	var content := main.find_child("Content", true, false) as Control
	var combat_log := main.get_node("%CombatLog") as RichTextLabel
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	var content_height_720 := content.size.y
	var combat_log_height_720 := combat_log.size.y
	await _settle_post_m8_layout(main, Vector2(1280, 800))
	assert_true(
		content.size.y > content_height_720,
		"1280x800 gives extra height to Content",
	)
	assert_true(
		combat_log.size.y > combat_log_height_720,
		"1280x800 gives extra height to CombatLog",
	)
	var content_height_800 := content.size.y
	var combat_log_height_800 := combat_log.size.y
	await _settle_post_m8_layout(main, Vector2(1280, 900))
	assert_true(
		content.size.y > content_height_800,
		"1280x900 continues expanding Content",
	)
	assert_true(
		combat_log.size.y > combat_log_height_800,
		"1280x900 continues expanding CombatLog",
	)
	var content_height_900 := content.size.y
	var combat_log_height_900 := combat_log.size.y
	await _settle_post_m8_layout(main, Vector2(1920, 1080))
	var content_height_1080 := content.size.y
	var combat_log_height_1080 := combat_log.size.y
	assert_true(
		content.size.y > content_height_900,
		"1920x1080 continues expanding Content",
	)
	assert_true(
		combat_log.size.y > combat_log_height_900,
		"1920x1080 continues expanding CombatLog",
	)
	print(
		"Post-M8 responsive heights: 720=%.1f/%.1f 800=%.1f/%.1f 900=%.1f/%.1f 1080=%.1f/%.1f"
		% [
			content_height_720,
			combat_log_height_720,
			content_height_800,
			combat_log_height_800,
			content_height_900,
			combat_log_height_900,
			content_height_1080,
			combat_log_height_1080,
		]
	)
	_assert_post_m8_control_inside(main, "ControlsPanel")
	_free_main(main)


func test_post_m8_farming_hint_dynamic_geometry_fits_1280x720() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"] as Control
	var fake = fixture["fake"]
	_set_fake_farming_state(fake, 10, 8, 0, "progression", false, 8)
	fake.state["phase"] = "revive"
	fake.state["last_combat_result"] = {"outcome": "defeat"}
	main.set("_farming_feedback_text", "")
	main.refresh_from_session()
	_prime_post_m8_production_startup_row(main)
	assert_true(
		_label(main, "FarmingHint").visible,
		"formal progression defeat exposes FarmingHint",
	)
	assert_contains(
		_label(main, "FarmingHint").text,
		"推进受阻",
		"FarmingHint uses the formal progression-defeat advice",
	)
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	_print_post_m8_layout_metrics("FarmingHint", main)
	_assert_post_m8_dynamic_layout_fits(main, "FarmingHint")
	for node_name in [
		"FarmingPanel",
		"FarmingStageOption",
		"GoFarmingButton",
		"ContinueChallengeButton",
	]:
		_assert_post_m8_control_inside(main, node_name)
	_assert_post_m8_bottom_controls_inside(main)
	_free_main(main)


func test_post_m8_profession_hint_dynamic_geometry_fits_1280x720() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"] as Control
	var option := _option(main, "ProfessionOption")
	var mage_index := _profession_option_index(option, "mage")
	option.select(mage_index)
	option.emit_signal("item_selected", mage_index)
	_prime_post_m8_production_startup_row(main)
	assert_true(
		_label(main, "ProfessionChangeHint").visible,
		"formal profession request exposes ProfessionChangeHint",
	)
	assert_contains(
		_label(main, "ProfessionChangeHint").text,
		"下场战斗生效",
		"profession hint keeps the approved next-encounter wording",
	)
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	_print_post_m8_layout_metrics("ProfessionChangeHint", main)
	_assert_post_m8_dynamic_layout_fits(main, "ProfessionChangeHint")
	_assert_post_m8_bottom_controls_inside(main)
	_free_main(main)


func test_post_m8_bottleneck_hint_dynamic_geometry_fits_1280x720() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"] as Control
	var fake = fixture["fake"]
	var boss_combat := FakeSessionController._sample_combat_state()
	boss_combat["enemy"]["enemy_type_id"] = "boss"
	boss_combat["simulation_time"] = 180.0
	fake.state["phase"] = "battle"
	fake.state["is_paused"] = false
	fake.combat_state = boss_combat
	main.refresh_from_session()
	_prime_post_m8_production_startup_row(main)
	assert_true(
		_label(main, "BottleneckHint").visible,
		"formal long-running Boss condition exposes BottleneckHint",
	)
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	_print_post_m8_layout_metrics("BottleneckHint", main)
	_assert_post_m8_dynamic_layout_fits(main, "BottleneckHint")
	_assert_post_m8_bottom_controls_inside(main)
	_free_main(main)


func test_m10_04_boss_projection_layout_fits_supported_viewports() -> void:
	for viewport_size in [Vector2(1600, 900), Vector2(1280, 720)]:
		var fixture := _new_fake_main()
		var main = fixture["main"] as Control
		var fake = fixture["fake"]
		fake.state["phase"] = "battle"
		fake.state["is_paused"] = false
		fake.state["current_stage_number"] = 40
		fake.combat_state = _formal_boss_combat_state(
			"深渊猎手",
			"abyss_hunter_critical_guard",
			{
				"active": true,
				"phase": "guarded",
				"stacks": 3,
				"effective_def_multiplier": 1.30,
				"incoming_damage_multiplier": 1.0,
			},
		)
		main.refresh_from_session()
		await _settle_post_m8_layout(main, viewport_size)
		var section := main.get_node("%BossMechanicSection") as VBoxContainer
		var combat_log := main.get_node("%CombatLog") as RichTextLabel
		print(
			"M10-04 Boss layout %s: MainMargin=%s RootVBox=%s Section=%s"
			% [
				viewport_size,
				str((main.get_node("MainMargin") as Control).get_combined_minimum_size()),
				str((main.get_node("MainMargin/RootVBox") as Control).get_combined_minimum_size()),
				str(section.get_combined_minimum_size()),
			]
		)
		assert_true(section.visible, "Boss mechanic section is visible at %s" % viewport_size)
		assert_approx(
			combat_log.custom_minimum_size.y,
			72.0,
			"Boss layout retains a usable three-line CombatLog minimum",
		)
		_assert_post_m8_control_inside(main, "BossMechanicSection")
		_assert_post_m8_core_layout_inside(main)
		var battle_panel := main.find_child("BattlePanel", true, false) as Control
		var section_bottom := section.get_global_rect().end.y
		var battle_bottom := battle_panel.get_global_rect().end.y
		assert_true(
			section_bottom <= battle_bottom + 0.01,
			"Boss mechanic section remains inside BattlePanel at %s" % viewport_size,
		)
		assert_true(
			section.get_combined_minimum_size().x <= section.size.x + 0.01,
			"wrapped Boss description does not horizontally clip at %s" % viewport_size,
		)
		_free_main(main)


func test_post_m8_normal_static_major_event_geometry_fits_1280x720() -> void:
	var fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{
					"office_mode_enabled": false,
					"static_presentation_enabled": true,
				}
			),
		}
	)
	var main = fixture["main"] as Control
	var fake = fixture["fake"]
	_prime_post_m8_production_startup_row(main)
	fake.session_events.append(
		_session_event(1, "stage_cleared", {"stage_number": 11})
	)
	fake.state["session_event_sequence"] = 1
	main._process(0.1)
	assert_true(
		_label(main, "StaticMajorEventValue").visible,
		"Normal Static major event exposes the shared surface",
	)
	assert_contains(
		_label(main, "StaticMajorEventValue").text,
		"已通关第 11 关",
		"Normal Static surface uses the formal localized event",
	)
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	_print_post_m8_layout_metrics("StaticMajorEventValue", main)
	_assert_post_m8_dynamic_layout_fits(main, "StaticMajorEventValue")
	for node_name in ["Content", "FarmingPanel", "ControlsPanel"]:
		_assert_post_m8_control_inside(main, node_name)
	_free_main(main)


func test_post_m8_runtime_error_dynamic_geometry_fits_1280x720() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"] as Control
	_prime_post_m8_production_startup_row(main)
	main.call("_record_runtime_error", "布局检查错误")
	assert_true(
		_label(main, "RuntimeError").visible,
		"formal runtime error path exposes RuntimeError",
	)
	assert_contains(
		_label(main, "RuntimeError").text,
		"布局检查错误",
		"runtime geometry uses visible representative error text",
	)
	await _settle_post_m8_layout(main, Vector2(1280, 720))
	_print_post_m8_layout_metrics("RuntimeError", main)
	_assert_post_m8_dynamic_layout_fits(main, "RuntimeError")
	_assert_post_m8_control_inside(main, "FarmingPanel")
	_assert_post_m8_bottom_controls_inside(main)
	_free_main(main)


func test_m8_presentation_scheduler_intervals_and_gameplay_pipeline() -> void:
	var normal_fixture := _new_fake_main()
	var normal_main = normal_fixture["main"]
	var normal_fake = normal_fixture["fake"]
	var normal_refreshes_before: int = normal_fake.evaluate_breakthrough_calls
	var normal_drains_before: int = normal_fake.combat_event_drain_calls
	assert_approx(
		float(normal_main.call("_automatic_presentation_refresh_interval_seconds")),
		0.0,
		"Normal non-static presentation refreshes every frame",
	)
	normal_main._process(0.1)
	normal_main._process(0.1)
	assert_equal(normal_fake.advance_deltas, [0.1, 0.1], "Normal scheduler forwards every original delta")
	assert_equal(normal_fake.evaluate_breakthrough_calls, normal_refreshes_before + 2, "Normal scheduler performs one full refresh per frame")
	assert_equal(normal_fake.combat_event_drain_calls, normal_drains_before + 2, "Normal scheduler drains CombatEvent every frame")
	_free_main(normal_main)

	var office_fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{"office_mode_enabled": true}
			),
		}
	)
	var office_main = office_fixture["main"]
	var office_fake = office_fixture["fake"]
	var office_refreshes_before: int = office_fake.evaluate_breakthrough_calls
	assert_approx(
		float(office_main.call("_automatic_presentation_refresh_interval_seconds")),
		0.5,
		"Office non-static policy uses 0.5 seconds",
	)
	office_main._process(0.25)
	office_main._process(0.24)
	assert_equal(office_fake.evaluate_breakthrough_calls, office_refreshes_before, "Office presentation stays stale below 0.5 seconds")
	office_main._process(0.01)
	assert_equal(office_fake.evaluate_breakthrough_calls, office_refreshes_before + 1, "Office presentation refreshes at 0.5 seconds")
	assert_equal(office_fake.advance_deltas, [0.25, 0.24, 0.01], "Office scheduler advances gameplay on every frame")
	_free_main(office_main)

	var static_fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{"static_presentation_enabled": true}
			),
		}
	)
	var static_main = static_fixture["main"]
	var static_fake = static_fixture["fake"]
	var static_refreshes_before: int = static_fake.evaluate_breakthrough_calls
	assert_approx(
		float(static_main.call("_automatic_presentation_refresh_interval_seconds")),
		2.0,
		"Static policy uses 2.0 seconds",
	)
	static_main._process(1.0)
	static_main._process(0.99)
	assert_equal(static_fake.evaluate_breakthrough_calls, static_refreshes_before, "Static presentation stays stale below 2.0 seconds")
	static_main._process(0.01)
	assert_equal(static_fake.evaluate_breakthrough_calls, static_refreshes_before + 1, "Static presentation refreshes at 2.0 seconds")
	assert_equal(static_fake.advance_deltas, [1.0, 0.99, 0.01], "Static scheduler advances gameplay on every frame")
	_free_main(static_main)

	var combined_fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{
					"office_mode_enabled": true,
					"static_presentation_enabled": true,
				}
			),
		}
	)
	var combined_main = combined_fixture["main"]
	var combined_fake = combined_fixture["fake"]
	var combined_refreshes_before: int = combined_fake.evaluate_breakthrough_calls
	assert_approx(
		float(combined_main.call("_automatic_presentation_refresh_interval_seconds")),
		2.0,
		"Static policy overrides Office policy",
	)
	combined_main._process(0.5)
	assert_equal(combined_fake.evaluate_breakthrough_calls, combined_refreshes_before, "Office plus Static does not refresh at the Office interval")
	combined_main._process(1.5)
	assert_equal(combined_fake.evaluate_breakthrough_calls, combined_refreshes_before + 1, "Office plus Static refreshes at the Static interval")

	var refreshes_before_large_delta: int = combined_fake.evaluate_breakthrough_calls
	var advances_before_large_delta: int = combined_fake.advance_calls
	var drains_before_large_delta: int = combined_fake.combat_event_drain_calls
	combined_main._process(5.0)
	assert_equal(combined_fake.advance_calls, advances_before_large_delta + 1, "large delta advances Session exactly once")
	assert_approx(combined_fake.last_advance_delta, 5.0, "large delta reaches Session unchanged")
	assert_equal(combined_fake.combat_event_drain_calls, drains_before_large_delta + 1, "large delta drains CombatEvent exactly once")
	assert_equal(combined_fake.evaluate_breakthrough_calls, refreshes_before_large_delta + 1, "large delta performs at most one full visual refresh")
	assert_approx(float(combined_main.get("_presentation_refresh_elapsed")), 0.0, "large-delta refresh resets rather than catches up accumulator")

	for target_fps in [30, 10, 60]:
		assert_true(bool(combined_main.set_target_presentation_fps(target_fps).get("accepted", false)), "%d FPS remains a valid presentation setting" % target_fps)
		assert_approx(float(combined_main.call("_automatic_presentation_refresh_interval_seconds")), 2.0, "target FPS does not change Static cadence")
	_free_main(combined_main)


func test_m8_presentation_major_event_bypass_and_breakthrough_schedule() -> void:
	var fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{
					"office_mode_enabled": true,
					"static_presentation_enabled": true,
				}
			),
		}
	)
	var main = fixture["main"]
	var fake = fixture["fake"]
	var dirty_before: bool = main.is_save_dirty()
	var event_cases := [
		["battle_finished", {"outcome": "defeat"}, "本场战斗失败"],
		["stage_cleared", {"stage_number": 11}, "已通关第 11 关"],
		["character_level_changed", {"level_after": 24}, "角色升级至 Lv.24"],
		["breakthrough_succeeded", {}, "突破成功"],
		["boss_fallback_applied", {}, "Boss 连续失败，已返回挂机"],
		["progression_challenge_return_applied", {}, "推进失败，已返回挂机"],
		["technical_stop", {}, "运行遇到技术问题"],
	]
	var sequence := 0
	for event_case in event_cases:
		sequence += 1
		fake.session_events.append(
			_session_event(sequence, String(event_case[0]), event_case[1])
		)
		fake.state["session_event_sequence"] = sequence
		var refreshes_before: int = fake.evaluate_breakthrough_calls
		main._process(0.1)
		assert_equal(fake.evaluate_breakthrough_calls, refreshes_before + 1, "%s bypasses the 2-second interval" % event_case[0])
		assert_contains(_label(main, "OfficeMajorEventValue").text, String(event_case[2]), "%s updates the localized summary in the same frame" % event_case[0])
		assert_approx(float(main.get("_presentation_refresh_elapsed")), 0.0, "major-event refresh resets the automatic accumulator")
	assert_equal(fake.advance_calls, event_cases.size(), "major-event bypass never skips Session.advance")
	assert_equal(fake.session_events.size(), event_cases.size(), "presentation observer never mutates Session events")
	assert_equal(main.is_save_dirty(), dirty_before, "presentation observer never dirties gameplay Save")
	var refreshes_before_runtime_error: int = fake.evaluate_breakthrough_calls
	main.call("_record_runtime_error", "scheduler runtime failure")
	main._process(0.1)
	assert_equal(fake.evaluate_breakthrough_calls, refreshes_before_runtime_error + 1, "Main runtime error forces a same-frame presentation refresh")
	assert_contains(_label(main, "RuntimeError").text, "scheduler runtime failure", "forced refresh keeps Main runtime errors visible")
	var refreshes_before_persistence_error: int = fake.evaluate_breakthrough_calls
	main.call(
		"_record_persistence_error",
		{"error": "scheduler_save_failure", "message": "test"},
	)
	main._process(0.1)
	assert_equal(fake.evaluate_breakthrough_calls, refreshes_before_persistence_error + 1, "Main persistence error forces a same-frame presentation refresh")
	assert_contains(_label(main, "RuntimeError").text, "scheduler_save_failure", "forced refresh keeps persistence errors visible")
	_free_main(main)

	var breakthrough_fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{
					"office_mode_enabled": true,
					"static_presentation_enabled": true,
				}
			),
		}
	)
	var breakthrough_main = breakthrough_fixture["main"]
	var breakthrough_fake = breakthrough_fixture["fake"]
	var character = breakthrough_fixture["character"]
	breakthrough_fake.evaluation = _breakthrough_evaluation(
		character, "minor", 2, "mortal_body", 2, 0, [], {}, []
	)
	breakthrough_main._process(1.9)
	assert_false(_label(breakthrough_main, "OfficeGrowthValue").text.contains("突破已可用"), "Static mode does not full-refresh eligibility early")
	breakthrough_main._process(0.1)
	assert_contains(_label(breakthrough_main, "OfficeGrowthValue").text, "突破已可用", "next scheduled Static refresh exposes breakthrough availability")
	_free_main(breakthrough_main)


func test_m8_static_major_event_surface_visibility_and_shared_truth() -> void:
	var static_fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{
					"office_mode_enabled": false,
					"static_presentation_enabled": true,
				}
			),
		}
	)
	var static_main = static_fixture["main"]
	var static_fake = static_fixture["fake"]
	var static_surface := _label(static_main, "StaticMajorEventValue")
	assert_true(static_surface != null, "Normal Static mode has a shared major-event surface")
	assert_false(static_surface.visible, "shared surface stays hidden until a major event exists")
	static_fake.session_events.append(
		_session_event(1, "stage_cleared", {"stage_number": 11})
	)
	static_fake.state["session_event_sequence"] = 1
	var advances_before: int = static_fake.advance_calls
	var refreshes_before: int = static_fake.evaluate_breakthrough_calls
	static_main._process(0.1)
	assert_equal(static_fake.advance_calls, advances_before + 1, "Normal Static major event keeps Session.advance running")
	assert_approx(static_fake.last_advance_delta, 0.1, "Normal Static major-event frame forwards raw delta")
	assert_equal(static_fake.evaluate_breakthrough_calls, refreshes_before + 1, "Normal Static major event bypasses the 2-second interval")
	assert_true(static_surface.visible, "Normal Static major event is visible in the same frame")
	assert_contains(static_surface.text, "已通关第 11 关", "shared surface displays the localized major-event summary")
	assert_equal(static_main.get("_office_major_event_text"), "已通关第 11 关", "Static surface reuses the existing bounded major-event truth")
	assert_false((static_main.find_child("OfficePanel", true, false) as Control).visible, "Normal Static does not expose the Office panel")
	assert_true((static_main.find_child("Content", true, false) as Control).visible, "Normal Content remains visible in Static mode")
	_free_main(static_main)

	var normal_fixture := _new_fake_main()
	var normal_main = normal_fixture["main"]
	normal_main.set("_office_major_event_text", "既有重大事件")
	normal_main.refresh_from_session()
	assert_false(_label(normal_main, "StaticMajorEventValue").visible, "Normal non-Static keeps the shared surface hidden")
	_free_main(normal_main)

	var office_fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{
					"office_mode_enabled": true,
					"static_presentation_enabled": true,
				}
			),
		}
	)
	var office_main = office_fixture["main"]
	var office_fake = office_fixture["fake"]
	office_fake.session_events.append(
		_session_event(1, "character_level_changed", {"level_after": 24})
	)
	office_fake.state["session_event_sequence"] = 1
	office_main._process(0.1)
	assert_false(_label(office_main, "StaticMajorEventValue").visible, "Office mode hides the shared Static surface")
	assert_true((office_main.find_child("OfficePanel", true, false) as Control).visible, "OfficePanel remains controlled by office mode")
	assert_contains(_label(office_main, "OfficeMajorEventValue").text, "角色升级至 Lv.24", "Office major-event projection remains active without duplicate surfaces")
	_free_main(office_main)


func test_m8_presentation_combat_log_freeze_and_resume() -> void:
	var normal_fixture := _new_fake_main()
	var normal_main = normal_fixture["main"]
	var normal_log := normal_main.find_child("CombatLog", true, false) as RichTextLabel
	normal_main.consume_combat_event_envelopes(
		[FakeSessionController._envelope(1, 1, "normal_visible")]
	)
	assert_equal(normal_main.get_visible_log_lines().size(), 1, "Normal CombatEvent enters the bounded buffer")
	assert_contains(normal_log.text, "normal_visible", "Normal non-static CombatLog redraws immediately")
	assert_false(bool(normal_main.get("_combat_log_visual_dirty")), "Normal redraw clears visual dirty state")
	_free_main(normal_main)

	var office_fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{"office_mode_enabled": true}
			),
		}
	)
	var office_main = office_fixture["main"]
	var office_log := office_main.find_child("CombatLog", true, false) as RichTextLabel
	office_log.text = "旧日志画面"
	var office_events: Array[Dictionary] = []
	for event_index in range(105):
		office_events.append(
			FakeSessionController._envelope(
				1, 1, "office_%d" % event_index
			)
		)
	office_main.consume_combat_event_envelopes(office_events)
	assert_equal(office_main.get_visible_log_lines().size(), 100, "Office CombatLog buffer remains capped at 100")
	assert_equal(office_log.text, "旧日志画面", "Office mode freezes CombatLog visual text")
	assert_true(bool(office_main.get("_combat_log_visual_dirty")), "Office events mark the frozen visual dirty")
	office_main._process(0.5)
	assert_equal(office_log.text, "旧日志画面", "Office scheduled full refresh still does not rewrite hidden CombatLog")
	assert_true(bool(office_main.set_office_mode_enabled(false).get("accepted", false)), "leaving Office mode is accepted")
	assert_contains(office_log.text, "office_104", "returning to Normal flushes the latest bounded buffer once")
	assert_contains(office_main.get_visible_log_lines()[0], "office_5", "resume flush starts from the oldest retained bounded entry")
	assert_false(bool(office_main.get("_combat_log_visual_dirty")), "resume flush clears visual dirty state")
	_free_main(office_main)

	var static_fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{"static_presentation_enabled": true}
			),
		}
	)
	var static_main = static_fixture["main"]
	var static_log := static_main.find_child("CombatLog", true, false) as RichTextLabel
	static_log.text = "静态旧日志"
	static_main.consume_combat_event_envelopes(
		[FakeSessionController._envelope(1, 1, "static_buffered")]
	)
	assert_equal(static_main.get_visible_log_lines().size(), 1, "Static CombatEvent still enters the buffer")
	assert_equal(static_log.text, "静态旧日志", "Static mode freezes CombatLog visual text")
	static_main._process(2.0)
	assert_equal(static_log.text, "静态旧日志", "Static scheduled full refresh does not redraw CombatLog")
	static_main.clear_visible_combat_log()
	assert_true(static_main.get_visible_log_lines().is_empty(), "explicit clear empties the buffer in Static mode")
	assert_equal(static_log.text, "", "explicit clear removes stale visible text in Static mode")
	assert_false(bool(static_main.get("_combat_log_visual_dirty")), "explicit clear clears visual dirty state")
	_free_main(static_main)


func test_m8_presentation_retained_equipment_uses_final_ownership() -> void:
	var fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{
					"office_mode_enabled": false,
					"static_presentation_enabled": true,
				}
			),
		}
	)
	var main = fixture["main"]
	var fake = fixture["fake"]
	var inventory := FakeFinalEquipmentInventory.new(
		["retained_a", "retained_b"] as Array[String]
	)
	main.set("_equipment_inventory", inventory)
	var inventory_before := inventory.snapshot()
	var dirty_before: bool = main.is_save_dirty()
	var gameplay_state_before: Dictionary = fake.state.duplicate(true)
	main.call(
		"_observe_retained_equipment_from_final_ownership",
		["retained_a", "auto_salvaged", "retained_b"],
	)
	var refreshes_before: int = fake.evaluate_breakthrough_calls
	main._process(0.1)
	assert_equal(fake.evaluate_breakthrough_calls, refreshes_before + 1, "retained equipment bypasses the Static interval")
	assert_true(_label(main, "StaticMajorEventValue").visible, "retained equipment exposes the Normal Static surface immediately")
	assert_contains(_label(main, "StaticMajorEventValue").text, "获得新装备 ×2", "retained-equipment event counts only final Inventory ownership")
	assert_false((main.find_child("OfficePanel", true, false) as Control).visible, "retained-equipment visibility does not expose OfficePanel")
	assert_true((main.find_child("Content", true, false) as Control).visible, "retained-equipment visibility preserves Normal Content")
	assert_equal(inventory.snapshot(), inventory_before, "presentation ownership observation does not mutate Inventory")
	assert_equal(main.is_save_dirty(), dirty_before, "retained-equipment presentation adds no gameplay Save dirty")
	assert_equal(fake.session_events.size(), 0, "retained-equipment presentation does not mutate Session events")
	assert_equal(fake.state, gameplay_state_before, "retained-equipment projection does not change gameplay state")
	_free_main(main)

	var salvaged_fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{
					"office_mode_enabled": false,
					"static_presentation_enabled": true,
				}
			),
		}
	)
	var salvaged_main = salvaged_fixture["main"]
	var salvaged_inventory := FakeFinalEquipmentInventory.new([] as Array[String])
	salvaged_main.set("_equipment_inventory", salvaged_inventory)
	salvaged_main.call(
		"_observe_retained_equipment_from_final_ownership",
		["auto_salvaged"],
	)
	assert_false(bool(salvaged_main.get("_presentation_force_refresh_pending")), "fully auto-salvaged equipment requests no presentation bypass")
	salvaged_main.refresh_from_session()
	assert_equal(salvaged_main.get("_office_major_event_text"), "", "fully auto-salvaged equipment creates no obtained-equipment event")
	assert_false(_label(salvaged_main, "StaticMajorEventValue").visible, "fully auto-salvaged equipment exposes no false Static event")
	assert_false(_label(salvaged_main, "StaticMajorEventValue").text.contains("获得新装备"), "fully auto-salvaged equipment never reports retained ownership")
	_free_main(salvaged_main)


func test_m8_presentation_settings_reset_and_explicit_refresh() -> void:
	var fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{"static_presentation_enabled": true}
			),
		}
	)
	var main = fixture["main"]
	var fake = fixture["fake"]
	main.set("_presentation_refresh_elapsed", 1.5)
	var refreshes_before_fps: int = fake.evaluate_breakthrough_calls
	assert_true(bool(main.set_target_presentation_fps(30).get("changed", false)), "effective FPS change is accepted")
	assert_approx(float(main.get("_presentation_refresh_elapsed")), 0.0, "FPS change resets the presentation accumulator")
	assert_equal(fake.evaluate_breakthrough_calls, refreshes_before_fps, "FPS change does not force an unrelated full refresh")

	main.set("_presentation_refresh_elapsed", 1.0)
	var refreshes_before_office: int = fake.evaluate_breakthrough_calls
	assert_true(bool(main.set_office_mode_enabled(true).get("changed", false)), "effective Office change is accepted")
	assert_true((main.find_child("OfficePanel", true, false) as Control).visible, "Office layout changes immediately")
	assert_equal(fake.evaluate_breakthrough_calls, refreshes_before_office + 1, "Office change forces one immediate full refresh")
	assert_approx(float(main.get("_presentation_refresh_elapsed")), 0.0, "Office immediate refresh resets the accumulator")

	var refreshes_before_static: int = fake.evaluate_breakthrough_calls
	assert_true(bool(main.set_static_presentation_enabled(false).get("changed", false)), "effective Static change is accepted")
	assert_equal(fake.evaluate_breakthrough_calls, refreshes_before_static + 1, "Static change forces one immediate full refresh")
	assert_approx(float(main.call("_automatic_presentation_refresh_interval_seconds")), 0.5, "Office cadence applies after Static is disabled")

	fake.state["highest_cleared_stage"] = 10
	fake.state["current_stage_number"] = 11
	var refreshes_before_explicit: int = fake.evaluate_breakthrough_calls
	main.refresh_from_session()
	assert_equal(fake.evaluate_breakthrough_calls, refreshes_before_explicit + 1, "refresh_from_session remains an immediate full refresh")
	assert_contains(_label(main, "OfficeProgressionTargetValue").text, "第 11 关", "explicit refresh uses the current runtime snapshot without waiting")
	_free_main(main)


func test_m8_office_scene_defaults_and_persisted_layout() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var client_settings = fixture["client_settings"]
	for node_name in [
		"PresentationPanel",
		"OfficeModeToggle",
		"PresentationFpsOption",
		"StaticPresentationToggle",
		"PresentationSettingsFeedback",
		"OfficePanel",
		"OfficeActivityValue",
		"OfficeLocationValue",
		"OfficeProgressionTargetValue",
		"OfficeFarmingValue",
		"OfficeCharacterValue",
		"OfficeResourcesValue",
		"OfficeEfficiencyValue",
		"OfficeRewardValue",
		"OfficeGrowthValue",
		"OfficeMajorEventValue",
	]:
		assert_true(
			main.find_child(node_name, true, false) != null,
			"M8-06A scene has %s" % node_name,
		)
	assert_true(
		(main.find_child("PresentationPanel", true, false) as Control).visible,
		"Presentation panel is visible in Normal mode",
	)
	assert_false(
		(main.find_child("OfficePanel", true, false) as Control).visible,
		"Office panel is hidden by default",
	)
	for node_name in ["Content", "FarmingPanel", "ControlsPanel"]:
		assert_true(
			(main.find_child(node_name, true, false) as Control).visible,
			"Normal mode keeps %s visible" % node_name,
		)
	assert_false(
		_check_button(main, "OfficeModeToggle").button_pressed,
		"default Office toggle reflects false",
	)
	assert_false(
		_check_button(main, "StaticPresentationToggle").button_pressed,
		"default Static toggle reflects false",
	)
	var fps_option := _option(main, "PresentationFpsOption")
	assert_equal(
		_option_stage_numbers(fps_option),
		[60, 30, 10],
		"FPS options store formal integer metadata",
	)
	assert_equal(
		int(fps_option.get_item_metadata(fps_option.selected)),
		60,
		"default FPS control reflects 60",
	)
	assert_equal(client_settings.change_calls, 0, "startup control sync writes no settings")
	main.refresh_from_session()
	main.refresh_from_session()
	assert_equal(
		client_settings.change_calls,
		0,
		"programmatic presentation refresh creates no signal feedback loop",
	)
	_free_main(main)

	var persisted_settings := FakeClientSettingsService.new(
		{
			"office_mode_enabled": true,
			"target_presentation_fps": 10,
			"static_presentation_enabled": true,
		}
	)
	var persisted_fixture := _new_fake_main(
		{"client_settings_service": persisted_settings}
	)
	var persisted_main = persisted_fixture["main"]
	assert_true(persisted_main.is_runtime_ready(), "persisted Office settings keep gameplay ready")
	assert_true(
		(persisted_main.find_child("OfficePanel", true, false) as Control).visible,
		"persisted Office mode shows compact panel at startup",
	)
	for node_name in ["Content", "FarmingPanel", "ControlsPanel"]:
		assert_false(
			(persisted_main.find_child(node_name, true, false) as Control).visible,
			"persisted Office mode hides %s" % node_name,
		)
	assert_true(
		(persisted_main.find_child("PresentationPanel", true, false) as Control).visible,
		"Presentation panel stays visible in Office mode",
	)
	assert_true(
		_check_button(persisted_main, "OfficeModeToggle").button_pressed,
		"persisted Office toggle reflects runtime truth",
	)
	assert_true(
		_check_button(persisted_main, "StaticPresentationToggle").button_pressed,
		"persisted Static toggle reflects runtime truth",
	)
	var persisted_fps := _option(persisted_main, "PresentationFpsOption")
	assert_equal(
		int(persisted_fps.get_item_metadata(persisted_fps.selected)),
		10,
		"persisted FPS control reflects 10",
	)
	assert_equal(persisted_settings.change_calls, 0, "persisted control sync performs no duplicate save")
	_free_main(persisted_main)


func test_m8_office_controls_share_truth_and_preserve_gameplay() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake = fixture["fake"]
	var character = fixture["character"]
	var client_settings = fixture["client_settings"]
	var presentation_runtime = fixture["presentation_runtime"]
	fake.state["phase"] = "battle"
	fake.state["is_paused"] = false
	fake.combat_state = FakeSessionController._sample_combat_state()
	main.refresh_from_session()
	var session_before: Dictionary = fake.get_state()
	var combat_before: Dictionary = fake.get_current_combat_state()
	var character_before: Dictionary = character.to_dictionary()
	var wallet_before: Variant = main.get("_resource_wallet")
	var inventory_before: Variant = main.get("_equipment_inventory")
	var loadout_before: Variant = main.get("_equipment_loadout")
	var dirty_before: bool = main.is_save_dirty()

	_check_button(main, "OfficeModeToggle").emit_signal("toggled", true)
	assert_true(
		bool(main.get_client_settings_snapshot()["office_mode_enabled"]),
		"visible Office toggle updates formal Client Settings truth",
	)
	assert_true(
		(main.find_child("OfficePanel", true, false) as Control).visible,
		"visible Office toggle changes layout immediately",
	)
	main._unhandled_key_input(_f10_event(true, false))
	assert_false(
		bool(main.get_client_settings_snapshot()["office_mode_enabled"]),
		"F10 toggles the same Office truth back off",
	)
	assert_false(
		(main.find_child("OfficePanel", true, false) as Control).visible,
		"F10 updates the same layout immediately",
	)
	_check_button(main, "OfficeModeToggle").emit_signal("toggled", true)
	assert_true(
		_check_button(main, "OfficeModeToggle").button_pressed,
		"visible toggle resynchronizes from the shared snapshot",
	)

	var fps_option := _option(main, "PresentationFpsOption")
	for target_fps in [30, 10, 60]:
		var item_index := _option_index_for_stage(fps_option, target_fps)
		assert_true(item_index >= 0, "%d FPS exists as metadata" % target_fps)
		fps_option.select(item_index)
		fps_option.emit_signal("item_selected", item_index)
		assert_equal(
			main.get_client_settings_snapshot()["target_presentation_fps"],
			target_fps,
			"FPS control forwards formal %d value" % target_fps,
		)
	assert_equal(
		presentation_runtime.applied_fps,
		[60, 30, 10, 60],
		"FPS UI continues through the formal runtime adapter",
	)
	_check_button(main, "StaticPresentationToggle").emit_signal("toggled", true)
	assert_true(
		bool(main.get_client_settings_snapshot()["static_presentation_enabled"]),
		"Static toggle updates the formal runtime flag",
	)
	assert_true(client_settings.change_calls >= 1, "visible controls use Client Settings setters")

	main._process(0.125)
	assert_equal(fake.advance_calls, 1, "Office + Static still run Session.advance")
	assert_approx(fake.last_advance_delta, 0.125, "presentation controls preserve exact frame delta")
	assert_equal(fake.get_state(), session_before, "presentation controls preserve Session progression state")
	assert_equal(fake.get_current_combat_state(), combat_before, "presentation controls preserve active Combat snapshot")
	assert_equal(character.to_dictionary(), character_before, "presentation controls preserve Character")
	assert_true(main.get("_resource_wallet") == wallet_before, "presentation controls preserve wallet runtime")
	assert_true(main.get("_equipment_inventory") == inventory_before, "presentation controls preserve Inventory runtime")
	assert_true(main.get("_equipment_loadout") == loadout_before, "presentation controls preserve equipment loadout runtime")
	assert_equal(main.is_save_dirty(), dirty_before, "presentation controls do not dirty gameplay Save")
	assert_equal(fake.pause_calls, 0, "presentation controls never pause Session")
	assert_equal(fake.go_farming_calls, 0, "presentation controls never route farming")
	assert_equal(fake.continue_progression_calls, 0, "presentation controls never route progression")
	_free_main(main)


func test_m8_office_save_failure_feedback_is_nonfatal() -> void:
	var failing_path := "%s/missing_parent/settings.cfg" % _m8_client_settings_path(
		"m8_06a_failure"
	)
	var fixture := _new_fake_main(
		{
			"client_settings_service": ClientSettingsServiceScript.new(
				failing_path
			),
		}
	)
	var main = fixture["main"]
	var fake = fixture["fake"]
	var persistence_before: bool = bool(main.get("_persistence_enabled"))
	var dirty_before: bool = main.is_save_dirty()
	_check_button(main, "OfficeModeToggle").emit_signal("toggled", true)
	assert_true(
		bool(main.get_client_settings_snapshot()["office_mode_enabled"]),
		"save failure keeps current-process Office truth",
	)
	assert_true(
		_check_button(main, "OfficeModeToggle").button_pressed,
		"save failure control reflects runtime snapshot",
	)
	assert_true(
		(main.find_child("OfficePanel", true, false) as Control).visible,
		"save failure still applies Office layout",
	)
	assert_contains(
		_label(main, "PresentationSettingsFeedback").text,
		"未保存",
		"save failure shows concise non-fatal user feedback",
	)
	assert_false(
		_label(main, "PresentationSettingsFeedback").text.contains("settings_save_failed"),
		"save failure does not expose internal error identifiers",
	)
	assert_true(main.is_runtime_ready(), "Client Settings save failure keeps gameplay ready")
	assert_equal(bool(main.get("_persistence_enabled")), persistence_before, "save failure preserves gameplay persistence")
	assert_equal(main.is_save_dirty(), dirty_before, "save failure does not dirty gameplay Save")
	main._process(0.2)
	assert_equal(fake.advance_calls, 1, "simulation continues after Client Settings save failure")
	assert_approx(fake.last_advance_delta, 0.2, "save failure preserves Session delta")
	_free_main(main)
	_remove_m8_client_settings_file(failing_path)


func test_m8_office_runtime_summaries_are_formal_and_bounded() -> void:
	var fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{"office_mode_enabled": true}
			),
		}
	)
	var main = fixture["main"]
	var fake = fixture["fake"]
	var character = fixture["character"]
	_set_fake_farming_state(fake, 10, 8, 0, "progression", false, 11)
	fake.state["phase"] = "battle"
	fake.state["is_paused"] = false
	main.refresh_from_session()
	assert_contains(_label(main, "OfficeActivityValue").text, "推进", "Office activity uses progression mode truth")
	assert_contains(_label(main, "OfficeLocationValue").text, "第 11 关", "Office location uses actual current Stage")
	assert_contains(_label(main, "OfficeProgressionTargetValue").text, "第 11 关", "Office progression target uses highest clear plus one")
	assert_contains(_label(main, "OfficeFarmingValue").text, "第 8 关", "Office farming target uses automatic resolver")

	_set_fake_farming_state(fake, 10, 8, 7, "farming", false, 7)
	main.refresh_from_session()
	assert_contains(_label(main, "OfficeActivityValue").text, "挂机", "Office activity uses farming mode truth")
	assert_contains(_label(main, "OfficeLocationValue").text, "第 7 关", "Office location follows actual farming encounter")
	assert_contains(_label(main, "OfficeFarmingValue").text, "第 7 关", "Office farming summary honors explicit selection")
	assert_contains(_label(main, "OfficeProgressionTargetValue").text, "第 11 关", "farming mode keeps independent progression target")

	character.level = 23
	character.minor_layer = 4
	character.profession_level = 12
	character.cultivation = 4200
	fake.evaluation = _breakthrough_evaluation(
		character, "minor", 5, "mortal_body", 5, 4200, [], {}, []
	)
	fake.state["last_combat_result"] = {
		"outcome": "victory",
		"duration_seconds": 8.42,
		"average_dps": 123.4,
	}
	fake.state["last_reward_settlement"] = _sample_reward_settlement()
	main.refresh_from_session()
	var character_text := _label(main, "OfficeCharacterValue").text
	assert_contains(character_text, "Lv.23", "Office character reads formal character level")
	assert_contains(character_text, "第 4 层", "Office character reads formal realm layer")
	assert_contains(character_text, "Lv.12", "Office character reads formal profession level")
	var resources_text := _label(main, "OfficeResourcesValue").text
	assert_contains(resources_text, "金币 --", "Office resources do not invent Gold when the test wallet is absent")
	assert_contains(resources_text, "修为 4200", "Office resources read Character cultivation")
	assert_contains(resources_text, "装备精华 --", "Office resources do not invent Essence when the test wallet is absent")
	var efficiency_text := _label(main, "OfficeEfficiencyValue").text
	assert_contains(efficiency_text, "胜利", "Office efficiency displays last outcome")
	assert_contains(efficiency_text, "8.42 秒", "Office efficiency displays last duration")
	assert_contains(efficiency_text, "DPS 123.4", "Office efficiency displays last DPS")
	assert_contains(_label(main, "OfficeRewardValue").text, "经验 +120", "Office reward reuses last settlement summary")
	assert_contains(_label(main, "OfficeGrowthValue").text, "角色升级", "Office growth reuses bounded growth feedback")
	assert_contains(_label(main, "OfficeGrowthValue").text, "突破已可用", "Office view exposes breakthrough availability")

	fake.state["last_combat_result"] = {
		"outcome": "victory",
		"duration_seconds": 0.0,
		"average_dps": 0.0,
	}
	main.refresh_from_session()
	assert_contains(_label(main, "OfficeEfficiencyValue").text, "瞬杀", "instant result uses formal sentinel")
	assert_false(_label(main, "OfficeEfficiencyValue").text.contains("DPS 0"), "instant result avoids misleading zero DPS")

	_set_fake_farming_state(fake, 50, 48, 0, "progression", true, 50)
	main.refresh_from_session()
	assert_contains(_label(main, "OfficeProgressionTargetValue").text, "已完成（第 50 关）", "Office completion is explicit")
	assert_false(_label(main, "OfficeProgressionTargetValue").text.contains("51"), "Office completion never creates Stage 51")
	assert_true(main.get("_office_major_event_text") is String, "major-event state is one bounded runtime string")
	_free_main(main)


func test_m8_office_major_events_are_localized_and_runtime_only() -> void:
	var fixture := _new_fake_main(
		{
			"client_settings_service": FakeClientSettingsService.new(
				{"office_mode_enabled": true}
			),
		}
	)
	var main = fixture["main"]
	var fake = fixture["fake"]
	var dirty_before: bool = main.is_save_dirty()
	var event_cases := [
		["battle_finished", {"outcome": "defeat"}, "本场战斗失败"],
		["stage_cleared", {"stage_number": 11}, "已通关第 11 关"],
		["progression_completed", {}, "主线推进已完成"],
		["character_level_changed", {"level_after": 24}, "角色升级至 Lv.24"],
		["profession_level_changed", {"level_after": 13}, "职业升级至 Lv.13"],
		["profession_milestone_reached", {"milestone_level": 30}, "职业里程碑 Lv.30"],
		["breakthrough_succeeded", {"result": {}}, "突破成功"],
		["breakthrough_rejected", {"result": {}}, "突破条件尚未满足"],
		["boss_fallback_applied", {}, "Boss 连续失败，已返回挂机"],
		["progression_challenge_return_applied", {}, "推进失败，已返回挂机"],
		["online_activity_mode_changed", {"online_activity_mode": "farming"}, "已切换为挂机"],
		["technical_stop", {}, "运行遇到技术问题"],
	]
	var sequence := 0
	for event_case in event_cases:
		sequence += 1
		fake.session_events.append(
			_session_event(sequence, String(event_case[0]), event_case[1])
		)
		fake.state["session_event_sequence"] = sequence
		main.refresh_from_session()
		assert_contains(
			_label(main, "OfficeMajorEventValue").text,
			String(event_case[2]),
			"Office localizes high-value event %s" % event_case[0],
		)
		assert_false(
			_label(main, "OfficeMajorEventValue").text.contains(String(event_case[0])),
			"Office does not expose internal event id %s" % event_case[0],
		)
	assert_equal(main.get("_office_event_cursor"), sequence, "Office uses an independent runtime event cursor")
	assert_equal(main.is_save_dirty(), dirty_before, "Office event consumption never dirties gameplay Save")
	assert_equal(fake.session_events.size(), event_cases.size(), "Office event consumption does not mutate Session events")
	_free_main(main)


func _test_project_main_scene_and_scene_structure() -> void:
	assert_equal(
		String(ProjectSettings.get_setting("application/run/main_scene", "")),
		MAIN_SCENE_PATH,
		"project.godot points to the formal Main Scene",
	)
	assert_true(_main_scene != null, "formal Main Scene loads headlessly")
	if _main_scene == null:
		return
	var main = _main_scene.instantiate()
	assert_equal(main.name, "Main", "formal scene root has stable name")
	assert_true(main is Control, "formal scene root is a Control")
	assert_true(main.find_child("PlayerPanel", true, false) != null, "scene has player panel")
	assert_true(main.find_child("BattlePanel", true, false) != null, "scene has battle panel")
	assert_true(main.find_child("StatsPanel", true, false) != null, "scene has statistics panel")
	assert_true(main.find_child("CombatLog", true, false) is RichTextLabel, "scene has combat log")
	assert_true(
		main.find_child("BossMechanicSection", true, false) is VBoxContainer,
		"M10-04 scene has a compact Boss mechanic section",
	)
	assert_true(
		main.find_child("BossMechanicHeader", true, false) is Label,
		"M10-04 scene has a Boss mechanic header",
	)
	assert_true(
		main.find_child("BossMechanicDescription", true, false) is Label,
		"M10-04 scene has a Boss mechanic description",
	)
	assert_true(
		main.find_child("BossMechanicState", true, false) is Label,
		"M10-04 scene has a Boss mechanic state line",
	)
	assert_true(main.find_child("StartButton", true, false) is Button, "scene has Start button")
	assert_true(main.find_child("PauseButton", true, false) is Button, "scene has Pause button")
	assert_true(main.find_child("FarmingPanel", true, false) is PanelContainer, "scene has Farming panel")
	assert_true(main.find_child("ProgressionTargetValue", true, false) is Label, "scene has progression target")
	assert_true(main.find_child("CurrentFarmingValue", true, false) is Label, "scene has current farming target")
	assert_true(main.find_child("FarmingStageOption", true, false) is OptionButton, "scene has farming selector")
	assert_true(main.find_child("GoFarmingButton", true, false) is Button, "scene has go farming button")
	assert_true(main.find_child("FarmingHint", true, false) is Label, "scene has farming feedback")
	assert_true(
		main.find_child("ContinueChallengeButton", true, false) is Button,
		"scene has continue progression button",
	)
	assert_true(
		main.find_child("ProfessionOption", true, false) is OptionButton,
		"M2-06 scene has a profession selector",
	)
	assert_true(
		main.find_child("ProfessionChangeHint", true, false) is Label,
		"M2-06 scene has a next-encounter hint",
	)
	assert_true(
		main.find_child("ProfessionExpValue", true, false) is Label,
		"M4-06 scene has Profession EXP",
	)
	assert_true(
		main.find_child("GoldValue", true, false) is Label,
		"M4-06 scene has Gold",
	)
	assert_true(
		main.find_child("EquipmentEssenceValue", true, false) is Label,
		"M6-06 scene has Equipment Essence",
	)
	assert_true(
		main.find_child("LastRewardValue", true, false) is Label,
		"M4-06 scene has Last Reward",
	)
	assert_true(
		main.find_child("GrowthFeedbackValue", true, false) is Label,
		"M4-06 scene has aggregated growth feedback",
	)
	assert_true(main.find_child("DebugPanel", true, false) == null, "M2-05 has no Debug Panel")
	main.free()


func _test_real_main_controller_initialization_smoke() -> void:
	var main = _main_scene.instantiate()
	_add_main(main)
	assert_true(main.is_runtime_ready(), "real MainController initializes formal dependencies")
	assert_equal(main.get_initialization_error(), "", "real initialization has no error")
	assert_true(main.get("_resource_wallet") != null, "real Main holds ResourceWallet")
	assert_true(main.get("_breakthrough_service") != null, "real Main holds BreakthroughService")
	assert_true(
		is_same(
			main.get("_session_controller").get("_resource_wallet"),
			main.get("_resource_wallet"),
		),
		"production Session and Reward composition share one ResourceWallet",
	)
	assert_true(
		is_same(
			main.get("_session_controller").get("_breakthrough_service"),
			main.get("_breakthrough_service"),
		),
		"production Session receives the formal BreakthroughService",
	)
	assert_true(main.get("_resource_wallet").is_valid(), "production ResourceWallet accepts resources config")
	assert_equal(
		main.get("_resource_wallet").materials_snapshot(),
		{
			"equipment_essence": 0,
			"body_refinement_core": 0,
			"qi_gathering_core": 0,
			"foundation_establishment_core": 0,
		},
		"production ResourceWallet initializes all configured progression materials",
	)
	assert_true(main.get("_character_progression_service") != null, "real Main holds CharacterProgressionService")
	assert_true(main.get("_battle_reward_resolver") != null, "real Main holds BattleRewardResolver")
	assert_true(main.get("_battle_reward_settlement_service") != null, "real Main holds BattleRewardSettlementService")
	assert_equal(_label(main, "PhaseValue").text, "待机", "initial phase is Chinese idle")
	assert_equal(_label(main, "LevelValue").text, "Lv.1 / 100", "initial Character Level includes maximum")
	assert_equal(_label(main, "ExpValue").text, "0 / 100", "initial Character EXP uses formal requirement")
	assert_equal(_label(main, "CultivationValue").text, "0 / 25000", "initial Cultivation uses minor-layer requirement")
	assert_equal(_label(main, "ProfessionValue").text, "战士 · Lv.1", "profession name and level come from config/state")
	assert_equal(_label(main, "ProfessionExpValue").text, "0 / 80", "initial Profession EXP uses formal requirement")
	assert_equal(_label(main, "GoldValue").text, "0", "initial Gold reads the formal wallet")
	assert_equal(_label(main, "EquipmentEssenceLabel").text, "装备精华", "Equipment Essence display name comes from resources data")
	assert_equal(_label(main, "EquipmentEssenceValue").text, "0", "initial Equipment Essence reads the formal wallet")
	assert_true(main.get("_slot_enhancement_service") != null, "production Main owns formal SlotEnhancementService")
	assert_true(
		main.get("_slot_enhancement_service").uses_runtime_dependencies(
			main.get("_equipment_repository"),
			main.get("_feature_unlock_resolver"),
			main.get("_character_state"),
			main.get("_slot_enhancement_state"),
			main.get("_resource_wallet"),
		),
		"production enhancement UI gateway shares one Repository, resolver, Character, State, and Wallet",
	)
	assert_equal(_label(main, "LastRewardValue").text, "--", "no settlement has no Last Reward")
	assert_equal(_label(main, "GrowthFeedbackValue").text, "--", "no settlement has no growth feedback")
	assert_equal(_label(main, "RealmValue").text, "凡体境 · 第 1 层", "realm display comes from config")
	assert_equal(_label(main, "RegionValue").text, "青石村外", "region display comes from config")
	assert_equal(_label(main, "StageValue").text, "第 1 关", "initial Stage is visible")
	assert_equal(_label(main, "ProgressionTargetValue").text, "推进目标：第 1 关 · 普通敌人", "new game progression target uses long-term truth")
	assert_equal(_label(main, "CurrentFarmingValue").text, "当前挂机：自动（暂无已通关普通关）", "new game has no farming Stage")
	assert_equal(_option(main, "FarmingStageOption").item_count, 1, "new game selector contains only automatic")
	assert_true(_button(main, "GoFarmingButton").disabled, "new game cannot go farming")
	assert_equal(_button(main, "ContinueChallengeButton").text, "继续推进", "formal product action is continue progression")
	assert_false(_button(main, "StartButton").disabled, "idle Main can start battle")
	assert_true(_button(main, "PauseButton").disabled, "idle Main cannot pause")
	assert_true(_button(main, "ContinueChallengeButton").disabled, "non-blocked challenge is disabled")
	assert_false(_option(main, "ProfessionOption").disabled, "idle profession selector is enabled")
	var growth_before_battle: Dictionary = main.get("_character_state").to_dictionary()
	_button(main, "StartButton").emit_signal("pressed")
	assert_equal(_label(main, "PhaseValue").text, "战斗中", "real Start creates a live battle")
	main._process(8.0)
	var growth_after_battle: Dictionary = main.get("_character_state").to_dictionary()
	assert_true(
		int(_label(main, "HighestClearedValue").text) >= 1,
		"real Session advances after the first victory",
	)
	assert_true(
		int(growth_after_battle["current_exp"])
		> int(growth_before_battle["current_exp"]),
		"production Main victory changes Character EXP",
	)
	assert_true(
		int(growth_after_battle["cultivation"])
		> int(growth_before_battle["cultivation"]),
		"production Main victory accumulates Cultivation",
	)
	assert_true(
		int(growth_after_battle["profession_exp"])
		> int(growth_before_battle["profession_exp"]),
		"production Main victory changes active Profession EXP",
	)
	assert_true(
		int(main.get("_resource_wallet").get_gold()) > 0,
		"real Main victory settles Gold through the production wallet",
	)
	assert_false(
		main.get("_session_controller").get_state()["last_reward_settlement"].is_empty(),
		"real Main Session records a successful production settlement",
	)
	assert_true(
		int(main.get("_session_controller").get_state()["battle_serial"]) >= 2,
		"production Main creates a next encounter after the first settlement",
	)
	assert_equal(
		main.get_runtime_error(),
		"",
		"production Main continues without Reward, Loot, or Equipment runtime errors",
	)
	var last_reward_text := _label(main, "LastRewardValue").text
	for reward_line in ["经验 +", "修为 +", "金币 +", "战士经验 +"]:
		assert_contains(
			last_reward_text,
			reward_line,
			"normal victory exposes %s in Last Reward" % reward_line,
		)
	assert_equal(
		_label(main, "GoldValue").text,
		str(main.get("_resource_wallet").get_gold()),
		"Gold UI reads the current formal wallet balance",
	)
	var character_before_refresh: Dictionary = main.get("_character_state").to_dictionary()
	var wallet_before_refresh: Dictionary = main.get("_resource_wallet").to_dictionary()
	var session_before_refresh: Dictionary = main.get("_session_controller").get_state()
	main.refresh_from_session()
	assert_equal(
		main.get("_character_state").to_dictionary(),
		character_before_refresh,
		"UI refresh does not modify CharacterState",
	)
	assert_equal(
		main.get("_resource_wallet").to_dictionary(),
		wallet_before_refresh,
		"UI refresh does not modify ResourceWallet",
	)
	assert_equal(
		main.get("_session_controller").get_state(),
		session_before_refresh,
		"UI refresh does not modify Session progression",
	)
	assert_true(main.get_visible_log_lines().size() > 0, "real battle emits visible Chinese logs")
	_button(main, "PauseButton").emit_signal("pressed")
	var paused_battle_time := _label(main, "BattleTimeValue").text
	main._process(10.0)
	assert_equal(
		_label(main, "BattleTimeValue").text,
		paused_battle_time,
		"real Pause freezes Session simulation",
	)
	_button(main, "PauseButton").emit_signal("pressed")
	assert_false(
		_label(main, "PhaseValue").text.contains("已暂停"),
		"real Resume continues the original Session phase",
	)
	_free_main(main)


func _test_reward_growth_and_max_feedback() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	var character = fixture["character"]
	assert_equal(
		_label(main, "GoldValue").text,
		"--",
		"test override without complete M4 runtime safely displays missing wallet",
	)
	fake.state["last_reward_settlement"] = {
		"error": "reward_settlement_failed",
		"success": false,
	}
	main.refresh_from_session()
	assert_equal(
		_label(main, "LastRewardValue").text,
		"--",
		"failed settlement is not presented as a successful Last Reward",
	)
	fake.state["last_reward_settlement"] = _sample_reward_settlement()
	var state_before := fake.state.duplicate(true)
	var character_before: Dictionary = character.to_dictionary()
	main.refresh_from_session()
	var reward_text := _label(main, "LastRewardValue").text
	for expected in [
		"经验 +120",
		"修为 +14",
		"金币 +8",
		"战士经验 +40",
		"经验溢出 17 → 修为 +11",
		"首通经验加成 +40",
	]:
		assert_contains(reward_text, expected, "Last Reward shows %s" % expected)
	var growth_text := _label(main, "GrowthFeedbackValue").text
	assert_contains(
		growth_text,
		"角色升级：Lv.12 → Lv.15（+3）",
		"Character multi-level feedback is aggregated",
	)
	assert_contains(
		growth_text,
		"战士升级：Lv.9 → Lv.11（+2）",
		"Profession multi-level feedback is aggregated and localized",
	)
	assert_contains(
		growth_text,
		"职业里程碑：战士 Lv.10",
		"Profession milestone feedback exposes no internal parameter key",
	)
	assert_contains(
		growth_text,
		"职业里程碑：战士 Lv.30",
		"parameter-only Profession milestone uses generic localized feedback",
	)
	assert_false(
		growth_text.contains("fighting_spirit_max_stacks"),
		"parameter-only milestone never exposes its internal parameter key",
	)
	assert_equal(fake.state, state_before, "reward UI reads a Session snapshot without mutation")
	assert_equal(character.to_dictionary(), character_before, "reward UI does not mutate CharacterState")

	character.level = int(_configs["progression"]["character_level"]["maximum"])
	character.current_exp = 0
	character.profession_level = int(
		_configs["progression"]["profession_level"]["alpha_maximum"]
	)
	character.profession_exp = 0
	main.refresh_from_session()
	assert_contains(_label(main, "ExpValue").text, "MAX", "Character maximum displays MAX")
	assert_contains(
		_label(main, "ExpValue").text,
		"70%",
		"Character maximum overflow hint uses configured conversion rate",
	)
	assert_equal(_label(main, "ProfessionExpValue").text, "MAX", "Profession Alpha maximum displays MAX")

	character.minor_layer = int(
		_configs["progression"]["cultivation"]["minor_layer_count"]
	)
	character.major_realm = "mortal_body"
	character.cultivation = 9
	fake.evaluation = _breakthrough_evaluation(
		character,
		"major",
		10,
		"body_refinement",
		1,
		1250000,
	)
	main.refresh_from_session()
	assert_equal(
		_label(main, "CultivationValue").text,
		"9 / 1250000",
		"final minor layer uses formal major-breakthrough requirement",
	)
	character.major_realm = "foundation_establishment"
	fake.evaluation = _breakthrough_evaluation(
		character,
		"cap",
		0,
		"",
		0,
		0,
	)
	main.refresh_from_session()
	assert_equal(
		_label(main, "CultivationValue").text,
		"9 / --",
		"realm without a formal major-breakthrough requirement displays --",
	)
	_free_main(main)


func _test_breakthrough_ui_states_are_data_driven_and_localized() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	var character = fixture["character"]
	character.level = 100
	character.cultivation = 25000
	fake.evaluation = _breakthrough_evaluation(
		character, "minor", 2, "mortal_body", 2, 25000, [], {}, []
	)
	main.refresh_from_session()
	assert_equal(_label(main, "LevelValue").text, "Lv.100 / 100", "minor UI shows current and maximum Level")
	assert_equal(_label(main, "CultivationValue").text, "25000 / 25000", "minor UI consumes Evaluation cultivation values")
	assert_equal(_label(main, "BreakthroughReadinessValue").text, "100%", "minor UI shows Evaluation readiness")
	assert_false(_label(main, "BreakthroughMaterialsValue").visible, "minor UI hides empty material requirements")
	assert_equal(_label(main, "BreakthroughBlockersValue").text, "突破条件已满足", "eligible minor UI is localized")
	assert_false(_button(main, "BreakthroughButton").disabled, "eligible minor enables breakthrough button")
	for blocker_case in [
		["level_not_maximum", "角色等级尚未达到当前层上限"],
		["cultivation_insufficient", "修为不足"],
		["material_insufficient", "突破材料不足"],
		["invalid_state", "角色突破状态无效"],
		["invalid_config", "突破配置无效"],
		["invalid_wallet", "突破材料钱包无效"],
	]:
		fake.evaluation = _breakthrough_evaluation(
			character,
			"minor",
			2,
			"mortal_body",
			2,
			25000,
			[],
			{},
			[blocker_case[0]],
		)
		main.refresh_from_session()
		assert_contains(_label(main, "BreakthroughBlockersValue").text, blocker_case[1], "%s has Chinese UI copy" % blocker_case[0])
		assert_false(_label(main, "BreakthroughBlockersValue").text.contains(blocker_case[0]), "%s is hidden from formal UI" % blocker_case[0])
	fake.evaluation["current_cultivation"] = 234
	fake.evaluation["required_cultivation"] = 12345
	main.refresh_from_session()
	assert_equal(
		_label(main, "CultivationValue").text,
		"234 / 12345",
		"Main renders Session Evaluation values instead of recalculating cultivation rules",
	)

	character.global_layer = 9
	character.major_realm = "mortal_body"
	character.minor_layer = 9
	character.cultivation = 1250000
	fake.evaluation = _breakthrough_evaluation(
		character,
		"major",
		10,
		"body_refinement",
		1,
		1250000,
		[{"resource_id": "body_refinement_core", "amount": 1}],
		{"body_refinement_core": 0},
		["material_insufficient"],
	)
	main.refresh_from_session()
	assert_true(_label(main, "BreakthroughMaterialsValue").visible, "major UI displays material requirements")
	assert_equal(_label(main, "BreakthroughMaterialsValue").text, "炼体核心：0 / 1", "major material name comes from resources display_name_zh")
	assert_contains(_label(main, "BreakthroughBlockersValue").text, "突破材料不足", "major blocker is localized")
	assert_true(_button(main, "BreakthroughButton").disabled, "ineligible major disables breakthrough button")
	var major_formal_text := "\n".join([
		_label(main, "RealmValue").text,
		_label(main, "BreakthroughMaterialsValue").text,
		_label(main, "BreakthroughBlockersValue").text,
	])
	for internal_id in ["mortal_body", "body_refinement", "body_refinement_core", "material_insufficient"]:
		assert_false(major_formal_text.contains(internal_id), "formal major UI hides %s" % internal_id)

	character.global_layer = 36
	character.major_realm = "foundation_establishment"
	character.minor_layer = 9
	fake.evaluation = _breakthrough_evaluation(
		character, "cap", 0, "", 0, 0, [], {}, ["no_next_layer"]
	)
	main.refresh_from_session()
	assert_equal(_label(main, "BreakthroughBlockersValue").text, "当前 Alpha 境界上限", "cap UI shows the formal Alpha message")
	assert_true(_button(main, "BreakthroughButton").disabled, "cap has no valid breakthrough action")
	assert_equal(_button(main, "BreakthroughButton").text, "已达上限", "cap button is visibly inert")
	assert_false(_label(main, "RealmValue").text.contains("foundation_establishment"), "cap realm uses configured Chinese display name")
	_free_main(main)


func _test_breakthrough_actions_and_event_feedback() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	var character = fixture["character"]
	character.level = 100
	character.cultivation = 30000
	fake.state["phase"] = "battle"
	fake.evaluation = _breakthrough_evaluation(
		character, "minor", 2, "mortal_body", 2, 25000, [], {}, []
	)
	fake.request_response = {
		"accepted": true,
		"pending": true,
		"immediate": false,
		"idempotent": false,
		"evaluation": fake.evaluation.duplicate(true),
		"result": {},
	}
	main.refresh_from_session()
	var evaluation_calls_before := fake.evaluate_breakthrough_calls
	_button(main, "BreakthroughButton").emit_signal("pressed")
	assert_equal(fake.request_breakthrough_calls, 1, "breakthrough button forwards exactly one Session request")
	assert_true(fake.evaluate_breakthrough_calls > evaluation_calls_before, "Main refresh obtains Evaluation only through Session")
	assert_equal(_label(main, "BreakthroughFeedbackValue").text, "已准备突破，将在本场结束后的安全边界执行", "active request shows Chinese pending feedback")
	assert_true(_button(main, "BreakthroughButton").disabled, "pending intent disables duplicate UI requests")
	_button(main, "BreakthroughButton").emit_signal("pressed")
	assert_equal(fake.request_breakthrough_calls, 1, "disabled pending button cannot duplicate the request")

	var success := _breakthrough_result(
		"success",
		fake.evaluation,
		25000,
		5000,
		{},
	)
	fake.state["pending_breakthrough"] = {}
	fake.state["last_breakthrough_result"] = success.duplicate(true)
	fake.session_events.append(_session_event(1, "breakthrough_succeeded", {"result": success}))
	fake.evaluation = _breakthrough_evaluation(
		character, "minor", 3, "mortal_body", 3, 38750
	)
	var events_before := fake.session_events.duplicate(true)
	main.refresh_from_session()
	var success_text := _label(main, "BreakthroughFeedbackValue").text
	for expected in ["突破成功", "凡体境 · 第 1 层", "凡体境 · 第 2 层", "消耗修为：25000", "剩余修为：5000"]:
		assert_contains(success_text, expected, "success feedback shows %s" % expected)
	assert_equal(fake.session_events, events_before, "Main consumes isolated Session event snapshots")

	var rejection := _breakthrough_result(
		"gameplay_rejection",
		_breakthrough_evaluation(
			character, "minor", 3, "mortal_body", 3, 38750, [], {}, ["cultivation_insufficient"]
		),
		0,
		5000,
		{},
	)
	fake.session_events.append(_session_event(2, "breakthrough_rejected", {"result": rejection}))
	main.refresh_from_session()
	assert_contains(_label(main, "BreakthroughFeedbackValue").text, "修为不足", "gameplay rejection is localized")
	assert_false(_label(main, "BreakthroughFeedbackValue").text.contains("cultivation_insufficient"), "gameplay feedback hides blocker ID")

	var technical := _breakthrough_result(
		"technical_failure", fake.evaluation, 0, 5000, {}, "wallet_commit_failed"
	)
	fake.session_events.append(_session_event(3, "breakthrough_rejected", {"result": technical}))
	main.refresh_from_session()
	assert_contains(_label(main, "BreakthroughFeedbackValue").text, "技术错误", "technical failure is not disguised as eligibility")
	assert_contains(_label(main, "BreakthroughFeedbackValue").text, "突破材料提交失败", "technical error has Chinese detail")
	assert_false(_label(main, "BreakthroughFeedbackValue").text.contains("wallet_commit_failed"), "technical feedback hides internal error ID")
	_free_main(main)

	var immediate_fixture := _new_fake_main()
	var immediate_main = immediate_fixture["main"]
	var immediate_fake: FakeSessionController = immediate_fixture["fake"]
	var immediate_character = immediate_fixture["character"]
	immediate_character.level = 100
	immediate_character.cultivation = 25000
	immediate_fake.evaluation = _breakthrough_evaluation(
		immediate_character, "minor", 2, "mortal_body", 2, 25000, [], {}, []
	)
	var immediate_result := _breakthrough_result(
		"success", immediate_fake.evaluation, 25000, 0, {}
	)
	immediate_fake.request_response = {
		"accepted": true,
		"pending": false,
		"immediate": true,
		"idempotent": false,
		"evaluation": immediate_fake.evaluation.duplicate(true),
		"result": immediate_result,
	}
	immediate_main.refresh_from_session()
	_button(immediate_main, "BreakthroughButton").emit_signal("pressed")
	assert_contains(_label(immediate_main, "BreakthroughFeedbackValue").text, "突破成功", "immediate Result drives success feedback")
	_free_main(immediate_main)


func _test_real_main_profession_switch_integration() -> void:
	var main = _main_scene.instantiate()
	_add_main(main)
	var session_controller = main.get("_session_controller")
	var character = main.get("_character_state")
	_button(main, "StartButton").emit_signal("pressed")
	var warrior_combat: Dictionary = session_controller.get_current_combat_state()
	assert_equal(warrior_combat["player"]["profession_id"], "warrior", "real current battle starts warrior")
	assert_equal(warrior_combat["skill"]["id"], "warrior_heavy_slash", "real current battle uses warrior skill")
	var option := _option(main, "ProfessionOption")
	var mage_index := _profession_option_index(option, "mage")
	option.select(mage_index)
	option.emit_signal("item_selected", mage_index)
	assert_equal(character.profession_id, "mage", "real UI changes long-term profession to mage")
	assert_equal(
		session_controller.get_current_combat_state(),
		warrior_combat,
		"real UI leaves active warrior CombatState byte-for-byte unchanged",
	)
	assert_true(_label(main, "ProfessionChangeHint").visible, "real UI shows next-battle hint")

	for _step in range(200):
		var session_state: Dictionary = session_controller.get_state()
		if int(session_state.get("battle_serial", 0)) >= 2 and String(
			session_state.get("phase", "")
		) == "battle":
			break
		main._process(0.1)
	var next_combat: Dictionary = session_controller.get_current_combat_state()
	assert_equal(session_controller.get_state()["battle_serial"], 2, "real Session reaches one next encounter")
	assert_equal(next_combat["player"]["profession_id"], "mage", "real next encounter snapshots mage")
	assert_equal(next_combat["skill"]["id"], "mage_fireball", "real next encounter uses mage skill")
	assert_false(_label(main, "ProfessionChangeHint").visible, "real next encounter consumes the hint")
	_free_main(main)


func _test_phase_hp_statistics_and_boss_hint_refresh() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	var character = fixture["character"]
	var character_before: Dictionary = character.to_dictionary()

	var phase_names := {
		"idle": "待机",
		"battle": "战斗中",
		"intermission": "战斗间隔",
		"revive": "复活中",
		"technical_stop": "技术停止",
	}
	for phase_id in phase_names:
		fake.state["phase"] = phase_id
		fake.state["is_paused"] = phase_id == "technical_stop"
		fake.state["technical_stop_reason"] = (
			"max_processed_events" if phase_id == "technical_stop" else ""
		)
		fake.combat_state = (
			FakeSessionController._sample_combat_state()
			if phase_id == "battle"
			else {}
		)
		main.refresh_from_session()
		assert_equal(
			_label(main, "PhaseValue").text,
			phase_names[phase_id],
			"%s phase refresh is safe and localized" % phase_id,
		)

	fake.state["phase"] = "battle"
	fake.combat_state = FakeSessionController._sample_combat_state()
	main.refresh_from_session()
	assert_approx(_progress(main, "PlayerHPBar").value, 92.0, "player HP uses combat snapshot")
	assert_approx(_progress(main, "EnemyHPBar").value, 25.0, "enemy HP uses combat snapshot")
	assert_equal(_label(main, "BattleTimeValue").text, "1.50 秒", "battle time uses simulation time")
	assert_equal(_label(main, "BasicAttackValue").text, "3", "basic count uses combat metrics")
	assert_equal(_label(main, "SkillCastValue").text, "1", "skill count uses combat metrics")
	assert_equal(_label(main, "CriticalValue").text, "2", "critical count uses combat metrics")

	fake.state["phase"] = "technical_stop"
	fake.state["technical_stop_reason"] = "max_processed_events"
	fake.combat_state = {}
	main.refresh_from_session()
	assert_true(_label(main, "TechnicalReason").visible, "technical stop reason is visible")
	assert_false(
		_label(main, "TechnicalReason").text.contains("max_processed_events"),
		"formal technical-stop UI does not expose stable internal IDs",
	)
	assert_equal(_label(main, "OutcomeValue").text, "技术停止", "technical stop is not shown as defeat")
	for technical_reason in [
		["invalid_reward_settlement_dependency", "奖励结算依赖无效"],
		["reward_settlement_failed", "奖励结算失败"],
	]:
		fake.state["technical_stop_reason"] = technical_reason[0]
		main.refresh_from_session()
		assert_contains(
			_label(main, "TechnicalReason").text,
			technical_reason[1],
			"M4 technical reason has a Chinese display name",
		)
		assert_false(
			_label(main, "TechnicalReason").text.contains(technical_reason[0]),
			"M4 technical reason keeps its internal ID out of formal UI",
		)

	var boss_combat := FakeSessionController._sample_combat_state()
	(boss_combat["enemy"] as Dictionary)["enemy_type_id"] = "boss"
	boss_combat["simulation_time"] = 180.0
	fake.state["phase"] = "battle"
	fake.state["technical_stop_reason"] = ""
	fake.combat_state = boss_combat
	var state_before := fake.state.duplicate(true)
	var combat_before := fake.combat_state.duplicate(true)
	main.refresh_from_session()
	assert_true(_label(main, "BottleneckHint").visible, "running Boss at 180s shows hint")
	assert_equal(fake.state, state_before, "Boss hint does not modify Session state")
	assert_equal(fake.combat_state, combat_before, "Boss hint does not modify combat snapshot")
	assert_equal(character.to_dictionary(), character_before, "UI refresh grants no rewards")
	_free_main(main)


func _test_boss_mechanic_projection_and_stale_cleanup() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	fake.state["phase"] = "battle"
	fake.state["is_paused"] = false
	fake.state["current_stage_number"] = 40
	fake.combat_state = _formal_boss_combat_state(
		"深渊猎手",
		"abyss_hunter_critical_guard",
		{
			"active": true,
			"phase": "guarded",
			"stacks": 3,
			"effective_def_multiplier": 1.30,
			"incoming_damage_multiplier": 1.0,
		},
	)
	var combat_before := fake.combat_state.duplicate(true)
	main.refresh_from_session()
	var section := main.get_node("%BossMechanicSection") as VBoxContainer
	assert_true(section.visible, "valid active Boss exposes mechanic projection")
	assert_equal(_label(main, "BossMechanicHeader").text, "Boss · 深渊猎手", "Boss name comes from enemy snapshot")
	assert_equal(
		_label(main, "BossMechanicDescription").text,
		"机制：受到玩家暴击后防御提高10%，持续2秒，最多5层，新的暴击刷新持续时间。",
		"Boss description comes from resolved mechanic config",
	)
	assert_equal(_label(main, "BossMechanicState").text, "当前：3层 / DEF +30%", "current state comes from runtime snapshot")
	assert_approx(
		(main.get_node("%CombatLog") as RichTextLabel).custom_minimum_size.y,
		72.0,
		"visible Boss projection uses the compact usable CombatLog minimum",
	)
	assert_equal(fake.combat_state, combat_before, "Main projection does not modify combat truth")

	for enemy_type_id in ["normal", "elite"]:
		var non_boss := fake.combat_state.duplicate(true)
		(non_boss["enemy"] as Dictionary)["enemy_type_id"] = enemy_type_id
		fake.combat_state = non_boss
		main.refresh_from_session()
		assert_false(section.visible, "%s encounter hides injected Boss mechanic data" % enemy_type_id)
		assert_equal(_label(main, "BossMechanicHeader").text, "", "hidden projection clears stale Boss name")
		assert_equal(_label(main, "BossMechanicDescription").text, "", "hidden projection clears stale description")
		assert_equal(_label(main, "BossMechanicState").text, "", "hidden projection clears stale runtime state")
		assert_approx(
			(main.get_node("%CombatLog") as RichTextLabel).custom_minimum_size.y,
			120.0,
			"non-Boss encounter restores the formal CombatLog minimum",
		)

	fake.state["phase"] = "technical_stop"
	fake.state["technical_stop_reason"] = "max_processed_events"
	fake.combat_state = {}
	main.refresh_from_session()
	assert_false(section.visible, "technical stop leaves no stale Boss projection")
	assert_equal(_label(main, "BossMechanicHeader").text, "", "technical stop keeps Boss text cleared")
	_free_main(main)


func _test_buttons_only_forward_to_session_api() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	_button(main, "StartButton").emit_signal("pressed")
	assert_equal(fake.start_calls, 1, "Start button calls Session start once")
	assert_equal(fake.advance_calls, 0, "Start button does not advance simulation directly")
	assert_equal(fake.state["phase"], "battle", "Start result comes from fake Session")
	assert_equal(main.get_visible_log_lines().size(), 1, "Start drains Session combat bridge")

	_button(main, "PauseButton").emit_signal("pressed")
	assert_equal(fake.pause_calls, 1, "Pause button calls Session pause")
	assert_true(fake.state["is_paused"], "Session owns paused state")
	assert_equal(_button(main, "PauseButton").text, "继续自动战斗", "paused UI offers Resume")
	_button(main, "PauseButton").emit_signal("pressed")
	assert_equal(fake.resume_calls, 1, "Resume button calls Session resume")
	assert_false(fake.state["is_paused"], "Session owns resumed state")

	fake.state["current_stage_number"] = 8
	fake.state["highest_cleared_stage"] = 9
	fake.state["highest_stable_normal_stage"] = 8
	fake.state["online_activity_mode"] = "farming"
	fake.state["progression_blocked_by_boss"] = true
	fake.state["pending_challenge_stage"] = 0
	main.refresh_from_session()
	assert_false(_button(main, "ContinueChallengeButton").disabled, "farming Session enables continue progression")
	_button(main, "ContinueChallengeButton").emit_signal("pressed")
	assert_equal(fake.continue_progression_calls, 1, "continue button calls formal progression API once")
	assert_equal(fake.continue_calls, 0, "formal Main UI does not call legacy continue challenge")
	assert_equal(fake.state["current_stage_number"], 8, "UI never rewrites active Stage")
	assert_equal(fake.state["pending_route"]["target_stage_number"], 10, "Session records pending progression route")
	assert_true(_button(main, "ContinueChallengeButton").disabled, "registered challenge disables duplicate input")
	_free_main(main)


func _test_profession_options_use_config_ids_and_forward_to_session() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	var character = fixture["character"]
	var option := _option(main, "ProfessionOption")
	assert_equal(option.item_count, 3, "profession option count comes from formal config")
	var expected := [
		["warrior", "战士"],
		["ranger", "游侠"],
		["mage", "法师"],
	]
	for item_index in range(expected.size()):
		assert_equal(
			String(option.get_item_metadata(item_index)),
			expected[item_index][0],
			"profession option stores stable English ID",
		)
		assert_equal(
			option.get_item_text(item_index),
			expected[item_index][1],
			"profession option displays configured Chinese name",
		)
	assert_equal(
		String(option.get_item_metadata(option.selected)),
		"warrior",
		"selector follows CharacterState profession",
	)

	var mage_index := _profession_option_index(option, "mage")
	option.select(mage_index)
	option.emit_signal("item_selected", mage_index)
	assert_equal(fake.profession_change_calls, 1, "UI forwards one profession request to Session")
	assert_equal(fake.last_profession_change_id, "mage", "UI forwards metadata ID, not Chinese text")
	assert_equal(character.profession_id, "mage", "fake Session owns CharacterState change")
	assert_equal(_label(main, "ProfessionValue").text, "法师 · Lv.1", "current profession display refreshes")
	assert_true(_label(main, "ProfessionChangeHint").visible, "successful change shows hint")
	assert_contains(
		_label(main, "ProfessionChangeHint").text,
		"下场战斗生效",
		"success hint makes snapshot timing explicit",
	)
	option.emit_signal("item_selected", mage_index)
	assert_equal(
		fake.profession_change_calls,
		1,
		"same profession is a UI-safe no-op without duplicate Session request",
	)

	fake.pending_envelopes.append(
		FakeSessionController._envelope(
			2,
			2,
			"battle_started",
			{"stage_number": 2, "profession_id": "mage"},
		)
	)
	main._process(0.0)
	assert_false(
		_label(main, "ProfessionChangeHint").visible,
		"matching next battle_started clears next-encounter hint",
	)
	_free_main(main)


func _test_profession_controls_follow_session_rules_and_preserve_snapshot() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	var character = fixture["character"]
	var option := _option(main, "ProfessionOption")
	var mage_index := _profession_option_index(option, "mage")

	fake.state["phase"] = "battle"
	fake.combat_state = FakeSessionController._sample_combat_state()
	var normal_snapshot := fake.combat_state.duplicate(true)
	main.refresh_from_session()
	assert_false(option.disabled, "normal active battle enables profession selector")
	option.select(mage_index)
	option.emit_signal("item_selected", mage_index)
	assert_equal(character.profession_id, "mage", "normal UI request changes CharacterState")
	assert_equal(fake.combat_state, normal_snapshot, "normal UI request cannot modify battle snapshot")
	assert_equal(fake.combat_state["skill"]["id"], "warrior_heavy_slash", "current UI fixture skill remains warrior")

	assert_true(character.switch_profession("warrior"), "fixture returns to warrior")
	var elite_combat := FakeSessionController._sample_combat_state()
	(elite_combat["enemy"] as Dictionary)["enemy_type_id"] = "elite"
	fake.combat_state = elite_combat
	main.refresh_from_session()
	assert_false(option.disabled, "elite active battle enables profession selector")

	var boss_combat := FakeSessionController._sample_combat_state()
	(boss_combat["enemy"] as Dictionary)["enemy_type_id"] = "boss"
	fake.combat_state = boss_combat
	var boss_snapshot := fake.combat_state.duplicate(true)
	main.refresh_from_session()
	assert_true(option.disabled, "Boss active battle disables profession selector")
	option.select(mage_index)
	option.emit_signal("item_selected", mage_index)
	assert_equal(character.profession_id, "warrior", "Boss rejection leaves CharacterState unchanged")
	assert_equal(fake.combat_state, boss_snapshot, "Boss rejection leaves battle snapshot unchanged")
	assert_contains(
		_label(main, "ProfessionChangeHint").text,
		"不能切换职业",
		"programmatic rejected input receives a clear UI message",
	)

	for phase_id in ["idle", "intermission", "revive"]:
		fake.state["phase"] = phase_id
		fake.combat_state = {}
		main.refresh_from_session()
		assert_false(option.disabled, "%s phase permits profession change" % phase_id)
	fake.state["phase"] = "technical_stop"
	main.refresh_from_session()
	assert_true(option.disabled, "technical stop disables profession selector")
	_free_main(main)


func _test_process_drains_cross_battle_bridge() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	fake.pending_envelopes = [
		FakeSessionController._envelope(
			1, 1, "battle_ended", {"outcome": "victory", "duration_seconds": 0.0}
		),
		FakeSessionController._envelope(
			2, 2, "battle_started", {"stage_number": 2}
		),
	]
	main._process(0.25)
	assert_equal(fake.advance_calls, 1, "Main _process advances only through Session")
	assert_approx(fake.last_advance_delta, 0.25, "Main forwards frame delta unchanged")
	var lines: Array[String] = main.get_visible_log_lines()
	assert_equal(lines.size(), 2, "one drain keeps events from both battle serials")
	assert_contains(lines[0], "第 1 场", "old battle event remains available")
	assert_contains(lines[1], "第 2 场", "new battle event is also consumed")
	assert_true(fake.pending_envelopes.is_empty(), "UI consumes the Session queue once")
	_free_main(main)


func _test_visible_combat_log_is_bounded() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var envelopes: Array[Dictionary] = []
	for event_index in range(105):
		envelopes.append(
			FakeSessionController._envelope(
				1,
				1,
				"custom_%d" % event_index,
			)
		)
	main.consume_combat_event_envelopes(envelopes)
	var lines: Array[String] = main.get_visible_log_lines()
	assert_equal(lines.size(), 100, "visible combat log retains exactly 100 lines")
	assert_contains(lines[0], "custom_5", "bounded log removes the five oldest lines")
	assert_contains(lines[-1], "custom_104", "bounded log keeps the newest line")
	assert_equal(envelopes.size(), 105, "bounded display does not delete formal event input")
	_free_main(main)


func _test_instant_kill_dps_sentinel() -> void:
	var fixture := _new_fake_main()
	var main = fixture["main"]
	var fake: FakeSessionController = fixture["fake"]
	fake.state["phase"] = "intermission"
	fake.state["last_combat_result"] = {
		"outcome": "victory",
		"duration_seconds": 0.0,
		"average_dps": 0.0,
		"player_hp_remaining": 100.0,
		"enemy_hp_remaining": 0.0,
	}
	main.refresh_from_session()
	assert_equal(_label(main, "DpsValue").text, "瞬杀", "t=0 DPS sentinel displays instant kill")
	fake.state["last_combat_result"]["duration_seconds"] = 1.0
	main.refresh_from_session()
	assert_equal(_label(main, "DpsValue").text, "0.0", "positive-duration zero DPS is not instant kill")
	_free_main(main)


func _sample_reward_settlement() -> Dictionary:
	return {
		"error": "",
		"success": true,
		"battle_serial": 7,
		"stage_number": 10,
		"enemy_type_id": "boss",
		"first_progression_clear": true,
		"profession_id_snapshot": "warrior",
		"grant": {
			"character_exp": 120,
			"cultivation": 3,
			"gold": 8,
			"profession_exp": 40,
			"boss_first_clear_exp_bonus": 40,
		},
		"character_progression": {
			"character_exp_granted": 120,
			"character_level_before": 12,
			"character_level_after": 15,
			"character_levels_gained": 3,
			"base_cultivation_reward": 3,
			"overflow_exp": 17,
			"overflow_cultivation": 11,
			"total_cultivation_gained": 14,
		},
		"profession_progression": {
			"profession_id": "warrior",
			"profession_exp_granted": 40,
			"profession_level_before": 9,
			"profession_level_after": 11,
			"profession_levels_gained": 2,
			"milestones_reached": [10, 30],
		},
		"gold_before": 0,
		"gold_after": 8,
		"gold_gained": 8,
	}


func _settle_post_m8_layout(main: Control, viewport_size: Vector2) -> void:
	main.anchor_left = 0.0
	main.anchor_top = 0.0
	main.anchor_right = 0.0
	main.anchor_bottom = 0.0
	main.position = Vector2.ZERO
	main.size = viewport_size
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	await tree.process_frame


func _prime_post_m8_production_startup_row(main: Control) -> void:
	var startup_status := _label(main, "StartupPersistenceStatus")
	startup_status.text = "存档：新游戏"
	startup_status.visible = true


func _post_m8_long_lines(prefix: String, line_count: int) -> String:
	var lines: Array[String] = []
	for line_number in range(1, line_count + 1):
		lines.append("%s第 %d 行：这是用于验证栏内纵向滚动的正式代表文本" % [prefix, line_number])
	return "\n".join(lines)


func _assert_post_m8_core_layout_inside(main: Control) -> void:
	for node_name in ["PresentationPanel", "Content", "FarmingPanel"]:
		_assert_post_m8_control_inside(main, node_name)
	_assert_post_m8_bottom_controls_inside(main)


func _print_post_m8_layout_metrics(label: String, main: Control) -> void:
	var root_vbox := main.get_node("MainMargin/RootVBox") as VBoxContainer
	var main_margin := main.get_node("MainMargin") as MarginContainer
	var controls := main.find_child("ControlsPanel", true, false) as Control
	print(
		"Post-M8 %s: RootVBox=%s MainMargin=%s ControlsBottom=%.1f"
		% [
			label,
			str(root_vbox.get_combined_minimum_size()),
			str(main_margin.get_combined_minimum_size()),
			controls.global_position.y + controls.size.y,
		]
	)


func _assert_post_m8_dynamic_layout_fits(
	main: Control, feedback_node_name: String
) -> void:
	var main_margin := main.get_node("MainMargin") as MarginContainer
	var minimum := main_margin.get_combined_minimum_size()
	assert_true(
		minimum.x <= 1280.0,
		"%s state Main minimum fits formal width (actual=%s)"
		% [feedback_node_name, str(minimum)],
	)
	assert_true(
		minimum.y <= 720.0,
		"%s state Main minimum fits formal height (actual=%s)"
		% [feedback_node_name, str(minimum)],
	)
	_assert_post_m8_control_inside(main, feedback_node_name)


func _assert_post_m8_bottom_controls_inside(main: Control) -> void:
	for node_name in [
		"ControlsPanel",
		"StartButton",
		"PauseButton",
		"EquipmentButton",
		"ProfessionOption",
	]:
		_assert_post_m8_control_inside(main, node_name)


func _assert_post_m8_control_inside(main: Control, node_name: String) -> void:
	var control := main.find_child(node_name, true, false) as Control
	assert_true(control != null, "%s exists for geometry acceptance" % node_name)
	if control == null:
		return
	assert_true(control.visible, "%s is visible for geometry acceptance" % node_name)
	var main_top_left := main.global_position
	var main_bottom_right := main.global_position + main.size
	var control_top_left := control.global_position
	var control_bottom_right := control.global_position + control.size
	assert_true(
		control_top_left.x >= main_top_left.x - 0.01,
		"%s does not cross the left viewport edge" % node_name,
	)
	assert_true(
		control_top_left.y >= main_top_left.y - 0.01,
		"%s does not cross the top viewport edge" % node_name,
	)
	assert_true(
		control_bottom_right.x <= main_bottom_right.x + 0.01,
		"%s does not cross the right viewport edge" % node_name,
	)
	assert_true(
		control_bottom_right.y <= main_bottom_right.y + 0.01,
		"%s does not cross the bottom viewport edge" % node_name,
	)


func _new_fake_main(extra_dependencies: Dictionary = {}) -> Dictionary:
	var fake = FakeSessionController.new()
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	fake.character_state = character
	fake.evaluation = _breakthrough_evaluation(
		character,
		"minor",
		2,
		"mortal_body",
		2,
		25000,
	)
	var main = _main_scene.instantiate()
	var client_settings = extra_dependencies.get(
		"client_settings_service", FakeClientSettingsService.new()
	)
	var presentation_runtime = extra_dependencies.get(
		"presentation_runtime", FakePresentationRuntime.new()
	)
	var dependencies := {
		"character_state": character,
		"session_controller": fake,
		"stage_repository": StageRepositoryScript.new(_configs["stages"]),
		"core_stats": _configs["core_stats"],
		"progression": _configs["progression"],
		"resources": _configs["resources"],
		"equipment_slots": _configs["equipment_slots"],
		"professions": _configs["professions"],
		"stages": _configs["stages"],
		"combat_runtime": _configs["combat_runtime"],
		"session_runtime": _configs["session_runtime"],
		"skills": _configs["skills"],
		"boss_mechanics": _configs.get("boss_mechanics", {}),
		"log_formatter": CombatLogFormatterScript.new(
			_configs["skills"], _configs.get("boss_mechanics", {})
		),
		"client_settings_service": client_settings,
		"presentation_runtime": presentation_runtime,
	}
	for key in extra_dependencies:
		dependencies[key] = extra_dependencies[key]
	assert_true(
		main.configure_for_testing(dependencies),
		"test fixture configures dependencies before Ready",
	)
	_add_main(main)
	assert_true(main.is_runtime_ready(), "fake Main fixture initializes")
	return {
		"main": main,
		"fake": fake,
		"character": character,
		"client_settings": client_settings,
		"presentation_runtime": presentation_runtime,
	}


func _formal_boss_combat_state(
	enemy_display_name_zh: String,
	mechanic_id: String,
	runtime_fields: Dictionary
) -> Dictionary:
	var mechanic_config: Dictionary = {}
	for mechanic_value in _configs.get("boss_mechanics", {}).get("mechanics", []):
		if String(mechanic_value.get("id", "")) == mechanic_id:
			mechanic_config = (mechanic_value as Dictionary).duplicate(true)
			break
	var combat_state := FakeSessionController._sample_combat_state()
	combat_state["enemy"] = {
		"stage_number": 40,
		"enemy_type_id": "boss",
		"enemy_display_name_zh": enemy_display_name_zh,
		"boss_mechanic_id": mechanic_id,
		"boss_mechanic": mechanic_config,
		"max_hp": 100.0,
		"current_hp": 100.0,
	}
	var runtime := runtime_fields.duplicate(true)
	runtime["boss_mechanic_id"] = mechanic_id
	runtime["mechanic_type"] = String(mechanic_config.get("type", ""))
	combat_state["boss_mechanic"] = runtime
	return combat_state


func _breakthrough_evaluation(
	character,
	kind: String,
	target_global_layer: int,
	target_realm: String,
	target_minor_layer: int,
	required_cultivation: int,
	required_materials: Array = [],
	current_materials: Dictionary = {},
	blockers: Array = ["level_not_maximum", "cultivation_insufficient"],
) -> Dictionary:
	return {
		"breakthrough_kind": kind,
		"source_global_layer": int(character.global_layer),
		"target_global_layer": target_global_layer,
		"source_major_realm": String(character.major_realm),
		"source_minor_layer": int(character.minor_layer),
		"target_major_realm": target_realm,
		"target_minor_layer": target_minor_layer,
		"required_level": 100,
		"current_level": int(character.level),
		"required_cultivation": required_cultivation,
		"current_cultivation": int(character.cultivation),
		"required_materials": required_materials.duplicate(true),
		"current_materials": current_materials.duplicate(true),
		"readiness_percent": 100 if blockers.is_empty() else 0,
		"is_eligible": blockers.is_empty(),
		"blockers": blockers.duplicate(true),
	}


func _breakthrough_result(
	status: String,
	evaluation: Dictionary,
	cultivation_spent: int,
	cultivation_after: int,
	materials_spent: Dictionary,
	error: String = "",
) -> Dictionary:
	return {
		"status": status,
		"error": error if not error.is_empty() else (
			"" if status == "success" else "eligibility_rejected"
		),
		"evaluation": evaluation.duplicate(true),
		"cultivation_spent": cultivation_spent,
		"cultivation_after": cultivation_after,
		"materials_spent": materials_spent.duplicate(true),
	}


func _session_event(
	sequence: int,
	event_type: String,
	payload: Dictionary
) -> Dictionary:
	return {
		"sequence": sequence,
		"session_time": float(sequence),
		"type": event_type,
		"payload": payload.duplicate(true),
	}


func _add_main(main) -> void:
	var dependency_overrides_value: Variant = main.get("_dependency_overrides")
	if (
		typeof(dependency_overrides_value) == TYPE_DICTIONARY
		and (dependency_overrides_value as Dictionary).is_empty()
	):
		var suffix := str(Time.get_ticks_usec())
		var persistence_paths := {
			"save_path": "res://.test_artifacts/main_ui_%s_save.json" % suffix,
			"backup_path": "res://.test_artifacts/main_ui_%s_save.bak" % suffix,
			"temporary_path": "res://.test_artifacts/main_ui_%s_save.tmp" % suffix,
			"backup_temporary_path": "res://.test_artifacts/main_ui_%s_save.bak.tmp" % suffix,
		}
		_cleanup_persistence_paths(persistence_paths)
		var test_dependencies := persistence_paths.duplicate()
		test_dependencies["client_settings_service"] = (
			FakeClientSettingsService.new()
		)
		test_dependencies["presentation_runtime"] = (
			FakePresentationRuntime.new()
		)
		main.configure_for_testing(test_dependencies)
		main.set_meta("test_persistence_paths", persistence_paths)
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(main)
	main.set_process(false)


func _free_main(main) -> void:
	var persistence_paths: Dictionary = {}
	if main.has_meta("test_persistence_paths"):
		persistence_paths = main.get_meta("test_persistence_paths")
		main.set("_persistence_enabled", false)
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()
	_cleanup_persistence_paths(persistence_paths)


func _cleanup_persistence_paths(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		for candidate in [path, path + ".replace_old"]:
			if FileAccess.file_exists(candidate):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))


func _m8_client_settings_path(label: String) -> String:
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("res://.test_artifacts")
	)
	return (
		"res://.test_artifacts/m8_05_%s_%s.cfg"
		% [label, str(Time.get_ticks_usec())]
	)


func _write_m8_client_settings_raw(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_true(file != null, "Main Client Settings artifact opens")
	if file == null:
		return
	file.store_string(content)
	file.close()


func _remove_m8_client_settings_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var artifact_directory := ProjectSettings.globalize_path(
		"res://.test_artifacts"
	)
	if (
		DirAccess.dir_exists_absolute(artifact_directory)
		and DirAccess.get_files_at(artifact_directory).is_empty()
		and DirAccess.get_directories_at(artifact_directory).is_empty()
	):
		DirAccess.remove_absolute(artifact_directory)


func _f10_event(pressed: bool, echo: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_F10
	event.pressed = pressed
	event.echo = echo
	return event


func _label(main, unique_name: String) -> Label:
	return main.get_node("%%%s" % unique_name) as Label


func _button(main, unique_name: String) -> Button:
	return main.get_node("%%%s" % unique_name) as Button


func _check_button(main, unique_name: String) -> CheckButton:
	return main.get_node("%%%s" % unique_name) as CheckButton


func _progress(main, unique_name: String) -> ProgressBar:
	return main.get_node("%%%s" % unique_name) as ProgressBar


func _option(main, unique_name: String) -> OptionButton:
	return main.get_node("%%%s" % unique_name) as OptionButton


func _set_fake_farming_state(
	fake,
	highest_cleared: int,
	highest_stable: int,
	selected: int,
	mode: String,
	complete: bool,
	current_stage: int,
) -> void:
	fake.state["highest_cleared_stage"] = highest_cleared
	fake.state["highest_stable_normal_stage"] = highest_stable
	fake.state["selected_farming_stage_number"] = selected
	fake.state["online_activity_mode"] = mode
	fake.state["progression_complete"] = complete
	fake.state["current_stage_number"] = current_stage
	fake.state["pending_route"] = {}
	fake.state["last_combat_result"] = {}
	fake.state["phase"] = "idle"
	fake.combat_state = {}


func _option_stage_numbers(option: OptionButton) -> Array[int]:
	var result: Array[int] = []
	for item_index in range(option.item_count):
		result.append(int(option.get_item_metadata(item_index)))
	return result


func _option_index_for_stage(option: OptionButton, stage_number: int) -> int:
	for item_index in range(option.item_count):
		if int(option.get_item_metadata(item_index)) == stage_number:
			return item_index
	return -1


func _profession_option_index(option: OptionButton, profession_id: String) -> int:
	for item_index in range(option.item_count):
		if String(option.get_item_metadata(item_index)) == profession_id:
			return item_index
	return -1
