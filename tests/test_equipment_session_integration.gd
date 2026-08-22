extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatLogFormatterScript = preload("res://scripts/ui/combat_log_formatter.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const EquipmentStatAggregatorSourceScript = preload(
	"res://tests/support/equipment_stat_aggregator_source.gd"
)
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const NORMALIZATION_SCALE := 100000000.0

var _configs: Dictionary = {}
var _equipment_repository
var _affix_repository
var _aggregator


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in [
		"core_stats",
		"progression",
		"resources",
		"reward_policy",
		"equipment_slots",
		"equipment",
		"affixes",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository, _affix_repository
	)
	assert_true(_aggregator.is_valid(), "formal Session equipment aggregator initializes")
	if not _aggregator.is_valid():
		return
	_test_battle_snapshot_and_next_encounter_swap()
	_test_invalid_equipment_preflight_preserves_seed()
	_test_empty_equipment_m2_compatibility()
	_test_same_loadout_seed_replay_and_fps_determinism()
	_test_main_runtime_and_session_use_same_final_stats()


func _test_battle_snapshot_and_next_encounter_swap() -> void:
	var baseline_character = _new_character("warrior", 1)
	var changed_character = _new_character("warrior", 1)
	_set_safe_profile(baseline_character)
	_set_safe_profile(changed_character)
	var baseline_loadout = EquipmentLoadoutScript.new()
	var changed_loadout = EquipmentLoadoutScript.new()
	var baseline_weapon = _common_item("baseline-a", "weapon", {"atk": 1.25})
	var changed_weapon = _common_item("changed-a", "weapon", {"atk": 1.25})
	assert_true(
		baseline_loadout._set_item_for_transfer(
			EquipmentSlotScript.WEAPON, baseline_weapon
		),
		"baseline Battle A weapon equips"
	)
	assert_true(
		changed_loadout._set_item_for_transfer(
			EquipmentSlotScript.WEAPON, changed_weapon
		),
		"changed Battle A weapon equips"
	)
	var baseline_rng = ScriptedSeedRNGScript.new([41001, 41002])
	var changed_rng = ScriptedSeedRNGScript.new([41001, 41002])
	var baseline_controller = _new_controller(
		baseline_character, baseline_rng, baseline_loadout, _aggregator
	)
	var changed_controller = _new_controller(
		changed_character, changed_rng, changed_loadout, _aggregator
	)
	assert_true(baseline_controller.start_auto_battle(), "baseline Battle A starts")
	assert_true(changed_controller.start_auto_battle(), "changed Battle A starts")
	var expected_a: Dictionary = _final_stats(baseline_character, baseline_loadout)
	_assert_player_snapshot_matches_stats(
		changed_controller.get_current_combat_state()["player"],
		expected_a,
		"Battle A"
	)
	assert_equal(
		changed_controller.get_current_combat_state(),
		baseline_controller.get_current_combat_state(),
		"same equipped contribution and battle seed create identical Battle A snapshots"
	)

	var inventory = EquipmentInventoryScript.new()
	var stronger_weapon = _common_item(
		"changed-b", "weapon", {"hp": 17.5, "atk": 11.75, "def": 2.25}
	)
	assert_true(inventory.add_item(stronger_weapon), "Battle B replacement enters Inventory")
	var manager = EquipmentManagerScript.new(
		{
			"inventory": inventory,
			"loadout": changed_loadout,
			"equipment_repository": _equipment_repository,
		}
	)
	var combat_before: Dictionary = changed_controller.get_current_combat_state()
	var session_before: Dictionary = changed_controller.get_state()
	var character_before: Dictionary = changed_character.to_dictionary()
	var rng_calls_before: int = int(changed_rng.call_count)
	assert_true(manager.equip("changed-b"), "active Battle A allows atomic weapon swap")
	assert_equal(
		changed_controller.get_current_combat_state(),
		combat_before,
		"active Battle A CombatState is byte-for-byte unchanged by equip"
	)
	assert_equal(changed_controller.get_state(), session_before, "active equip does not mutate Session state")
	assert_equal(changed_character.to_dictionary(), character_before, "active equip does not write equipment into CharacterState")
	assert_equal(changed_rng.call_count, rng_calls_before, "active equip consumes no Session seed")

	_finish_active_battle(baseline_controller, "baseline Battle A")
	_finish_active_battle(changed_controller, "changed Battle A")
	assert_equal(
		changed_controller.get_state()["last_combat_result"],
		baseline_controller.get_state()["last_combat_result"],
		"Battle A CombatResult is unaffected by the Loadout swap"
	)
	assert_equal(changed_rng.call_count, 1, "Battle A consumed exactly one battle seed")

	_start_next_encounter(baseline_controller, "baseline Battle B")
	_start_next_encounter(changed_controller, "changed Battle B")
	var expected_b: Dictionary = _final_stats(changed_character, changed_loadout)
	var changed_b_state: Dictionary = changed_controller.get_current_combat_state()
	_assert_player_snapshot_matches_stats(changed_b_state["player"], expected_b, "Battle B")
	assert_approx(
		changed_b_state["player"]["atk"],
		(10.0 + 11.75) * 1.03,
		"Battle B reads the newly equipped weapon through formal StatCalculator order"
	)
	assert_true(
		float(changed_b_state["player"]["atk"])
		> float(baseline_controller.get_current_combat_state()["player"]["atk"]),
		"Battle B differs from the baseline only after the encounter boundary"
	)
	assert_equal(changed_rng.call_count, 2, "Battle B allocates the next seed normally")

	var large_delta_character = _new_character("warrior", 1)
	_set_safe_profile(large_delta_character)
	var large_delta_loadout = EquipmentLoadoutScript.new()
	assert_true(
		large_delta_loadout._set_item_for_transfer(
			EquipmentSlotScript.WEAPON,
			_common_item("large-a", "weapon", {"atk": 1.25})
		),
		"large-delta Battle A weapon equips"
	)
	var large_delta_inventory = EquipmentInventoryScript.new()
	var large_delta_weapon = _common_item(
		"large-b", "weapon", {"hp": 17.5, "atk": 11.75, "def": 2.25}
	)
	assert_true(
		large_delta_inventory.add_item(large_delta_weapon),
		"large-delta Battle B weapon enters Inventory"
	)
	var large_delta_manager = EquipmentManagerScript.new(
		{
			"inventory": large_delta_inventory,
			"loadout": large_delta_loadout,
			"equipment_repository": _equipment_repository,
		}
	)
	var large_delta_rng = ScriptedSeedRNGScript.new([41001, 41002])
	var large_delta_controller = _new_controller(
		large_delta_character,
		large_delta_rng,
		large_delta_loadout,
		_aggregator
	)
	assert_true(large_delta_controller.start_auto_battle(), "large-delta Battle A starts")
	assert_true(large_delta_manager.equip("large-b"), "Loadout changes before one large advance")
	var battle_a_duration := float(
		baseline_controller.get_state()["last_combat_result"]["duration_seconds"]
	)
	var encounter_transition := float(
		_configs["session_runtime"].get("encounter_transition_seconds", 0.0)
	)
	large_delta_controller.advance(battle_a_duration + encounter_transition)
	assert_equal(large_delta_controller.get_state()["battle_serial"], 2, "one large advance starts the next encounter")
	assert_equal(large_delta_controller.get_state()["phase"], "battle", "large advance stops in active Battle B")
	_assert_player_snapshot_matches_stats(
		large_delta_controller.get_current_combat_state()["player"],
		_final_stats(large_delta_character, large_delta_loadout),
		"large-delta Battle B"
	)
	assert_equal(large_delta_rng.call_count, 2, "large-delta next encounter uses normal seed allocation")


func _test_invalid_equipment_preflight_preserves_seed() -> void:
	var invalid_affixes: Array[Dictionary] = [
		{
			"affix_id": "burn_can_crit",
			"tier_id": "t1",
			"value_kind": "ratio",
			"value": 1.0,
		}
	]
	var invalid_item = EquipmentInstanceScript.new(
		"invalid-preflight",
		"weapon",
		1,
		EquipmentRarityScript.RARE,
		{"atk": 1.0},
		invalid_affixes
	)
	var invalid_loadout = EquipmentLoadoutScript.new()
	assert_true(
		invalid_loadout._set_item_for_transfer(
			EquipmentSlotScript.WEAPON, invalid_item
		),
		"invalid preflight fixture enters Loadout"
	)
	var invalid_rng = CountingSeedRNGScript.new(42001)
	var invalid_controller = _new_controller(
		_new_character(), invalid_rng, invalid_loadout, _aggregator
	)
	assert_false(invalid_controller.start_auto_battle(), "Legendary Rule Affix preflight is rejected")
	_assert_preflight_stop_without_seed(
		invalid_controller,
		invalid_rng,
		"invalid_equipment",
		"invalid equipment"
	)

	var partial_rng = CountingSeedRNGScript.new(42002)
	var partial_controller = _new_controller(
		_new_character(), partial_rng, EquipmentLoadoutScript.new(), null
	)
	assert_false(partial_controller.start_auto_battle(), "partial equipment dependency pair is rejected")
	_assert_preflight_stop_without_seed(
		partial_controller,
		partial_rng,
		"invalid_equipment",
		"partial equipment dependency"
	)

	var invalid_contribution := EquipmentStatAggregatorScript.empty_contribution()
	invalid_contribution["flat_atk"] = INF
	var invalid_stats_source = EquipmentStatAggregatorSourceScript.new(
		invalid_contribution
	)
	var invalid_stats_rng = CountingSeedRNGScript.new(42003)
	var invalid_stats_controller = _new_controller(
		_new_character(),
		invalid_stats_rng,
		EquipmentLoadoutScript.new(),
		invalid_stats_source
	)
	assert_false(invalid_stats_controller.start_auto_battle(), "non-finite FinalCombatStats are rejected")
	_assert_preflight_stop_without_seed(
		invalid_stats_controller,
		invalid_stats_rng,
		"invalid_player_stats",
		"invalid FinalCombatStats"
	)


func _test_empty_equipment_m2_compatibility() -> void:
	var legacy_character = _new_character("ranger", 20)
	var equipment_character = _new_character("ranger", 20)
	legacy_character.foundation_hp = 500.0
	legacy_character.foundation_atk = 30.0
	legacy_character.foundation_def = 50.0
	equipment_character.foundation_hp = 500.0
	equipment_character.foundation_atk = 30.0
	equipment_character.foundation_def = 50.0
	var legacy_rng = ScriptedSeedRNGScript.new([43001])
	var equipment_rng = ScriptedSeedRNGScript.new([43001])
	var legacy = _new_controller(legacy_character, legacy_rng)
	var with_empty_equipment = _new_controller(
		equipment_character,
		equipment_rng,
		EquipmentLoadoutScript.new(),
		_aggregator
	)
	assert_true(legacy.start_auto_battle(), "legacy M2 dependency path starts")
	assert_true(with_empty_equipment.start_auto_battle(), "explicit empty equipment path starts")
	assert_equal(
		with_empty_equipment.get_current_combat_state(),
		legacy.get_current_combat_state(),
		"empty equipment Session creates the same CombatState snapshot as M2"
	)
	_finish_active_battle(legacy, "legacy empty-equipment battle")
	_finish_active_battle(with_empty_equipment, "formal empty-equipment battle")
	assert_equal(
		with_empty_equipment.get_state()["last_combat_result"],
		legacy.get_state()["last_combat_result"],
		"empty equipment preserves the M2 CombatResult"
	)
	assert_equal(
		with_empty_equipment.get_session_events(),
		legacy.get_session_events(),
		"empty equipment preserves the M2 Session event stream"
	)
	assert_equal(equipment_rng.call_count, legacy_rng.call_count, "empty equipment preserves seed allocation")


func _test_same_loadout_seed_replay_and_fps_determinism() -> void:
	var replay_a := _run_equipped_session(1.0 / 30.0, 8.0, false)
	var replay_b := _run_equipped_session(1.0 / 30.0, 8.0, false)
	assert_equal(replay_b, replay_a, "same Loadout and Session seed replay deterministically")
	var fps_10 := _run_equipped_session(0.1, 8.0, false)
	var fps_60 := _run_equipped_session(1.0 / 60.0, 8.0, false)
	var large_delta := _run_equipped_session(8.0, 8.0, true)
	assert_equal(fps_10, replay_a, "equipped Session is identical at 10 and 30 FPS")
	assert_equal(fps_60, replay_a, "equipped Session is identical at 60 and 30 FPS")
	assert_equal(large_delta, replay_a, "one large delta preserves equipped multi-encounter progression")
	var state: Dictionary = replay_a["session_state"]
	assert_true(int(state["battle_serial"]) >= 2, "equipped FPS fixture crosses multiple encounters")
	assert_true(int(state["highest_cleared_stage"]) >= 1, "equipped FPS fixture preserves progression")
	assert_true(String(state["phase"]) != "technical_stop", "equipment aggregation does not break Session progression")
	assert_equal(replay_a["seed_calls"], state["battle_serial"], "each equipped encounter still consumes one Session seed")


func _test_main_runtime_and_session_use_same_final_stats() -> void:
	var formal_scene: PackedScene = load(MAIN_SCENE_PATH)
	var formal_main = formal_scene.instantiate()
	_add_main(formal_main)
	assert_true(formal_main.is_runtime_ready(), "formal Main runtime initializes M3-05 dependencies")
	assert_true(formal_main.get("_equipment_repository") != null, "formal Main owns EquipmentRepository")
	assert_true(formal_main.get("_affix_repository") != null, "formal Main owns AffixRepository")
	assert_true(formal_main.get("_equipment_loadout") != null, "formal Main owns EquipmentLoadout")
	assert_true(formal_main.get("_equipment_stat_aggregator") != null, "formal Main owns EquipmentStatAggregator")
	assert_true(bool(formal_main.get("_equipment_stat_aggregator").is_valid()), "formal Main aggregator is valid")
	assert_true(bool(formal_main.get("_equipment_loadout").is_empty()), "formal M3-05 runtime starts with an empty Loadout")
	_free_main(formal_main)

	var character = _new_character("warrior", 20)
	var loadout = EquipmentLoadoutScript.new()
	var affixes: Array[Dictionary] = [
		_affix("attack_percent", 0.05),
		_affix("boss_damage", 0.08),
	]
	var item = EquipmentInstanceScript.new(
		"main-session-shared",
		"weapon",
		1,
		EquipmentRarityScript.RARE,
		{"hp": 12.5, "atk": 6.25, "def": 1.5},
		affixes
	)
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, item),
		"Main/Session shared equipment fixture equips"
	)
	var controller = _new_controller(
		character,
		ScriptedSeedRNGScript.new([44001]),
		loadout,
		_aggregator
	)
	var expected: Dictionary = _final_stats(character, loadout)
	var main = formal_scene.instantiate()
	assert_true(
		main.configure_for_testing(
			{
				"character_state": character,
				"session_controller": controller,
				"stage_repository": StageRepositoryScript.new(_configs["stages"]),
				"core_stats": _configs["core_stats"],
				"progression": _configs["progression"],
				"equipment": _configs["equipment"],
				"equipment_slots": _configs["equipment_slots"],
				"affixes": _configs["affixes"],
				"professions": _configs["professions"],
				"stages": _configs["stages"],
				"combat_runtime": _configs["combat_runtime"],
				"session_runtime": _configs["session_runtime"],
				"skills": _configs["skills"],
				"log_formatter": CombatLogFormatterScript.new(_configs["skills"]),
				"combat_math": CombatMathScript.new(_configs["core_stats"]),
				"equipment_repository": _equipment_repository,
				"affix_repository": _affix_repository,
				"equipment_loadout": loadout,
				"equipment_stat_aggregator": _aggregator,
				"debug_tools_enabled": false,
			}
		),
		"Main/Session shared fixture configures before Ready"
	)
	_add_main(main)
	assert_true(main.is_runtime_ready(), "Main accepts the same equipment dependencies as Session")
	var expected_power := CombatMathScript.new(_configs["core_stats"]).battle_power(expected)
	assert_equal(
		int((main.get_node("%BattlePowerValue") as Label).text),
		expected_power,
		"Main BattlePower uses the same aggregated FinalCombatStats"
	)
	assert_approx(
		(main.get_node("%PlayerHPBar") as ProgressBar).max_value,
		float(expected["hp"]),
		"Main player max HP uses the same aggregated FinalCombatStats"
	)
	assert_true(controller.start_auto_battle(), "shared Session starts an encounter")
	main.refresh_from_session()
	_assert_player_snapshot_matches_stats(
		controller.get_current_combat_state()["player"], expected, "Main/Session shared"
	)
	assert_approx(
		(main.get_node("%PlayerHPBar") as ProgressBar).max_value,
		float(controller.get_current_combat_state()["player"]["max_hp"]),
		"Main and Session display the same encounter max HP"
	)
	_free_main(main)


func _run_equipped_session(
	delta_seconds: float, duration_seconds: float, single_advance: bool
) -> Dictionary:
	var character = _new_character("ranger", 20)
	character.foundation_hp = 1000000.0
	character.foundation_atk = 30.0
	character.foundation_def = 1000000.0
	var loadout = EquipmentLoadoutScript.new()
	var affixes: Array[Dictionary] = [
		_affix("attack_speed_percent", 0.04),
		_affix("crit_rate", 0.02),
	]
	var item = EquipmentInstanceScript.new(
		"fps-weapon",
		"weapon",
		1,
		EquipmentRarityScript.RARE,
		{"atk": 5.125},
		affixes
	)
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, item),
		"equipped FPS fixture weapon equips"
	)
	var session_rng = CountingSeedRNGScript.new(45001)
	var controller = _new_controller(character, session_rng, loadout, _aggregator)
	assert_true(controller.start_auto_battle(), "equipped FPS fixture starts")
	var bridge: Array[Dictionary] = controller.drain_pending_combat_events()
	if single_advance:
		controller.advance(duration_seconds)
		bridge.append_array(controller.drain_pending_combat_events())
	else:
		var elapsed := 0.0
		while elapsed < duration_seconds - 0.000000001:
			var step := minf(delta_seconds, duration_seconds - elapsed)
			controller.advance(step)
			bridge.append_array(controller.drain_pending_combat_events())
			elapsed += step
	return _normalize_variant(
		{
			"session_state": controller.get_state(),
			"combat_state": controller.get_current_combat_state(),
			"session_events": controller.get_session_events(),
			"bridge": bridge,
			"seed_calls": session_rng.call_count,
		}
	)


func _new_controller(
	character,
	session_rng,
	equipment_loadout = null,
	equipment_stat_aggregator = null
):
	var dependencies := {
		"character_state": character,
		"core_stats": _configs["core_stats"],
		"professions": _configs["professions"],
		"combat_runtime": _configs["combat_runtime"],
		"session_runtime": _configs["session_runtime"],
		"stage_repository": StageRepositoryScript.new(_configs["stages"]),
		"enemy_factory": EnemyFactoryScript.new(_configs["combat_runtime"]),
		"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
		"session_rng": session_rng,
		"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(
			_configs
		),
	}
	if equipment_loadout != null:
		dependencies["equipment_loadout"] = equipment_loadout
	if equipment_stat_aggregator != null:
		dependencies["equipment_stat_aggregator"] = equipment_stat_aggregator
	return BattleSessionControllerScript.new(dependencies)


func _new_character(profession_id: String = "warrior", profession_level: int = 1):
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		profession_id
	)
	character.set_active_profession_progress(profession_level, 0)
	return character


func _set_safe_profile(character) -> void:
	character.foundation_hp = 1000000.0
	character.foundation_atk = 10.0
	character.foundation_def = 1000000.0


func _common_item(instance_id: String, template_id: String, main_stats: Dictionary):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		EquipmentRarityScript.COMMON,
		main_stats,
		[]
	)


func _affix(affix_id: String, value: float) -> Dictionary:
	var definition: Dictionary = _affix_repository.get_affix(affix_id)
	return {
		"affix_id": affix_id,
		"tier_id": "t1",
		"value_kind": String(definition["value_kind"]),
		"value": value,
	}


func _final_stats(character, loadout) -> Dictionary:
	return StatCalculatorScript.calculate(
		character,
		_configs["core_stats"],
		_configs["professions"],
		_aggregator.aggregate(loadout)
	)


func _finish_active_battle(controller, label: String) -> void:
	var step_count := 0
	while String(controller.get_state()["phase"]) == "battle" and step_count < 100000:
		controller.advance(0.02)
		step_count += 1
	assert_true(step_count < 100000, "%s finishes within the test guard" % label)
	assert_equal(controller.get_state()["phase"], "intermission", "%s ends in victory intermission" % label)


func _start_next_encounter(controller, label: String) -> void:
	var remaining := float(controller.get_state()["phase_time_remaining"])
	controller.advance(remaining)
	assert_equal(controller.get_state()["phase"], "battle", "%s starts at the encounter boundary" % label)


func _assert_preflight_stop_without_seed(
	controller, session_rng, expected_reason: String, label: String
) -> void:
	var state: Dictionary = controller.get_state()
	assert_equal(state["phase"], "technical_stop", "%s enters technical stop" % label)
	assert_equal(state["technical_stop_reason"], expected_reason, "%s exposes stable reason" % label)
	assert_equal(session_rng.call_count, 0, "%s consumes no battle seed" % label)
	assert_equal(state["start_attempt_serial"], 0, "%s creates no start attempt" % label)
	assert_equal(state["battle_serial"], 0, "%s creates no battle serial" % label)
	assert_true(controller.get_current_combat_state().is_empty(), "%s creates no CombatState" % label)


func _assert_player_snapshot_matches_stats(
	player: Dictionary, stats: Dictionary, label: String
) -> void:
	var field_pairs := {
		"max_hp": "hp",
		"atk": "atk",
		"def": "def",
		"aps": "aps",
		"crit_rate": "crit_rate",
		"crit_damage_multiplier": "crit_damage_multiplier",
		"penetration": "penetration",
		"haste": "haste",
		"basic_attack_damage_multiplier": "basic_attack_damage_multiplier",
		"skill_damage_multiplier": "skill_damage_multiplier",
		"burn_damage_multiplier": "burn_damage_multiplier",
		"boss_damage_multiplier": "boss_damage_multiplier",
		"full_hp_damage_multiplier": "full_hp_damage_multiplier",
		"low_hp_damage_multiplier": "low_hp_damage_multiplier",
		"low_hp_damage_activation_ratio": "low_hp_damage_activation_ratio",
		"crit_heal_max_hp_ratio": "crit_heal_max_hp_ratio",
		"crit_heal_internal_cooldown_seconds": "crit_heal_internal_cooldown_seconds",
	}
	for player_field in field_pairs:
		var stats_field := String(field_pairs[player_field])
		assert_approx(
			float(player[player_field]),
			float(stats[stats_field]),
			"%s snapshot field %s matches FinalCombatStats" % [label, player_field]
		)
	assert_equal(
		player["profession_parameters"],
		stats["profession_parameters"],
		"%s snapshot deep-copies profession parameters" % label
	)


func _normalize_variant(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			var number := float(value)
			if not is_finite(number):
				return number
			return round(number * NORMALIZATION_SCALE) / NORMALIZATION_SCALE
		TYPE_ARRAY:
			var normalized_array: Array = []
			for item in value:
				normalized_array.append(_normalize_variant(item))
			return normalized_array
		TYPE_DICTIONARY:
			var normalized_dictionary: Dictionary = {}
			for key in value:
				normalized_dictionary[key] = _normalize_variant(value[key])
			return normalized_dictionary
		_:
			return value


func _add_main(main) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(main)
	main.set_process(false)


func _free_main(main) -> void:
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()
