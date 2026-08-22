extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")

var _core: Dictionary = {}
var _runtime: Dictionary = {}
var _skill_repository


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_core = balance.get_config("core_stats")
	_runtime = balance.get_config("combat_runtime")
	_skill_repository = SkillRepositoryScript.new(balance.get_config("skills"))
	_test_attack_kind_specific_multipliers()
	_test_boss_damage_for_all_player_packets()
	_test_full_and_low_hp_dynamic_conditions()
	_test_multiplier_composition()
	_test_crit_heal_trigger_and_rng_behavior()
	_test_crit_heal_shared_icd()
	_test_crit_heal_packet_ordering()


func _test_attack_kind_specific_multipliers() -> void:
	var player := _player()
	player["basic_attack_damage_multiplier"] = 2.0
	var engine = _start_engine(
		player,
		_enemy("normal", 0.0),
		_skill_repository.get_primary_skill("mage"),
		[]
	)
	engine.advance(1.0)
	assert_approx(_packet_damage(engine, "skill", 1), 22.0, "basic_attack_damage does not affect skill hits")
	assert_approx(_packet_damage(engine, "status_tick", 1), 2.5, "basic_attack_damage does not affect burn ticks")
	assert_approx(_packet_damage(engine, "basic_attack", 1), 20.0, "basic_attack_damage affects direct player basics")

	player = _player()
	player["skill_damage_multiplier"] = 1.5
	engine = _start_engine(
		player,
		_enemy("normal", 0.0),
		_skill_repository.get_primary_skill("mage"),
		[]
	)
	engine.advance(1.0)
	assert_approx(_packet_damage(engine, "skill", 1), 33.0, "skill_damage affects direct skill damage")
	assert_approx(
		_packet_damage(engine, "status_tick", 1),
		3.75,
		"skill_damage remains in the formal burn source snapshot"
	)
	assert_approx(_packet_damage(engine, "basic_attack", 1), 10.0, "skill_damage does not affect basics")

	player = _player()
	player["burn_damage_multiplier"] = 2.0
	engine = _start_engine(
		player,
		_enemy("normal", 0.0),
		_skill_repository.get_primary_skill("mage"),
		[]
	)
	engine.advance(1.0)
	assert_approx(_packet_damage(engine, "skill", 1), 22.0, "burn_damage does not affect direct skill hits")
	assert_approx(_packet_damage(engine, "basic_attack", 1), 10.0, "burn_damage does not affect basics")
	assert_approx(_packet_damage(engine, "status_tick", 1), 5.0, "burn_damage affects only burn status damage")


func _test_boss_damage_for_all_player_packets() -> void:
	for enemy_type_id in ["normal", "elite", "boss"]:
		var player := _player()
		player["boss_damage_multiplier"] = 2.0
		var engine = _start_engine(
			player,
			_enemy(enemy_type_id, 0.0),
			_simple_skill(),
			[]
		)
		engine.advance(1.0)
		var expected := 20.0 if enemy_type_id == "boss" else 10.0
		assert_approx(
			_packet_damage(engine, "skill", 1),
			expected,
			"boss_damage %s direct skill rule" % enemy_type_id
		)
		assert_approx(
			_packet_damage(engine, "basic_attack", 1),
			expected,
			"boss_damage %s basic attack rule" % enemy_type_id
		)

	var boss_player := _player()
	boss_player["boss_damage_multiplier"] = 2.0
	var boss_engine = _start_engine(
		boss_player,
		_enemy("boss", 0.0),
		_skill_repository.get_primary_skill("mage"),
		[]
	)
	boss_engine.advance(1.0)
	assert_approx(_packet_damage(boss_engine, "skill", 1), 44.0, "boss_damage affects Boss skill hits")
	assert_approx(_packet_damage(boss_engine, "basic_attack", 1), 20.0, "boss_damage affects Boss basic hits")
	assert_approx(_packet_damage(boss_engine, "status_tick", 1), 5.0, "boss_damage affects Boss burn ticks")

	var normal_player := _player()
	normal_player["boss_damage_multiplier"] = 2.0
	var normal_engine = _start_engine(
		normal_player,
		_enemy("normal", 0.0),
		_skill_repository.get_primary_skill("mage"),
		[]
	)
	normal_engine.advance(1.0)
	assert_approx(_packet_damage(normal_engine, "status_tick", 1), 2.5, "boss_damage does not affect normal burn ticks")


func _test_full_and_low_hp_dynamic_conditions() -> void:
	var full_player := _player()
	full_player["full_hp_damage_multiplier"] = 2.0
	var full_engine = _start_engine(
		full_player,
		_enemy("normal", 0.0),
		_skill_repository.get_primary_skill("mage"),
		[]
	)
	full_engine.advance(1.0)
	assert_approx(_packet_damage(full_engine, "skill", 1), 44.0, "full_hp_damage affects a full-HP skill packet")
	assert_approx(_packet_damage(full_engine, "status_tick", 1), 5.0, "full_hp_damage affects a full-HP burn packet")
	assert_approx(_packet_damage(full_engine, "basic_attack", 1), 20.0, "full_hp_damage affects a full-HP basic packet")

	var injured_player := _player()
	injured_player["full_hp_damage_multiplier"] = 2.0
	var injured_enemy := _enemy("normal", 2.0)
	injured_enemy["atk"] = 10.0
	var injured_engine = _start_engine(
		injured_player,
		injured_enemy,
		_skill_repository.get_primary_skill("mage"),
		[]
	)
	injured_engine.advance(1.0)
	assert_approx(_packet_damage(injured_engine, "skill", 1), 44.0, "full-HP skill at t=0 receives the multiplier")
	assert_approx(_packet_damage(injured_engine, "status_tick", 1), 2.5, "burn rechecks HP after the player is hurt")
	assert_approx(_packet_damage(injured_engine, "basic_attack", 1), 10.0, "basic attack rechecks HP after the player is hurt")

	assert_approx(
		_basic_damage_after_enemy_hit(60.001),
		20.0,
		"low_hp_damage is active at 39.999 percent HP"
	)
	assert_approx(
		_basic_damage_after_enemy_hit(60.0),
		10.0,
		"low_hp_damage is inactive at exactly 40.000 percent HP"
	)

	var dynamic_player := _player()
	dynamic_player["aps"] = 4.0
	dynamic_player["full_hp_damage_multiplier"] = 3.0
	dynamic_player["low_hp_damage_multiplier"] = 2.0
	dynamic_player["low_hp_damage_activation_ratio"] = 0.4
	var dynamic_enemy := _enemy("normal", 1.0 / 0.6)
	dynamic_enemy["atk"] = 70.0
	var dynamic_engine = _start_engine(dynamic_player, dynamic_enemy, {}, [])
	dynamic_engine.advance(1.0)
	var basic_packets := _packet_damages(dynamic_engine, "basic_attack")
	assert_equal(basic_packets.size(), 4, "four basic packets execute around the HP transition")
	assert_approx(basic_packets[0], 30.0, "first packet sees full HP")
	assert_approx(basic_packets[1], 30.0, "second packet still sees full HP")
	assert_approx(basic_packets[2], 20.0, "packet after enemy damage sees low HP")
	assert_approx(basic_packets[3], 20.0, "later packet continues to use current low HP")


func _test_multiplier_composition() -> void:
	var player := _player()
	player["basic_attack_damage_multiplier"] = 1.2
	player["boss_damage_multiplier"] = 1.3
	player["low_hp_damage_multiplier"] = 1.4
	player["low_hp_damage_activation_ratio"] = 0.4
	var enemy := _enemy("boss", 1.0)
	enemy["atk"] = 70.0
	var engine = _start_engine(player, enemy, {}, [])
	engine.advance(2.0)
	var packets := _packet_damages(engine, "basic_attack")
	assert_true(packets.size() >= 2, "composition fixture reaches a low-HP packet")
	assert_approx(packets[1], 10.0 * 1.2 * 1.3 * 1.4, "different outgoing multiplier categories multiply together")


func _test_crit_heal_trigger_and_rng_behavior() -> void:
	var baseline_player := _player()
	baseline_player["aps"] = 4.0
	baseline_player["crit_rate"] = 0.75
	baseline_player["crit_damage_multiplier"] = 1.0
	var baseline_rng = ScriptedRNGScript.new([0.99, 0.99, 0.0], 31001)
	var baseline_enemy := _enemy("normal", 1.0 / 0.6)
	baseline_enemy["atk"] = 50.0
	var baseline_engine = _start_engine_with_rng(
		baseline_player, baseline_enemy, {}, baseline_rng
	)
	baseline_engine.advance(0.75)

	var heal_player := baseline_player.duplicate(true)
	heal_player["crit_heal_max_hp_ratio"] = 0.10
	heal_player["crit_heal_internal_cooldown_seconds"] = 0.50
	var heal_rng = ScriptedRNGScript.new([0.99, 0.99, 0.0], 31001)
	var heal_engine = _start_engine_with_rng(
		heal_player, baseline_enemy, {}, heal_rng
	)
	heal_engine.advance(0.75)
	var heal_state: Dictionary = heal_engine.get_state()
	assert_approx(heal_state["player"]["current_hp"], 60.0, "successful critical hit restores max-HP ratio")
	assert_equal(heal_state["metrics"]["crit_heal_trigger_count"], 1, "critical hit triggers one crit heal")
	assert_approx(heal_state["metrics"]["crit_heal_effective_healing"], 10.0, "crit heal records effective healing")
	assert_equal(heal_rng.call_count, baseline_rng.call_count, "crit heal consumes zero additional RNG calls")
	assert_equal(heal_rng.call_count, 3, "three crit-capable packets consume exactly three original rolls")
	assert_approx(baseline_engine.get_state()["player"]["current_hp"], 50.0, "no crit-heal equipment preserves old HP behavior")

	var non_crit_player := heal_player.duplicate(true)
	var non_crit_rng = ScriptedRNGScript.new([0.99, 0.99, 0.99], 31002)
	var non_crit_engine = _start_engine_with_rng(
		non_crit_player, baseline_enemy, {}, non_crit_rng
	)
	non_crit_engine.advance(0.75)
	assert_approx(non_crit_engine.get_state()["player"]["current_hp"], 50.0, "non-critical packet does not heal")
	assert_equal(non_crit_engine.get_state()["metrics"]["crit_heal_trigger_count"], 0, "non-critical packet never starts crit-heal ICD")

	var replay_rng_a = ScriptedRNGScript.new([0.99, 0.99, 0.0], 31003)
	var replay_rng_b = ScriptedRNGScript.new([0.99, 0.99, 0.0], 31003)
	var replay_a = _start_engine_with_rng(heal_player, baseline_enemy, {}, replay_rng_a)
	var replay_b = _start_engine_with_rng(heal_player, baseline_enemy, {}, replay_rng_b)
	replay_a.advance(0.75)
	replay_b.advance(0.75)
	assert_equal(replay_a.get_state(), replay_b.get_state(), "crit-heal combat remains deterministic")
	assert_equal(replay_a.get_events(), replay_b.get_events(), "crit-heal event stream remains deterministic")


func _test_crit_heal_shared_icd() -> void:
	var ranger_player := _player()
	ranger_player["aps"] = 0.0
	ranger_player["crit_rate"] = 0.75
	ranger_player["crit_damage_multiplier"] = 1.0
	ranger_player["crit_heal_max_hp_ratio"] = 0.10
	ranger_player["crit_heal_internal_cooldown_seconds"] = 0.50
	var ranger_enemy := _enemy("normal", 1.0)
	ranger_enemy["atk"] = 10.0
	var ranger_rng = ScriptedRNGScript.new([0.0, 0.0, 0.0, 0.0, 0.0, 0.0], 32001)
	var ranger_engine = _start_engine_with_rng(
		ranger_player,
		ranger_enemy,
		_skill_repository.get_primary_skill("ranger"),
		ranger_rng
	)
	ranger_engine.advance(4.5)
	var ranger_state: Dictionary = ranger_engine.get_state()
	assert_equal(ranger_state["metrics"]["critical_hit_count"], 6, "two Ranger casts produce six scripted critical hits")
	assert_equal(ranger_state["metrics"]["crit_heal_trigger_count"], 2, "same-time Ranger hits share one crit-heal ICD trigger per cast")
	assert_approx(ranger_state["metrics"]["crit_heal_effective_healing"], 10.0, "second Ranger cast heals only once")
	assert_approx(ranger_state["player"]["current_hp"], 70.0, "shared ICD prevents three same-time heals")
	assert_equal(ranger_rng.call_count, 6, "Ranger crit heal adds no RNG beyond six hit rolls")

	var expiry_player := _player()
	expiry_player["aps"] = 4.0
	expiry_player["crit_rate"] = 0.75
	expiry_player["crit_damage_multiplier"] = 1.0
	expiry_player["crit_heal_max_hp_ratio"] = 0.10
	expiry_player["crit_heal_internal_cooldown_seconds"] = 0.50
	var expiry_rng = ScriptedRNGScript.new([0.0, 0.0, 0.0, 0.0], 32002)
	var expiry_engine = _start_engine_with_rng(
		expiry_player, _enemy("normal", 0.0), {}, expiry_rng
	)
	expiry_engine.advance(1.0)
	assert_equal(expiry_engine.get_state()["metrics"]["crit_heal_trigger_count"], 2, "ICD expiry permits a later critical hit to trigger again")
	assert_approx(expiry_engine.get_state()["next_crit_heal_ready_time"], 1.25, "shared ICD advances from the latest accepted trigger")
	assert_approx(expiry_engine.get_state()["player"]["current_hp"], 100.0, "crit heal never overheals above max HP")
	assert_approx(expiry_engine.get_state()["metrics"]["crit_heal_effective_healing"], 0.0, "overheal is clamped to zero effective healing")


func _test_crit_heal_packet_ordering() -> void:
	var player := _player()
	player["aps"] = 4.0
	player["crit_rate"] = 0.75
	player["crit_damage_multiplier"] = 1.0
	player["full_hp_damage_multiplier"] = 3.0
	player["low_hp_damage_multiplier"] = 2.0
	player["low_hp_damage_activation_ratio"] = 0.4
	player["crit_heal_max_hp_ratio"] = 0.70
	player["crit_heal_internal_cooldown_seconds"] = 0.50
	var enemy := _enemy("normal", 1.0 / 0.6)
	enemy["atk"] = 70.0
	var rng = ScriptedRNGScript.new([0.99, 0.99, 0.0, 0.99], 33001)
	var engine = _start_engine_with_rng(player, enemy, {}, rng)
	engine.advance(1.0)
	var packets := _packet_damages(engine, "basic_attack")
	assert_equal(packets.size(), 4, "packet-order fixture executes four basics")
	assert_approx(packets[2], 20.0, "healing on the third packet cannot retroactively replace its low-HP modifier")
	assert_approx(packets[3], 30.0, "next packet sees crit heal restored full HP")
	assert_approx(engine.get_state()["player"]["current_hp"], 100.0, "large crit heal is capped at max HP")
	assert_equal(engine.get_state()["metrics"]["crit_heal_trigger_count"], 1, "packet-order fixture uses one shared ICD trigger")
	assert_equal(rng.call_count, 4, "packet-order crit heal consumes no extra RNG")


func _basic_damage_after_enemy_hit(enemy_attack: float) -> float:
	var player := _player()
	player["low_hp_damage_multiplier"] = 2.0
	player["low_hp_damage_activation_ratio"] = 0.4
	var enemy := _enemy("normal", 1.0)
	enemy["atk"] = enemy_attack
	var engine = _start_engine(player, enemy, {}, [])
	engine.advance(2.0)
	return _packet_damage(engine, "basic_attack", 2)


func _start_engine(
	player: Dictionary,
	enemy: Dictionary,
	skill: Dictionary,
	rolls: Array
):
	return _start_engine_with_rng(
		player, enemy, skill, ScriptedRNGScript.new(rolls, 30001)
	)


func _start_engine_with_rng(
	player: Dictionary,
	enemy: Dictionary,
	skill: Dictionary,
	rng
):
	var engine = CombatEngineScript.new(_core, _runtime, rng)
	assert_true(
		engine.start_battle(player, "test", 1, enemy, skill),
		"combat-effect fixture starts"
	)
	return engine


func _player() -> Dictionary:
	return {
		"hp": 100.0,
		"atk": 10.0,
		"def": 0.0,
		"aps": 1.0,
		"crit_rate": 0.0,
		"crit_damage_multiplier": 1.5,
		"penetration": 0.0,
		"haste": 0.0,
		"basic_attack_damage_multiplier": 1.0,
		"skill_damage_multiplier": 1.0,
		"burn_damage_multiplier": 1.0,
		"boss_damage_multiplier": 1.0,
		"full_hp_damage_multiplier": 1.0,
		"low_hp_damage_multiplier": 1.0,
		"low_hp_damage_activation_ratio": 0.0,
		"crit_heal_max_hp_ratio": 0.0,
		"crit_heal_internal_cooldown_seconds": 0.0,
		"profession_parameters": {},
	}


func _enemy(enemy_type_id: String, aps: float) -> Dictionary:
	return {
		"unit_id": "target",
		"stage_number": 1,
		"enemy_type_id": enemy_type_id,
		"max_hp": 1000000.0,
		"current_hp": 1000000.0,
		"atk": 0.0,
		"def": 0.0,
		"aps": aps,
	}


func _simple_skill() -> Dictionary:
	return {
		"id": "test_skill",
		"profession_id": "test",
		"cooldown_seconds": 100.0,
		"damage_coefficient": 1.0,
		"hit_count": 1,
		"can_crit": false,
	}


func _packet_damage(engine, attack_kind: String, packet_number: int) -> float:
	var packets := _packet_damages(engine, attack_kind)
	if packet_number <= 0 or packet_number > packets.size():
		return -1.0
	return float(packets[packet_number - 1])


func _packet_damages(engine, attack_kind: String) -> Array[float]:
	var damages: Array[float] = []
	for event in engine.get_events():
		if String(event.get("type", "")) != "damage_dealt":
			continue
		if String(event.get("source_id", "")) != "player":
			continue
		var payload: Dictionary = event.get("payload", {})
		if String(payload.get("attack_kind", "")) == attack_kind:
			damages.append(float(payload.get("attempted_damage", 0.0)))
	return damages
