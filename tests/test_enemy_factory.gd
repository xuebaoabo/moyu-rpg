extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	var stages = StageRepositoryScript.new(balance.get_config("stages"))
	var boss_mechanics = BossMechanicRepositoryScript.new(
		balance.get_config("boss_mechanics")
	)
	var factory = EnemyFactoryScript.new(
		balance.get_config("combat_runtime"), boss_mechanics
	)
	for stage_number in stages.get_stage_numbers():
		var stage: Dictionary = stages.get_stage(stage_number)
		var enemy = factory.create_from_stage(stage)
		assert_true(enemy != null, "stage %d creates an enemy" % stage_number)
		if enemy == null:
			continue
		assert_equal(enemy.stage_number, stage_number, "enemy retains stage number %d" % stage_number)
		assert_equal(enemy.enemy_type_id, stage.get("enemy_type_id"), "enemy type comes from stage %d" % stage_number)
		assert_approx(enemy.max_hp, float(stage["hp"]), "enemy HP comes from stage %d" % stage_number)
		assert_approx(enemy.current_hp, enemy.max_hp, "enemy starts at full HP for stage %d" % stage_number)
		assert_approx(enemy.atk, float(stage["atk"]), "enemy ATK comes from stage %d" % stage_number)
		assert_approx(enemy.def, float(stage["def"]), "enemy DEF comes from stage %d" % stage_number)
		assert_approx(enemy.aps, 1.0, "enemy APS comes from runtime config for stage %d" % stage_number)
	var source_stage := stages.get_stage(1)
	var isolated_enemy = factory.create_from_stage(source_stage)
	source_stage["hp"] = 999999
	assert_approx(isolated_enemy.max_hp, 100.0, "enemy state is isolated from stage data")
	assert_true(factory.create_from_stage({}) == null, "empty stage does not create an enemy")
	for invalid_hp in [0, -1]:
		assert_true(
			factory.create_from_stage(
				{
					"number": 1,
					"enemy_type_id": "fixture",
					"hp": invalid_hp,
					"atk": 0,
					"def": 0,
				}
			) == null,
			"enemy factory rejects stage HP %d" % invalid_hp
		)
