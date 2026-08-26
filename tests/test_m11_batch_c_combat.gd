extends "res://tests/support/test_suite.gd"

const ActiveSkillResolverScript = preload(
	"res://scripts/combat/active_skill_resolver.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

var _configs: Dictionary = {}
var _skill_repository
var _active_skill_resolver


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_skill_repository = SkillRepositoryScript.new(_configs["skills"])
	_active_skill_resolver = ActiveSkillResolverScript.new(
		{
			"skill_repository": _skill_repository,
			"feature_unlock_resolver": FeatureUnlockResolverScript.new(
				_configs["progression"]
			),
		}
	)
	_test_secondary_unlock_and_detached_resolution()
	_test_warrior_setup_order_effect_interval_and_passive()
	_test_same_priority_skill_id_tie_break_and_battle_reset()
	_test_ranger_authoritative_critical_cooldown_reduction()
	_test_mage_cast_order_and_haste_snapshot()
	_test_five_boss_timeline_compatibility()
	_test_multi_skill_determinism_matrix()


func _test_secondary_unlock_and_detached_resolution() -> void:
	assert_true(_active_skill_resolver.is_valid(), "active skill resolver is valid")
	for profession_id in ["warrior", "ranger", "mage"]:
		var locked: Array[Dictionary] = _active_skill_resolver.resolve(
			profession_id, 18
		)
		var unlocked: Array[Dictionary] = _active_skill_resolver.resolve(
			profession_id, 19
		)
		assert_equal(locked.size(), 1, "%s has primary only before unlock" % profession_id)
		assert_equal(unlocked.size(), 2, "%s has primary plus secondary after unlock" % profession_id)
		assert_equal(String(locked[0]["slot_id"]), "primary", "%s locked skill is primary" % profession_id)
		var slot_ids: Array[String] = []
		for skill in unlocked:
			slot_ids.append(String(skill["slot_id"]))
		assert_true(slot_ids.has("primary") and slot_ids.has("secondary"), "%s resolved slots are complete" % profession_id)
		unlocked[0]["id"] = "mutated"
		assert_false(
			String(_active_skill_resolver.resolve(profession_id, 19)[0]["id"]) == "mutated",
			"%s active skills are detached" % profession_id,
		)


func _test_warrior_setup_order_effect_interval_and_passive() -> void:
	var setup_rng = ScriptedRNGScript.new([0.99, 0.99, 0.99], 1101)
	var setup_engine = _new_engine(setup_rng)
	var setup_player := _player_stats("warrior", 1, false)
	setup_player["aps"] = 0.0
	assert_true(
		setup_engine.start_battle(
			setup_player,
			"warrior",
			1,
			_enemy(1000.0),
			_active_skill_resolver.resolve("warrior", 19),
		),
		"warrior dual-skill battle starts",
	)
	setup_engine.advance(0.0)
	var casts := _events_of_type(setup_engine.get_events(), "skill_cast")
	assert_equal(_skill_ids_from_events(casts), ["warrior_war_cry", "warrior_heavy_slash"], "secondary casts before primary at t=0")
	var damage_events := _events_of_type(setup_engine.get_events(), "damage_dealt", "player")
	assert_approx(float(damage_events[0]["payload"]["attempted_damage"]), 21.6, "war cry buffs t=0 primary damage")
	assert_equal(setup_rng.call_count, 1, "war cry consumes no RNG and primary consumes one crit roll")
	var ready_times: Dictionary = setup_engine.get_state()["next_skill_ready_times"]
	assert_approx(float(ready_times["warrior_heavy_slash"]), 4.0, "primary owns four-second cooldown")
	assert_approx(float(ready_times["warrior_war_cry"]), 12.0, "secondary owns twelve-second cooldown")
	setup_engine.advance(8.0)
	var skill_damage_events := _skill_damage_events(setup_engine.get_events(), "warrior_heavy_slash")
	assert_equal(skill_damage_events.size(), 3, "warrior primary casts at t=0, 4, and 8")
	assert_approx(float(skill_damage_events[1]["payload"]["attempted_damage"]), 21.6, "buff remains active before expiry")
	assert_approx(float(skill_damage_events[2]["payload"]["attempted_damage"]), 18.0, "buff is absent at exact expiry")

	var passive_rng = ScriptedRNGScript.new([0.99], 1102)
	var passive_engine = _new_engine(passive_rng)
	var passive_player := _player_stats("warrior", 1, true)
	passive_player["aps"] = 0.2
	assert_true(passive_engine.start_battle(passive_player, "warrior", 1, _enemy(1000.0)), "warrior passive-only battle starts")
	passive_engine.advance(5.0)
	var passive_state: Dictionary = passive_engine.get_state()
	assert_equal(int(passive_state["profession_passive"]["stack_count"]), 1, "warrior gains first stack at exact t=5")
	var basic_damage := _damage_at(passive_engine.get_events(), 5.0, "basic_attack")
	assert_approx(basic_damage, 10.1, "t=5 stack applies before same-timestamp basic damage")
	var t5_types := _event_types_at(passive_engine.get_events(), 5.0)
	assert_true(t5_types.find("player_effect") < t5_types.find("attack"), "player effect precedes player damage at t=5")

	var cap_engine = _new_engine(ScriptedRNGScript.new([], 1103))
	var cap_player := _player_stats("warrior", 30, true)
	cap_player["aps"] = 0.0
	assert_true(cap_engine.start_battle(cap_player, "warrior", 30, _enemy(1000.0)), "level-30 warrior passive starts")
	cap_engine.advance(60.0)
	assert_equal(int(cap_engine.get_state()["profession_passive"]["stack_count"]), 12, "level-30 warrior cap is 12")


func _test_same_priority_skill_id_tie_break_and_battle_reset() -> void:
	var engine = _new_engine(ScriptedRNGScript.new([0.99, 0.99], 1151))
	var player := _player_stats("warrior", 1, true)
	player["aps"] = 0.0
	var primary_a: Dictionary = _skill_repository.get_primary_skill("warrior")
	primary_a["id"] = "a_equal_priority"
	var primary_z: Dictionary = primary_a.duplicate(true)
	primary_z["id"] = "z_equal_priority"
	assert_true(
		engine.start_battle(
			player, "warrior", 1, _enemy(1000.0), [primary_z, primary_a]
		),
		"equal-priority tie-break fixture starts",
	)
	engine.advance(0.0)
	assert_equal(
		_skill_ids_from_events(_events_of_type(engine.get_events(), "skill_cast")),
		["a_equal_priority", "z_equal_priority"],
		"equal cast priority is resolved by stable skill ID order",
	)
	engine.advance(5.0)
	assert_equal(
		int(engine.get_state()["profession_passive"]["stack_count"]),
		1,
		"first encounter owns its passive stack",
	)
	assert_true(
		engine.start_battle(player, "warrior", 1, _enemy(1000.0), [primary_a]),
		"the same engine accepts a fresh encounter",
	)
	assert_equal(
		int(engine.get_state()["profession_passive"]["stack_count"]),
		0,
		"profession passive state resets at the encounter boundary",
	)
	assert_true(
		(engine.get_state()["active_player_effects"] as Dictionary).is_empty(),
		"temporary player effects reset at the encounter boundary",
	)


func _test_ranger_authoritative_critical_cooldown_reduction() -> void:
	var rng = ScriptedRNGScript.new([0.0, 0.0, 0.0], 1201)
	var engine = _new_engine(rng)
	var player := _player_stats("ranger", 1, true)
	player["aps"] = 0.0
	player["crit_rate"] = 1.0
	assert_true(
		engine.start_battle(player, "ranger", 1, _enemy(1000.0), _active_skill_resolver.resolve("ranger", 19)),
		"ranger dual-skill battle starts",
	)
	engine.advance(0.0)
	var state: Dictionary = engine.get_state()
	assert_equal(rng.call_count, 3, "three rapid-shot packets consume exactly three crit rolls")
	assert_equal(int(state["profession_passive"]["trigger_count"]), 3, "each actual critical packet triggers hunting rhythm")
	assert_approx(float(state["next_skill_ready_times"]["ranger_rapid_shot"]), 3.9, "three crits reduce primary cooldown by 0.6 seconds")
	assert_approx(float(state["next_skill_ready_times"]["ranger_weakness_mark"]), 9.4, "three crits reduce secondary cooldown by 0.6 seconds")
	var damage_events := _skill_damage_events(engine.get_events(), "ranger_rapid_shot")
	assert_approx(float(damage_events[0]["payload"]["attempted_damage"]), 12.075, "weakness mark applies after crit to player damage")

	var fatal_rng = ScriptedRNGScript.new([0.0], 1202)
	var fatal_engine = _new_engine(fatal_rng)
	assert_true(
		fatal_engine.start_battle(player, "ranger", 1, _enemy(1.0), _active_skill_resolver.resolve("ranger", 19)),
		"fatal ranger fixture starts",
	)
	fatal_engine.advance(0.0)
	var fatal_state: Dictionary = fatal_engine.get_state()
	assert_equal(int(fatal_state["profession_passive"]["trigger_count"]), 0, "fatal critical packet does not change cooldowns")
	assert_equal(fatal_rng.call_count, 1, "fatal packet still consumes only its authoritative crit roll")


func _test_mage_cast_order_and_haste_snapshot() -> void:
	var rng = ScriptedRNGScript.new([0.99, 0.99], 1301)
	var engine = _new_engine(rng)
	var player := _player_stats("mage", 1, true)
	player["aps"] = 0.0
	assert_true(
		engine.start_battle(player, "mage", 1, _enemy(1000.0), _active_skill_resolver.resolve("mage", 19)),
		"mage dual-skill battle starts",
	)
	engine.advance(0.0)
	var casts := _events_of_type(engine.get_events(), "skill_cast")
	assert_equal(_skill_ids_from_events(casts), ["mage_arcane_amplification", "mage_fireball"], "arcane amplification casts before fireball")
	var state: Dictionary = engine.get_state()
	assert_approx(float(state["next_skill_ready_times"]["mage_arcane_amplification"]), 14.0, "arcane amplification cooldown uses pre-buff haste")
	assert_approx(float(state["next_skill_ready_times"]["mage_fireball"]), 5.5 / 1.35, "fireball cooldown uses cast-time buffed haste")
	assert_equal(int(state["profession_passive"]["stack_count"]), 1, "secondary completion stack is consumed by primary and primary completion grants one stack")
	var damage_events := _skill_damage_events(engine.get_events(), "mage_fireball")
	assert_approx(float(damage_events[0]["payload"]["cast_damage_multiplier"]), 1.05, "same-timestamp secondary stack empowers primary cast")
	var fireball_ready_at := float(state["next_skill_ready_times"]["mage_fireball"])
	engine.advance(6.0)
	assert_approx(float(engine.get_state()["next_skill_ready_times"]["mage_fireball"]), fireball_ready_at * 2.0, "later haste expiry does not rewrite already fixed cooldown")
	assert_equal(rng.call_count, 2, "two executed fireballs consume two crit rolls and effects consume none")


func _test_five_boss_timeline_compatibility() -> void:
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var boss_repository = BossMechanicRepositoryScript.new(_configs["boss_mechanics"])
	var enemy_factory = EnemyFactoryScript.new(_configs["combat_runtime"], boss_repository)
	for stage_number in [10, 20, 30, 40, 50]:
		var profession_id := "ranger" if stage_number == 40 else "warrior"
		var player := _player_stats(profession_id, 1, true)
		player["hp"] = 1000000000.0
		player["def"] = 1000000000.0
		player["atk"] = 1.0
		player["aps"] = 0.0
		player["crit_rate"] = 1.0 if stage_number == 40 else 0.0
		var rolls: Array[float] = []
		for _index in range(40):
			rolls.append(0.0 if stage_number == 40 else 0.99)
		var engine = _new_engine(ScriptedRNGScript.new(rolls, 1400 + stage_number))
		var enemy = enemy_factory.create_from_stage(stage_repository.get_stage(stage_number))
		assert_true(
			engine.start_battle(player, profession_id, 1, enemy, _active_skill_resolver.resolve(profession_id, 19)),
			"Stage %d Boss accepts Batch C skill/passive runtime" % stage_number,
		)
		var boundary: float = {
			10: 10.0, 20: 1.0, 30: 15.0, 40: 0.0, 50: 20.0
		}[stage_number]
		engine.advance(boundary)
		var state: Dictionary = engine.get_state()
		assert_equal(String(state["boss_mechanic"].get("boss_mechanic_id", "")), String(stage_repository.get_stage(stage_number)["boss_mechanic_id"]), "Stage %d Boss mechanic remains active" % stage_number)
		assert_false((state.get("profession_passive", {}) as Dictionary).is_empty(), "Stage %d profession passive coexists" % stage_number)
		if stage_number == 10:
			var event_types := _event_types_at(engine.get_events(), 10.0)
			assert_true(event_types.find("boss_mechanic") < event_types.find("player_effect"), "Boss mechanic remains before player_effect at t=10")
		elif stage_number == 40:
			assert_equal(int(state["boss_mechanic"].get("stacks", 0)), 3, "Hunter receives three post-critical rapid-shot packets")
		elif stage_number == 50:
			assert_true(bool(state["boss_mechanic"].get("shield_active", false)), "Warden shield window opens with player effects present")


func _test_multi_skill_determinism_matrix() -> void:
	var baseline := _determinism_fingerprint("run")
	for fps in [10, 30, 60]:
		assert_equal(_determinism_fingerprint(str(fps)), baseline, "%d FPS matches run_to_completion with dual skills/passive" % fps)


func _determinism_fingerprint(mode: String) -> Dictionary:
	var engine = _new_engine(GameRNGScript.new(1501))
	var player := _player_stats("mage", 30, true)
	player["hp"] = 10000.0
	player["atk"] = 20.0
	player["aps"] = 1.0
	assert_true(engine.start_battle(player, "mage", 30, _enemy(500.0), _active_skill_resolver.resolve("mage", 19)), "%s determinism battle starts" % mode)
	if mode == "run":
		engine.run_to_completion()
	else:
		var delta := 1.0 / float(mode.to_int())
		var guard := 0
		while not engine.is_finished() and guard < 100000:
			engine.advance(delta)
			guard += 1
		assert_true(guard < 100000, "%s determinism battle terminates" % mode)
	return {
		"result": engine.get_result().to_dictionary(),
		"events": engine.get_events(),
		"state": engine.get_state(),
	}


func _new_engine(rng):
	return CombatEngineScript.new(
		_configs["core_stats"], _configs["combat_runtime"], rng
	)


func _player_stats(
	profession_id: String, profession_level: int, include_parameters: bool
) -> Dictionary:
	return {
		"hp": 1000.0,
		"atk": 10.0,
		"def": 0.0,
		"aps": 1.0,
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
		"low_hp_damage_activation_ratio": 0.4,
		"crit_heal_max_hp_ratio": 0.0,
		"crit_heal_internal_cooldown_seconds": 1.0,
		"profession_parameters": (
			_profession_parameters(profession_id, profession_level)
			if include_parameters
			else {}
		),
	}


func _profession_parameters(profession_id: String, profession_level: int) -> Dictionary:
	var parameters: Dictionary = {}
	for profession_value in _configs["professions"]["professions"] as Array:
		var profession: Dictionary = profession_value
		if String(profession.get("id", "")) != profession_id:
			continue
		parameters = (profession.get("parameters", {}) as Dictionary).duplicate(true)
		for milestone_value in profession.get("milestones", []) as Array:
			var milestone: Dictionary = milestone_value
			if int(milestone.get("level", 0)) > profession_level:
				continue
			var milestone_parameters: Dictionary = milestone.get("parameters", {})
			for parameter_id in milestone_parameters:
				parameters[parameter_id] = milestone_parameters[parameter_id]
		break
	return parameters


static func _enemy(hp: float) -> Dictionary:
	return {
		"unit_id": "enemy",
		"stage_number": 1,
		"enemy_type_id": "normal",
		"max_hp": hp,
		"current_hp": hp,
		"atk": 0.0,
		"def": 0.0,
		"aps": 0.0,
	}


static func _events_of_type(
	events: Array[Dictionary], event_type: String, source_id: String = ""
) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in events:
		if String(event.get("type", "")) != event_type:
			continue
		if not source_id.is_empty() and String(event.get("source_id", "")) != source_id:
			continue
		matches.append(event)
	return matches


static func _skill_ids_from_events(events: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for event in events:
		ids.append(String(event["payload"].get("skill_id", "")))
	return ids


static func _skill_damage_events(
	events: Array[Dictionary], skill_id: String
) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in events:
		if (
			String(event.get("type", "")) == "damage_dealt"
			and String(event.get("source_id", "")) == "player"
			and String((event.get("payload", {}) as Dictionary).get("skill_id", "")) == skill_id
		):
			matches.append(event)
	return matches


static func _damage_at(
	events: Array[Dictionary], sim_time: float, attack_kind: String
) -> float:
	for event in events:
		var payload: Dictionary = event.get("payload", {})
		if (
			String(event.get("type", "")) == "damage_dealt"
			and is_equal_approx(float(event.get("sim_time", -1.0)), sim_time)
			and String(payload.get("attack_kind", "")) == attack_kind
		):
			return float(payload.get("attempted_damage", -1.0))
	return -1.0


static func _event_types_at(
	events: Array[Dictionary], sim_time: float
) -> Array[String]:
	var types: Array[String] = []
	for event in events:
		if is_equal_approx(float(event.get("sim_time", -1.0)), sim_time):
			types.append(String(event.get("type", "")))
	return types
