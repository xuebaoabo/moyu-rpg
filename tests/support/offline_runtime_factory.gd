class_name OfflineRuntimeFactory
extends RefCounted

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const ActiveSkillResolverScript = preload(
	"res://scripts/combat/active_skill_resolver.gd"
)
const AutoSalvageServiceScript = preload(
	"res://scripts/equipment/auto_salvage_service.gd"
)
const AutoSalvageSettingsScript = preload(
	"res://scripts/equipment/auto_salvage_settings.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleRewardResolverScript = preload(
	"res://scripts/reward/battle_reward_resolver.gd"
)
const BattleSessionStateScript = preload(
	"res://scripts/session/battle_session_state.gd"
)
const CharacterProgressionServiceScript = preload(
	"res://scripts/reward/character_progression_service.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const CollectionStateScript = preload("res://scripts/collection/collection_state.gd")
const CultivationContributionCalculatorScript = preload(
	"res://scripts/cultivation/cultivation_contribution_calculator.gd"
)
const CultivationDomainStateScript = preload(
	"res://scripts/cultivation/cultivation_domain_state.gd"
)
const CultivationRulesScript = preload(
	"res://scripts/cultivation/cultivation_rules.gd"
)
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentComparisonServiceScript = preload(
	"res://scripts/equipment/equipment_comparison_service.gd"
)
const EquipmentEvaluationServiceScript = preload(
	"res://scripts/equipment/equipment_evaluation_service.gd"
)
const EquipmentRecommendationClassifierScript = preload(
	"res://scripts/equipment/equipment_recommendation_classifier.gd"
)
const EquipmentInstanceSerialScript = preload(
	"res://scripts/equipment/equipment_instance_serial.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentLoadoutScript = preload(
	"res://scripts/equipment/equipment_loadout.gd"
)
const LegendaryRuleActiveSetResolverScript = preload(
	"res://scripts/equipment/legendary_rule_active_set_resolver.gd"
)
const EquipmentRepositoryScript = preload(
	"res://scripts/equipment/equipment_repository.gd"
)
const EquipmentSalvageServiceScript = preload(
	"res://scripts/equipment/equipment_salvage_service.gd"
)
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const OfflineServiceScript = preload("res://scripts/offline/offline_service.gd")
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const SafeCommonAutoSalvagePolicyScript = preload(
	"res://scripts/equipment/safe_common_auto_salvage_policy.gd"
)
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")


func create(options: Dictionary = {}) -> Dictionary:
	var balance = BalanceRepositoryScript.new()
	if not balance.load_from_directory():
		return {"error": balance.get_error_report()}
	var configs: Dictionary = {}
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		configs[config_id] = balance.get_config(config_id)
	if bool(options.get("force_normal_drop", false)):
		var drops: Dictionary = configs["loot"]["drops"]
		(drops["normal"] as Dictionary)["equipment_drop_chance"] = 1.0
	if bool(options.get("force_common_rarity", false)):
		var weights: Dictionary = configs["loot"]["quality_weights"]
		for rarity_id in weights:
			weights[rarity_id] = 1.0 if String(rarity_id) == "common" else 0.0
	if bool(options.get("force_legendary_rarity", false)):
		var weights: Dictionary = configs["loot"]["quality_weights"]
		for rarity_id in weights:
			weights[rarity_id] = 1.0 if String(rarity_id) == "legendary" else 0.0

	var equipment_repository = EquipmentRepositoryScript.new(
		configs["equipment"], configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(configs["affixes"])
	var collection_state = CollectionStateScript.new(
		affix_repository.get_legendary_rule_ids()
	)
	var character_state = CharacterStateScript.create_default(
		configs["core_stats"],
		configs["progression"],
		configs["equipment_slots"],
		"warrior",
	)
	var cultivation_state = CultivationDomainStateScript.new(
		configs["cultivation_domain"], configs["alchemy"]
	)
	var cultivation_rules = CultivationRulesScript.new(
		configs["cultivation_domain"], configs["alchemy"], configs["progression"]
	)
	var cultivation_contribution_calculator = (
		CultivationContributionCalculatorScript.new(cultivation_rules)
	)
	var progression_state = BattleSessionStateScript.new()
	progression_state.current_stage_number = 2
	progression_state.highest_cleared_stage = 1
	progression_state.highest_stable_normal_stage = 1
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var enhancement_state = SlotEnhancementStateScript.new(
		configs["equipment_slots"]
	)
	var stat_aggregator = EquipmentStatAggregatorScript.new(
		equipment_repository, affix_repository, enhancement_state
	)
	var wallet = ResourceWalletScript.new(configs["resources"])
	var settings = AutoSalvageSettingsScript.new()
	var feature_unlock = FeatureUnlockResolverScript.new(configs["progression"])
	var skill_repository = SkillRepositoryScript.new(configs["skills"])
	var active_skill_resolver = ActiveSkillResolverScript.new(
		{
			"skill_repository": skill_repository,
			"feature_unlock_resolver": feature_unlock,
		}
	)
	var legendary_rule_active_set_resolver = (
		LegendaryRuleActiveSetResolverScript.new(
			{
				"equipment_loadout": loadout,
				"feature_unlock_resolver": feature_unlock,
				"affix_repository": affix_repository,
			}
		)
	)
	var salvage_service = EquipmentSalvageServiceScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"wallet": wallet,
			"equipment_repository": equipment_repository,
		}
	)
	var safe_policy = SafeCommonAutoSalvagePolicyScript.new(equipment_repository)
	var combat_math = CombatMathScript.new(configs["core_stats"])
	var comparison_service = EquipmentComparisonServiceScript.new(
		{
			"character_state": character_state,
			"equipment_loadout": loadout,
			"equipment_repository": equipment_repository,
			"affix_repository": affix_repository,
			"equipment_stat_aggregator": stat_aggregator,
			"slot_enhancement_state": enhancement_state,
			"core_stats": configs["core_stats"],
			"professions": configs["professions"],
			"combat_math": combat_math,
			"cultivation_state": cultivation_state,
			"cultivation_contribution_calculator": cultivation_contribution_calculator,
		}
	)
	var evaluation_service = EquipmentEvaluationServiceScript.new(
		{
			"character_state": character_state,
			"equipment_comparison_service": comparison_service,
			"combat_math": combat_math,
			"skill_repository": skill_repository,
			"feature_unlock_resolver": feature_unlock,
			"equipment_loadout": loadout,
			"affix_repository": affix_repository,
			"equipment_evaluation": configs["equipment_evaluation"],
		}
	)
	var recommendation_classifier = EquipmentRecommendationClassifierScript.new(
		configs["equipment_evaluation"]
	)
	var auto_salvage_service = AutoSalvageServiceScript.new(
		{
			"settings": settings,
			"feature_unlock_resolver": feature_unlock,
			"character_state": character_state,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": equipment_repository,
			"policy": safe_policy,
			"salvage_service": salvage_service,
			"evaluation_service": evaluation_service,
			"recommendation_classifier": recommendation_classifier,
		}
	)
	var environment := {
		"error": "",
		"configs": configs,
		"character_state": character_state,
		"cultivation_state": cultivation_state,
		"cultivation_rules": cultivation_rules,
		"cultivation_contribution_calculator": cultivation_contribution_calculator,
		"progression_state": progression_state,
		"stage_repository": StageRepositoryScript.new(configs["stages"]),
		"equipment_repository": equipment_repository,
		"affix_repository": affix_repository,
		"collection_state": collection_state,
		"equipment_generator": EquipmentGeneratorScript.new(
			equipment_repository, affix_repository
		),
		"inventory": inventory,
		"loadout": loadout,
		"slot_enhancement_state": enhancement_state,
		"equipment_stat_aggregator": stat_aggregator,
		"equipment_instance_serial": EquipmentInstanceSerialScript.new(),
		"wallet": wallet,
		"auto_salvage_settings": settings,
		"auto_salvage_service": auto_salvage_service,
		"equipment_evaluation_service": evaluation_service,
		"equipment_recommendation_classifier": recommendation_classifier,
		"feature_unlock_resolver": feature_unlock,
		"skill_repository": skill_repository,
		"active_skill_resolver": active_skill_resolver,
		"legendary_rule_active_set_resolver": legendary_rule_active_set_resolver,
		"loot_repository": LootRepositoryScript.new(configs["loot"]),
		"reward_resolver": BattleRewardResolverScript.new(
			configs["reward_policy"]
		),
		"character_progression_service": CharacterProgressionServiceScript.new(
			configs["core_stats"], configs["progression"], configs["professions"]
		),
	}
	environment["service"] = create_service(environment, options)
	return environment


func create_service(
	environment: Dictionary, overrides: Dictionary = {}
):
	var configs: Dictionary = environment["configs"]
	var dependencies := {
		"offline_config": configs["offline"],
		"core_stats": configs["core_stats"],
		"professions": configs["professions"],
		"combat_runtime": configs["combat_runtime"],
		"session_runtime": configs["session_runtime"],
		"character_state": environment["character_state"],
		"progression_source": environment["progression_state"],
		"stage_repository": environment["stage_repository"],
		"enemy_factory": EnemyFactoryScript.new(configs["combat_runtime"]),
		"skill_repository": environment["skill_repository"],
		"active_skill_resolver": environment["active_skill_resolver"],
		"legendary_rule_active_set_resolver": environment[
			"legendary_rule_active_set_resolver"
		],
		"equipment_loadout": environment["loadout"],
		"equipment_stat_aggregator": environment["equipment_stat_aggregator"],
		"reward_resolver": environment["reward_resolver"],
		"character_progression_service": environment["character_progression_service"],
		"wallet": environment["wallet"],
		"loot_repository": environment["loot_repository"],
		"equipment_repository": environment["equipment_repository"],
		"equipment_generator": environment["equipment_generator"],
		"equipment_inventory": environment["inventory"],
		"collection_state": environment["collection_state"],
		"equipment_instance_serial": environment["equipment_instance_serial"],
		"auto_salvage_service": environment["auto_salvage_service"],
		"cultivation_state": environment["cultivation_state"],
		"cultivation_contribution_calculator": environment[
			"cultivation_contribution_calculator"
		],
	}
	for dependency_id in overrides:
		dependencies[dependency_id] = overrides[dependency_id]
	return OfflineServiceScript.new(dependencies)
