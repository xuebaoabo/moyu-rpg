extends "res://tests/support/test_suite.gd"

const ActiveSkillResolverScript = preload(
	"res://scripts/combat/active_skill_resolver.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const EquipmentEvaluationResultScript = preload(
	"res://scripts/equipment/equipment_evaluation_result.gd"
)
const EquipmentEvaluationServiceScript = preload(
	"res://scripts/equipment/equipment_evaluation_service.gd"
)
const EquipmentInstanceScript = preload(
	"res://scripts/equipment/equipment_instance.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentRecommendationClassifierScript = preload(
	"res://scripts/equipment/equipment_recommendation_classifier.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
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

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"


class StubComparisonService:
	extends RefCounted

	var result: Dictionary

	func _init(p_result: Dictionary) -> void:
		result = p_result.duplicate(true)

	func is_valid() -> bool:
		return true

	func preview(_candidate) -> Dictionary:
		return result.duplicate(true)

	func get_last_error() -> String:
		return ""


class RecordingCombatEngine:
	extends RefCounted

	var engine
	var records: Array

	func _init(
		core_stats: Dictionary,
		combat_runtime: Dictionary,
		combat_rng,
		p_records: Array
	) -> void:
		engine = CombatEngineScript.new(core_stats, combat_runtime, combat_rng)
		records = p_records

	func start_battle(
		player_stats: Dictionary,
		profession_id: String,
		profession_level: int,
		enemy,
		skills: Variant = {},
		active_legendary_rule_ids: Variant = [],
		active_legendary_rules: Variant = []
	) -> bool:
		var skill_ids: Array[String] = []
		if typeof(skills) == TYPE_ARRAY:
			for skill_value in skills as Array:
				if typeof(skill_value) == TYPE_DICTIONARY:
					skill_ids.append(String(skill_value.get("id", "")))
		var accepted: bool = engine.start_battle(
			player_stats,
			profession_id,
			profession_level,
			enemy,
			skills,
			active_legendary_rule_ids,
			active_legendary_rules,
		)
		records.append(
			{
				"accepted": accepted,
				"profession_id": profession_id,
				"profession_level": profession_level,
				"skill_ids": skill_ids,
				"active_legendary_rule_ids": (
					active_legendary_rule_ids as Array
				).duplicate(),
			}
		)
		return accepted

	func run_to_completion():
		var result = engine.run_to_completion()
		if not records.is_empty():
			records[-1]["final_state"] = engine.get_state()
		return result


var _configs: Dictionary = {}
var _offline_combat_records: Array = []


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_test_session_uses_unlock_and_encounter_snapshot()
	_test_offline_uses_full_formal_combat_engine()
	_test_equipment_synergy_reasons_are_explanatory_only()
	_test_production_main_startup_and_save_smoke()


func _test_session_uses_unlock_and_encounter_snapshot() -> void:
	var environment := M11BatchBRuntimeFactoryScript.new().create()
	assert_equal(environment.get("error", "missing"), "", "Session fixture loads")
	if not String(environment.get("error", "")).is_empty():
		return
	var character = environment["character"]
	character.global_layer = 18
	var locked_controller = _new_session_controller(environment)
	assert_true(locked_controller.start_auto_battle(), "pre-unlock encounter starts")
	var locked_metadata: Dictionary = locked_controller.get_active_encounter_metadata()
	var locked_combat: Dictionary = locked_controller.get_current_combat_state()
	assert_equal(
		locked_metadata["skill_ids_snapshot"],
		["warrior_heavy_slash"],
		"Session resolves primary only before secondary unlock",
	)

	character.global_layer = 19
	character.set_active_profession_progress(30, 0)
	assert_equal(
		locked_controller.get_current_combat_state(),
		locked_combat,
		"mid-encounter layer and profession growth cannot mutate CombatState",
	)
	assert_equal(
		locked_controller.get_active_encounter_metadata(),
		locked_metadata,
		"mid-encounter growth cannot mutate the encounter skill/reward snapshot",
	)

	var unlocked_controller = _new_session_controller(environment)
	assert_true(unlocked_controller.start_auto_battle(), "post-unlock encounter starts")
	var unlocked_metadata: Dictionary = unlocked_controller.get_active_encounter_metadata()
	assert_equal(
		unlocked_metadata["skill_ids_snapshot"],
		["warrior_heavy_slash", "warrior_war_cry"],
		"next encounter resolves the newly unlocked secondary skill",
	)
	assert_equal(
		int(unlocked_metadata["profession_level_snapshot"]),
		30,
		"next encounter freezes the current profession level",
	)
	assert_equal(
		int(unlocked_controller.get_current_combat_state()["profession_passive"]["maximum_stacks"]),
		12,
		"next encounter resolves the level-30 passive milestone",
	)


func _test_offline_uses_full_formal_combat_engine() -> void:
	_offline_combat_records.clear()
	var environment := OfflineRuntimeFactoryScript.new().create()
	assert_equal(environment.get("error", "missing"), "", "Offline fixture loads")
	if not String(environment.get("error", "")).is_empty():
		return
	environment["character_state"].global_layer = 19
	environment["service"] = OfflineRuntimeFactoryScript.new().create_service(
		environment,
		{"combat_engine_factory": Callable(self, "_create_recording_combat_engine")},
	)
	var result: Dictionary = environment["service"].settle(1700000000, 1700000060)
	assert_true(result.get("success", false), "Offline representative settlement succeeds")
	assert_equal(_offline_combat_records.size(), 1, "one partial chunk runs one representative combat")
	if _offline_combat_records.is_empty():
		return
	var record: Dictionary = _offline_combat_records[0]
	assert_equal(
		record["skill_ids"],
		["warrior_heavy_slash", "warrior_war_cry"],
		"Offline passes the full FeatureUnlock-resolved skill set to CombatEngine",
	)
	assert_equal(
		String(record["final_state"]["profession_passive"]["passive_id"]),
		"warrior_fighting_spirit",
		"Offline representative combat executes the same formal passive runtime",
	)


func _test_equipment_synergy_reasons_are_explanatory_only() -> void:
	var combat_math = CombatMathScript.new(_configs["core_stats"])
	var skill_repository = SkillRepositoryScript.new(_configs["skills"])
	var feature_unlock = FeatureUnlockResolverScript.new(_configs["progression"])
	var classifier = EquipmentRecommendationClassifierScript.new(
		_configs["equipment_evaluation"]
	)
	for profession_id in ["warrior", "ranger", "mage"]:
		var character = CharacterStateScript.create_default(
			_configs["core_stats"],
			_configs["progression"],
			_configs["equipment_slots"],
			profession_id,
		)
		character.global_layer = 19
		var before: Dictionary = character.to_dictionary()
		var current := _synthetic_stats()
		var preview: Dictionary = current.duplicate(true)
		match profession_id:
			"warrior":
				preview["atk"] = 11.0
			"ranger":
				preview["atk"] = 11.0
				preview["crit_rate"] = 0.06
			"mage":
				preview["haste"] = 0.1
		var candidate = _equipment("candidate-%s" % profession_id)
		var comparison = StubComparisonService.new(
			_comparison(candidate, current, preview, combat_math)
		)
		var service = EquipmentEvaluationServiceScript.new(
			{
				"character_state": character,
				"equipment_comparison_service": comparison,
				"combat_math": combat_math,
				"skill_repository": skill_repository,
				"feature_unlock_resolver": feature_unlock,
				"equipment_evaluation": _configs["equipment_evaluation"],
			}
		)
		var first = service.evaluate(candidate)
		var second = service.evaluate(candidate)
		assert_true(first.is_success(), "%s synergy evaluation succeeds" % profession_id)
		assert_equal(
			first.synergy_reasons,
			["profession_passive_synergy", "secondary_skill_synergy"],
			"%s exposes deterministic passive and secondary reasons" % profession_id,
		)
		assert_equal(first.to_dictionary(), second.to_dictionary(), "%s synergy evaluation is deterministic" % profession_id)
		assert_equal(character.to_dictionary(), before, "%s synergy evaluation is read-only" % profession_id)

		var recommendation = classifier.classify(first)
		var without_synergy_data: Dictionary = first.to_dictionary()
		without_synergy_data["synergy_reasons"] = []
		var without_synergy = classifier.classify(
			EquipmentEvaluationResultScript.new(without_synergy_data)
		)
		assert_equal(
			recommendation.classification,
			without_synergy.classification,
			"%s explanatory reasons do not change M9 classification" % profession_id,
		)
		assert_true(
			recommendation.reason_codes.has("profession_passive_synergy")
			and recommendation.reason_codes.has("secondary_skill_synergy"),
			"%s classifier displays both Batch C reasons" % profession_id,
		)

	var locked_character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	locked_character.global_layer = 18
	var locked_current := _synthetic_stats()
	var locked_preview: Dictionary = locked_current.duplicate(true)
	locked_preview["atk"] = 11.0
	var locked_candidate = _equipment("locked-candidate")
	var locked_service = EquipmentEvaluationServiceScript.new(
		{
			"character_state": locked_character,
			"equipment_comparison_service": StubComparisonService.new(
				_comparison(locked_candidate, locked_current, locked_preview, combat_math)
			),
			"combat_math": combat_math,
			"skill_repository": skill_repository,
			"feature_unlock_resolver": feature_unlock,
			"equipment_evaluation": _configs["equipment_evaluation"],
		}
	)
	var locked_result = locked_service.evaluate(locked_candidate)
	assert_equal(
		locked_result.synergy_reasons,
		["profession_passive_synergy"],
		"secondary synergy reason follows the formal feature unlock",
	)


func _test_production_main_startup_and_save_smoke() -> void:
	var scene: PackedScene = load(MAIN_SCENE_PATH)
	assert_true(scene != null, "production Main scene loads for Batch C smoke")
	if scene == null:
		return
	var suffix := str(Time.get_ticks_usec())
	var paths := {
		"save_path": "res://.godot/m11_c_%s_save.json" % suffix,
		"backup_path": "res://.godot/m11_c_%s_save.bak" % suffix,
		"temporary_path": "res://.godot/m11_c_%s_save.tmp" % suffix,
		"backup_temporary_path": "res://.godot/m11_c_%s_save.bak.tmp" % suffix,
		"client_settings_path": "res://.godot/m11_c_%s_settings.cfg" % suffix,
	}
	_cleanup_paths(paths)
	var main = scene.instantiate()
	var overrides := paths.duplicate(true)
	overrides["periodic_save_interval_seconds"] = 3600.0
	overrides["unix_time_provider"] = Callable(self, "_startup_smoke_unix")
	assert_true(main.configure_for_testing(overrides), "production Main accepts isolated Batch C paths")
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	main.set_process(false)
	assert_true(
		main.is_runtime_ready(),
		"production Main initializes with Batch C wiring: %s"
		% main.get_initialization_error(),
	)
	if main.is_runtime_ready():
		var resolver = main.get("_active_skill_resolver")
		assert_true(
			resolver != null and resolver.is_valid(),
			"production Main owns one valid active-skill resolver",
		)
		var legendary_rule_resolver = main.get(
			"_legendary_rule_active_set_resolver"
		)
		assert_true(
			legendary_rule_resolver != null and legendary_rule_resolver.is_valid(),
			"production Main owns one valid Legendary Rule active-set resolver",
		)
		main.get("_character_state").global_layer = 19
		var session = main.get("_session_controller")
		assert_true(session.start_auto_battle(), "production Session starts after secondary unlock")
		assert_equal(
			session.get_active_encounter_metadata()["skill_ids_snapshot"],
			["warrior_heavy_slash", "warrior_war_cry"],
			"production Session receives both resolved skills",
		)
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()
	_cleanup_paths(paths)


func _new_session_controller(environment: Dictionary):
	var configs: Dictionary = environment["configs"]
	var boss_repository = BossMechanicRepositoryScript.new(configs["boss_mechanics"])
	var skill_repository = SkillRepositoryScript.new(configs["skills"])
	var active_skill_resolver = ActiveSkillResolverScript.new(
		{
			"skill_repository": skill_repository,
			"feature_unlock_resolver": FeatureUnlockResolverScript.new(
				configs["progression"]
			),
		}
	)
	return BattleSessionControllerScript.new(
		{
			"character_state": environment["character"],
			"core_stats": configs["core_stats"],
			"professions": configs["professions"],
			"combat_runtime": configs["combat_runtime"],
			"session_runtime": configs["session_runtime"],
			"stage_repository": StageRepositoryScript.new(configs["stages"]),
			"boss_mechanic_repository": boss_repository,
			"enemy_factory": EnemyFactoryScript.new(
				configs["combat_runtime"], boss_repository
			),
			"skill_repository": skill_repository,
			"active_skill_resolver": active_skill_resolver,
			"session_rng": GameRNGScript.new(81173),
			"reward_settlement_service": RewardRuntimeFactoryScript.create(
				configs
			)["settlement_service"],
			"cultivation_state": environment["cultivation"],
			"cultivation_contribution_calculator": environment[
				"contribution_calculator"
			],
		}
	)


func _create_recording_combat_engine(
	core_stats: Dictionary, combat_runtime: Dictionary, combat_rng
):
	return RecordingCombatEngine.new(
		core_stats, combat_runtime, combat_rng, _offline_combat_records
	)


func _startup_smoke_unix() -> int:
	return 1900000000


static func _cleanup_paths(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		for candidate in [path, path + ".replace_old"]:
			if FileAccess.file_exists(candidate):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))


static func _comparison(
	candidate,
	current_stats: Dictionary,
	preview_stats: Dictionary,
	combat_math
) -> Dictionary:
	var current_equipment = _equipment("current")
	var current_power := int(combat_math.battle_power(current_stats))
	var preview_power := int(combat_math.battle_power(preview_stats))
	return {
		"slot": EquipmentSlotScript.WEAPON,
		"current_equipment": current_equipment,
		"candidate_equipment": candidate,
		"current_final_stats": current_stats.duplicate(true),
		"preview_final_stats": preview_stats.duplicate(true),
		"current_battle_power": current_power,
		"preview_battle_power": preview_power,
		"battle_power_delta": preview_power - current_power,
	}


static func _synthetic_stats() -> Dictionary:
	return {
		"hp": 100.0,
		"atk": 10.0,
		"def": 10.0,
		"aps": 1.0,
		"crit_rate": 0.05,
		"crit_damage_multiplier": 1.5,
		"penetration": 0.0,
		"haste": 0.0,
		"basic_attack_damage_multiplier": 1.0,
		"skill_damage_multiplier": 1.0,
		"burn_damage_multiplier": 1.0,
		"boss_damage_multiplier": 1.0,
		"full_hp_damage_multiplier": 1.0,
		"low_hp_damage_multiplier": 1.0,
		"crit_heal_max_hp_ratio": 0.0,
	}


static func _equipment(instance_id: String):
	return EquipmentInstanceScript.new(
		instance_id,
		"weapon",
		1,
		EquipmentRarityScript.COMMON,
		{},
		[],
	)
