class_name CombatResult
extends RefCounted

var outcome: String = ""
var termination_reason: String = ""
var duration_seconds: float = 0.0
var player_hp_remaining: float = 0.0
var enemy_hp_remaining: float = 0.0
var player_effective_damage: float = 0.0
var enemy_effective_damage: float = 0.0
var average_dps: float = 0.0
var player_basic_attack_count: int = 0
var enemy_basic_attack_count: int = 0
var skill_cast_count: int = 0
var critical_hit_count: int = 0
var damage_packet_count: int = 0
var event_count: int = 0
var seed: int = 0


func to_dictionary() -> Dictionary:
	return {
		"outcome": outcome,
		"termination_reason": termination_reason,
		"duration_seconds": duration_seconds,
		"player_hp_remaining": player_hp_remaining,
		"enemy_hp_remaining": enemy_hp_remaining,
		"player_effective_damage": player_effective_damage,
		"enemy_effective_damage": enemy_effective_damage,
		"average_dps": average_dps,
		"player_basic_attack_count": player_basic_attack_count,
		"enemy_basic_attack_count": enemy_basic_attack_count,
		"skill_cast_count": skill_cast_count,
		"critical_hit_count": critical_hit_count,
		"damage_packet_count": damage_packet_count,
		"event_count": event_count,
		"seed": seed,
	}
