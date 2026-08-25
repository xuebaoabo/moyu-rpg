extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const BossMechanicPresenterScript = preload(
	"res://scripts/ui/boss_mechanic_presenter.gd"
)
const BossMechanicRegistryScript = preload(
	"res://scripts/combat/boss_mechanic_registry.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const CombatLogFormatterScript = preload(
	"res://scripts/ui/combat_log_formatter.gd"
)
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const PHASE_BATTLE := "battle"
const PHASE_INTERMISSION := "intermission"
const PHASE_REVIVE := "revive"

const FORMAL_BOSSES := {
	10: {
		"name": "黑风头目",
		"mechanic_id": "black_wind_chieftain_fury",
		"mechanic_type": "periodic_atk_stack",
		"runtime_path": "res://scripts/combat/boss_periodic_atk_stack_runtime.gd",
		"required_actions": ["stack_added"],
	},
	20: {
		"name": "腐化树王",
		"mechanic_id": "corrupted_tree_king_regeneration",
		"mechanic_type": "periodic_max_hp_regeneration",
		"runtime_path": "res://scripts/combat/boss_periodic_regeneration_runtime.gd",
		"required_actions": ["heal_tick"],
	},
	30: {
		"name": "遗迹守卫",
		"mechanic_id": "ruins_guardian_overload",
		"mechanic_type": "timed_defense_overload",
		"runtime_path": "res://scripts/combat/boss_timed_defense_overload_runtime.gd",
		"required_actions": ["phase_changed"],
	},
	40: {
		"name": "深渊猎手",
		"mechanic_id": "abyss_hunter_critical_guard",
		"mechanic_type": "post_critical_defense_stack",
		"runtime_path": "res://scripts/combat/boss_post_critical_defense_stack_runtime.gd",
		"required_actions": ["stack_added", "stacks_cleared"],
	},
	50: {
		"name": "深渊看守",
		"mechanic_id": "abyss_warden_shield_cycle",
		"mechanic_type": "periodic_damage_reduction_window",
		"runtime_path": "res://scripts/combat/boss_periodic_damage_reduction_window_runtime.gd",
		"required_actions": ["shield_activated", "shield_expired"],
	},
}

var _configs: Dictionary = {}
var _stage_repository
var _mechanic_repository
var _enemy_factory
var _skill_repository


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_stage_repository = StageRepositoryScript.new(_configs["stages"])
	_mechanic_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	_enemy_factory = EnemyFactoryScript.new(
		_configs["combat_runtime"], _mechanic_repository
	)
	_skill_repository = SkillRepositoryScript.new(_configs["skills"])

	_test_formal_mapping_registry_and_five_boss_determinism()
	_test_all_five_runtime_states_reset_on_same_engine()
	_test_session_boss_retry_fallback_and_fresh_challenge()
	_test_stage_fifty_completion_and_terminal_repeat()
	_test_rng_isolation_and_normal_elite_regression()
	_test_real_event_presentation_integration()


func _test_formal_mapping_registry_and_five_boss_determinism() -> void:
	for stage_number in FORMAL_BOSSES:
		var expected: Dictionary = FORMAL_BOSSES[stage_number]
		var stage: Dictionary = _stage_repository.get_stage(stage_number)
		assert_equal(
			stage.get("enemy_type_id"),
			"boss",
			"formal Stage %d is a Boss content row" % stage_number,
		)
		assert_equal(
			stage.get("enemy_display_name_zh"),
			expected["name"],
			"formal Stage %d carries its display name" % stage_number,
		)
		assert_equal(
			stage.get("boss_mechanic_id"),
			expected["mechanic_id"],
			"formal Stage %d maps to its mechanic id" % stage_number,
		)
		var enemy = _enemy_factory.create_from_stage(stage)
		assert_true(enemy != null, "formal Stage %d resolves an enemy" % stage_number)
		if enemy == null:
			continue
		var enemy_snapshot: Dictionary = enemy.to_dictionary()
		var mechanic: Dictionary = enemy_snapshot.get("boss_mechanic", {})
		assert_equal(
			mechanic.get("id"),
			expected["mechanic_id"],
			"formal Stage %d resolves the referenced mechanic" % stage_number,
		)
		assert_equal(
			mechanic.get("type"),
			expected["mechanic_type"],
			"formal Stage %d resolves the frozen mechanic type" % stage_number,
		)
		var runtime = BossMechanicRegistryScript.create_runtime(
			mechanic, enemy_snapshot
		)
		assert_true(runtime != null, "formal Stage %d resolves a runtime" % stage_number)
		if runtime != null:
			assert_equal(
				runtime.get_script().resource_path,
				expected["runtime_path"],
				"formal Stage %d dispatches by mechanic type" % stage_number,
			)

		var baseline := _formal_boss_fingerprint(stage_number, "run_to_completion")
		var replay := _formal_boss_fingerprint(stage_number, "run_to_completion")
		assert_equal(
			replay,
			baseline,
			"formal Stage %d same-seed replay is identical" % stage_number,
		)
		for mode in ["fps_10", "fps_30", "fps_60", "large_delta"]:
			assert_equal(
				_formal_boss_fingerprint(stage_number, mode),
				baseline,
				"formal Stage %d %s matches run_to_completion"
				% [stage_number, mode],
			)
		assert_equal(
			(baseline.get("result", {}) as Dictionary).get("outcome"),
			"victory",
			"formal Stage %d still produces the CombatEngine victory contract"
			% stage_number,
		)
		assert_equal(
			(baseline.get("initial_runtime", {}) as Dictionary).get(
				"boss_mechanic_id"
			),
			expected["mechanic_id"],
			"formal Stage %d exposes the resolved runtime identity" % stage_number,
		)
		var actions: Array = baseline.get("mechanic_actions", [])
		for required_action in expected["required_actions"]:
			assert_true(
				actions.has(required_action),
				"formal Stage %d emits %s" % [stage_number, required_action],
			)

	assert_true(
		_event_exists_at(
			_formal_boss_fingerprint(10, "run_to_completion")["events"],
			"stack_added",
			10.0,
		),
		"formal Black Wind emits its first stack at exact t=10",
	)
	assert_true(
		_event_exists_at(
			_formal_boss_fingerprint(20, "run_to_completion")["events"],
			"heal_tick",
			1.0,
		),
		"formal Tree King emits its first heal at exact t=1",
	)
	assert_true(
		_event_exists_at(
			_formal_boss_fingerprint(30, "run_to_completion")["events"],
			"phase_changed",
			15.0,
		),
		"formal Guardian changes phase at exact t=15",
	)
	var warden_events: Array = _formal_boss_fingerprint(
		50, "run_to_completion"
	)["events"]
	for transition in [
		["shield_activated", 20.0],
		["shield_expired", 25.0],
		["shield_activated", 40.0],
		["shield_expired", 45.0],
	]:
		assert_true(
			_event_exists_at(warden_events, transition[0], transition[1]),
			"formal Warden emits %s at exact t=%s" % transition,
		)


func _test_all_five_runtime_states_reset_on_same_engine() -> void:
	for stage_number in FORMAL_BOSSES:
		var rng = ScriptedRNGScript.new([0.0], 20000 + stage_number)
		var engine = CombatEngineScript.new(
			_configs["core_stats"], _configs["combat_runtime"], rng
		)
		var enemy = _enemy_factory.create_from_stage(
			_stage_repository.get_stage(stage_number)
		)
		var player := _passive_player()
		var skill: Dictionary = {}
		if stage_number == 40:
			player["atk"] = 1000.0
			player["crit_rate"] = 0.75
			skill = _skill_repository.get_primary_skill("warrior")
		assert_true(
			engine.start_battle(player, "warrior", 1, enemy, skill),
			"formal Stage %d reset fixture starts" % stage_number,
		)
		engine.advance(_mutation_boundary(stage_number))
		var mutated: Dictionary = engine.get_state()["boss_mechanic"]
		match stage_number:
			10:
				assert_true(int(mutated.get("stacks", 0)) > 0, "Black Wind mutates before reset")
			20:
				assert_true(float(mutated.get("next_trigger_at", 0.0)) > 1.0, "Tree schedule advances before reset")
			30:
				assert_equal(mutated.get("phase"), "overload", "Guardian overloads before reset")
			40:
				assert_true(int(mutated.get("stacks", 0)) > 0, "Hunter stacks before reset")
			50:
				assert_true(bool(mutated.get("shield_active", false)), "Warden shields before reset")

		var fresh_enemy = _enemy_factory.create_from_stage(
			_stage_repository.get_stage(stage_number)
		)
		assert_true(
			engine.start_battle(
				_passive_player(), "warrior", 1, fresh_enemy, {}
			),
			"same CombatEngine accepts fresh Stage %d encounter" % stage_number,
		)
		var fresh: Dictionary = engine.get_state()["boss_mechanic"]
		assert_approx(
			float(engine.get_state().get("simulation_time", -1.0)),
			0.0,
			"Stage %d fresh encounter resets battle time" % stage_number,
		)
		match stage_number:
			10:
				assert_equal(fresh.get("stacks"), 0, "Black Wind stacks do not leak")
				assert_approx(float(fresh.get("next_trigger_at")), 10.0, "Black Wind schedule resets")
			20:
				assert_approx(float(fresh.get("next_trigger_at")), 1.0, "Tree schedule restarts at t=1")
			30:
				assert_equal(fresh.get("phase"), "fortified", "Guardian restarts fortified")
				assert_approx(float(fresh.get("next_trigger_at")), 15.0, "Guardian transition resets")
			40:
				assert_equal(fresh.get("stacks"), 0, "Hunter stacks do not leak")
				assert_false(fresh.has("expires_at"), "Hunter expiry does not leak")
			50:
				assert_false(bool(fresh.get("shield_active", true)), "Warden restarts unshielded")
				assert_approx(float(fresh.get("next_trigger_at")), 20.0, "Warden activation resets")


func _test_session_boss_retry_fallback_and_fresh_challenge() -> void:
	var character = _new_character()
	character.foundation_hp = 2000.0
	character.foundation_atk = 0.0
	character.foundation_def = 0.0
	var fixture := _new_session_fixture(
		_progression(9, 8, false, 0, "progression"), character
	)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "formal Stage 10 Session starts")
	controller.advance(10.0)
	assert_true(
		int(controller.get_current_combat_state()["boss_mechanic"].get("stacks", 0)) >= 1,
		"first Stage 10 encounter reaches mutable Black Wind state",
	)

	for expected_failure in [1, 2, 3]:
		_advance_until_battle_finishes(controller, "Stage 10 failure %d" % expected_failure)
		var defeated: Dictionary = controller.get_state()
		assert_equal(defeated.get("phase"), PHASE_REVIVE, "Boss defeat enters revive")
		assert_equal(
			defeated.get("consecutive_boss_failures"),
			expected_failure,
			"Boss failure streak remains Session-owned",
		)
		controller.advance(float(defeated.get("phase_time_remaining", 0.0)))
		if expected_failure < 3:
			assert_equal(controller.get_state().get("current_stage_number"), 10, "Boss retry targets Stage 10")
			var retry_runtime: Dictionary = controller.get_current_combat_state().get(
				"boss_mechanic", {}
			)
			assert_equal(retry_runtime.get("stacks"), 0, "Boss retry creates fresh stacks")
			assert_approx(float(retry_runtime.get("next_trigger_at")), 10.0, "Boss retry creates a fresh schedule")

	var fallback: Dictionary = controller.get_state()
	assert_equal(fallback.get("current_stage_number"), 8, "third Boss failure falls back to stable Normal")
	assert_true(bool(fallback.get("progression_blocked_by_boss")), "fallback preserves the Boss bottleneck")
	assert_equal(
		controller.get_active_encounter_metadata().get("enemy_type_id"),
		"normal",
		"fallback encounter remains a formal Normal",
	)
	assert_true(
		(controller.get_current_combat_state().get("boss_mechanic", {}) as Dictionary).is_empty(),
		"fallback Normal has no Boss runtime snapshot",
	)
	assert_true(controller.continue_challenge(), "fallback accepts the formal Boss challenge route")
	_advance_until_battle_finishes(controller, "fallback Normal defeat")
	var fallback_defeat: Dictionary = controller.get_state()
	assert_equal(fallback_defeat.get("phase"), PHASE_REVIVE, "fallback defeat uses normal revive")
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 0.0
	character.foundation_def = 1000000000.0
	controller.advance(float(fallback_defeat.get("phase_time_remaining", 0.0)))
	assert_equal(controller.get_state().get("current_stage_number"), 10, "pending challenge returns to Stage 10")
	var challenged: Dictionary = controller.get_current_combat_state().get(
		"boss_mechanic", {}
	)
	assert_equal(challenged.get("stacks"), 0, "post-fallback Boss challenge starts fresh")
	assert_approx(float(challenged.get("next_trigger_at")), 10.0, "post-fallback Boss schedule starts at t=10")
	assert_equal(controller.get_state().get("consecutive_boss_failures"), 0, "challenge boundary resets the old streak")


func _test_stage_fifty_completion_and_terminal_repeat() -> void:
	var character = _new_character()
	character.foundation_hp = 1000000000000.0
	character.foundation_atk = 200000.0
	character.foundation_def = 1000000000000.0
	var fixture := _new_session_fixture(
		_progression(49, 48, false, 0, "progression"), character
	)
	var controller = fixture["controller"]
	assert_true(controller.start_auto_battle(), "formal terminal Stage 50 Session starts")
	var initial: Dictionary = controller.get_current_combat_state()["boss_mechanic"]
	assert_false(bool(initial.get("shield_active", true)), "first Stage 50 battle starts without shield")
	assert_approx(float(initial.get("next_trigger_at")), 20.0, "first Stage 50 activation is t=20")
	controller.advance(20.0)
	assert_true(
		bool(controller.get_current_combat_state()["boss_mechanic"].get("shield_active", false)),
		"first terminal battle reaches the shield-active window",
	)
	_advance_until_battle_finishes(controller, "Stage 50 first clear")
	var completed: Dictionary = controller.get_state()
	assert_equal(completed.get("phase"), PHASE_INTERMISSION, "Stage 50 victory enters intermission")
	assert_equal(completed.get("highest_cleared_stage"), 50, "Stage 50 records the final clear")
	assert_true(bool(completed.get("progression_complete")), "Stage 50 completes progression")
	assert_equal(
		(completed.get("last_reward_settlement", {}) as Dictionary).get("stage_number"),
		50,
		"Stage 50 victory preserves reward settlement ownership",
	)
	assert_true(
		bool((completed.get("last_reward_settlement", {}) as Dictionary).get("first_progression_clear", false)),
		"Stage 50 first clear is reported to reward settlement",
	)
	for event in controller.get_session_events():
		if String(event.get("type", "")) == "stage_changed":
			assert_true(
				int((event.get("payload", {}) as Dictionary).get("to_stage_number", 0)) <= 50,
				"terminal progression never creates Stage 51",
			)

	controller.advance(float(completed.get("phase_time_remaining", 0.0)))
	var repeated_session: Dictionary = controller.get_state()
	assert_equal(repeated_session.get("phase"), PHASE_BATTLE, "terminal repeat starts a new battle")
	assert_equal(repeated_session.get("current_stage_number"), 50, "terminal repeat remains Stage 50")
	assert_equal(repeated_session.get("battle_serial"), 2, "terminal repeat allocates a new encounter serial")
	assert_equal(fixture["session_rng"].call_count, 2, "terminal repeat allocates one fresh battle seed")
	var repeated: Dictionary = controller.get_current_combat_state()["boss_mechanic"]
	assert_false(bool(repeated.get("shield_active", true)), "terminal repeat does not inherit shield state")
	assert_approx(float(repeated.get("next_trigger_at")), 20.0, "terminal repeat restarts activation at t=20")
	assert_approx(
		float(controller.get_current_combat_state().get("simulation_time", -1.0)),
		0.0,
		"terminal repeat does not inherit battle time",
	)
	controller.advance(20.0)
	assert_true(
		bool(controller.get_current_combat_state()["boss_mechanic"].get("shield_active", false)),
		"terminal repeat independently activates its shield at t=20",
	)


func _test_rng_isolation_and_normal_elite_regression() -> void:
	for stage_number in FORMAL_BOSSES:
		var rng = ScriptedRNGScript.new([], 30000 + stage_number)
		var engine = CombatEngineScript.new(
			_configs["core_stats"], _configs["combat_runtime"], rng
		)
		assert_true(
			engine.start_battle(
				_passive_player(),
				"warrior",
				1,
				_enemy_factory.create_from_stage(
					_stage_repository.get_stage(stage_number)
				),
				{},
			),
			"formal Stage %d zero-RNG fixture starts" % stage_number,
		)
		engine.advance(_passive_rng_boundary(stage_number))
		assert_equal(rng.call_count, 0, "Stage %d mechanic transitions consume zero RNG" % stage_number)

	var hunter_rng = ScriptedRNGScript.new([0.0], 40040)
	var hunter = CombatEngineScript.new(
		_configs["core_stats"], _configs["combat_runtime"], hunter_rng
	)
	var packet_player := _passive_player()
	packet_player["atk"] = 1000.0
	packet_player["crit_rate"] = 0.75
	assert_true(
		hunter.start_battle(
			packet_player,
			"warrior",
			1,
			_enemy_factory.create_from_stage(_stage_repository.get_stage(40)),
			_skill_repository.get_primary_skill("warrior"),
		),
		"Hunter critical-fact RNG fixture starts",
	)
	var normal_rng = ScriptedRNGScript.new([0.0], 40040)
	var normal = CombatEngineScript.new(
		_configs["core_stats"], _configs["combat_runtime"], normal_rng
	)
	assert_true(
		normal.start_battle(
			packet_player,
			"warrior",
			1,
			_enemy_factory.create_from_stage(_stage_repository.get_stage(1)),
			_skill_repository.get_primary_skill("warrior"),
		),
		"equivalent Normal critical packet fixture starts",
	)
	hunter.advance(0.0)
	normal.advance(0.0)
	assert_equal(hunter_rng.call_count, 1, "Hunter packet uses the existing critical roll once")
	assert_equal(hunter_rng.call_count, normal_rng.call_count, "Hunter hook adds no independent RNG roll")
	assert_equal(hunter.get_state()["boss_mechanic"].get("stacks"), 1, "Hunter consumes the resolved crit fact")

	for stage_number in [1, 9]:
		var engine = CombatEngineScript.new(
			_configs["core_stats"],
			_configs["combat_runtime"],
			ScriptedRNGScript.new([], 50000 + stage_number),
		)
		var player := _passive_player()
		player["atk"] = 1000000000.0
		assert_true(
			engine.start_battle(
				player,
				"warrior",
				1,
				_enemy_factory.create_from_stage(
					_stage_repository.get_stage(stage_number)
				),
				_skill_repository.get_primary_skill("warrior"),
			),
			"formal non-Boss Stage %d starts" % stage_number,
		)
		engine.run_to_completion()
		assert_equal(engine.get_result().to_dictionary().get("outcome"), "victory", "formal non-Boss combat result remains valid")
		assert_true((engine.get_state()["boss_mechanic"] as Dictionary).is_empty(), "formal non-Boss has no runtime")
		assert_true(_mechanic_events(engine.get_events()).is_empty(), "formal non-Boss emits no mechanic events")


func _test_real_event_presentation_integration() -> void:
	var stage: Dictionary = _stage_repository.get_stage(10)
	var engine = CombatEngineScript.new(
		_configs["core_stats"],
		_configs["combat_runtime"],
		ScriptedRNGScript.new([], 60010),
	)
	assert_true(
		engine.start_battle(
			_passive_player(),
			"warrior",
			1,
			_enemy_factory.create_from_stage(stage),
			{},
		),
		"formal presentation integration battle starts",
	)
	engine.advance(10.0)
	var mechanic_events := _mechanic_events(engine.get_events())
	assert_false(mechanic_events.is_empty(), "real CombatEngine produces a mechanic event")
	if mechanic_events.is_empty():
		return
	var formatter = CombatLogFormatterScript.new(
		_configs["skills"], _configs["boss_mechanics"]
	)
	var formatted := formatter.format_event(mechanic_events[0])
	assert_false(formatted.contains("boss_mechanic"), "real mechanic event avoids the unknown-event fallback")
	assert_contains(
		formatted,
		String((engine.get_state()["enemy"]["boss_mechanic"] as Dictionary).get("display_name_zh", "")),
		"real mechanic log uses the resolved Chinese mechanic name",
	)
	var combat_state: Dictionary = engine.get_state()
	var projection: Dictionary = BossMechanicPresenterScript.create_projection(
		stage, combat_state["enemy"], combat_state["boss_mechanic"]
	)
	assert_true(bool(projection.get("visible")), "formal Boss runtime produces a visible projection")
	assert_contains(projection.get("header", ""), String(stage.get("enemy_display_name_zh", "")), "projection uses the formal Boss name")
	assert_contains(
		projection.get("description", ""),
		String((combat_state["enemy"]["boss_mechanic"] as Dictionary).get("description_zh", "")),
		"projection uses the resolved mechanic description",
	)
	for stage_number in [1, 9]:
		var enemy = _enemy_factory.create_from_stage(
			_stage_repository.get_stage(stage_number)
		)
		var hidden: Dictionary = BossMechanicPresenterScript.create_projection(
			_stage_repository.get_stage(stage_number), enemy.to_dictionary(), {}
		)
		assert_false(bool(hidden.get("visible")), "formal non-Boss Stage %d hides the Boss section" % stage_number)


func _formal_boss_fingerprint(stage_number: int, mode: String) -> Dictionary:
	var rng = ScriptedRNGScript.new([0.0], 10000 + stage_number)
	var engine = CombatEngineScript.new(
		_configs["core_stats"], _configs["combat_runtime"], rng
	)
	var enemy = _enemy_factory.create_from_stage(
		_stage_repository.get_stage(stage_number)
	)
	var enemy_snapshot: Dictionary = enemy.to_dictionary()
	assert_true(
		engine.start_battle(
			_integration_player(enemy_snapshot),
			"warrior",
			1,
			enemy,
			_skill_repository.get_primary_skill("warrior"),
		),
		"formal Stage %d %s fingerprint starts" % [stage_number, mode],
	)
	var initial_runtime: Dictionary = engine.get_state()["boss_mechanic"]
	if mode == "run_to_completion":
		engine.run_to_completion()
	elif mode == "large_delta":
		engine.advance(float(_configs["combat_runtime"]["max_battle_duration_seconds"]))
	else:
		var delta := 0.1
		if mode == "fps_30":
			delta = 1.0 / 30.0
		elif mode == "fps_60":
			delta = 1.0 / 60.0
		var frame_count := 0
		while not engine.is_finished() and frame_count < 100000:
			engine.advance(delta)
			frame_count += 1
		assert_true(engine.is_finished(), "formal Stage %d %s terminates" % [stage_number, mode])
	var events := _normalized_events(engine.get_events())
	return {
		"result": _normalize_variant(engine.get_result().to_dictionary()),
		"events": events,
		"mechanic_actions": _mechanic_actions(events),
		"initial_runtime": _normalize_variant(initial_runtime),
		"final_runtime": _normalize_variant(engine.get_state()["boss_mechanic"]),
		"processed_internal_events": engine.get_state()["processed_internal_events"],
		"rng_calls": rng.call_count,
	}


func _integration_player(enemy_snapshot: Dictionary) -> Dictionary:
	var combat_math = CombatMathScript.new(_configs["core_stats"])
	var reduction: float = combat_math.damage_reduction(
		float(enemy_snapshot.get("def", 0.0)), 0.0
	)
	var damage_ratio := maxf(0.000001, 1.0 - reduction)
	var attack := float(enemy_snapshot.get("max_hp", 0.0)) / (65.0 * damage_ratio)
	var player := _passive_player()
	player["atk"] = attack
	player["aps"] = 1.0
	player["crit_rate"] = 0.75
	return player


func _passive_player() -> Dictionary:
	return {
		"hp": 1000000000000.0,
		"atk": 0.0,
		"def": 1000000000000.0,
		"aps": 0.0,
		"crit_rate": 0.0,
		"crit_damage_multiplier": 1.5,
		"penetration": 0.0,
		"haste": 0.0,
		"skill_damage_multiplier": 1.0,
		"burn_damage_multiplier": 1.0,
		"basic_attack_damage_multiplier": 1.0,
		"boss_damage_multiplier": 1.0,
		"full_hp_damage_multiplier": 1.0,
		"low_hp_damage_multiplier": 1.0,
		"low_hp_damage_activation_ratio": 0.0,
		"crit_heal_max_hp_ratio": 0.0,
		"crit_heal_internal_cooldown_seconds": 0.0,
		"profession_parameters": {},
	}


func _new_session_fixture(progression: Dictionary, character) -> Dictionary:
	var session_rng = CountingSeedRNGScript.new(70005)
	var dependencies := {
		"character_state": character,
		"core_stats": _configs["core_stats"],
		"professions": _configs["professions"],
		"combat_runtime": _configs["combat_runtime"],
		"session_runtime": _configs["session_runtime"],
		"stage_repository": _stage_repository,
		"boss_mechanic_repository": _mechanic_repository,
		"enemy_factory": _enemy_factory,
		"skill_repository": _skill_repository,
		"session_rng": session_rng,
		"combat_rng_factory": Callable(self, "_create_scripted_combat_rng"),
		"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(
			_configs
		),
	}
	var controller = BattleSessionControllerScript.new(dependencies)
	assert_true(
		controller.restore_progression_snapshot(progression),
		"M10-05 Session fixture restores legal progression",
	)
	return {
		"controller": controller,
		"session_rng": session_rng,
	}


func _new_character():
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)


func _create_scripted_combat_rng(seed_value: int):
	return ScriptedRNGScript.new([], seed_value)


func _progression(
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


func _advance_until_battle_finishes(controller, label: String) -> void:
	for _step in range(1000):
		if String(controller.get_state().get("phase", "")) != PHASE_BATTLE:
			return
		controller.advance(1.0)
	assert_false(
		String(controller.get_state().get("phase", "")) == PHASE_BATTLE,
		"%s finishes within the formal battle duration" % label,
	)


func _mutation_boundary(stage_number: int) -> float:
	match stage_number:
		10:
			return 10.0
		20:
			return 1.0
		30:
			return 15.0
		40:
			return 0.0
		50:
			return 20.0
	return 0.0


func _passive_rng_boundary(stage_number: int) -> float:
	match stage_number:
		10:
			return 30.0
		20:
			return 3.0
		30:
			return 15.0
		40:
			return 5.0
		50:
			return 45.0
	return 0.0


func _mechanic_events(events: Array) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		if (
			typeof(event_value) == TYPE_DICTIONARY
			and String((event_value as Dictionary).get("type", "")) == "boss_mechanic"
		):
			matches.append((event_value as Dictionary).duplicate(true))
	return matches


func _mechanic_actions(events: Array) -> Array[String]:
	var actions: Array[String] = []
	for event in _mechanic_events(events):
		actions.append(String((event.get("payload", {}) as Dictionary).get("action", "")))
	return actions


func _event_exists_at(events: Array, action: String, timestamp: float) -> bool:
	for event in _mechanic_events(events):
		if (
			String((event.get("payload", {}) as Dictionary).get("action", "")) == action
			and is_equal_approx(float(event.get("sim_time", -1.0)), timestamp)
		):
			return true
	return false


func _normalized_events(events: Array) -> Array[Dictionary]:
	var normalized: Array[Dictionary] = []
	for event_value in events:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		normalized.append(_normalize_variant(event_value))
	return normalized


func _normalize_variant(value: Variant) -> Variant:
	if typeof(value) == TYPE_FLOAT:
		return snappedf(float(value), 0.000001)
	if typeof(value) == TYPE_DICTIONARY:
		var normalized_dictionary: Dictionary = {}
		for key in value:
			normalized_dictionary[key] = _normalize_variant(value[key])
		return normalized_dictionary
	if typeof(value) == TYPE_ARRAY:
		var normalized_array: Array = []
		for item in value:
			normalized_array.append(_normalize_variant(item))
		return normalized_array
	return value
