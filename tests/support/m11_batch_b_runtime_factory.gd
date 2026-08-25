class_name M11BatchBRuntimeFactory
extends RefCounted

const AlchemyServiceScript = preload(
	"res://scripts/cultivation/alchemy_service.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterProgressionServiceScript = preload(
	"res://scripts/reward/character_progression_service.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CultivationContributionCalculatorScript = preload(
	"res://scripts/cultivation/cultivation_contribution_calculator.gd"
)
const CultivationDomainStateScript = preload(
	"res://scripts/cultivation/cultivation_domain_state.gd"
)
const CultivationGameplayServiceScript = preload(
	"res://scripts/cultivation/cultivation_gameplay_service.gd"
)
const CultivationRulesScript = preload(
	"res://scripts/cultivation/cultivation_rules.gd"
)
const CultivationTimeSettlementServiceScript = preload(
	"res://scripts/cultivation/cultivation_time_settlement_service.gd"
)
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")


func create(options: Dictionary = {}) -> Dictionary:
	var balance = BalanceRepositoryScript.new()
	if not balance.load_from_directory():
		return {"error": balance.get_error_report()}
	var configs: Dictionary = {}
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		configs[config_id] = balance.get_config(config_id)
	for config_id in ["cultivation_domain", "alchemy", "progression"]:
		var option_id := "%s_config" % config_id
		if typeof(options.get(option_id)) == TYPE_DICTIONARY:
			configs[config_id] = (options[option_id] as Dictionary).duplicate(true)
	var character = CharacterStateScript.create_default(
		configs["core_stats"],
		configs["progression"],
		configs["equipment_slots"],
		String(options.get("profession_id", "warrior")),
	)
	var cultivation = CultivationDomainStateScript.new(
		configs["cultivation_domain"], configs["alchemy"]
	)
	var wallet = ResourceWalletScript.new(configs["resources"])
	var rules = CultivationRulesScript.new(
		configs["cultivation_domain"],
		configs["alchemy"],
		configs["progression"],
	)
	var progression_service = CharacterProgressionServiceScript.new(
		configs["core_stats"], configs["progression"], configs["professions"]
	)
	var feature_unlock = FeatureUnlockResolverScript.new(configs["progression"])
	var active_battle_probe = options.get("active_battle_probe")
	var action_dependencies := {
		"character_state": character,
		"cultivation_state": cultivation,
		"wallet": wallet,
		"rules": rules,
	}
	if typeof(active_battle_probe) == TYPE_CALLABLE:
		action_dependencies["active_battle_query"] = active_battle_probe
	var environment := {
		"error": "",
		"configs": configs,
		"character": character,
		"cultivation": cultivation,
		"wallet": wallet,
		"rules": rules,
		"feature_unlock": feature_unlock,
		"progression_service": progression_service,
		"contribution_calculator": CultivationContributionCalculatorScript.new(rules),
		"gameplay": CultivationGameplayServiceScript.new(action_dependencies),
		"alchemy": AlchemyServiceScript.new(
			{
				"character_state": character,
				"cultivation_state": cultivation,
				"wallet": wallet,
				"rules": rules,
				"feature_unlock_resolver": feature_unlock,
				"character_progression_service": progression_service,
			}
		),
		"time": CultivationTimeSettlementServiceScript.new(
			{
				"character_state": character,
				"cultivation_state": cultivation,
				"wallet": wallet,
				"rules": rules,
				"feature_unlock_resolver": feature_unlock,
				"character_progression_service": progression_service,
			}
		),
	}
	return environment
