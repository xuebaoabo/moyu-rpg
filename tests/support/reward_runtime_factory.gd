class_name RewardRuntimeTestFactory
extends RefCounted

const BattleRewardResolverScript = preload(
	"res://scripts/reward/battle_reward_resolver.gd"
)
const BattleRewardSettlementServiceScript = preload(
	"res://scripts/reward/battle_reward_settlement_service.gd"
)
const CharacterProgressionServiceScript = preload(
	"res://scripts/reward/character_progression_service.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const BreakthroughServiceScript = preload(
	"res://scripts/cultivation/breakthrough_service.gd"
)


static func create(configs: Dictionary, wallet_override = null) -> Dictionary:
	var wallet = (
		wallet_override
		if wallet_override != null
		else ResourceWalletScript.new(configs.get("resources", {}))
	)
	var progression_service = CharacterProgressionServiceScript.new(
		configs.get("core_stats", {}),
		configs.get("progression", {}),
		configs.get("professions", {}),
	)
	var resolver = BattleRewardResolverScript.new(
		configs.get("reward_policy", {})
	)
	var settlement_service = BattleRewardSettlementServiceScript.new(
		resolver,
		progression_service,
		wallet,
	)
	var breakthrough_service = BreakthroughServiceScript.new(
		configs.get("progression", {})
	)
	return {
		"wallet": wallet,
		"progression_service": progression_service,
		"resolver": resolver,
		"settlement_service": settlement_service,
		"breakthrough_service": breakthrough_service,
	}


static func create_settlement_service(configs: Dictionary):
	return create(configs)["settlement_service"]
