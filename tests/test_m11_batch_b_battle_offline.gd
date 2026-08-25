extends "res://tests/support/test_suite.gd"

const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const M11BatchBRuntimeFactoryScript = preload(
	"res://tests/support/m11_batch_b_runtime_factory.gd"
)
const OfflineRuntimeFactoryScript = preload(
	"res://tests/support/offline_runtime_factory.gd"
)
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")


func run() -> void:
	_test_encounter_cultivation_and_profession_snapshot()
	_test_offline_combat_uses_loaded_cultivation_snapshot()


func _test_encounter_cultivation_and_profession_snapshot() -> void:
	var environment := M11BatchBRuntimeFactoryScript.new().create()
	assert_equal(environment.get("error", "missing"), "", "battle cultivation fixture loads")
	var configs: Dictionary = environment["configs"]
	var character = environment["character"]
	character.foundation_atk = 50.0
	var reward_runtime: Dictionary = RewardRuntimeFactoryScript.create(configs)
	var boss_repository = BossMechanicRepositoryScript.new(configs["boss_mechanics"])
	var controller = BattleSessionControllerScript.new(
		{
			"character_state": character,
			"core_stats": configs["core_stats"],
			"professions": configs["professions"],
			"combat_runtime": configs["combat_runtime"],
			"session_runtime": configs["session_runtime"],
			"stage_repository": StageRepositoryScript.new(configs["stages"]),
			"boss_mechanic_repository": boss_repository,
			"enemy_factory": EnemyFactoryScript.new(configs["combat_runtime"], boss_repository),
			"skill_repository": SkillRepositoryScript.new(configs["skills"]),
			"session_rng": GameRNGScript.new(77123),
			"reward_settlement_service": reward_runtime["settlement_service"],
			"cultivation_state": environment["cultivation"],
			"cultivation_contribution_calculator": environment["contribution_calculator"],
		}
	)
	assert_true(controller.start_auto_battle(), "cultivation-aware battle starts")
	var first_metadata: Dictionary = controller.get_active_encounter_metadata()
	var first_combat: Dictionary = controller.get_current_combat_state()
	assert_approx(first_metadata["profession_exp_multiplier_snapshot"], 1.01, "encounter freezes initial profession multiplier")

	var changed: Dictionary = environment["cultivation"].to_dictionary()
	changed["selected_path_id"] = "dao_comprehension"
	changed["techniques"]["dao_comprehension_art"] = {"level": 3, "insight": 0}
	changed["techniques"]["fire_spirit_art"] = {"level": 1, "insight": 0}
	changed["spiritual_root_allocations"]["fire"] = 2
	changed["equipped_inheritance_technique_ids"][0] = "fire_spirit_art"
	changed["pill_consumed_counts"]["body_tempering_pill"] = 1
	assert_true(environment["cultivation"].restore_snapshot(changed), "mid-encounter cultivation mutation commits long-term state")
	assert_equal(controller.get_current_combat_state(), first_combat, "mid-encounter cultivation mutation does not alter CombatState")
	assert_equal(controller.get_active_encounter_metadata(), first_metadata, "mid-encounter mutation does not alter frozen reward metadata")

	var guard := 0
	while int(controller.get_state().get("battle_serial", 0)) < 2 and guard < 1000:
		controller.advance(0.05)
		guard += 1
	assert_true(
		guard < 1000 and controller.has_active_battle(),
		"next encounter starts after first settlement: %s" % controller.get_state(),
	)
	var second_metadata: Dictionary = controller.get_active_encounter_metadata()
	var second_combat: Dictionary = controller.get_current_combat_state()
	if second_metadata.is_empty() or second_combat.is_empty():
		return
	assert_approx(second_metadata["profession_exp_multiplier_snapshot"], 1.236, "next encounter reads new path and technique multiplier")
	assert_true(float((second_combat.get("player", {}) as Dictionary).get("max_hp", 0.0)) > float((first_combat.get("player", {}) as Dictionary).get("max_hp", 0.0)), "next encounter reads new permanent-pill HP contribution")
	assert_true(float((second_combat.get("player", {}) as Dictionary).get("skill_damage_multiplier", 0.0)) > float((first_combat.get("player", {}) as Dictionary).get("skill_damage_multiplier", 0.0)), "next encounter reads newly equipped inheritance contribution")
	var first_settlement: Dictionary = controller.get_state().get("last_reward_settlement", {})
	assert_equal(first_settlement["grant"]["profession_exp"], 3, "first victory uses encounter-start multiplier with deterministic floor")


func _test_offline_combat_uses_loaded_cultivation_snapshot() -> void:
	var environment := OfflineRuntimeFactoryScript.new().create()
	assert_equal(environment.get("error", "missing"), "", "Offline cultivation fixture loads")
	var character = environment["character_state"]
	character.global_layer = 12
	character.major_realm = "body_refinement"
	character.minor_layer = 3
	var cultivation: Dictionary = environment["cultivation_state"].to_dictionary()
	cultivation["selected_path_id"] = "dao_comprehension"
	cultivation["techniques"]["dao_comprehension_art"] = {"level": 12, "insight": 0}
	assert_true(environment["cultivation_state"].restore_snapshot(cultivation), "Offline loaded cultivation fixture restores")
	var result: Dictionary = environment["service"].settle(1700000000, 1700001799)
	assert_true(result.get("success", false), "Offline cultivation-aware combat settles")
	var victories := int(result.get("estimated_victories", 0))
	assert_true(victories > 0, "Offline representative combat estimates victories")
	assert_equal(result["profession_exp_gained"], victories * 4, "Offline profession EXP uses floor(3 * 1.344) per victory")
