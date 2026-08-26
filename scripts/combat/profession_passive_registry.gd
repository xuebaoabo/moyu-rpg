class_name ProfessionPassiveRegistry
extends RefCounted

const MageManaSurgeRuntimeScript = preload(
	"res://scripts/combat/mage_mana_surge_runtime.gd"
)
const RangerHuntingRhythmRuntimeScript = preload(
	"res://scripts/combat/ranger_hunting_rhythm_runtime.gd"
)
const WarriorFightingSpiritRuntimeScript = preload(
	"res://scripts/combat/warrior_fighting_spirit_runtime.gd"
)


static func create_runtime(
	profession_id: String,
	profession_level: int,
	profession_parameters: Dictionary,
	time_epsilon: float
):
	match profession_id:
		"warrior":
			if not _has_parameters(
				profession_parameters,
				[
					"fighting_spirit_interval_seconds",
					"fighting_spirit_damage_per_stack",
					"fighting_spirit_max_stacks",
				],
			):
				return null
			return WarriorFightingSpiritRuntimeScript.new(
				profession_level, profession_parameters, time_epsilon
			)
		"ranger":
			if not _has_parameters(
				profession_parameters,
				["hunting_rhythm_cooldown_reduction_seconds"],
			):
				return null
			return RangerHuntingRhythmRuntimeScript.new(
				profession_level, profession_parameters, time_epsilon
			)
		"mage":
			if not _has_parameters(
				profession_parameters,
				["mana_surge_damage_per_stack", "mana_surge_max_stacks"],
			):
				return null
			return MageManaSurgeRuntimeScript.new(
				profession_level, profession_parameters, time_epsilon
			)
	return null


static func _has_parameters(parameters: Dictionary, ids: Array) -> bool:
	for parameter_id_value in ids:
		if not parameters.has(String(parameter_id_value)):
			return false
	return true
