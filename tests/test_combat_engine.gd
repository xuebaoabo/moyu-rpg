extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const EnemyStateScript = preload("res://scripts/combat/enemy_state.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")

var _core_stats: Dictionary = {}
var _runtime: Dictionary = {}
var _skills


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_core_stats = balance.get_config("core_stats")
	_runtime = balance.get_config("combat_runtime")
	_skills = SkillRepositoryScript.new(balance.get_config("skills"))
	_test_invalid_initial_hp_is_rejected()
	_test_golden_mini_battle()
	_test_incremental_event_api()
	_test_fps_and_run_mode_independence()
	_test_warrior_heavy_slash()
	_test_ranger_rapid_shot_packets_and_rng()
	_test_rapid_shot_stops_after_target_death()
	_test_multi_hit_event_budget_guard()
	_test_mage_fireball_and_four_burn_ticks()
	_test_skill_and_burn_multipliers()
	_test_burn_refresh_preserves_cadence_and_updates_snapshot()
	_test_status_tick_death_preempts_same_time_skill()
	_test_haste_and_independent_attack_clock()
	_test_snapshot_isolation()
	_test_timeout()


func _test_invalid_initial_hp_is_rejected() -> void:
	for invalid_player_hp in [0.0, -1.0]:
		var player_engine = _new_engine(ScriptedRNGScript.new([], 10))
		var player := _player_stats()
		player["hp"] = invalid_player_hp
		assert_false(
			player_engine.start_battle(
				player, "warrior", 1, _enemy(100.0, 0.0, 0.0, 0.0)
			),
			"player max HP %.1f is rejected" % invalid_player_hp
		)
		_assert_engine_never_started(player_engine, "invalid player max HP")

	for invalid_enemy_max_hp in [0.0, -1.0]:
		var maximum_engine = _new_engine(ScriptedRNGScript.new([], 11))
		var maximum_snapshot := _enemy_snapshot(
			invalid_enemy_max_hp, 1.0
		)
		assert_false(
			maximum_engine.start_battle(
				_player_stats(), "warrior", 1, maximum_snapshot
			),
			"enemy max HP %.1f is rejected" % invalid_enemy_max_hp
		)
		_assert_engine_never_started(maximum_engine, "invalid enemy max HP")

	for invalid_enemy_current_hp in [0.0, -1.0]:
		var current_engine = _new_engine(ScriptedRNGScript.new([], 12))
		var current_snapshot := _enemy_snapshot(
			100.0, invalid_enemy_current_hp
		)
		assert_false(
			current_engine.start_battle(
				_player_stats(), "warrior", 1, current_snapshot
			),
			"enemy current HP %.1f is rejected" % invalid_enemy_current_hp
		)
		_assert_engine_never_started(current_engine, "invalid enemy current HP")


func _test_golden_mini_battle() -> void:
	var rng = ScriptedRNGScript.new([], 101)
	var engine = _new_engine(rng)
	assert_true(
		engine.start_battle(_player_stats(), "warrior", 1, _enemy(25.0, 4.0, 0.0, 1.0)),
		"golden battle starts"
	)
	var result = engine.run_to_completion()
	assert_true(result != null, "golden battle produces a result")
	if result == null:
		return
	assert_equal(result.outcome, "victory", "golden battle is a victory")
	_assert_termination_reason(engine, "unit_died", "golden battle")
	assert_approx(result.duration_seconds, 3.0, "golden battle lasts exactly three seconds")
	assert_approx(result.player_hp_remaining, 92.0, "golden player ends with 92 HP")
	assert_approx(result.enemy_hp_remaining, 0.0, "golden enemy ends with zero HP")
	assert_approx(result.player_effective_damage, 25.0, "golden player effective damage excludes overkill")
	assert_approx(result.enemy_effective_damage, 8.0, "golden enemy deals eight effective damage")
	assert_approx(result.average_dps, 25.0 / 3.0, "golden DPS uses effective damage")
	assert_equal(result.player_basic_attack_count, 3, "golden player attacks three times")
	assert_equal(result.enemy_basic_attack_count, 2, "dead enemy loses its same-time attack")
	assert_equal(result.skill_cast_count, 0, "golden fixture has no skill")
	assert_equal(result.damage_packet_count, 5, "golden fixture resolves five damage packets")
	assert_equal(rng.call_count, 3, "each executed player basic attack consumes one crit roll")
	var events: Array[Dictionary] = engine.get_events()
	assert_equal(events.size(), 13, "golden event sequence has the expected size")
	_assert_event_sequence_is_valid(events, "golden")
	events[0]["payload"]["seed"] = -1
	assert_equal(engine.get_events()[0]["payload"]["seed"], 101, "event queries return isolated copies")
	events = engine.get_events()
	var damage_events := _events_of_type(events, "damage_dealt")
	assert_approx(float(damage_events[4]["payload"]["attempted_damage"]), 10.0, "killing hit attempted damage")
	assert_approx(float(damage_events[4]["payload"]["effective_damage"]), 5.0, "killing hit effective damage")
	assert_approx(float(damage_events[4]["payload"]["overkill"]), 5.0, "killing hit overkill")
	var enemy_attacks := _events_of_type(events, "attack", "enemy")
	assert_equal(enemy_attacks.size(), 2, "enemy has no attack event after dying at t=3")
	assert_approx(float(enemy_attacks[0]["sim_time"]), 1.0, "first enemy attack is at t=1")
	assert_approx(float(enemy_attacks[1]["sim_time"]), 2.0, "second enemy attack is at t=2")


func _test_incremental_event_api() -> void:
	var engine = _new_engine(ScriptedRNGScript.new([], 102))
	assert_true(
		engine.start_battle(
			_player_stats(), "warrior", 1, _enemy(25.0, 4.0, 0.0, 1.0)
		),
		"incremental event fixture starts"
	)
	var initial_events: Array[Dictionary] = engine.get_events()
	assert_equal(initial_events.size(), 1, "start produces one event")
	assert_equal(
		engine.get_events_since(-10),
		initial_events,
		"negative event cursor returns all existing events"
	)
	assert_equal(
		engine.get_events_since(0),
		initial_events,
		"zero event cursor returns all existing events"
	)
	assert_true(
		engine.get_events_since(1).is_empty(),
		"cursor at the latest sequence has no increment"
	)

	engine.run_to_completion()
	var all_events: Array[Dictionary] = engine.get_events()
	var incremental_events: Array[Dictionary] = engine.get_events_since(1)
	assert_equal(
		incremental_events.size(),
		all_events.size() - 1,
		"incremental query excludes the cursor event"
	)
	for event_index in range(incremental_events.size()):
		assert_equal(
			incremental_events[event_index],
			all_events[event_index + 1],
			"incremental event %d preserves order and content" % event_index
		)
	var last_sequence := int(all_events[-1]["sequence"])
	assert_true(
		engine.get_events_since(last_sequence).is_empty(),
		"cursor at final sequence returns no events"
	)
	assert_true(
		engine.get_events_since(last_sequence + 100).is_empty(),
		"cursor beyond final sequence returns no events"
	)
	incremental_events[0]["payload"]["review_mutation"] = true
	assert_false(
		engine.get_events_since(1)[0]["payload"].has("review_mutation"),
		"incremental event payloads are isolated deep copies"
	)
	assert_equal(
		engine.get_events(),
		all_events,
		"incremental queries do not change legacy event history"
	)


func _test_fps_and_run_mode_independence() -> void:
	var run_mode := _simulate_fps_fixture("run_to_completion")
	for mode in ["fps_10", "fps_30", "fps_60"]:
		var stepped := _simulate_fps_fixture(mode)
		assert_equal(stepped["result"], run_mode["result"], "%s result matches run_to_completion" % mode)
		assert_equal(stepped["events"], run_mode["events"], "%s normalized events match run_to_completion" % mode)
	assert_equal((run_mode["result"] as Dictionary).get("outcome"), "victory", "FPS fixture reaches victory")
	_assert_event_sequence_is_valid(run_mode["events"], "FPS fixture")
	var replay := _simulate_fps_fixture("run_to_completion")
	assert_equal(replay, run_mode, "same seed and input reproduce the full battle")


func _test_warrior_heavy_slash() -> void:
	var rng = ScriptedRNGScript.new([0.0], 201)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["aps"] = 0.0
	player["crit_rate"] = 0.75
	assert_true(
		engine.start_battle(player, "warrior", 1, _enemy(100.0, 0.0, 0.0, 0.0), _skills.get_primary_skill("warrior")),
		"warrior skill battle starts"
	)
	engine.advance(0.0)
	var state: Dictionary = engine.get_state()
	assert_approx(float(state["enemy"]["current_hp"]), 73.0, "heavy slash deals 180 percent ATK and can crit")
	assert_equal(int(state["metrics"]["skill_cast_count"]), 1, "heavy slash casts at t=0")
	assert_equal(int(state["metrics"]["critical_hit_count"]), 1, "heavy slash critical hit is recorded")
	assert_equal(rng.call_count, 1, "heavy slash consumes exactly one RNG roll")
	var cast_events := _events_of_type(engine.get_events(), "skill_cast")
	assert_approx(float(cast_events[0]["sim_time"]), 0.0, "heavy slash is ready at t=0")
	assert_approx(float(cast_events[0]["payload"]["cooldown_seconds"]), 4.0, "heavy slash uses four-second cooldown")


func _test_ranger_rapid_shot_packets_and_rng() -> void:
	var rng = ScriptedRNGScript.new([0.0, 0.9, 0.9], 301)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["aps"] = 0.0
	player["crit_rate"] = 0.75
	assert_true(
		engine.start_battle(player, "ranger", 1, _enemy(100.0, 0.0, 0.0, 0.0), _skills.get_primary_skill("ranger")),
		"rapid shot battle starts"
	)
	engine.advance(0.0)
	var state: Dictionary = engine.get_state()
	assert_approx(float(state["enemy"]["current_hp"]), 75.5, "rapid shot resolves three independent 70 percent packets")
	assert_equal(int(state["metrics"]["skill_cast_count"]), 1, "rapid shot casts once")
	assert_equal(int(state["metrics"]["damage_packet_count"]), 3, "rapid shot creates three damage packets")
	assert_equal(int(state["metrics"]["critical_hit_count"]), 1, "rapid shot packets roll crit independently")
	assert_equal(rng.call_count, 3, "three executed rapid shot packets consume three rolls")
	var damage_events := _events_of_type(engine.get_events(), "damage_dealt", "player")
	assert_equal(damage_events.size(), 3, "rapid shot emits three player damage events")
	for index in range(3):
		assert_equal(int(damage_events[index]["payload"]["hit_number"]), index + 1, "rapid shot hit order %d" % (index + 1))
		assert_equal(int(damage_events[index]["payload"]["hit_count"]), 3, "rapid shot reports total hit count")


func _test_rapid_shot_stops_after_target_death() -> void:
	var rng = ScriptedRNGScript.new([0.9, 0.9, 0.0], 302)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["aps"] = 0.0
	player["crit_rate"] = 0.75
	assert_true(
		engine.start_battle(player, "ranger", 1, _enemy(8.0, 0.0, 0.0, 0.0), _skills.get_primary_skill("ranger")),
		"lethal rapid shot battle starts"
	)
	engine.advance(0.0)
	var result = engine.get_result()
	assert_true(result != null, "rapid shot ends immediately when a packet kills")
	assert_equal(result.outcome, "victory", "lethal rapid shot wins")
	assert_approx(result.duration_seconds, 0.0, "lethal rapid shot resolves at t=0")
	assert_true(
		result.duration_seconds <= float(_runtime["time_epsilon"]),
		"lethal rapid shot duration is within the instant-kill epsilon"
	)
	assert_approx(result.player_effective_damage, 8.0, "instant kill still records real damage")
	assert_approx(result.average_dps, 0.0, "instant kill uses the undefined-DPS sentinel")
	assert_equal(result.damage_packet_count, 2, "only two rapid shot packets execute before death")
	assert_equal(rng.call_count, 2, "unexecuted rapid shot packet consumes no RNG")
	assert_equal(
		_events_of_type(engine.get_events(), "attack", "player").size(),
		2,
		"unexecuted rapid shot packet emits no attack"
	)


func _test_multi_hit_event_budget_guard() -> void:
	var guarded_runtime := _runtime.duplicate(true)
	guarded_runtime["max_processed_events"] = 5
	var rng = ScriptedRNGScript.new([], 303)
	var engine = CombatEngineScript.new(_core_stats, guarded_runtime, rng)
	var player := _player_stats()
	player["aps"] = 0.0
	var oversized_skill: Dictionary = _skills.get_primary_skill("ranger")
	oversized_skill["hit_count"] = 1000000
	assert_true(
		engine.start_battle(
			player,
			"ranger",
			1,
			_enemy(1000000000.0, 0.0, 0.0, 0.0),
			oversized_skill
		),
		"oversized multi-hit guard fixture starts"
	)
	engine.advance(0.0)
	var result = engine.get_result()
	assert_true(result != null, "event budget terminates oversized multi-hit at t=0")
	assert_equal(result.outcome, "timeout", "event budget uses the existing timeout outcome")
	assert_approx(result.duration_seconds, 0.0, "multi-hit guard terminates without advancing time")
	assert_equal(result.skill_cast_count, 1, "guard fixture emits one skill cast")
	assert_equal(result.damage_packet_count, 4, "only budgeted multi-hit packets execute")
	assert_equal(rng.call_count, 4, "blocked multi-hit packets consume no RNG")
	assert_equal(
		_events_of_type(engine.get_events(), "attack", "player").size(),
		4,
		"blocked multi-hit packets emit no attack events"
	)
	assert_true(
		result.damage_packet_count < int(oversized_skill["hit_count"]),
		"event guard does not run the complete oversized hit count"
	)
	assert_equal(
		int(engine.get_state()["processed_internal_events"]),
		6,
		"the first over-budget packet triggers termination"
	)
	_assert_termination_reason(engine, "max_processed_events", "multi-hit guard")


func _test_mage_fireball_and_four_burn_ticks() -> void:
	var rng = ScriptedRNGScript.new([0.0], 401)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["aps"] = 0.0
	player["crit_rate"] = 0.75
	assert_true(
		engine.start_battle(player, "mage", 1, _enemy(100.0, 0.0, 0.0, 0.0), _skills.get_primary_skill("mage")),
		"fireball battle starts"
	)
	engine.advance(0.0)
	player["atk"] = 1000.0
	engine.advance(4.0)
	var state: Dictionary = engine.get_state()
	assert_approx(float(state["enemy"]["current_hp"]), 57.0, "critical fireball plus four burn ticks deals 43 damage")
	assert_equal(int(state["metrics"]["skill_cast_count"]), 1, "fireball casts once before t=4")
	assert_equal(int(state["metrics"]["damage_packet_count"]), 5, "fireball creates one direct and four DOT packets")
	assert_equal(int(state["metrics"]["critical_hit_count"]), 1, "fireball can crit while burn never crits")
	assert_equal(rng.call_count, 1, "only fireball direct damage consumes an RNG roll")
	var tick_events := _events_of_type(engine.get_events(), "status_tick")
	assert_equal(tick_events.size(), 4, "burn ticks exactly four times")
	for index in range(4):
		assert_approx(float(tick_events[index]["sim_time"]), float(index + 1), "burn tick %d timestamp" % (index + 1))
	assert_true((state["active_statuses"] as Dictionary).is_empty(), "burn expires after its fourth tick")
	var burn_damage := _status_tick_damage_events(engine.get_events())
	for event in burn_damage:
		assert_approx(float(event["payload"]["attempted_damage"]), 2.5, "burn uses its t=0 ATK snapshot")


func _test_burn_refresh_preserves_cadence_and_updates_snapshot() -> void:
	var rng = ScriptedRNGScript.new([0.9, 0.9], 402)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["aps"] = 0.0
	player["haste"] = 1.0
	assert_true(
		engine.start_battle(player, "mage", 1, _enemy(1000.0, 0.0, 0.0, 0.0), _skills.get_primary_skill("mage")),
		"burn refresh battle starts"
	)
	engine.advance(2.5)
	var internal_state = engine._state
	var status_key: Variant = internal_state.active_statuses.keys()[0]
	var existing_status: Dictionary = internal_state.active_statuses[status_key]
	(existing_status["source_snapshot"] as Dictionary)["atk"] = 20.0
	internal_state.active_statuses[status_key] = existing_status
	engine.advance(2.5)
	var state: Dictionary = engine.get_state()
	assert_approx(
		float(state["enemy"]["current_hp"]),
		943.5,
		"burn refresh replaces source snapshot without resetting cadence"
	)
	assert_equal(rng.call_count, 2, "two fireball casts consume two rolls while burn consumes none")
	var applications := _events_of_type(engine.get_events(), "status_applied")
	assert_equal(applications.size(), 2, "burn is applied then refreshed")
	assert_false(bool(applications[0]["payload"]["refreshed"]), "first burn application is not a refresh")
	assert_true(bool(applications[1]["payload"]["refreshed"]), "second fireball refreshes burn")
	assert_approx(float(applications[1]["sim_time"]), 2.75, "haste moves second fireball to t=2.75")
	assert_approx(float(applications[1]["payload"]["next_tick_at"]), 3.0, "refresh retains existing next tick at t=3")
	assert_approx(float(applications[1]["payload"]["expires_at"]), 6.75, "refresh extends expiration from its cast time")
	var ticks := _events_of_type(engine.get_events(), "status_tick")
	assert_equal(ticks.size(), 5, "burn cadence produces ticks at t=1 through t=5")
	for index in range(5):
		assert_approx(float(ticks[index]["sim_time"]), float(index + 1), "refreshed burn tick %d cadence" % (index + 1))
	var tick_damage := _status_tick_damage_events(engine.get_events())
	assert_approx(float(tick_damage[0]["payload"]["attempted_damage"]), 2.5, "pre-refresh burn uses original ATK snapshot")
	assert_approx(
		float(tick_damage[1]["payload"]["attempted_damage"]),
		2.5,
		"second pre-refresh tick keeps original snapshot"
	)
	for index in range(2, 5):
		assert_approx(
			float(tick_damage[index]["payload"]["attempted_damage"]),
			2.5,
			"refresh replaces the prior status source snapshot"
		)


func _test_skill_and_burn_multipliers() -> void:
	var rng = ScriptedRNGScript.new([0.9], 403)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["aps"] = 0.0
	player["skill_damage_multiplier"] = 2.0
	player["burn_damage_multiplier"] = 3.0
	assert_true(
		engine.start_battle(
			player,
			"mage",
			1,
			_enemy(200.0, 0.0, 0.0, 0.0),
			_skills.get_primary_skill("mage")
		),
		"skill and burn multiplier fixture starts"
	)
	engine.advance(1.0)
	var damage_events := _events_of_type(engine.get_events(), "damage_dealt", "player")
	assert_equal(damage_events.size(), 2, "multiplier fixture resolves direct damage and one burn tick")
	assert_approx(
		float(damage_events[0]["payload"]["attempted_damage"]),
		44.0,
		"skill multiplier applies to fireball direct damage"
	)
	assert_approx(
		float(damage_events[1]["payload"]["attempted_damage"]),
		15.0,
		"skill and burn multipliers both apply to burn"
	)
	assert_equal(rng.call_count, 1, "multiplied burn still consumes no RNG")


func _test_status_tick_death_preempts_same_time_skill() -> void:
	var rng = ScriptedRNGScript.new([0.9], 404)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["aps"] = 0.0
	player["haste"] = 0.375
	assert_true(
		engine.start_battle(
			player,
			"mage",
			1,
			_enemy(31.0, 0.0, 0.0, 0.0),
			_skills.get_primary_skill("mage")
		),
		"status priority fixture starts"
	)
	var result = engine.run_to_completion()
	assert_equal(result.outcome, "victory", "burn tick wins the status priority fixture")
	assert_approx(result.duration_seconds, 4.0, "lethal fourth burn tick occurs at t=4")
	assert_equal(result.skill_cast_count, 1, "same-time second fireball is canceled after burn kills")
	assert_equal(rng.call_count, 1, "canceled same-time fireball consumes no RNG")
	var time_four_events := _events_at_time(engine.get_events(), 4.0, "status_tick", "player")
	assert_equal(time_four_events.size(), 1, "status tick executes at the shared t=4 timestamp")
	assert_equal(
		_events_of_type(engine.get_events(), "skill_cast").size(),
		1,
		"no skill event is emitted after status-tick death"
	)


func _test_haste_and_independent_attack_clock() -> void:
	var rng = ScriptedRNGScript.new([], 501)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["haste"] = 1.0
	assert_true(
		engine.start_battle(player, "warrior", 1, _enemy(1000.0, 0.0, 0.0, 0.0), _skills.get_primary_skill("warrior")),
		"haste fixture starts"
	)
	engine.advance(4.0)
	var state: Dictionary = engine.get_state()
	assert_equal(int(state["metrics"]["skill_cast_count"]), 3, "100 percent haste yields heavy slash at t=0,2,4")
	assert_equal(
		int(state["metrics"]["player_basic_attack_count"]),
		4,
		"skill haste does not move one-per-second basic attacks"
	)
	var casts := _events_of_type(engine.get_events(), "skill_cast")
	assert_approx(float(casts[0]["sim_time"]), 0.0, "first hasted cast timestamp")
	assert_approx(float(casts[1]["sim_time"]), 2.0, "second hasted cast timestamp")
	assert_approx(float(casts[2]["sim_time"]), 4.0, "third hasted cast timestamp")
	var time_two_attacks := _events_at_time(engine.get_events(), 2.0, "attack", "player")
	assert_equal(time_two_attacks.size(), 2, "skill and basic attack both execute at t=2")
	assert_equal(
		time_two_attacks[0]["payload"]["attack_kind"],
		"skill",
		"skill priority precedes basic attack at the same timestamp"
	)
	assert_equal(
		time_two_attacks[1]["payload"]["attack_kind"],
		"basic_attack",
		"basic attack follows skill at the same timestamp"
	)


func _test_snapshot_isolation() -> void:
	var rng = ScriptedRNGScript.new([0.9], 601)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["aps"] = 0.0
	var enemy = _enemy(100.0, 0.0, 0.0, 0.0)
	var skill: Dictionary = _skills.get_primary_skill("warrior")
	assert_true(engine.start_battle(player, "warrior", 7, enemy, skill), "snapshot fixture starts")
	player["atk"] = 1000.0
	player["hp"] = 1.0
	enemy.current_hp = 1.0
	enemy.def = 1000.0
	skill["damage_coefficient"] = 100.0
	engine.advance(0.0)
	var state: Dictionary = engine.get_state()
	assert_approx(float(state["player"]["max_hp"]), 100.0, "player HP snapshot ignores external mutation")
	assert_approx(float(state["player"]["atk"]), 10.0, "player ATK snapshot ignores external mutation")
	assert_equal(state["player"]["profession_id"], "warrior", "profession identity is captured in snapshot")
	assert_equal(int(state["player"]["profession_level"]), 7, "profession level is captured in snapshot")
	assert_approx(float(state["enemy"]["current_hp"]), 82.0, "enemy and skill snapshots ignore external mutation")
	state["player"]["atk"] = -1.0
	assert_approx(float(engine.get_state()["player"]["atk"]), 10.0, "state queries cannot mutate the live battle snapshot")


func _test_timeout() -> void:
	var rng = ScriptedRNGScript.new([], 701)
	var engine = _new_engine(rng)
	var player := _player_stats()
	player["atk"] = 0.0
	player["aps"] = 0.0
	assert_true(engine.start_battle(player, "warrior", 1, _enemy(100.0, 0.0, 0.0, 0.0)), "timeout fixture starts")
	var result = engine.run_to_completion()
	assert_true(result != null, "timeout fixture terminates")
	assert_equal(result.outcome, "timeout", "unkillable fixture times out")
	assert_approx(result.duration_seconds, 600.0, "timeout occurs at configured 600 seconds")
	assert_approx(result.player_hp_remaining, 100.0, "timeout preserves player HP when no attacks occur")
	assert_approx(result.enemy_hp_remaining, 100.0, "timeout preserves enemy HP when no attacks occur")
	assert_equal(result.damage_packet_count, 0, "timeout fixture has no damage packets")
	assert_equal(result.event_count, 2, "timeout fixture emits start and end events")
	assert_equal(rng.call_count, 0, "timeout fixture consumes no RNG")
	_assert_termination_reason(engine, "max_battle_duration", "duration timeout")


func _simulate_fps_fixture(mode: String) -> Dictionary:
	var engine = _new_engine(GameRNGScript.new(24681357))
	var player := _player_stats()
	player["hp"] = 500.0
	player["atk"] = 20.0
	player["def"] = 5.0
	player["aps"] = 1.3
	player["crit_rate"] = 0.35
	assert_true(
		engine.start_battle(player, "ranger", 20, _enemy(300.0, 3.0, 10.0, 1.0), _skills.get_primary_skill("ranger")),
		"%s FPS fixture starts" % mode
	)
	if mode == "run_to_completion":
		engine.run_to_completion()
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
		assert_true(engine.is_finished(), "%s stepped simulation terminates" % mode)
	return {
		"result": engine.get_result().to_dictionary(),
		"events": engine.get_events(),
	}


func _new_engine(rng):
	return CombatEngineScript.new(_core_stats, _runtime, rng)


func _player_stats() -> Dictionary:
	return {
		"hp": 100.0,
		"atk": 10.0,
		"def": 0.0,
		"aps": 1.0,
		"crit_rate": 0.0,
		"crit_damage_multiplier": 1.5,
		"penetration": 0.0,
		"haste": 0.0,
		"skill_damage_multiplier": 1.0,
		"burn_damage_multiplier": 1.0,
	}


func _enemy(hp: float, atk: float, defense: float, aps: float):
	return EnemyStateScript.new(
		{
			"number": 0,
			"enemy_type_id": "fixture",
			"hp": hp,
			"atk": atk,
			"def": defense,
		},
		aps
	)


func _enemy_snapshot(maximum_hp: float, current_hp: float) -> Dictionary:
	return {
		"unit_id": "enemy",
		"stage_number": 0,
		"enemy_type_id": "fixture",
		"max_hp": maximum_hp,
		"current_hp": current_hp,
		"atk": 0.0,
		"def": 0.0,
		"aps": 0.0,
	}


func _assert_engine_never_started(engine, label: String) -> void:
	assert_true(engine.get_state().is_empty(), "%s leaves no combat state" % label)
	assert_true(engine.get_events().is_empty(), "%s emits no battle_started event" % label)
	assert_true(
		engine.get_events_since(0).is_empty(),
		"%s exposes no incremental events" % label
	)
	assert_true(engine.get_result() == null, "%s produces no combat result" % label)
	assert_false(engine.is_finished(), "%s is not reported as a finished battle" % label)


func _assert_termination_reason(engine, expected_reason: String, label: String) -> void:
	var result = engine.get_result()
	assert_true(result != null, "%s has a result for termination reason" % label)
	if result == null:
		return
	assert_equal(
		result.termination_reason,
		expected_reason,
		"%s exposes the termination reason" % label
	)
	assert_equal(
		result.to_dictionary().get("termination_reason"),
		expected_reason,
		"%s serializes the termination reason" % label
	)
	var end_events := _events_of_type(engine.get_events(), "battle_ended")
	assert_equal(end_events.size(), 1, "%s emits one battle-ended event" % label)
	if end_events.size() != 1:
		return
	assert_equal(
		end_events[0]["payload"].get("reason"),
		expected_reason,
		"%s result and battle-ended reason agree" % label
	)


func _events_of_type(
	events: Array,
	event_type: String,
	source_id: String = ""
) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event_value in events:
		var event: Dictionary = event_value
		if String(event.get("type", "")) != event_type:
			continue
		if not source_id.is_empty() and String(event.get("source_id", "")) != source_id:
			continue
		matches.append(event)
	return matches


func _events_at_time(
	events: Array,
	timestamp: float,
	event_type: String,
	source_id: String
) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in _events_of_type(events, event_type, source_id):
		if is_equal_approx(float(event["sim_time"]), timestamp):
			matches.append(event)
	return matches


func _status_tick_damage_events(events: Array) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in _events_of_type(events, "damage_dealt", "player"):
		if String(event["payload"].get("attack_kind", "")) == "status_tick":
			matches.append(event)
	return matches


func _assert_event_sequence_is_valid(events: Array, label: String) -> void:
	var previous_time := -1.0
	for index in range(events.size()):
		var event: Dictionary = events[index]
		assert_equal(int(event.get("sequence", 0)), index + 1, "%s event sequence %d" % [label, index + 1])
		var timestamp := float(event.get("sim_time", -1.0))
		assert_true(timestamp >= previous_time, "%s event time is nondecreasing at sequence %d" % [label, index + 1])
		previous_time = timestamp
