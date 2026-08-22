extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

var _configs: Dictionary = {}
var _equipment_repository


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
	assert_true(_equipment_repository.is_valid(), _equipment_repository.get_error_report())
	if not _equipment_repository.is_valid():
		return
	_test_active_battle_isolated_from_manager_operations()


func _test_active_battle_isolated_from_manager_operations() -> void:
	var baseline_character = _new_character()
	var changed_character = _new_character()
	_set_instant_victory_profile(baseline_character)
	_set_instant_victory_profile(changed_character)
	var baseline_session_rng = ScriptedSeedRNGScript.new([74001])
	var changed_session_rng = ScriptedSeedRNGScript.new([74001])
	var baseline_controller = _new_controller(baseline_character, baseline_session_rng)
	var changed_controller = _new_controller(changed_character, changed_session_rng)
	assert_true(baseline_controller.start_auto_battle(), "baseline active battle starts")
	assert_true(changed_controller.start_auto_battle(), "manager active battle starts")
	assert_equal(
		changed_controller.get_current_combat_state(),
		baseline_controller.get_current_combat_state(),
		"same battle seed starts identical CombatState snapshots"
	)

	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = EquipmentManagerScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": _equipment_repository,
		}
	)
	var weapon = EquipmentInstanceScript.new(
		"active-battle-weapon",
		"weapon",
		54,
		EquipmentRarityScript.LEGENDARY,
		{"atk": 999999999.0, "hp": 999999999.0, "def": 999999999.0},
		[]
	)
	assert_true(inventory.add_item(weapon), "active battle fixture stores fixed equipment")

	var combat_before: Dictionary = changed_controller.get_current_combat_state()
	var session_before: Dictionary = changed_controller.get_state()
	var events_before: Array[Dictionary] = changed_controller.get_session_events()
	var metadata_before: Dictionary = changed_controller.get_active_encounter_metadata()
	var character_before: Dictionary = changed_character.to_dictionary()
	var session_rng_calls_before: int = changed_session_rng.call_count
	assert_true(manager.equip("active-battle-weapon"), "active battle permits Manager equip")
	assert_true(
		loadout.get_item(EquipmentSlotScript.WEAPON) == weapon,
		"active battle Loadout changes immediately"
	)
	assert_equal(
		changed_controller.get_current_combat_state(),
		combat_before,
		"active battle equip cannot mutate current CombatState"
	)
	assert_equal(changed_controller.get_state(), session_before, "Manager equip cannot mutate Session state")
	assert_equal(changed_controller.get_session_events(), events_before, "Manager equip emits no Session event")
	assert_equal(
		changed_controller.get_active_encounter_metadata(),
		metadata_before,
		"Manager equip cannot change battle serial, Stage, or battle seed"
	)
	assert_equal(changed_character.to_dictionary(), character_before, "new equipment runtime is independent of CharacterState")
	assert_equal(changed_session_rng.call_count, session_rng_calls_before, "Manager equip consumes no Session RNG")

	baseline_controller.advance(0.0)
	changed_controller.advance(0.0)
	assert_equal(
		changed_controller.get_state()["last_combat_result"],
		baseline_controller.get_state()["last_combat_result"],
		"active-battle Loadout change cannot alter CombatResult"
	)
	assert_equal(
		changed_controller.get_state(),
		baseline_controller.get_state(),
		"active-battle Loadout change cannot alter Session progression"
	)
	assert_equal(
		changed_controller.get_session_events(),
		baseline_controller.get_session_events(),
		"active-battle Loadout change cannot alter deterministic Session events"
	)
	assert_equal(
		changed_session_rng.call_count,
		baseline_session_rng.call_count,
		"active-battle Loadout change cannot alter battle seed allocation"
	)


func _new_controller(character, session_rng):
	return BattleSessionControllerScript.new(
		{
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
	)


func _new_character():
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior"
	)


func _set_instant_victory_profile(character) -> void:
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 1000000000.0
	character.foundation_def = 1000000000.0
