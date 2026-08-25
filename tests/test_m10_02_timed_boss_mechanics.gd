extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BalanceValidatorScript = preload("res://scripts/core/balance_validator.gd")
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
	_test_registry_dispatch_and_fresh_runtime()
	_test_six_level_priority_contract()
	_test_normal_and_deferred_runtime_boundaries()
	_test_black_wind_boundaries_linear_atk_and_events()
	_test_black_wind_large_delta_reset_and_event_budget()
	_test_tree_king_heal_ticks_and_cap()
	_test_tree_king_large_delta_and_zero_rng()
	_test_ruins_guardian_phase_boundary_and_skill_damage()
	_test_ruins_guardian_basic_status_and_critical_damage()
	_test_runtime_snapshot_and_event_detachment()
	_test_timed_mechanic_determinism_matrix()


func _test_registry_dispatch_and_fresh_runtime() -> void:
	var config := _mechanic(BLACK_WIND_ID)
	config["id"] = "type_driven_fixture"
	var enemy := _boss_enemy(config, 999, 1000.0, 100.0, 10.0, 0.0)
	var first = BossMechanicRegistryScript.create_runtime(config, enemy)
	var second = BossMechanicRegistryScript.create_runtime(config, enemy)
	assert_true(first != null, "registry resolves periodic ATK runtime by type")
	assert_true(second != null and second != first, "registry creates a fresh runtime per battle")
	if first == null or second == null:
		return
	assert_equal(
		first.get_snapshot().get("phase"),
		"stacking",
		"arbitrary Stage number still selects strategy from mechanic type",
	)
	first.process_due(10.0, _epsilon())
	assert_equal(first.get_snapshot().get("stacks"), 1, "first runtime mutates independently")
	assert_equal(second.get_snapshot().get("stacks"), 0, "second runtime retains fresh state")
	assert_true(
		BossMechanicRegistryScript.create_runtime(
			{"id": "unknown", "type": "unknown_type"}, enemy
		) == null,
		"registry rejects an unknown mechanic type",
	)


func _test_six_level_priority_contract() -> void:
	var priorities: Array = _configs["combat_runtime"].get(
		"same_timestamp_priorities", []
	)
	var ids: Array[String] = []
	var orders: Array[int] = []
	for priority_value in priorities:
		var priority: Dictionary = priority_value
		ids.append(String(priority.get("id", "")))
		orders.append(int(priority.get("order", 0)))
	assert_equal(
		ids,
		[
			"boss_mechanic",
			"status_tick",
			"player_skill",
			"player_basic_attack",
			"enemy_basic_attack",
			"status_expire",
		],
		"combat runtime exposes the frozen six-level priority order",
	)
	assert_equal(orders, [10, 20, 30, 40, 50, 60], "priority order values are unique and increasing")

	var missing := _copy_configs()
	((missing["combat_runtime"] as Dictionary)["same_timestamp_priorities"] as Array).remove_at(0)
	_assert_validation_error(
		missing,
		"missing priority 'boss_mechanic'",
		"validator requires the boss_mechanic priority",
	)
	var reordered := _copy_configs()
	var reordered_priorities: Array = (
		(reordered["combat_runtime"] as Dictionary)["same_timestamp_priorities"]
	)
	(reordered_priorities[0] as Dictionary)["order"] = 20
	(reordered_priorities[1] as Dictionary)["order"] = 10
	_assert_validation_error(
		reordered,
		"priority order must be boss_mechanic -> status_tick",
		"validator rejects a semantic priority reorder",
	)


func _test_normal_and_deferred_runtime_boundaries() -> void:
	var normal_engine = _new_engine(ScriptedRNGScript.new([], 1001))
	assert_true(
		normal_engine.start_battle(
			_player(1000.0, 0.0, 0.0, 0.0),
			"warrior",
			1,
			_normal_enemy(1000.0),
			{},
		),
		"Normal encounter starts without a mechanic runtime",
	)
	normal_engine.advance(30.0)
	assert_true(
		(normal_engine.get_state().get("boss_mechanic", {}) as Dictionary).is_empty(),
		"Normal encounter exposes a stable empty mechanic snapshot",
	)
	assert_true(
		_events_of_type(normal_engine.get_events(), "boss_mechanic").is_empty(),
		"Normal encounter emits no mechanic events",
	)

	var hunter_config := _mechanic(HUNTER_ID)
	var hunter_rng = ScriptedRNGScript.new([0.0], 1002)
	var hunter_engine = _new_engine(hunter_rng)
	var hunter_player := _player(1000000.0, 10.0, 1000000.0, 0.0)
	hunter_player["crit_rate"] = 0.75
	assert_true(
		hunter_engine.start_battle(
			hunter_player,
			"warrior",
			1,
			_boss_enemy(hunter_config, 123, 1000.0, 0.0, 100.0, 0.0),
			_direct_skill(100.0, 1.0, true),
		),
		"Stage 40 mechanic type starts as deferred no-op",
	)
	hunter_engine.advance(0.0)
	var hunter_snapshot: Dictionary = hunter_engine.get_state()["boss_mechanic"]
	assert_equal(hunter_snapshot.get("phase"), "deferred", "Hunter runtime is explicitly deferred")
	assert_false(hunter_snapshot.has("stacks"), "Hunter gains no M10-03 critical DEF stack")
	assert_approx(
		float(hunter_engine.get_state()["enemy"]["def"]),
		100.0,
		"Hunter base DEF truth remains unchanged",
	)
	assert_true(
		_events_of_type(hunter_engine.get_events(), "boss_mechanic").is_empty(),
		"Hunter emits no premature mechanic event",
	)

	var warden_config := _mechanic(WARDEN_ID)
	var warden_rng = ScriptedRNGScript.new([0.9], 1003)
	var warden_engine = _new_engine(warden_rng)
	var warden_player := _player(1000000.0, 100.0, 1000000.0, 0.05)
	assert_true(
		warden_engine.start_battle(
			warden_player,
			"warrior",
			1,
			_boss_enemy(warden_config, 456, 1000.0, 0.0, 0.0, 0.0),
			{},
		),
		"Stage 50 mechanic type starts as deferred no-op",
	)
	warden_engine.advance(20.0)
	var warden_damage := _player_damage_events(warden_engine.get_events())
	assert_equal(warden_damage.size(), 1, "Warden fixture produces one t=20 player packet")
	if not warden_damage.is_empty():
		assert_approx(
			float(warden_damage[0]["payload"]["attempted_damage"]),
			100.0,
			"Warden has no premature shield damage reduction",
		)
	var warden_snapshot: Dictionary = warden_engine.get_state()["boss_mechanic"]
	assert_equal(warden_snapshot.get("phase"), "deferred", "Warden runtime is explicitly deferred")
	assert_false(warden_snapshot.has("shield_active"), "Warden creates no M10-03 shield state")
	assert_true(
		_events_of_type(warden_engine.get_events(), "boss_mechanic").is_empty(),
		"Warden emits no premature shield transition",
	)

	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var factory = EnemyFactoryScript.new(
		_configs["combat_runtime"], _mechanic_repository
	)
	for stage_number in [40, 50]:
		var engine = _new_engine(ScriptedRNGScript.new([0.9], 1100 + stage_number))
		assert_true(
			engine.start_battle(
				_player(1000.0, 1000000000.0, 0.0, 0.0),
				"warrior",
				1,
				factory.create_from_stage(stage_repository.get_stage(stage_number)),
				_direct_skill(100.0, 1.0, false),
			),
			"formal deferred Boss Stage %d starts" % stage_number,
		)
		engine.run_to_completion()
		assert_equal(
			engine.get_result().outcome,
			"victory",
			"formal deferred Boss Stage %d completes through old combat" % stage_number,
		)
		assert_true(
			_events_of_type(engine.get_events(), "boss_mechanic").is_empty(),
			"formal deferred Boss Stage %d emits no timed behavior" % stage_number,
		)


func _test_black_wind_boundaries_linear_atk_and_events() -> void:
	var config := _mechanic(BLACK_WIND_ID)
	var rng = ScriptedRNGScript.new([], 2001)
	var engine = _new_engine(rng)
	assert_true(
		engine.start_battle(
			_player(1000000.0, 0.0, 0.0, 0.0),
			"warrior",
			1,
			_boss_enemy(config, 710, 1000000.0, 100.0, 0.0, 0.1),
			{},
		),
		"Black Wind exact-boundary fixture starts",
	)
	engine.advance(9.999)
	var before: Dictionary = engine.get_state()["boss_mechanic"]
	assert_equal(before.get("stacks"), 0, "Black Wind has zero stacks before t=10")
	assert_approx(float(before.get("effective_atk_multiplier")), 1.0, "zero stacks use Base ATK")
	engine.advance(0.001)
	var at_ten: Dictionary = engine.get_state()["boss_mechanic"]
	assert_equal(at_ten.get("stacks"), 1, "Black Wind gains one stack exactly at t=10")
	assert_approx(float(at_ten.get("effective_atk_multiplier")), 1.05, "one stack is +5% ATK")
	var enemy_damage := _enemy_damage_events(engine.get_events())
	assert_equal(enemy_damage.size(), 1, "enemy attacks once at the shared t=10 timestamp")
	if not enemy_damage.is_empty():
		assert_approx(
			float(enemy_damage[0]["payload"]["attempted_damage"]),
			105.0,
			"t=10 enemy attack uses the stack applied earlier at that timestamp",
		)
	var time_ten := _events_at_time(engine.get_events(), 10.0)
	assert_equal(time_ten[0].get("type"), "boss_mechanic", "boss mechanic event leads the t=10 stream")
	engine.advance(10.0)
	assert_equal(engine.get_state()["boss_mechanic"].get("stacks"), 2, "Black Wind has two stacks at t=20")
	assert_approx(
		float(engine.get_state()["boss_mechanic"].get("effective_atk_multiplier")),
		1.10,
		"two stacks linearly produce +10% ATK",
	)
	engine.advance(10.0)
	assert_equal(engine.get_state()["boss_mechanic"].get("stacks"), 3, "Black Wind has three stacks at t=30")
	assert_approx(
		float(engine.get_state()["boss_mechanic"].get("effective_atk_multiplier")),
		1.15,
		"three stacks linearly produce +15% rather than compounding",
	)
	assert_approx(
		float(engine.get_state()["enemy"]["atk"]),
		100.0,
		"Black Wind never overwrites battle-start Base ATK",
	)
	var mechanic_events := _events_of_type(engine.get_events(), "boss_mechanic")
	assert_equal(mechanic_events.size(), 3, "Black Wind emits every stack transition")
	for index in range(mechanic_events.size()):
		var payload: Dictionary = mechanic_events[index]["payload"]
		assert_equal(payload.get("boss_mechanic_id"), BLACK_WIND_ID, "Black Wind event id")
		assert_equal(payload.get("mechanic_type"), "periodic_atk_stack", "Black Wind event type")
		assert_equal(payload.get("action"), "stack_added", "Black Wind event action")
		assert_equal(payload.get("stacks"), index + 1, "Black Wind event stack count")
		assert_approx(float(mechanic_events[index]["sim_time"]), float((index + 1) * 10), "Black Wind event time")
	assert_equal(rng.call_count, 0, "Black Wind transitions and enemy attacks consume zero RNG")


func _test_black_wind_large_delta_reset_and_event_budget() -> void:
	var config := _mechanic(BLACK_WIND_ID)
	var runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	runtime["max_battle_duration_seconds"] = 30.0
	var engine = CombatEngineScript.new(
		_configs["core_stats"], runtime, ScriptedRNGScript.new([], 2101)
	)
	var enemy := _boss_enemy(config, 720, 1000.0, 0.0, 0.0, 0.0)
	assert_true(
		engine.start_battle(_player(1000.0, 0.0, 0.0, 0.0), "warrior", 1, enemy, {}),
		"Black Wind large-delta fixture starts",
	)
	engine.advance(30.0)
	assert_equal(
		_events_of_type(engine.get_events(), "boss_mechanic").size(),
		3,
		"one large delta processes t=10,20,30 individually",
	)
	assert_equal(engine.get_state()["boss_mechanic"].get("stacks"), 3, "large delta reaches three stacks")
	assert_true(engine.is_finished(), "large-delta fixture reaches its duration boundary")
	assert_true(
		engine.start_battle(_player(1000.0, 0.0, 0.0, 0.0), "warrior", 1, enemy, {}),
		"same CombatEngine accepts the next fresh battle",
	)
	assert_equal(engine.get_state()["boss_mechanic"].get("stacks"), 0, "new battle resets Black Wind stacks")
	assert_approx(
		float(engine.get_state()["boss_mechanic"].get("next_trigger_at")),
		10.0,
		"new battle resets Black Wind schedule",
	)

	var guarded_runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	guarded_runtime["max_battle_duration_seconds"] = 31.0
	guarded_runtime["max_processed_events"] = 2
	var guarded = CombatEngineScript.new(
		_configs["core_stats"], guarded_runtime, ScriptedRNGScript.new([], 2102)
	)
	assert_true(
		guarded.start_battle(
			_player(1000.0, 0.0, 0.0, 0.0), "warrior", 1, enemy, {}
		),
		"mechanic event-budget fixture starts",
	)
	guarded.advance(31.0)
	assert_equal(guarded.get_result().termination_reason, "max_processed_events", "mechanic transitions use the internal-event guard")
	assert_equal(
		_events_of_type(guarded.get_events(), "boss_mechanic").size(),
		2,
		"over-budget mechanic boundary does not execute",
	)


func _test_tree_king_heal_ticks_and_cap() -> void:
	var config := _mechanic(TREE_KING_ID)
	var full_rng = ScriptedRNGScript.new([], 3001)
	var full = _new_engine(full_rng)
	assert_true(
		full.start_battle(
			_player(1000.0, 0.0, 0.0, 0.0),
			"warrior",
			1,
			_boss_enemy(config, 730, 1000.0, 0.0, 0.0, 0.0),
			{},
		),
		"Tree King full-health fixture starts",
	)
	full.advance(0.999)
	assert_true(
		_events_of_type(full.get_events(), "boss_mechanic").is_empty(),
		"Tree King has no heal tick before t=1",
	)
	full.advance(0.001)
	var first_tick := _events_of_type(full.get_events(), "boss_mechanic")
	assert_equal(first_tick.size(), 1, "Tree King heals exactly at t=1")
	assert_approx(float(first_tick[0]["sim_time"]), 1.0, "first Tree King heal timestamp")
	assert_equal(first_tick[0]["payload"].get("action"), "heal_tick", "Tree King event action")
	assert_approx(float(first_tick[0]["payload"].get("requested_healing")), 8.0, "Tree King requests MaxHP x 0.008")
	assert_approx(float(first_tick[0]["payload"].get("effective_healing")), 0.0, "full-health heal has zero effective amount")
	full.advance(1.0)
	assert_equal(
		_events_of_type(full.get_events(), "boss_mechanic").size(),
		2,
		"full-health timer continues to its t=2 tick",
	)
	assert_approx(
		float(full.get_state()["boss_mechanic"].get("next_trigger_at")),
		3.0,
		"Tree King timer advances after zero-effective ticks",
	)
	assert_equal(full_rng.call_count, 0, "Tree King full-health ticks consume zero RNG")

	var damaged = _new_engine(ScriptedRNGScript.new([], 3002))
	assert_true(
		damaged.start_battle(
			_player(1000.0, 0.0, 0.0, 0.0),
			"warrior",
			1,
			_boss_enemy(config, 731, 1000.0, 0.0, 0.0, 0.0, 900.0),
			{},
		),
		"Tree King missing-health fixture starts",
	)
	damaged.advance(1.0)
	assert_approx(float(damaged.get_state()["enemy"]["current_hp"]), 908.0, "Tree King applies eight effective healing")
	var damaged_tick := _events_of_type(damaged.get_events(), "boss_mechanic")[0]
	assert_approx(float(damaged_tick["payload"]["requested_healing"]), 8.0, "damaged tick requested healing")
	assert_approx(float(damaged_tick["payload"]["effective_healing"]), 8.0, "damaged tick effective healing")

	var capped = _new_engine(ScriptedRNGScript.new([], 3003))
	assert_true(
		capped.start_battle(
			_player(1000.0, 0.0, 0.0, 0.0),
			"warrior",
			1,
			_boss_enemy(config, 732, 1000.0, 0.0, 0.0, 0.0, 995.0),
			{},
		),
		"Tree King cap fixture starts",
	)
	capped.advance(1.0)
	assert_approx(float(capped.get_state()["enemy"]["current_hp"]), 1000.0, "Tree King healing clamps to MaxHP")
	var cap_tick := _events_of_type(capped.get_events(), "boss_mechanic")[0]
	assert_approx(float(cap_tick["payload"]["requested_healing"]), 8.0, "cap tick preserves requested amount")
	assert_approx(float(cap_tick["payload"]["effective_healing"]), 5.0, "cap tick reports only missing HP as effective")


func _test_tree_king_large_delta_and_zero_rng() -> void:
	var rng = ScriptedRNGScript.new([], 3101)
	var engine = _new_engine(rng)
	assert_true(
		engine.start_battle(
			_player(1000.0, 0.0, 0.0, 0.0),
			"warrior",
			1,
			_boss_enemy(_mechanic(TREE_KING_ID), 733, 1000.0, 0.0, 0.0, 0.0, 900.0),
			{},
		),
		"Tree King large-delta fixture starts",
	)
	engine.advance(3.0)
	var events := _events_of_type(engine.get_events(), "boss_mechanic")
	assert_equal(events.size(), 3, "large delta processes three Tree King ticks")
	for index in range(events.size()):
		assert_approx(float(events[index]["sim_time"]), float(index + 1), "Tree King large-delta tick time")
	assert_approx(float(engine.get_state()["enemy"]["current_hp"]), 924.0, "three Tree King ticks heal 24 HP")
	assert_equal(rng.call_count, 0, "Tree King transitions add no RNG consumption")


func _test_ruins_guardian_phase_boundary_and_skill_damage() -> void:
	var config := _mechanic(RUINS_GUARDIAN_ID)
	var rng = ScriptedRNGScript.new([], 4001)
	var engine = _new_engine(rng)
	assert_true(
		engine.start_battle(
			_player(1000000.0, 300.0, 1000000.0, 0.0),
			"warrior",
			1,
			_boss_enemy(config, 740, 10000.0, 0.0, 100.0, 0.0),
			_direct_skill(15.0, 1.0, false),
		),
		"Ruins Guardian skill-boundary fixture starts",
	)
	var start_snapshot: Dictionary = engine.get_state()["boss_mechanic"]
	assert_equal(start_snapshot.get("phase"), "fortified", "Guardian starts fortified")
	assert_approx(float(start_snapshot.get("effective_def_multiplier")), 1.5, "fortified DEF multiplier is 1.5")
	engine.advance(14.999)
	assert_equal(engine.get_state()["boss_mechanic"].get("phase"), "fortified", "Guardian remains fortified for t<15")
	engine.advance(0.001)
	var overload: Dictionary = engine.get_state()["boss_mechanic"]
	assert_equal(overload.get("phase"), "overload", "Guardian enters overload exactly at t=15")
	assert_approx(float(overload.get("effective_def_multiplier")), 1.0, "overload restores Base DEF")
	assert_approx(float(overload.get("incoming_damage_multiplier")), 1.3, "overload exposes x1.30 incoming damage")
	assert_false(overload.has("next_trigger_at"), "one-shot Guardian transition has no later schedule")
	assert_approx(float(engine.get_state()["enemy"]["def"]), 100.0, "Guardian never overwrites Base DEF snapshot")
	var damage := _player_damage_events(engine.get_events())
	assert_true(damage.size() >= 2, "Guardian fixture produces t=0 and t=15 skill packets")
	if damage.size() >= 2:
		assert_approx(float(damage[0]["payload"]["attempted_damage"]), 120.0, "t=0 skill uses Base DEF x1.5")
		assert_approx(float(damage[1]["payload"]["attempted_damage"]), 195.0, "t=15 skill uses Base DEF then overload x1.30")
	var time_fifteen := _events_at_time(engine.get_events(), 15.0)
	assert_equal(time_fifteen[0].get("type"), "boss_mechanic", "Guardian transition leads the t=15 stream")
	var mechanic_event := _events_of_type(engine.get_events(), "boss_mechanic")[0]
	assert_equal(mechanic_event["payload"].get("action"), "phase_changed", "Guardian event action")
	assert_equal(mechanic_event["payload"].get("phase"), "overload", "Guardian event phase")
	assert_approx(float(mechanic_event["payload"].get("effective_modifier")), 1.3, "Guardian event exposes effective modifier")
	assert_equal(rng.call_count, 0, "non-critical Guardian skill fixture consumes zero RNG")


func _test_ruins_guardian_basic_status_and_critical_damage() -> void:
	var config := _mechanic(RUINS_GUARDIAN_ID)
	var basic_rng = ScriptedRNGScript.new([0.9], 4101)
	var basic = _new_engine(basic_rng)
	assert_true(
		basic.start_battle(
			_player(1000000.0, 300.0, 1000000.0, 1.0 / 15.0),
			"warrior",
			1,
			_boss_enemy(config, 741, 10000.0, 0.0, 100.0, 0.0),
			{},
		),
		"Guardian basic-attack fixture starts",
	)
	basic.advance(15.0)
	var basic_damage := _player_damage_events(basic.get_events())
	assert_equal(basic_damage.size(), 1, "Guardian fixture has one exact-t15 basic packet")
	if not basic_damage.is_empty():
		assert_equal(basic_damage[0]["payload"].get("attack_kind"), "basic_attack", "packet is a basic attack")
		assert_approx(float(basic_damage[0]["payload"]["attempted_damage"]), 195.0, "basic uses overload DEF and incoming hook")
	assert_equal(basic_rng.call_count, 1, "only the existing basic crit check consumes RNG")

	var status_rng = ScriptedRNGScript.new([], 4102)
	var status = _new_engine(status_rng)
	assert_true(
		status.start_battle(
			_player(1000000.0, 300.0, 1000000.0, 0.0),
			"mage",
			1,
			_boss_enemy(config, 742, 10000.0, 0.0, 100.0, 0.0),
			_status_skill_at_fifteen(),
		),
		"Guardian status-tick fixture starts",
	)
	status.advance(15.0)
	var status_damage := _damage_events_of_kind(status.get_events(), "status_tick")
	assert_equal(status_damage.size(), 1, "Guardian fixture has one exact-t15 status packet")
	if not status_damage.is_empty():
		assert_approx(float(status_damage[0]["payload"]["attempted_damage"]), 195.0, "status tick uses overload DEF and incoming hook")
	assert_equal(status_rng.call_count, 0, "non-critical status tick and Guardian transition consume zero RNG")

	var critical_rng = ScriptedRNGScript.new([0.0, 0.0], 4103)
	var critical = _new_engine(critical_rng)
	var critical_player := _player(1000000.0, 300.0, 1000000.0, 0.0)
	critical_player["crit_rate"] = 0.75
	critical_player["crit_damage_multiplier"] = 2.0
	assert_true(
		critical.start_battle(
			critical_player,
			"warrior",
			1,
			_boss_enemy(config, 743, 10000.0, 0.0, 100.0, 0.0),
			_direct_skill(15.0, 1.0, true),
		),
		"Guardian critical ordering fixture starts",
	)
	critical.advance(15.0)
	var critical_damage := _player_damage_events(critical.get_events())
	assert_true(critical_damage.size() >= 2, "critical fixture produces t=0 and t=15 packets")
	if critical_damage.size() >= 2:
		assert_approx(float(critical_damage[0]["payload"]["attempted_damage"]), 240.0, "fortified packet applies critical to 120")
		assert_approx(float(critical_damage[1]["payload"]["attempted_damage"]), 390.0, "overload packet applies critical then x1.30")
	var t_fifteen := _events_at_time(critical.get_events(), 15.0)
	var critical_index := _event_index(t_fifteen, "critical_hit")
	var damage_index := _event_index(t_fifteen, "damage_dealt")
	assert_true(critical_index >= 0 and damage_index > critical_index, "critical fact precedes unified damage settlement")
	assert_equal(critical_rng.call_count, 2, "Guardian mechanic adds no rolls around two existing crit checks")


func _test_runtime_snapshot_and_event_detachment() -> void:
	var engine = _new_engine(ScriptedRNGScript.new([], 5001))
	assert_true(
		engine.start_battle(
			_player(1000.0, 0.0, 0.0, 0.0),
			"warrior",
			1,
			_boss_enemy(_mechanic(BLACK_WIND_ID), 750, 1000.0, 0.0, 0.0, 0.0),
			{},
		),
		"detached mechanic snapshot fixture starts",
	)
	engine.advance(10.0)
	var state: Dictionary = engine.get_state()
	(state["boss_mechanic"] as Dictionary)["stacks"] = 999
	assert_equal(engine.get_state()["boss_mechanic"].get("stacks"), 1, "caller cannot mutate live runtime snapshot")
	var events: Array[Dictionary] = engine.get_events()
	var mechanic_event := _events_of_type(events, "boss_mechanic")[0]
	(mechanic_event["payload"] as Dictionary)["stacks"] = 999
	assert_equal(
		_events_of_type(engine.get_events(), "boss_mechanic")[0]["payload"].get("stacks"),
		1,
		"caller cannot mutate live mechanic event payload",
	)
	assert_equal(
		engine.get_state()["enemy"]["boss_mechanic"].get("interval_seconds"),
		10.0,
		"runtime mutation never writes into resolved mechanic config",
	)


func _test_timed_mechanic_determinism_matrix() -> void:
	for mechanic_id in [BLACK_WIND_ID, TREE_KING_ID, RUINS_GUARDIAN_ID]:
		var run_mode := _timed_fingerprint(mechanic_id, "run_to_completion")
		var replay := _timed_fingerprint(mechanic_id, "run_to_completion")
		assert_equal(replay, run_mode, "%s same-seed replay is identical" % mechanic_id)
		for mode in ["fps_10", "fps_30", "fps_60", "large_delta"]:
			var stepped := _timed_fingerprint(mechanic_id, mode)
			assert_equal(
				stepped,
				run_mode,
				"%s %s matches run_to_completion" % [mechanic_id, mode],
			)
		assert_equal(
			(run_mode["result"] as Dictionary).get("termination_reason"),
			"max_battle_duration",
			"%s deterministic fixture reaches its formal duration boundary" % mechanic_id,
		)
		assert_equal(run_mode.get("rng_calls"), 0, "%s timed transitions consume zero RNG" % mechanic_id)


func _timed_fingerprint(mechanic_id: String, mode: String) -> Dictionary:
	var runtime: Dictionary = _configs["combat_runtime"].duplicate(true)
	runtime["max_battle_duration_seconds"] = 31.0
	var rng = ScriptedRNGScript.new([], 6001)
	var engine = CombatEngineScript.new(_configs["core_stats"], runtime, rng)
	var current_hp := 900.0 if mechanic_id == TREE_KING_ID else 1000.0
	assert_true(
		engine.start_battle(
			_player(1000.0, 0.0, 0.0, 0.0),
			"warrior",
			1,
			_boss_enemy(_mechanic(mechanic_id), 888, 1000.0, 100.0, 100.0, 0.0, current_hp),
			{},
		),
		"%s %s deterministic fixture starts" % [mechanic_id, mode],
	)
	if mode == "run_to_completion":
		engine.run_to_completion()
	elif mode == "large_delta":
		engine.advance(31.0)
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
		assert_true(engine.is_finished(), "%s %s stepped fixture terminates" % [mechanic_id, mode])
	var state: Dictionary = engine.get_state()
	return {
		"result": engine.get_result().to_dictionary(),
		"events": engine.get_events(),
		"boss_mechanic": state["boss_mechanic"],
		"enemy_current_hp": state["enemy"]["current_hp"],
		"processed_internal_events": state["processed_internal_events"],
		"rng_calls": rng.call_count,
	}


func _new_engine(rng):
	return CombatEngineScript.new(
		_configs["core_stats"], _configs["combat_runtime"], rng
	)


func _mechanic(mechanic_id: String) -> Dictionary:
	return _mechanic_repository.get_mechanic(mechanic_id)


func _boss_enemy(
	mechanic: Dictionary,
	stage_number: int,
	maximum_hp: float,
	attack: float,
	defense: float,
	aps: float,
	current_hp: float = -1.0
) -> Dictionary:
	return {
		"unit_id": "enemy",
		"stage_number": stage_number,
		"enemy_type_id": "boss",
		"enemy_display_name_zh": "测试 Boss",
		"boss_mechanic_id": String(mechanic.get("id", "")),
		"boss_mechanic": mechanic.duplicate(true),
		"max_hp": maximum_hp,
		"current_hp": maximum_hp if current_hp < 0.0 else current_hp,
		"atk": attack,
		"def": defense,
		"aps": aps,
	}


func _normal_enemy(maximum_hp: float) -> Dictionary:
	return {
		"unit_id": "enemy",
		"stage_number": 1,
		"enemy_type_id": "normal",
		"max_hp": maximum_hp,
		"current_hp": maximum_hp,
		"atk": 0.0,
		"def": 0.0,
		"aps": 0.0,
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
		"id": "m10_02_direct_skill",
		"cooldown_seconds": cooldown,
		"damage_coefficient": coefficient,
		"hit_count": 1,
		"can_crit": can_crit,
	}


func _status_skill_at_fifteen() -> Dictionary:
	var skill := _direct_skill(100.0, 0.0, false)
	skill["status_on_hit"] = {
		"id": "m10_02_status",
		"duration_seconds": 15.0,
		"tick_interval_seconds": 15.0,
		"damage_coefficient": 1.0,
		"can_crit": false,
		"source_stat_id": "atk",
		"penetration_stat_id": "penetration",
		"multiplier_stat_ids": [],
		"refresh_resets_next_tick": false,
	}
	return skill


func _epsilon() -> float:
	return float(_configs["combat_runtime"].get("time_epsilon", 0.000000001))


func _events_of_type(events: Array, event_type: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		var event: Dictionary = event_value
		if String(event.get("type", "")) == event_type:
			matches.append(event)
	return matches


func _events_at_time(events: Array, timestamp: float) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		var event: Dictionary = event_value
		if is_equal_approx(float(event.get("sim_time", -1.0)), timestamp):
			matches.append(event)
	return matches


func _player_damage_events(events: Array) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in _events_of_type(events, "damage_dealt"):
		if String(event.get("source_id", "")) == "player":
			matches.append(event)
	return matches


func _enemy_damage_events(events: Array) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in _events_of_type(events, "damage_dealt"):
		if String(event.get("target_id", "")) == "player":
			matches.append(event)
	return matches


func _damage_events_of_kind(events: Array, attack_kind: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in _player_damage_events(events):
		if String((event["payload"] as Dictionary).get("attack_kind", "")) == attack_kind:
			matches.append(event)
	return matches


func _event_index(events: Array[Dictionary], event_type: String) -> int:
	for index in range(events.size()):
		if String(events[index].get("type", "")) == event_type:
			return index
	return -1


func _copy_configs() -> Dictionary:
	return _configs.duplicate(true)


func _assert_validation_error(
	configs: Dictionary, expected_fragment: String, message: String
) -> void:
	var errors: Array[String] = BalanceValidatorScript.validate_all(configs)
	assert_contains("\n".join(errors), expected_fragment, message)
