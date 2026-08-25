class_name BossMechanicRegistry
extends RefCounted

const PeriodicAtkStackRuntimeScript = preload(
	"res://scripts/combat/boss_periodic_atk_stack_runtime.gd"
)
const PeriodicRegenerationRuntimeScript = preload(
	"res://scripts/combat/boss_periodic_regeneration_runtime.gd"
)
const TimedDefenseOverloadRuntimeScript = preload(
	"res://scripts/combat/boss_timed_defense_overload_runtime.gd"
)
const PostCriticalDefenseStackRuntimeScript = preload(
	"res://scripts/combat/boss_post_critical_defense_stack_runtime.gd"
)
const PeriodicDamageReductionWindowRuntimeScript = preload(
	"res://scripts/combat/boss_periodic_damage_reduction_window_runtime.gd"
)

const TYPE_PERIODIC_ATK_STACK := "periodic_atk_stack"
const TYPE_PERIODIC_MAX_HP_REGENERATION := "periodic_max_hp_regeneration"
const TYPE_TIMED_DEFENSE_OVERLOAD := "timed_defense_overload"
const TYPE_POST_CRITICAL_DEFENSE_STACK := "post_critical_defense_stack"
const TYPE_PERIODIC_DAMAGE_REDUCTION_WINDOW := (
	"periodic_damage_reduction_window"
)


static func create_runtime(config: Dictionary, enemy_snapshot: Dictionary):
	if config.is_empty():
		return null
	match String(config.get("type", "")):
		TYPE_PERIODIC_ATK_STACK:
			return PeriodicAtkStackRuntimeScript.new(config, enemy_snapshot)
		TYPE_PERIODIC_MAX_HP_REGENERATION:
			return PeriodicRegenerationRuntimeScript.new(config, enemy_snapshot)
		TYPE_TIMED_DEFENSE_OVERLOAD:
			return TimedDefenseOverloadRuntimeScript.new(config, enemy_snapshot)
		TYPE_POST_CRITICAL_DEFENSE_STACK:
			return PostCriticalDefenseStackRuntimeScript.new(
				config, enemy_snapshot
			)
		TYPE_PERIODIC_DAMAGE_REDUCTION_WINDOW:
			return PeriodicDamageReductionWindowRuntimeScript.new(
				config, enemy_snapshot
			)
		_:
			return null
