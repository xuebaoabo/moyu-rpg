extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BossMechanicRegistryScript = preload(
	"res://scripts/combat/boss_mechanic_registry.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const BLACK_WIND_ID := "black_wind_chieftain_fury"
const TREE_KING_ID := "corrupted_tree_king_regeneration"
const RUINS_GUARDIAN_ID := "ruins_guardian_overload"
const HUNTER_ID := "abyss_hunter_critical_guard"
const WARDEN_ID := "abyss_warden_shield_cycle"

var _configs: Dictionary = {}
var _mechanic_repository


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_mechanic_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	_test_registry_dispatch()
	_test_hunter_basic_ordering_and_fatal_boundary()
	_test_hunter_multi_hit_ordering()
	_test_hunter_status_critical_contract()
	_test_hunter_shared_expiry_and_exact_priority()
	_test_hunter_cap_refresh_detachment_and_reset()
	_test_warden_schedule_and_large_delta()
	_test_warden_damage_packet_coverage()
	_test_warden_detachment_reset_and_zero_rng()
	_test_formal_stage_40_and_50_pipeline()
	_test_reactive_determinism_matrix()


func _test_registry_dispatch() -> void:
	var arbitrary_enemy := _boss_enemy({}, 777, 1000.0, 0.0, 100.0, 0.0)
	var hunter_config := _mechanic(HUNTER_ID)
	hunter_config["id"] = "arbitrary_hunter_fixture"
	var hunter = BossMechanicRegistryScript.create_runtime(
		hunter_config, arbitrary_enemy
	)
	assert_true(hunter != null, "registry resolves Hunter by mechanic type")
	if hunter != null:
		assert_equal(
			hunter.get_snapshot().get("phase"),
			"inactive",
			"arbitrary Stage number does not prevent Hunter type dispatch",
		)
		assert_equal(hunter.get_snapshot().get("stacks"), 0, "Hunter starts at zero stacks")

	var warden_config := _mechanic(WARDEN_ID)
	warden_config["id"] = "arbitrary_warden_fixture"
	var warden = BossMechanicRegistryScript.create_runtime(
		warden_config, arbitrary_enemy
	)
	assert_true(warden != null, "registry resolves Warden by mechanic type")
	if warden != null:
		assert_equal(
			warden.get_snapshot().get("phase"),
			"unshielded",
			"arbitrary Stage number does not prevent Warden type dispatch",
		)
		assert_false(bool(warden.get_snapshot().get("shield_active")), "Warden has no opening shield")

	var expected_phases := {
		BLACK_WIND_ID: "stacking",
		TREE_KING_ID: "regenerating",
		RUINS_GUARDIAN_ID: "fortified",
	}
	for mechanic_id in expected_phases:
		var config := _mechanic(String(mechanic_id))
		var runtime = BossMechanicRegistryScript.create_runtime(
			config, arbitrary_enemy
		)
		assert_true(runtime != null, "%s still resolves" % mechanic_id)
		if runtime != null:
			assert_equal(
				runtime.get_snapshot().get("phase"),
				expected_phases[mechanic_id],
				"%s M10-02 dispatch is unchanged" % mechanic_id,
			)


func _test_hunter_basic_ordering_and_fatal_boundary() -> void:
	var non_critical_rng = ScriptedRNGScript.new([0.9], 1001)
	var non_critical = _new_engine(non_critical_rng)
	var player := _player(1000000.0, 210.0, 1000000.0, 0.0)
	player["crit_rate"] = 0.75
	player["crit_damage_multiplier"] = 2.0
	assert_true(
		non_critical.start_battle(
			player,
			"warrior",
			1,
			_boss_enemy(_mechanic(HUNTER_ID), 999, 10000.0, 0.0, 100.0, 0.0),
			_direct_skill(100.0, 1.0, true),
		),
		"Hunter non-critical fixture starts",
	)
	non_critical.advance(0.0)
	assert_equal(non_critical.get_state()["boss_mechanic"].get("stacks"), 0, "non-critical packet adds no Hunter stack")
	assert_true(_mechanic_events(non_critical.get_events()).is_empty(), "non-critical packet emits no Hunter mechanic event")
	assert_equal(non_critical_rng.call_count, 1, "non-critical packet consumes only its existing crit roll")

	var critical_rng = ScriptedRNGScript.new([0.0], 1002)
	var critical = _new_engine(critical_rng)
	assert_true(
		critical.start_battle(
			player,
			"warrior",
			1,
			_boss_enemy(_mechanic(HUNTER_ID), 123, 10000.0, 0.0, 100.0, 0.0),
			_direct_skill(100.0, 1.0, true),
		),
		"Hunter critical fixture starts",
	)
	critical.advance(0.0)
	var damage := _player_damage_events(critical.get_events())
	assert_equal(damage.size(), 1, "Hunter fixture resolves one critical packet")
	if not damage.is_empty():
		assert_approx(
			float(damage[0]["payload"]["attempted_damage"]),
			210.0,
			"triggering critical packet uses pre-trigger Base DEF",
		)
	var snapshot: Dictionary = critical.get_state()["boss_mechanic"]
	assert_equal(snapshot.get("phase"), "guarded", "first critical activates Hunter guard")
	assert_equal(snapshot.get("stacks"), 1, "first critical adds one stack")
	assert_approx(float(snapshot.get("effective_def_multiplier")), 1.1, "one stack grants linear x1.10 DEF")
	assert_approx(float(critical.get_state()["enemy"]["def"]), 100.0, "Hunter never overwrites enemy Base DEF snapshot")
	var time_zero := _events_at_time(critical.get_events(), 0.0)
	var critical_index := _event_index(time_zero, "critical_hit")
	var damage_index := _event_index(time_zero, "damage_dealt")
	var stack_index := _boss_action_index(time_zero, "stack_added")
	assert_true(
		critical_index >= 0 and damage_index > critical_index and stack_index > damage_index,
		"critical_hit -> damage_dealt -> Hunter stack event ordering is explicit",
	)
	assert_equal(critical_rng.call_count, 1, "Hunter hook consumes zero extra RNG")

	var fatal_rng = ScriptedRNGScript.new([0.0], 1003)
	var fatal = _new_engine(fatal_rng)
	assert_true(
		fatal.start_battle(
			player,
			"warrior",
			1,
			_boss_enemy(_mechanic(HUNTER_ID), 321, 100.0, 0.0, 100.0, 0.0),
			_direct_skill(100.0, 1.0, true),
		),
		"fatal Hunter critical fixture starts",
	)
	fatal.advance(0.0)
	assert_true(fatal.is_finished(), "fatal critical ends battle through existing settlement")
	assert_true(_mechanic_events(fatal.get_events()).is_empty(), "fatal critical emits no mechanic event after battle_ended")
	assert_equal(fatal.get_state()["boss_mechanic"].get("stacks"), 0, "fatal packet does not mutate unused Hunter state")


func _test_hunter_multi_hit_ordering() -> void:
	var rng = ScriptedRNGScript.new([0.0, 0.0], 2001)
	var engine = _new_engine(rng)
	var player := _player(1000000.0, 210.0, 1000000.0, 0.0)
	player["crit_rate"] = 0.75
	player["crit_damage_multiplier"] = 2.0
	var skill := _direct_skill(100.0, 1.0, true)
	skill["hit_count"] = 2
	assert_true(
		engine.start_battle(
			player,
			"ranger",
			1,
			_boss_enemy(_mechanic(HUNTER_ID), 456, 10000.0, 0.0, 100.0, 0.0),
			skill,
		),
		"Hunter multi-hit fixture starts",
	)
	engine.advance(0.0)
	var damage := _player_damage_events(engine.get_events())
	assert_equal(damage.size(), 2, "two multi-hit packets settle independently")
	if damage.size() >= 2:
		assert_approx(float(damage[0]["payload"]["attempted_damage"]), 210.0, "Hit 1 critical uses zero-stack DEF")
		assert_approx(float(damage[1]["payload"]["attempted_damage"]), 200.0, "Hit 2 critical immediately uses one-stack DEF")
	var time_zero := _events_at_time(engine.get_events(), 0.0)
	var first_damage := _event_index_matching(time_zero, "damage_dealt", "hit_number", 1)
	var first_stack := _boss_action_index_with_stacks(time_zero, "stack_added", 1)
	var second_critical := _event_index_matching(time_zero, "critical_hit", "hit_number", 2)
	var second_damage := _event_index_matching(time_zero, "damage_dealt", "hit_number", 2)
	var second_stack := _boss_action_index_with_stacks(time_zero, "stack_added", 2)
	assert_true(
		first_damage >= 0
		and first_stack > first_damage
		and second_critical > first_stack
		and second_damage > second_critical
		and second_stack > second_damage,
		"Hit 1 hook completes before Hit 2 formula, while Hit 2 hook remains post-settlement",
	)
	assert_equal(engine.get_state()["boss_mechanic"].get("stacks"), 2, "two critical hits end at two stacks")
	assert_equal(rng.call_count, 2, "two hits consume exactly two existing crit rolls")


func _test_hunter_status_critical_contract() -> void:
	for critical_case in [true, false]:
		var rng_value := 0.0 if critical_case else 0.9
		var rng = ScriptedRNGScript.new([rng_value], 3001 if critical_case else 3002)
		var engine = _new_engine(rng)
		var player := _player(1000000.0, 210.0, 1000000.0, 0.0)
		player["crit_rate"] = 0.75
		player["crit_damage_multiplier"] = 2.0
		assert_true(
			engine.start_battle(
				player,
				"mage",
				1,
				_boss_enemy(_mechanic(HUNTER_ID), 654, 10000.0, 0.0, 100.0, 0.0),
				_status_skill(1.0, 1.0, true),
			),
			"Hunter status fixture starts",
		)
		engine.advance(1.0)
		var status_damage := _damage_events_of_kind(engine.get_events(), "status_tick")
		assert_equal(status_damage.size(), 1, "status fixture resolves one player-origin tick")
		assert_equal(
			engine.get_state()["boss_mechanic"].get("stacks"),
			1 if critical_case else 0,
			"only a truly critical player-origin status tick adds a Hunter stack",
		)
		assert_equal(
			_mechanic_events(engine.get_events()).size(),
			1 if critical_case else 0,
			"status tick mechanic event follows the resolved critical fact",
		)
		assert_equal(rng.call_count, 1, "status fixture consumes only its existing crit roll")


func _test_hunter_shared_expiry_and_exact_priority() -> void:
	var rng = ScriptedRNGScript.new([0.0, 0.0, 0.9, 0.9], 4001)
	var engine = _new_engine(rng)
	var player := _player(1000000.0, 210.0, 1000000.0, 1.0)
	player["crit_rate"] = 0.75
	player["crit_damage_multiplier"] = 2.0
	assert_true(
		engine.start_battle(
			player,
			"warrior",
			1,
			_boss_enemy(_mechanic(HUNTER_ID), 789, 10000.0, 0.0, 100.0, 0.0),
			_direct_skill(100.0, 1.0, true),
		),
		"Hunter shared-expiry fixture starts",
	)
	engine.advance(0.0)
	assert_approx(float(engine.get_state()["boss_mechanic"].get("expires_at")), 2.0, "t=0 first crit sets expiry t=2")
	engine.advance(1.0)
	assert_equal(engine.get_state()["boss_mechanic"].get("stacks"), 2, "t=1 basic critical adds the second stack")
	assert_approx(float(engine.get_state()["boss_mechanic"].get("expires_at")), 3.0, "t=1 critical refreshes the whole buff to t=3")
	engine.advance(1.0)
	assert_equal(engine.get_state()["boss_mechanic"].get("stacks"), 2, "stacks remain at the superseded t=2 expiry")
	engine.advance(1.0)
	var snapshot: Dictionary = engine.get_state()["boss_mechanic"]
	assert_equal(snapshot.get("stacks"), 0, "exact shared expiry clears all stacks")
	assert_equal(snapshot.get("phase"), "inactive", "expiry restores inactive phase")
	assert_false(snapshot.has("expires_at"), "inactive snapshot carries no stale expiry")
	var time_three := _events_at_time(engine.get_events(), 3.0)
	var cleared_index := _boss_action_index(time_three, "stacks_cleared")
	var basic_damage_index := _event_index_matching(
		time_three, "damage_dealt", "attack_kind", "basic_attack"
	)
	assert_true(cleared_index >= 0 and basic_damage_index > cleared_index, "exact expiry has boss_mechanic priority over player damage")
	if basic_damage_index >= 0:
		assert_approx(
			float(time_three[basic_damage_index]["payload"]["attempted_damage"]),
			105.0,
			"same-timestamp packet after expiry uses Base DEF",
		)
	var cleared_event := time_three[cleared_index] if cleared_index >= 0 else {}
	assert_equal(cleared_event.get("payload", {}).get("stacks"), 0, "expiry event exposes zero stacks")
	assert_approx(float(cleared_event.get("payload", {}).get("effective_modifier", 0.0)), 1.0, "expiry event exposes restored modifier")

	var exact_rng = ScriptedRNGScript.new([0.0, 0.9], 4002)
	var exact = _new_engine(exact_rng)
	var exact_player := player.duplicate(true)
	exact_player["aps"] = 0.5
	assert_true(
		exact.start_battle(
			exact_player,
			"warrior",
			1,
			_boss_enemy(_mechanic(HUNTER_ID), 790, 10000.0, 0.0, 100.0, 0.0),
			_direct_skill(100.0, 1.0, true),
		),
		"Hunter exact-t2 expiry fixture starts",
	)
	exact.advance(2.0)
	var time_two := _events_at_time(exact.get_events(), 2.0)
	var exact_clear := _boss_action_index(time_two, "stacks_cleared")
	var exact_damage := _event_index_matching(
		time_two, "damage_dealt", "attack_kind", "basic_attack"
	)
	assert_true(exact_clear >= 0 and exact_damage > exact_clear, "single t=0 stack clears before exact-t2 player packet")
	if exact_damage >= 0:
		assert_approx(float(time_two[exact_damage]["payload"]["attempted_damage"]), 105.0, "exact-t2 packet uses Base DEF after clear")
	assert_equal(exact.get_state()["boss_mechanic"].get("stacks"), 0, "single shared expiry leaves zero stacks at t=2")


func _test_hunter_cap_refresh_detachment_and_reset() -> void:
	var rng = ScriptedRNGScript.new([0.0, 0.0, 0.0, 0.0, 0.0, 0.0], 5001)
	var engine = _new_engine(rng)
	var player := _player(1000000.0, 210.0, 1000000.0, 1.0)
	player["crit_rate"] = 0.75
	player["crit_damage_multiplier"] = 2.0
	var skill := _direct_skill(100.0, 1.0, true)
	skill["hit_count"] = 5
	var enemy := _boss_enemy(_mechanic(HUNTER_ID), 987, 100000.0, 0.0, 100.0, 0.0)
	assert_true(engine.start_battle(player, "ranger", 1, enemy, skill), "Hunter cap fixture starts")
	engine.advance(1.0)
	var snapshot: Dictionary = engine.get_state()["boss_mechanic"]
	assert_equal(snapshot.get("stacks"), 5, "Hunter caps at five stacks")
	assert_approx(float(snapshot.get("effective_def_multiplier")), 1.5, "Hunter DEF caps at Base x1.50")
	assert_approx(float(snapshot.get("expires_at")), 3.0, "sixth critical refreshes shared expiry to t=3")
	var mechanic_events := _mechanic_events(engine.get_events())
	assert_equal(_boss_actions(mechanic_events, "stack_added").size(), 5, "five real increases emit five stack_added events")
	if not mechanic_events.is_empty():
		assert_equal(mechanic_events[0]["payload"].get("boss_mechanic_id"), HUNTER_ID, "Hunter event carries mechanic id")
		assert_equal(mechanic_events[0]["payload"].get("mechanic_type"), "post_critical_defense_stack", "Hunter event carries mechanic type")
	var refresh_events := _boss_actions(mechanic_events, "stacks_refreshed")
	assert_equal(refresh_events.size(), 1, "sixth critical emits one refresh-only event")
	if not refresh_events.is_empty():
		assert_equal(refresh_events[0]["payload"].get("stacks"), 5, "refresh event never reports a sixth stack")
		assert_approx(float(refresh_events[0]["payload"].get("effective_def_multiplier")), 1.5, "refresh event retains x1.50 DEF")
		assert_approx(float(refresh_events[0]["payload"].get("expires_at")), 3.0, "refresh event exposes new schedule truth")
	var time_one_damage := _damage_events_at_time(engine.get_events(), 1.0, "basic_attack")
	assert_equal(time_one_damage.size(), 1, "sixth critical is the t=1 basic packet")
	if not time_one_damage.is_empty():
		assert_approx(float(time_one_damage[0]["payload"]["attempted_damage"]), 168.0, "sixth critical uses existing five-stack DEF before refresh")
	assert_equal(rng.call_count, 6, "six critical packets consume six original rolls and no mechanic rolls")

	(snapshot as Dictionary)["stacks"] = 999
	assert_equal(engine.get_state()["boss_mechanic"].get("stacks"), 5, "caller cannot mutate Hunter runtime snapshot")
	var detached_events: Array[Dictionary] = engine.get_events()
	(detached_events[-1]["payload"] as Dictionary)["stacks"] = 999
	assert_equal(_mechanic_events(engine.get_events())[-1]["payload"].get("stacks"), 5, "caller cannot mutate Hunter event payload")

	var short_runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	short_runtime["max_battle_duration_seconds"] = 1.5
	var reset_rng = ScriptedRNGScript.new([0.0], 5002)
	var reset_engine = CombatEngineScript.new(_configs["core_stats"], short_runtime, reset_rng)
	assert_true(reset_engine.start_battle(player, "warrior", 1, enemy, _direct_skill(100.0, 1.0, true)), "Hunter reset first battle starts")
	reset_engine.run_to_completion()
	assert_true(reset_engine.start_battle(player, "warrior", 1, enemy, {}), "Hunter reset second battle starts on same engine")
	var reset_snapshot: Dictionary = reset_engine.get_state()["boss_mechanic"]
	assert_equal(reset_snapshot.get("stacks"), 0, "Hunter stack does not leak to next battle")
	assert_false(reset_snapshot.has("expires_at"), "Hunter expiry does not leak to next battle")


func _test_warden_schedule_and_large_delta() -> void:
	var rng = ScriptedRNGScript.new([], 6001)
	var engine = _new_engine(rng)
	var enemy := _boss_enemy(_mechanic(WARDEN_ID), 852, 10000.0, 0.0, 100.0, 0.0)
	assert_true(engine.start_battle(_player(1000000.0, 0.0, 1000000.0, 0.0), "warrior", 1, enemy, {}), "Warden schedule fixture starts")
	var start: Dictionary = engine.get_state()["boss_mechanic"]
	assert_equal(start.get("phase"), "unshielded", "Warden starts unshielded")
	assert_false(bool(start.get("shield_active")), "Warden has no battle-start shield")
	assert_approx(float(start.get("next_trigger_at")), 20.0, "first activation is scheduled at t=20")
	engine.advance(19.999)
	assert_false(bool(engine.get_state()["boss_mechanic"].get("shield_active")), "t<20 remains unshielded")
	engine.advance(0.001)
	assert_true(bool(engine.get_state()["boss_mechanic"].get("shield_active")), "exact t=20 activates shield")
	assert_approx(float(engine.get_state()["boss_mechanic"].get("incoming_damage_multiplier")), 0.3, "active shield exposes x0.30 incoming multiplier")
	engine.advance(5.0)
	assert_false(bool(engine.get_state()["boss_mechanic"].get("shield_active")), "exact t=25 expires shield")
	engine.advance(15.0)
	assert_true(bool(engine.get_state()["boss_mechanic"].get("shield_active")), "exact t=40 activates second shield")
	engine.advance(5.0)
	var end_snapshot: Dictionary = engine.get_state()["boss_mechanic"]
	assert_false(bool(end_snapshot.get("shield_active")), "exact t=45 expires second shield")
	assert_approx(float(end_snapshot.get("next_trigger_at")), 60.0, "expiration schedules next activation at t=60, not t=65")
	assert_approx(float(engine.get_state()["enemy"]["def"]), 100.0, "Warden shield never changes Base DEF")
	assert_false(end_snapshot.has("shield_hp"), "Warden runtime has no shield HP")
	var events := _mechanic_events(engine.get_events())
	_assert_warden_transition_stream(events)
	if not events.is_empty():
		assert_equal(events[0]["payload"].get("boss_mechanic_id"), WARDEN_ID, "Warden event carries mechanic id")
		assert_equal(events[0]["payload"].get("mechanic_type"), "periodic_damage_reduction_window", "Warden event carries mechanic type")
	assert_equal(rng.call_count, 0, "four Warden transitions consume zero RNG")

	var large = _new_engine(ScriptedRNGScript.new([], 6002))
	assert_true(large.start_battle(_player(1000000.0, 0.0, 1000000.0, 0.0), "warrior", 1, enemy, {}), "Warden large-delta fixture starts")
	large.advance(45.0)
	var large_events := _mechanic_events(large.get_events())
	_assert_warden_transition_stream(large_events)
	assert_equal(large.get_state()["boss_mechanic"], end_snapshot, "large delta reaches the same Warden state as stepped boundaries")


func _test_warden_damage_packet_coverage() -> void:
	var enemy := _boss_enemy(_mechanic(WARDEN_ID), 951, 100000.0, 0.0, 100.0, 0.0)
	var player := _player(1000000.0, 200.0, 1000000.0, 0.0)

	var skill = _new_engine(ScriptedRNGScript.new([], 7001))
	assert_true(skill.start_battle(player, "warrior", 1, enemy, _direct_skill(5.0, 1.0, false)), "Warden skill fixture starts")
	skill.advance(25.0)
	_assert_damage_at_shield_boundaries(skill.get_events(), "skill", "skill")

	var basic_rng = ScriptedRNGScript.new([], 7002)
	var basic = _new_engine(basic_rng)
	var basic_player := player.duplicate(true)
	basic_player["aps"] = 0.2
	assert_true(basic.start_battle(basic_player, "warrior", 1, enemy, {}), "Warden basic fixture starts")
	basic.advance(25.0)
	_assert_damage_at_shield_boundaries(basic.get_events(), "basic_attack", "basic")
	assert_equal(basic_rng.call_count, 5, "five basic packets retain five existing crit rolls")

	var status = _new_engine(ScriptedRNGScript.new([], 7003))
	assert_true(status.start_battle(player, "mage", 1, enemy, _status_skill(5.0, 1.0, false)), "Warden status fixture starts")
	status.advance(25.0)
	_assert_damage_at_shield_boundaries(status.get_events(), "status_tick", "status")
	assert_approx(float(status.get_state()["enemy"]["def"]), 100.0, "shield packet coverage never mutates DEF")


func _test_warden_detachment_reset_and_zero_rng() -> void:
	var runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	runtime["max_battle_duration_seconds"] = 21.0
	var rng = ScriptedRNGScript.new([], 8001)
	var engine = CombatEngineScript.new(_configs["core_stats"], runtime, rng)
	var enemy := _boss_enemy(_mechanic(WARDEN_ID), 159, 10000.0, 0.0, 100.0, 0.0)
	var player := _player(1000000.0, 0.0, 1000000.0, 0.0)
	assert_true(engine.start_battle(player, "warrior", 1, enemy, {}), "Warden reset first battle starts")
	engine.run_to_completion()
	var detached: Dictionary = engine.get_state()["boss_mechanic"]
	assert_true(bool(detached.get("shield_active")), "first battle ends during active shield")
	detached["shield_active"] = false
	detached["incoming_damage_multiplier"] = 999.0
	assert_true(bool(engine.get_state()["boss_mechanic"].get("shield_active")), "caller cannot mutate Warden shield state")
	assert_approx(float(engine.get_state()["boss_mechanic"].get("incoming_damage_multiplier")), 0.3, "caller cannot mutate Warden multiplier")
	assert_true(engine.start_battle(player, "warrior", 1, enemy, {}), "Warden reset second battle starts on same engine")
	var reset: Dictionary = engine.get_state()["boss_mechanic"]
	assert_false(bool(reset.get("shield_active")), "Warden shield does not leak to next battle")
	assert_approx(float(reset.get("next_trigger_at")), 20.0, "Warden schedule resets to first t=20 activation")
	assert_equal(rng.call_count, 0, "Warden schedule and reset consume zero RNG")


func _test_formal_stage_40_and_50_pipeline() -> void:
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var factory = EnemyFactoryScript.new(_configs["combat_runtime"], _mechanic_repository)
	var hunter_rng = ScriptedRNGScript.new([0.0], 9001)
	var hunter = _new_engine(hunter_rng)
	var hunter_player := _player(1000000000.0, 10000.0, 1000000000.0, 0.0)
	hunter_player["crit_rate"] = 0.75
	hunter_player["crit_damage_multiplier"] = 2.0
	assert_true(
		hunter.start_battle(
			hunter_player,
			"warrior",
			1,
			factory.create_from_stage(stage_repository.get_stage(40)),
			_direct_skill(100.0, 1.0, true),
		),
		"formal Stage 40 starts through StageRepository -> BossMechanicRepository -> EnemyFactory",
	)
	hunter.advance(0.0)
	assert_equal(hunter.get_state()["boss_mechanic"].get("boss_mechanic_id"), HUNTER_ID, "formal Stage 40 resolves Hunter config")
	assert_equal(hunter.get_state()["boss_mechanic"].get("stacks"), 1, "formal Stage 40 enables Hunter behavior")

	var warden = _new_engine(ScriptedRNGScript.new([], 9002))
	assert_true(
		warden.start_battle(
			_player(1000000000.0, 0.0, 1000000000.0, 0.0),
			"warrior",
			1,
			factory.create_from_stage(stage_repository.get_stage(50)),
			{},
		),
		"formal Stage 50 starts through the repository pipeline",
	)
	warden.advance(20.0)
	assert_equal(warden.get_state()["boss_mechanic"].get("boss_mechanic_id"), WARDEN_ID, "formal Stage 50 resolves Warden config")
	assert_true(bool(warden.get_state()["boss_mechanic"].get("shield_active")), "formal Stage 50 activates Warden shield at t=20")


func _test_reactive_determinism_matrix() -> void:
	for stage_number in [40, 50]:
		var baseline := _reactive_fingerprint(stage_number, "run_to_completion")
		var replay := _reactive_fingerprint(stage_number, "run_to_completion")
		assert_equal(replay, baseline, "Stage %d same-seed replay is identical" % stage_number)
		for mode in ["fps_10", "fps_30", "fps_60", "large_delta"]:
			assert_equal(
				_reactive_fingerprint(stage_number, mode),
				baseline,
				"Stage %d %s matches run_to_completion" % [stage_number, mode],
			)
		var actions := _boss_action_names(baseline["events"])
		if stage_number == 40:
			assert_true(actions.has("stacks_cleared"), "Hunter determinism fixture lives through expiry")
		else:
			assert_true(actions.has("shield_activated") and actions.has("shield_expired"), "Warden determinism fixture crosses activation and expiration")
			assert_true(_event_exists_at(baseline["events"], "boss_mechanic", 40.0), "Warden determinism fixture lives through t=40")


func _reactive_fingerprint(stage_number: int, mode: String) -> Dictionary:
	var runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	runtime["max_battle_duration_seconds"] = 6.0 if stage_number == 40 else 42.0
	var rng_values: Array = [0.0, 0.9, 0.0, 0.9, 0.9, 0.0, 0.9] if stage_number == 40 else []
	var rng = ScriptedRNGScript.new(rng_values, 10000 + stage_number)
	var engine = CombatEngineScript.new(_configs["core_stats"], runtime, rng)
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var factory = EnemyFactoryScript.new(_configs["combat_runtime"], _mechanic_repository)
	var player := _player(1000000000.0, 10000.0, 1000000000.0, 0.0)
	player["crit_rate"] = 0.75
	player["crit_damage_multiplier"] = 2.0
	var skill := _direct_skill(1.0 if stage_number == 40 else 10.0, 1.0, stage_number == 40)
	assert_true(
		engine.start_battle(
			player,
			"warrior",
			1,
			factory.create_from_stage(stage_repository.get_stage(stage_number)),
			skill,
		),
		"Stage %d %s determinism fixture starts" % [stage_number, mode],
	)
	if mode == "run_to_completion":
		engine.run_to_completion()
	elif mode == "large_delta":
		engine.advance(float(runtime["max_battle_duration_seconds"]))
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
		assert_true(engine.is_finished(), "Stage %d %s stepped fixture terminates" % [stage_number, mode])
	return {
		"result": engine.get_result().to_dictionary(),
		"events": engine.get_events(),
		"boss_mechanic": engine.get_state()["boss_mechanic"],
		"enemy_current_hp": engine.get_state()["enemy"]["current_hp"],
		"processed_internal_events": engine.get_state()["processed_internal_events"],
		"rng_calls": rng.call_count,
	}


func _new_engine(rng):
	return CombatEngineScript.new(_configs["core_stats"], _configs["combat_runtime"], rng)


func _mechanic(mechanic_id: String) -> Dictionary:
	return _mechanic_repository.get_mechanic(mechanic_id)


func _boss_enemy(
	mechanic: Dictionary,
	stage_number: int,
	maximum_hp: float,
	attack: float,
	defense: float,
	aps: float
) -> Dictionary:
	return {
		"unit_id": "enemy",
		"stage_number": stage_number,
		"enemy_type_id": "boss",
		"enemy_display_name_zh": "测试 Boss",
		"boss_mechanic_id": String(mechanic.get("id", "")),
		"boss_mechanic": mechanic.duplicate(true),
		"max_hp": maximum_hp,
		"current_hp": maximum_hp,
		"atk": attack,
		"def": defense,
		"aps": aps,
	}


func _player(hp: float, attack: float, defense: float, aps: float) -> Dictionary:
	return {
		"hp": hp,
		"atk": attack,
		"def": defense,
		"aps": aps,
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
	}


func _direct_skill(cooldown: float, coefficient: float, can_crit: bool) -> Dictionary:
	return {
		"id": "m10_03_direct_skill",
		"cooldown_seconds": cooldown,
		"damage_coefficient": coefficient,
		"hit_count": 1,
		"can_crit": can_crit,
	}


func _status_skill(interval: float, coefficient: float, can_crit: bool) -> Dictionary:
	var skill := _direct_skill(100.0, 0.0, false)
	skill["status_on_hit"] = {
		"id": "m10_03_status",
		"duration_seconds": 25.0,
		"tick_interval_seconds": interval,
		"damage_coefficient": coefficient,
		"can_crit": can_crit,
		"source_stat_id": "atk",
		"penetration_stat_id": "penetration",
		"multiplier_stat_ids": [],
		"refresh_resets_next_tick": false,
	}
	return skill


func _mechanic_events(events: Array) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		var event: Dictionary = event_value
		if String(event.get("type", "")) == "boss_mechanic":
			matches.append(event)
	return matches


func _player_damage_events(events: Array) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		var event: Dictionary = event_value
		if String(event.get("type", "")) == "damage_dealt" and String(event.get("source_id", "")) == "player":
			matches.append(event)
	return matches


func _damage_events_of_kind(events: Array, attack_kind: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in _player_damage_events(events):
		if String((event["payload"] as Dictionary).get("attack_kind", "")) == attack_kind:
			matches.append(event)
	return matches


func _damage_events_at_time(events: Array, timestamp: float, attack_kind: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in _damage_events_of_kind(events, attack_kind):
		if is_equal_approx(float(event.get("sim_time", -1.0)), timestamp):
			matches.append(event)
	return matches


func _events_at_time(events: Array, timestamp: float) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		var event: Dictionary = event_value
		if is_equal_approx(float(event.get("sim_time", -1.0)), timestamp):
			matches.append(event)
	return matches


func _event_index(events: Array[Dictionary], event_type: String) -> int:
	for index in range(events.size()):
		if String(events[index].get("type", "")) == event_type:
			return index
	return -1


func _event_index_matching(
	events: Array[Dictionary], event_type: String, payload_key: String, value: Variant
) -> int:
	for index in range(events.size()):
		var event := events[index]
		if String(event.get("type", "")) != event_type:
			continue
		if (event.get("payload", {}) as Dictionary).get(payload_key) == value:
			return index
	return -1


func _boss_action_index(events: Array[Dictionary], action: String) -> int:
	return _event_index_matching(events, "boss_mechanic", "action", action)


func _boss_action_index_with_stacks(
	events: Array[Dictionary], action: String, stacks: int
) -> int:
	for index in range(events.size()):
		var event := events[index]
		var payload: Dictionary = event.get("payload", {})
		if (
			String(event.get("type", "")) == "boss_mechanic"
			and String(payload.get("action", "")) == action
			and int(payload.get("stacks", -1)) == stacks
		):
			return index
	return -1


func _boss_actions(events: Array[Dictionary], action: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in events:
		if String((event.get("payload", {}) as Dictionary).get("action", "")) == action:
			matches.append(event)
	return matches


func _boss_action_names(events: Array) -> Array[String]:
	var actions: Array[String] = []
	for event in _mechanic_events(events):
		actions.append(String((event["payload"] as Dictionary).get("action", "")))
	return actions


func _event_exists_at(events: Array, event_type: String, timestamp: float) -> bool:
	for event_value in events:
		var event: Dictionary = event_value
		if String(event.get("type", "")) == event_type and is_equal_approx(float(event.get("sim_time", -1.0)), timestamp):
			return true
	return false


func _assert_warden_transition_stream(events: Array[Dictionary]) -> void:
	assert_equal(events.size(), 4, "Warden emits all four transitions through t=45")
	var expected_actions := ["shield_activated", "shield_expired", "shield_activated", "shield_expired"]
	var expected_times := [20.0, 25.0, 40.0, 45.0]
	for index in range(mini(events.size(), 4)):
		assert_equal(events[index]["payload"].get("action"), expected_actions[index], "Warden transition action %d" % index)
		assert_approx(float(events[index].get("sim_time", -1.0)), expected_times[index], "Warden transition time %d" % index)
		var expected_active := index % 2 == 0
		assert_equal(bool(events[index]["payload"].get("shield_active")), expected_active, "Warden event shield state %d" % index)
		assert_approx(float(events[index]["payload"].get("effective_modifier")), 0.3 if expected_active else 1.0, "Warden event modifier %d" % index)


func _assert_damage_at_shield_boundaries(
	events: Array, attack_kind: String, label: String
) -> void:
	var at_twenty := _damage_events_at_time(events, 20.0, attack_kind)
	var at_twenty_five := _damage_events_at_time(events, 25.0, attack_kind)
	assert_equal(at_twenty.size(), 1, "%s has one exact-t20 packet" % label)
	assert_equal(at_twenty_five.size(), 1, "%s has one exact-t25 packet" % label)
	if not at_twenty.is_empty():
		assert_approx(float(at_twenty[0]["payload"]["attempted_damage"]), 30.0, "%s exact-t20 packet receives shield x0.30" % label)
		var time_twenty := _events_at_time(events, 20.0)
		assert_true(_boss_action_index(time_twenty, "shield_activated") < _event_index_matching(time_twenty, "damage_dealt", "attack_kind", attack_kind), "%s activation precedes exact-t20 damage" % label)
	if not at_twenty_five.is_empty():
		assert_approx(float(at_twenty_five[0]["payload"]["attempted_damage"]), 100.0, "%s exact-t25 packet is unshielded" % label)
		var time_twenty_five := _events_at_time(events, 25.0)
		assert_true(_boss_action_index(time_twenty_five, "shield_expired") < _event_index_matching(time_twenty_five, "damage_dealt", "attack_kind", attack_kind), "%s expiration precedes exact-t25 damage" % label)
