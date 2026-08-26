extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload(
	"res://scripts/equipment/affix_repository.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

var _configs: Dictionary = {}
var _affix_repository
var _skill_repository


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	_skill_repository = SkillRepositoryScript.new(_configs["skills"])
	assert_true(_affix_repository.is_valid(), "formal Legendary Rule data loads")
	_test_burn_critical_uses_one_roll_and_authoritative_hooks()
	_test_critical_cooldown_reduction_has_shared_icd()
	_test_follow_up_is_non_recursive_and_uses_critical_hooks()
	_test_low_hp_critical_damage_uses_strict_boundary()
	_test_skill_empowers_only_the_next_scheduled_basic()
	_test_boss_opening_uses_half_open_time_window()
	_test_five_basics_empower_all_damaging_skill_packets()
	_test_mage_mana_surge_composes_at_cast_start()
	_test_burn_expiration_explosion_boundary_and_order()


func _new_engine(rng):
	return CombatEngineScript.new(
		_configs["core_stats"], _configs["combat_runtime"], rng
	)


func _start(
	engine,
	player: Dictionary,
	profession_id: String,
	profession_level: int,
	enemy: Dictionary,
	skills: Variant,
	rule_ids: Array[String]
) -> bool:
	var definitions: Array[Dictionary] = []
	for rule_id in rule_ids:
		definitions.append(_affix_repository.get_legendary_rule(rule_id))
	return engine.start_battle(
		player,
		profession_id,
		profession_level,
		enemy,
		skills,
		rule_ids,
		definitions,
	)


func _player(
	profession_id: String = "warrior",
	profession_level: int = 1,
	include_profession_parameters: bool = false
) -> Dictionary:
	return {
		"hp": 100.0,
		"atk": 10.0,
		"def": 0.0,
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
		"crit_heal_internal_cooldown_seconds": 1.0,
		"profession_parameters": (
			_profession_parameters(profession_id, profession_level)
			if include_profession_parameters
			else {}
		),
	}


func _profession_parameters(
	profession_id: String, profession_level: int
) -> Dictionary:
	for profession_value in _configs["professions"]["professions"] as Array:
		var profession: Dictionary = profession_value
		if String(profession.get("id", "")) != profession_id:
			continue
		var parameters: Dictionary = (
			profession.get("parameters", {}) as Dictionary
		).duplicate(true)
		for milestone_value in profession.get("milestones", []) as Array:
			var milestone: Dictionary = milestone_value
			if int(milestone.get("level", 0)) <= profession_level:
				for parameter_id in milestone.get("parameters", {}):
					parameters[parameter_id] = milestone["parameters"][parameter_id]
		return parameters
	return {}


static func _enemy(
	hp: float = 1000.0,
	enemy_type_id: String = "normal",
	attack: float = 0.0,
	attacks_per_second: float = 0.0
) -> Dictionary:
	return {
		"unit_id": "enemy",
		"stage_number": 1,
		"enemy_type_id": enemy_type_id,
		"max_hp": hp,
		"current_hp": hp,
		"atk": attack,
		"def": 0.0,
		"aps": attacks_per_second,
	}


static func _damage_skill(
	skill_id: String,
	cooldown: float,
	coefficient: float,
	hit_count: int = 1,
	can_crit: bool = false,
	cast_priority: int = 20
) -> Dictionary:
	return {
		"id": skill_id,
		"slot_id": "primary",
		"behavior_type": "damage",
		"cast_priority": cast_priority,
		"cooldown_seconds": cooldown,
		"damage_coefficient": coefficient,
		"hit_count": hit_count,
		"can_crit": can_crit,
	}


static func _buff_skill(
	skill_id: String, cooldown: float, cast_priority: int = 10
) -> Dictionary:
	return {
		"id": skill_id,
		"slot_id": "secondary",
		"behavior_type": "self_stat_buff",
		"cast_priority": cast_priority,
		"cooldown_seconds": cooldown,
		"duration_seconds": 0.1,
		"effect_stat_id": "atk",
		"effect_operation": "multiply",
		"effect_value": 1.0,
		"stacking_rule": "refresh",
	}


static func _events(
	engine, event_type: String, attack_kind: String = ""
) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in engine.get_events():
		var payload: Dictionary = event.get("payload", {})
		if String(event.get("type", "")) != event_type:
			continue
		if (
			event_type == "damage_dealt"
			and String(event.get("source_id", "")) != "player"
		):
			continue
		if (
			not attack_kind.is_empty()
			and String(payload.get("attack_kind", "")) != attack_kind
		):
			continue
		matches.append(event)
	return matches


static func _events_at(
	engine, event_type: String, simulation_time: float
) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for event in engine.get_events():
		if (
			String(event.get("type", "")) == event_type
			and is_equal_approx(
				float(event.get("sim_time", -1.0)), simulation_time
			)
		):
			matches.append(event)
	return matches


static func _attempted_damage(event: Dictionary) -> float:
	return float((event.get("payload", {}) as Dictionary).get("attempted_damage", -1.0))


func _test_burn_critical_uses_one_roll_and_authoritative_hooks() -> void:
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var boss_repository = BossMechanicRepositoryScript.new(
		_configs["boss_mechanics"]
	)
	var enemy_factory = EnemyFactoryScript.new(
		_configs["combat_runtime"], boss_repository
	)
	var boss: Dictionary = enemy_factory.create_from_stage(
		stage_repository.get_stage(40)
	).to_dictionary()
	boss["atk"] = 0.0
	boss["aps"] = 0.0
	var player := _player("ranger", 1, true)
	player["hp"] = 1000000.0
	player["def"] = 1000000.0
	player["atk"] = 1.0
	player["crit_rate"] = 1.0
	player["crit_heal_max_hp_ratio"] = 0.01
	var fireball: Dictionary = _skill_repository.get_primary_skill("mage")
	fireball["cooldown_seconds"] = 100.0
	var rng = ScriptedRNGScript.new([0.0, 0.0, 0.0, 0.0, 0.0], 2101)
	var engine = _new_engine(rng)
	assert_true(
		_start(
			engine,
			player,
			"ranger",
			1,
			boss,
			[fireball],
			["burn_can_crit", "crit_extra_cooldown_reduction"],
		),
		"burn critical interaction battle starts",
	)
	engine.advance(0.0)
	var applied_statuses: Dictionary = engine.get_state()["active_statuses"]
	var burn_snapshot: Dictionary = (
		(applied_statuses.values()[0] as Dictionary)["source_snapshot"]
	)
	assert_approx(float(burn_snapshot["crit_rate"]), 1.0, "burn application snapshots CRIT")
	assert_approx(float(burn_snapshot["crit_damage_multiplier"]), 1.5, "burn application snapshots CDMG")
	engine.advance(4.0)
	var critical_events := _events(engine, "critical_hit")
	var burn_critical_count := 0
	for event in critical_events:
		if String(event["payload"].get("status_id", "")) == "burn":
			burn_critical_count += 1
	assert_equal(burn_critical_count, 4, "each actual burn tick crits through the unified path")
	assert_equal(rng.call_count, 5, "direct hit plus four burn ticks consume exactly five crit rolls")
	var state: Dictionary = engine.get_state()
	assert_equal(int(state["profession_passive"]["trigger_count"]), 5, "Ranger responds to the direct and four burn critical packets")
	assert_equal(int(state["boss_mechanic"]["stacks"]), 5, "Boss critical hook receives the same five authoritative packets")
	assert_equal(int(state["metrics"]["crit_heal_trigger_count"]), 5, "crit heal shares the authoritative critical packets")
	assert_equal(int(state["legendary_rules"]["crit_cooldown_reduction_trigger_count"]), 5, "one-second Rule ICD permits one trigger at each whole-second packet")

	var sealed_rng = ScriptedRNGScript.new([0.99], 2102)
	var sealed = _new_engine(sealed_rng)
	assert_true(
		_start(
			sealed,
			_player(),
			"warrior",
			1,
			_enemy(),
			[fireball],
			[],
		),
		"non-Rule burn battle starts",
	)
	sealed.advance(4.0)
	assert_equal(sealed_rng.call_count, 1, "burn consumes zero crit rolls when burn_can_crit is inactive")


func _test_critical_cooldown_reduction_has_shared_icd() -> void:
	var player := _player("ranger", 1, true)
	player["aps"] = 1.0
	player["crit_rate"] = 1.0
	var skills: Array[Dictionary] = [
		_skill_repository.get_secondary_skill("ranger"),
		_skill_repository.get_primary_skill("ranger"),
	]
	var rng = ScriptedRNGScript.new([0.0, 0.0, 0.0, 0.0], 2201)
	var engine = _new_engine(rng)
	assert_true(
		_start(
			engine,
			player,
			"ranger",
			1,
			_enemy(),
			skills,
			["crit_extra_cooldown_reduction"],
		),
		"shared critical cooldown reduction fixture starts",
	)
	engine.advance(0.0)
	var at_zero: Dictionary = engine.get_state()
	assert_equal(int(at_zero["profession_passive"]["trigger_count"]), 3, "Ranger passive responds independently to all rapid-shot crits")
	assert_equal(int(at_zero["legendary_rules"]["crit_cooldown_reduction_trigger_count"]), 1, "three same-timestamp crits share one Legendary ICD trigger")
	assert_approx(float(at_zero["next_skill_ready_times"]["ranger_rapid_shot"]), 3.4, "Ranger and one Legendary reduction compose on primary cooldown")
	assert_approx(float(at_zero["next_skill_ready_times"]["ranger_weakness_mark"]), 8.9, "Ranger and one Legendary reduction compose on secondary cooldown")
	engine.advance(1.0)
	var at_one: Dictionary = engine.get_state()
	assert_equal(int(at_one["profession_passive"]["trigger_count"]), 4, "scheduled basic crit remains an authoritative Ranger packet")
	assert_equal(int(at_one["legendary_rules"]["crit_cooldown_reduction_trigger_count"]), 2, "Legendary shared ICD reopens at exactly one second")
	assert_approx(float(at_one["next_skill_ready_times"]["ranger_rapid_shot"]), 2.7, "second Legendary trigger reduces remaining primary cooldown")
	assert_equal(rng.call_count, 4, "cooldown effects consume no RNG beyond the four damage crit rolls")


func _test_follow_up_is_non_recursive_and_uses_critical_hooks() -> void:
	var player := _player("ranger", 1, true)
	player["aps"] = 1.0
	player["crit_rate"] = 1.0
	player["crit_heal_max_hp_ratio"] = 0.1
	var enemy := _enemy(1000.0, "normal", 10.0, 2.0)
	var rng = ScriptedRNGScript.new([0.0, 0.1, 0.0], 2301)
	var engine = _new_engine(rng)
	assert_true(
		_start(
			engine,
			player,
			"ranger",
			1,
			enemy,
			[],
			[
				"basic_attack_follow_up",
				"crit_extra_cooldown_reduction",
			],
		),
		"follow-up critical interaction battle starts",
	)
	engine.advance(1.0)
	var basics := _events(engine, "damage_dealt", "basic_attack")
	var follow_ups := _events(engine, "damage_dealt", "basic_attack_follow_up")
	assert_equal(basics.size(), 1, "one scheduled basic resolves")
	assert_equal(follow_ups.size(), 1, "successful trigger adds exactly one follow-up")
	assert_approx(_attempted_damage(basics[0]), 15.0, "scheduled basic crit uses the normal damage path")
	assert_approx(_attempted_damage(follow_ups[0]), 9.0, "follow-up uses 60 percent ATK and can crit")
	assert_equal(rng.call_count, 3, "scheduled crit, trigger, and follow-up crit consume exactly three rolls")
	var state: Dictionary = engine.get_state()
	assert_equal(int(state["metrics"]["player_basic_attack_count"]), 1, "follow-up is not counted as a scheduled basic")
	assert_equal(int(state["profession_passive"]["trigger_count"]), 2, "both actual critical packets reach Hunting Rhythm")
	assert_equal(int(state["metrics"]["crit_heal_trigger_count"]), 1, "same-timestamp follow-up respects existing crit-heal ICD")
	assert_equal(int(state["legendary_rules"]["crit_cooldown_reduction_trigger_count"]), 1, "same-timestamp follow-up respects Legendary shared ICD")


func _test_low_hp_critical_damage_uses_strict_boundary() -> void:
	var exact_player := _player()
	exact_player["aps"] = 1.0
	exact_player["crit_rate"] = 1.0
	var exact = _new_engine(ScriptedRNGScript.new([0.0], 2401))
	assert_true(
		_start(
			exact,
			exact_player,
			"warrior",
			1,
			_enemy(1000.0, "normal", 60.0, 2.0),
			[],
			["low_hp_crit_damage"],
		),
		"exact low-HP threshold battle starts",
	)
	exact.advance(1.0)
	assert_approx(
		_attempted_damage(_events(exact, "damage_dealt", "basic_attack")[0]),
		15.0,
		"exactly 40 percent HP does not activate low-HP critical damage",
	)

	var below_player := _player()
	below_player["aps"] = 1.0
	below_player["crit_rate"] = 1.0
	var below = _new_engine(ScriptedRNGScript.new([0.0], 2402))
	assert_true(
		_start(
			below,
			below_player,
			"warrior",
			1,
			_enemy(1000.0, "normal", 61.0, 2.0),
			[],
			["low_hp_crit_damage"],
		),
		"below low-HP threshold battle starts",
	)
	below.advance(1.0)
	assert_approx(
		_attempted_damage(_events(below, "damage_dealt", "basic_attack")[0]),
		23.0,
		"below 40 percent HP adds 0.80 to the critical multiplier",
	)


func _test_skill_empowers_only_the_next_scheduled_basic() -> void:
	var player := _player()
	player["aps"] = 1.0
	var rng = ScriptedRNGScript.new(
		[0.99, 0.1, 0.99, 0.99, 0.99], 2501
	)
	var engine = _new_engine(rng)
	assert_true(
		_start(
			engine,
			player,
			"warrior",
			1,
			_enemy(),
			[_buff_skill("setup", 100.0)],
			[
				"skill_empowers_basic_attack",
				"basic_attack_follow_up",
			],
		),
		"skill-to-basic empowerment fixture starts",
	)
	engine.advance(2.0)
	var basics := _events(engine, "damage_dealt", "basic_attack")
	var follow_ups := _events(engine, "damage_dealt", "basic_attack_follow_up")
	assert_equal(basics.size(), 2, "two scheduled basics resolve after the setup skill")
	assert_approx(_attempted_damage(basics[0]), 25.0, "first scheduled basic total damage is multiplied by 2.50")
	assert_approx(_attempted_damage(basics[1]), 10.0, "empowerment is consumed after the first scheduled basic hit")
	assert_equal(follow_ups.size(), 1, "first scheduled basic can still produce one follow-up")
	assert_approx(_attempted_damage(follow_ups[0]), 6.0, "follow-up does not inherit or consume scheduled-basic empowerment")
	assert_false(bool(engine.get_state()["legendary_rules"]["empowered_basic_attack_armed"]), "scheduled-basic empowerment is no longer armed")
	assert_equal(rng.call_count, 5, "setup consumes no RNG and basic/follow-up draws stay explicit")


func _test_boss_opening_uses_half_open_time_window() -> void:
	var skill := _damage_skill("opening_probe", 15.0, 1.0)
	var engine = _new_engine(ScriptedRNGScript.new([], 2601))
	assert_true(
		_start(
			engine,
			_player(),
			"warrior",
			1,
			_enemy(1000.0, "boss"),
			[skill],
			["boss_opening_damage"],
		),
		"Boss opening window fixture starts",
	)
	engine.advance(15.0)
	var skill_damage := _events(engine, "damage_dealt", "skill")
	assert_equal(skill_damage.size(), 2, "opening probe casts at t=0 and exact t=15")
	assert_approx(_attempted_damage(skill_damage[0]), 14.0, "player-origin damage gains x1.40 inside [0,15)")
	assert_approx(_attempted_damage(skill_damage[1]), 10.0, "exact t=15 is outside the opening window")

	var normal = _new_engine(ScriptedRNGScript.new([], 2602))
	assert_true(
		_start(
			normal,
			_player(),
			"warrior",
			1,
			_enemy(),
			[skill],
			["boss_opening_damage"],
		),
		"normal-enemy opening comparison starts",
	)
	normal.advance(0.0)
	assert_approx(_attempted_damage(_events(normal, "damage_dealt", "skill")[0]), 10.0, "opening Rule never modifies normal-enemy damage")


func _test_five_basics_empower_all_damaging_skill_packets() -> void:
	var player := _player()
	player["aps"] = 1.0
	var damaging := _damage_skill("multi_packet", 6.0, 1.0, 3)
	damaging["status_on_hit"] = _skill_repository.get_status("burn")
	var non_damaging := _buff_skill("non_damaging", 5.5)
	var rng = ScriptedRNGScript.new(
		[0.99, 0.99, 0.99, 0.99, 0.99, 0.99], 2701
	)
	var engine = _new_engine(rng)
	assert_true(
		_start(
			engine,
			player,
			"warrior",
			1,
			_enemy(2000.0),
			[non_damaging, damaging],
			["basic_attacks_empower_skill"],
		),
		"five-basics skill empowerment fixture starts",
	)
	engine.advance(7.0)
	var empowered_packets: Array[Dictionary] = []
	for event in _events_at(engine, "damage_dealt", 6.0):
		if String(event["payload"].get("skill_id", "")) == "multi_packet":
			empowered_packets.append(event)
	assert_equal(empowered_packets.size(), 3, "empowered damaging cast keeps all three packets")
	for packet in empowered_packets:
		assert_approx(_attempted_damage(packet), 16.0, "every packet in the consumed damaging cast receives x1.60")
	var burn_at_seven := -1.0
	for event in _events_at(engine, "damage_dealt", 7.0):
		if String(event["payload"].get("status_id", "")) == "burn":
			burn_at_seven = _attempted_damage(event)
	assert_approx(burn_at_seven, 4.0, "burn snapshots the empowered cast multiplier")
	var state: Dictionary = engine.get_state()
	assert_false(bool(state["legendary_rules"]["empowered_skill_armed"]), "damaging cast consumes the five-basic empowerment")
	assert_equal(int(state["legendary_rules"]["scheduled_basic_attack_count"]), 2, "non-damaging cast does not consume and later scheduled basics restart the counter")
	assert_equal(rng.call_count, 7, "only the seven scheduled basics consume crit rolls")


func _test_mage_mana_surge_composes_at_cast_start() -> void:
	var player := _player("mage", 1, true)
	player["aps"] = 1.0
	var fireball: Dictionary = _skill_repository.get_primary_skill("mage")
	var engine = _new_engine(ScriptedRNGScript.new([], 2751))
	assert_true(
		_start(
			engine,
			player,
			"mage",
			1,
			_enemy(2000.0),
			[fireball],
			["basic_attacks_empower_skill"],
		),
		"Mage mana and five-basic empowerment fixture starts",
	)
	engine.advance(5.5)
	var fireball_packets: Array[Dictionary] = []
	for event in _events(engine, "damage_dealt", "skill"):
		if String(event["payload"].get("skill_id", "")) == "mage_fireball":
			fireball_packets.append(event)
	assert_equal(fireball_packets.size(), 2, "Mage casts before and after five scheduled basics")
	assert_approx(float(fireball_packets[1]["payload"]["cast_damage_multiplier"]), 1.68, "Mana Surge snapshot and Legendary x1.60 compose at second cast start")
	assert_approx(_attempted_damage(fireball_packets[1]), 36.96, "composed cast multiplier applies to the real Mage packet")
	var state: Dictionary = engine.get_state()
	assert_equal(int(state["profession_passive"]["stack_count"]), 1, "cast completion gains Mana Surge only after empowered damage resolves")
	assert_false(bool(state["legendary_rules"]["empowered_skill_armed"]), "the real damaging Mage cast consumes Legendary empowerment")


func _test_burn_expiration_explosion_boundary_and_order() -> void:
	var fireball: Dictionary = _skill_repository.get_primary_skill("mage")
	fireball["cooldown_seconds"] = 100.0
	var rng = ScriptedRNGScript.new([0.99], 2801)
	var engine = _new_engine(rng)
	assert_true(
		_start(
			engine,
			_player(),
			"mage",
			1,
			_enemy(1000.0, "boss"),
			[fireball],
			[
				"boss_opening_damage",
				"burn_expiration_explosion",
			],
		),
		"natural burn expiration fixture starts",
	)
	engine.advance(4.0)
	var explosions := _events(engine, "damage_dealt", "rule_explosion")
	assert_equal(explosions.size(), 1, "natural burn end appends exactly one explosion")
	assert_approx(_attempted_damage(explosions[0]), 2.8, "explosion uses remaining raw burn budget and common Boss-opening path")
	assert_equal(rng.call_count, 1, "non-critical explosion consumes no RNG")
	var t4_ticks: Array[Dictionary] = []
	for event in _events_at(engine, "damage_dealt", 4.0):
		if String(event["payload"].get("attack_kind", "")) == "status_tick":
			t4_ticks.append(event)
	assert_equal(t4_ticks.size(), 1, "final burn tick resolves exactly once")
	assert_true(int(t4_ticks[0]["sequence"]) < int(explosions[0]["sequence"]), "final tick damage precedes same-handler explosion damage")
	assert_true((engine.get_state()["active_statuses"] as Dictionary).is_empty(), "status_expire cleans burn without a second explosion")

	var lethal = _new_engine(ScriptedRNGScript.new([0.99], 2802))
	assert_true(
		_start(
			lethal,
			_player(),
			"mage",
			1,
			_enemy(32.0),
			[fireball],
			["burn_expiration_explosion"],
		),
		"lethal final burn tick fixture starts",
	)
	lethal.advance(4.0)
	assert_equal(_events(lethal, "damage_dealt", "rule_explosion").size(), 0, "final tick that ends battle does not append an explosion")

	var refreshed_fireball := fireball.duplicate(true)
	refreshed_fireball["cooldown_seconds"] = 3.0
	var refreshed = _new_engine(ScriptedRNGScript.new([0.99, 0.99], 2803))
	assert_true(
		_start(
			refreshed,
			_player(),
			"mage",
			1,
			_enemy(),
			[refreshed_fireball],
			["burn_expiration_explosion"],
		),
		"burn refresh boundary fixture starts",
	)
	refreshed.advance(4.0)
	assert_equal(_events(refreshed, "damage_dealt", "rule_explosion").size(), 0, "refresh before natural expiration does not explode at the old boundary")
