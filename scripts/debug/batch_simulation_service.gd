class_name BatchSimulationService
extends RefCounted

const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const ActiveSkillResolverScript = preload(
	"res://scripts/combat/active_skill_resolver.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

const ERROR_INVALID_COUNT := "invalid_battle_count"
const ERROR_INVALID_CHARACTER := "invalid_character_state"
const ERROR_INVALID_STAGE := "invalid_stage"
const ERROR_INVALID_STATS := "invalid_player_stats"
const ERROR_INVALID_SKILL := "invalid_skill"
const ERROR_INVALID_ENEMY := "invalid_enemy"
const ERROR_COMBAT_START_REJECTED := "combat_start_rejected"
const ERROR_COMBAT_RESULT_MISSING := "combat_result_missing"
const ERROR_UNSUPPORTED_OUTCOME := "unsupported_outcome"

var _core_stats_config: Dictionary = {}
var _professions_config: Dictionary = {}
var _stages_config: Dictionary = {}
var _combat_runtime_config: Dictionary = {}
var _skills_config: Dictionary = {}
var _boss_mechanics_config: Dictionary = {}
var _progression_config: Dictionary = {}


func _init(
	core_stats_config: Dictionary = {},
	professions_config: Dictionary = {},
	stages_config: Dictionary = {},
	combat_runtime_config: Dictionary = {},
	skills_config: Dictionary = {},
	boss_mechanics_config: Dictionary = {},
	progression_config: Dictionary = {}
) -> void:
	_core_stats_config = core_stats_config.duplicate(true)
	_professions_config = professions_config.duplicate(true)
	_stages_config = stages_config.duplicate(true)
	_combat_runtime_config = combat_runtime_config.duplicate(true)
	_skills_config = skills_config.duplicate(true)
	_boss_mechanics_config = boss_mechanics_config.duplicate(true)
	_progression_config = progression_config.duplicate(true)


func run(character_state, stage_number: int, session_seed: int, battle_count: int) -> Dictionary:
	if battle_count <= 0:
		return _error_result(ERROR_INVALID_COUNT, battle_count)
	if (
		character_state == null
		or not character_state.has_method("foundation_snapshot")
		or not character_state.has_method("to_dictionary")
	):
		return _error_result(ERROR_INVALID_CHARACTER, battle_count)
	var stage_repository = StageRepositoryScript.new(_stages_config)
	var stage: Dictionary = stage_repository.get_stage(stage_number)
	if stage.is_empty():
		return _error_result(ERROR_INVALID_STAGE, battle_count)
	var player_stats: Dictionary = StatCalculatorScript.calculate(
		character_state, _core_stats_config, _professions_config
	)
	if player_stats.is_empty() or float(player_stats.get("hp", 0.0)) <= 0.0:
		return _error_result(ERROR_INVALID_STATS, battle_count)
	var profession_id := String(character_state.get("profession_id"))
	var profession_level := int(character_state.get("profession_level"))
	var skill_repository = SkillRepositoryScript.new(_skills_config)
	var skills: Array[Dictionary] = []
	if not _progression_config.is_empty():
		var active_skill_resolver = ActiveSkillResolverScript.new(
			{
				"skill_repository": skill_repository,
				"feature_unlock_resolver": FeatureUnlockResolverScript.new(
					_progression_config
				),
			}
		)
		skills = active_skill_resolver.resolve(
			profession_id, int(character_state.get("global_layer"))
		)
	else:
		var primary := skill_repository.get_primary_skill(profession_id)
		if not primary.is_empty():
			skills.append(primary)
	if skills.is_empty():
		return _error_result(ERROR_INVALID_SKILL, battle_count)
	var boss_mechanic_repository = BossMechanicRepositoryScript.new(
		_boss_mechanics_config
	)
	var enemy_factory = EnemyFactoryScript.new(
		_combat_runtime_config, boss_mechanic_repository
	)
	var seed_stream = GameRNGScript.new(session_seed)
	var result := _empty_result(battle_count)
	var total_duration := 0.0
	var total_dps := 0.0
	for _battle_index in range(battle_count):
		var enemy = enemy_factory.create_from_stage(stage)
		if enemy == null or not enemy.has_method("to_dictionary"):
			return _error_result(ERROR_INVALID_ENEMY, battle_count)
		var battle_seed := int(seed_stream.next_seed())
		(result["battle_seeds"] as Array).append(battle_seed)
		var combat_rng = GameRNGScript.new(battle_seed)
		var engine = CombatEngineScript.new(
			_core_stats_config, _combat_runtime_config, combat_rng
		)
		if not engine.start_battle(
			player_stats,
			profession_id,
			profession_level,
			enemy,
			skills,
		):
			return _error_result(ERROR_COMBAT_START_REJECTED, battle_count)
		var combat_result = engine.run_to_completion()
		if combat_result == null or not combat_result.has_method("to_dictionary"):
			return _error_result(ERROR_COMBAT_RESULT_MISSING, battle_count)
		var battle_result: Dictionary = combat_result.to_dictionary()
		var outcome := String(battle_result.get("outcome", ""))
		match outcome:
			"victory":
				result["wins"] = int(result["wins"]) + 1
			"defeat":
				result["losses"] = int(result["losses"]) + 1
			"timeout":
				result["timeouts"] = int(result["timeouts"]) + 1
			_:
				return _error_result(ERROR_UNSUPPORTED_OUTCOME, battle_count)
		(result["outcomes"] as Array).append(outcome)
		total_duration += float(battle_result.get("duration_seconds", 0.0))
		total_dps += float(battle_result.get("average_dps", 0.0))
		result["completed_battles"] = int(result["completed_battles"]) + 1
	result["average_duration_seconds"] = total_duration / float(battle_count)
	result["average_dps"] = total_dps / float(battle_count)
	result["ok"] = true
	return result


func _empty_result(battle_count: int) -> Dictionary:
	return {
		"ok": false,
		"error": "",
		"requested_battles": battle_count,
		"completed_battles": 0,
		"wins": 0,
		"losses": 0,
		"timeouts": 0,
		"average_duration_seconds": 0.0,
		"average_dps": 0.0,
		"battle_seeds": [],
		"outcomes": [],
	}


func _error_result(error_id: String, battle_count: int) -> Dictionary:
	var result := _empty_result(battle_count)
	result["error"] = error_id
	return result
